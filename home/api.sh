# api [-f|-t] [FILE]: pick a procedure (-f, the default) or a type (-t) with
# vis-menu, listed in this order: FILE, its directory, its project (git
# repository), then the standard library (core: base: vendor: for Odin, std:
# for Go and Zig). No FILE: the current directory and its project, in their
# main language. In a terminal the pick opens in vis; piped (vis's Space f/t,
# home/vis/config/visrc.lua) it prints FILE:LINE.
# The idea is James Orcales' "I stopped using LSPs" (YouTube, 18:28): preset
# regexes per language instead of an LSP. odin, go and zig come from each
# project's devshell (dev, home/shell.nix)

kind=f
case ${1:-} in
  -f | -t)
    kind=${1#-}
    shift
    ;;
esac
file=
dir=$PWD
if [ $# -gt 0 ]; then
  file=$(realpath -- "$1")
  dir=${file%/*}
fi
project=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || project=$dir

lang=${file##*.}
if [ -z "$file" ]; then
  lang=$( { rg --files "$project" || true; } | sed -n 's/.*\.\(odin\|go\|zig\)$/\1/p' |
    sort | uniq -c | sort -rn | awk 'NR == 1 { print $2 }')
fi

# per language: its files, a regex for procedures (f) and one for types (t),
# and its standard library as LABEL DIR pairs
std=()
std_globs=()
case $lang in
  odin)
    # top level, or indented without a body: a foreign block's procs (raylib)
    globs=(-g '*.odin' -g '!*_test.odin' -g '!tests/')
    f='^[A-Za-z_]\w*\s*::\s*(?:#\w+\s+)*proc\b|^\s+[A-Za-z_]\w*\s*::\s*(?:#\w+\s+)*proc\b[^{]*$'
    t='^[A-Za-z_]\w*\s*::\s*(?:#\w+\s+)*(?:struct|union|enum|distinct|bit_set|bit_field)\b'
    if root=$(odin root 2>/dev/null); then
      std=(core: "${root%/}/core" base: "${root%/}/base" vendor: "${root%/}/vendor")
    fi
    ;;
  go)
    # exported names only
    globs=(-g '*.go' -g '!*_test.go' -g '!vendor/' -g '!testdata/')
    f='^func\s+(?:\([^)]*\)\s*)?[A-Z]\w*'
    t='^type\s+[A-Z]\w*'
    if root=$(go env GOROOT 2>/dev/null); then
      std=(std: "$root/src")
      # the toolchain's own code, and packages no one else can import
      std_globs=(-g '!/cmd/' -g '!internal/')
    fi
    ;;
  zig)
    globs=(-g '*.zig')
    f='^\s*pub\s+(?:inline\s+|export\s+|extern\s+(?:"\w+"\s+)?)?fn\s+\w+'
    t='^\s*pub\s+const\s+\w+\s*=\s*(?:extern\s+|packed\s+)?(?:struct|enum|union|opaque)\b'
    if root=$(zig env 2>/dev/null | sed -n 's/.*\.std_dir = "\(.*\)".*/\1/p') && [ -n "$root" ]; then
      std=(std: "$root")
    fi
    ;;
  *)
    echo "api: no Odin, Go or Zig in ${file:-$project}" >&2
    exit 1
    ;;
esac
re=$f
[ "$kind" = f ] || re=$t

# rg keeps the order of its paths, and gets explicit ones: vis gives it
# /dev/null for stdin
list() {
  rg --line-number --no-heading --color never --sort path "${globs[@]}" -e "$re" "$@" || true
}

# std paths show as LABEL+PATH, the project's relative to it; tabs as spaces:
# vis-menu draws them raw
show=()
for ((i = 0; i < ${#std[@]}; i += 2)); do
  show+=(-e "s|^${std[i + 1]}/|${std[i]}|")
done
show+=(-e "s|^$project/||" -e "s/\t/    /g")

pick=$(
  {
    list --max-depth 1 -- ${file:+"$file"} "$dir"
    list -- "$project"
    for ((i = 0; i < ${#std[@]}; i += 2)); do
      list "${std_globs[@]}" -- "${std[i + 1]}"
    done
  } | sed "${show[@]}" | awk '!seen[$0]++' | vis-menu -i -l 20 -p "api $lang -$kind"
) || exit 1

# back from LABEL+PATH:LINE:TEXT to a file
base=$project
for ((i = 0; i < ${#std[@]}; i += 2)); do
  case $pick in
    "${std[i]}"*)
      base=${std[i + 1]}
      pick=${pick#"${std[i]}"}
      ;;
  esac
done
path=$base/${pick%%:*}
line=${pick#*:}
line=${line%%:*}
case $line in
  '' | *[!0-9]*) exit 1 ;;
esac

if [ -t 1 ]; then
  exec vis "+$line" "$path"
fi
echo "$path:$line"
