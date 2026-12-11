# api: list procedures, functions or types with ripgrep, pick one with fzy,
# then open it. In a terminal it runs vis on that line; in a pipe (vis's
# Space f/t and :api, home/vis/config/api.lua) it prints FILE:LINE.
# The idea comes from James Orcales' "I stopped using LSPs" (YouTube, 18:28):
# preset regexes per language instead of LSP completion for API discovery.

usage() {
  cat >&2 <<'EOF'
usage: api [-f|-t] [-l] [TARGET]
  -f  procedures, functions, methods (default)
  -t  types
  -l  print the list, do not pick
TARGET:
  FILE       the file, its package (directory), its project (git repository),
             then the standard library: core:, base: and vendor: for Odin,
             std: for Go and Zig, none for TS. With an empty query, and
             between equal matches, fzy keeps that order
  (none)     the same from the current directory: its files, the project,
             then the standard library of its main language
  DIR        every source file under DIR, no standard library
  core:os    Odin collections core:, base:, vendor: (ODIN_ROOT or odin root)
  std:fs.path  Zig std (zig env), std alone for all of it
  net/http   a Go package, std or a go.mod dependency (go list)
EOF
  exit 2
}

die() {
  echo "api: $*" >&2
  exit 1
}

kind=f
list=
while getopts ftlh opt; do
  case $opt in
    f | t) kind=$opt ;;
    l) list=1 ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[ $# -le 1 ] || usage
target=${1:-}

lang_of() {
  case $1 in
    *.odin) echo odin ;;
    *.go) echo go ;;
    *.zig) echo zig ;;
    *.ts | *.tsx | *.mts | *.cts | *.js | *.mjs | *.svelte) echo ts ;;
  esac
}

# the language with the most files under a directory
lang_of_dir() {
  local ign=()
  case $(realpath -- "$1") in
    */node_modules | */node_modules/*) ign=(--no-ignore-parent) ;;
  esac
  { rg --files "${ign[@]}" -- "$1" 2>/dev/null || true; } |
    sed -n -e 's/.*\.odin$/odin/p' -e 's/.*\.go$/go/p' -e 's/.*\.zig$/zig/p' \
      -e 's/.*\.\(ts\|tsx\|mts\|cts\|js\|mjs\|svelte\)$/ts/p' |
    sort | uniq -c | sort -rn | sed -n '1s/^ *[0-9]* //p'
}

# standard libraries: the toolchains come from each project's devshell (dev)
odin_dir() {
  if [ -n "${ODIN_ROOT:-}" ]; then
    echo "${ODIN_ROOT%/}"
  else
    odin root 2>/dev/null | sed 's|/$||'
  fi
}
# zig env prints ZON (.std_dir = "…") since 0.14, JSON ("std_dir": "…") before
zig_std_dir() {
  zig env 2>/dev/null | sed -n 's/.*std_dir"\{0,1\} *[=:] *"\([^"]*\)".*/\1/p'
}
go_std_dir() {
  local goroot
  goroot=$(go env GOROOT 2>/dev/null) && echo "$goroot/src"
}

# Narrow: rg runs in root and searches paths there (. or files).
# Wide (a file, or no target): the project, then each standard library directory
lang=
wide=
root=
paths=(.)
depth=()
if [ -z "$target" ]; then
  lang=$(lang_of_dir .)
  [ -n "$lang" ] || die "no Odin, Go, Zig or TS/Svelte files under $PWD"
  wide=1
elif [ -f "$target" ]; then
  lang=$(lang_of "$target")
  [ -n "$lang" ] || die "$target: not an Odin, Go, Zig or TS/Svelte file"
  wide=1
elif [ -d "$target" ]; then
  root=$target
else
  case $target in
    core:* | base:* | vendor:*)
      odin=$(odin_dir) || odin=
      [ -n "$odin" ] || die "$target: needs ODIN_ROOT or odin in PATH (run dev)"
      root=$odin/${target%%:*}/${target#*:}
      [ -d "$root" ] || die "$target: $root does not exist"
      lang=odin
      ;;
    std | std:*)
      std_dir=$(zig_std_dir) || std_dir=
      [ -n "$std_dir" ] || die "$target: needs zig in PATH (run dev)"
      mod=${target#std}
      mod=${mod#:}
      mod=${mod//.//}
      root=$std_dir
      # std.heap is heap.zig and the files in heap/: search both
      if [ -n "$mod" ]; then
        paths=()
        if [ -f "$std_dir/$mod.zig" ]; then
          paths+=("$mod.zig")
        fi
        if [ -d "$std_dir/$mod" ]; then
          paths+=("$mod")
        fi
        [ ${#paths[@]} -gt 0 ] || die "$target: no $mod.zig or $mod/ in $std_dir"
      fi
      lang=zig
      ;;
    *)
      root=$(go list -f '{{.Dir}}' "$target" 2>/dev/null) ||
        die "$target: not a file, a directory, core:/base:/vendor:, std: or a Go package"
      lang=go
      depth=(--max-depth 1)
      ;;
  esac
fi

file=
pkg=
project=
std_labels=()
std_dirs=()
std_args=()
if [ -n "$wide" ]; then
  if [ -n "$target" ]; then
    file=$(realpath -- "$target")
    pkg=$(dirname -- "$file")
  else
    pkg=$(realpath .)
  fi
  case $lang in
    odin)
      # vendor: (raylib, vulkan, sdl… bindings, 28k procs) last: on a tie,
      # core: wins, then base:
      odin=$(odin_dir) || odin=
      if [ -n "$odin" ]; then
        std_labels=(core: base: vendor:)
        std_dirs=("$odin/core" "$odin/base" "$odin/vendor")
      fi
      ;;
    go)
      go_std=$(go_std_dir) || go_std=
      if [ -n "$go_std" ]; then
        std_labels=(std:)
        std_dirs=("$go_std")
        # the toolchain's own code, and packages no one else can import
        std_args=(-g '!/cmd/' -g '!internal/')
      fi
      ;;
    zig)
      zig_std=$(zig_std_dir) || zig_std=
      if [ -n "$zig_std" ]; then
        std_labels=(std:)
        std_dirs=("$zig_std")
      fi
      ;;
  esac
  for i in "${!std_dirs[@]}"; do
    std_dirs[i]=$(realpath -- "${std_dirs[i]}")
  done
  case $pkg/ in
    # the project's .gitignore hides node_modules: stay in this directory
    */node_modules/*) project=$pkg ;;
    *) project=$(git -C "$pkg" rev-parse --show-toplevel 2>/dev/null) || project=$pkg ;;
  esac
  # inside the standard library: that library is the project
  for d in "${std_dirs[@]}"; do
    case $pkg/ in
      "$d"/*) project= ;;
    esac
  done
else
  root=$(realpath -- "$root")
fi

# rg would read the project's .gitignore, which ignores node_modules
where=${root:-$pkg}
ignore=()
case $where in
  */node_modules | */node_modules/*) ignore=(--no-ignore-parent) ;;
esac

if [ -z "$lang" ]; then
  lang=$(lang_of_dir "$root")
  [ -n "$lang" ] || die "$root: no Odin, Go, Zig or TS/Svelte files"
fi

case $lang in
  odin)
    # top level: what a package exports. Indented and without a body ({) on the
    # line: a foreign block's procs (raylib's InitWindow, core:sys/posix)
    globs=(-g '*.odin' -g '!*_test.odin' -g '!tests/')
    f='^[A-Za-z_]\w*\s*::\s*(?:#\w+\s+)*proc\b|^\s+[A-Za-z_]\w*\s*::\s*(?:#\w+\s+)*proc\b[^{]*$'
    t='^[A-Za-z_]\w*\s*::\s*(?:#\w+\s+)*(?:struct|union|enum|distinct|bit_set|bit_field)\b'
    ;;
  go)
    # exported names only (capital letter); grouped type ( … ) blocks are missed
    globs=(-g '*.go' -g '!*_test.go' -g '!vendor/' -g '!testdata/')
    f='^func\s+(?:\([^)]*\)\s*)?[A-Z]\w*'
    t='^type\s+[A-Z]\w*'
    ;;
  zig)
    # methods stay indented under their container
    globs=(-g '*.zig')
    f='^\s*pub\s+(?:inline\s+|export\s+|extern\s+(?:"\w+"\s+)?)?fn\s+\w+'
    t='^\s*pub\s+const\s+\w+\s*=\s*(?:extern\s+|packed\s+)?(?:struct|enum|union|opaque)\b'
    ;;
  ts)
    # a library's API is its declaration files; a Svelte 5 component's is $props()
    case $where in
      # .d.cts only repeats .d.ts for CommonJS
      */node_modules | */node_modules/*) globs=(-g '*.d.ts' -g '*.d.mts') ;;
      *) globs=(-g '*.{ts,tsx,mts,cts,js,mjs,svelte}' -g '!*.test.*' -g '!*.spec.*') ;;
    esac
    # shellcheck disable=SC2016 # $props is regex text, not a shell variable
    f='^\s*export\s+(?:default\s+)?(?:declare\s+)?(?:async\s+)?function|^\s*export\s+(?:declare\s+)?(?:const|let)\s+\w+\s*[:=]|\$props\(\)'
    t='^\s*export\s+(?:default\s+)?(?:declare\s+)?(?:abstract\s+)?(?:interface|type|class|enum|namespace)\s+\w+|^\s*(?:interface|type)\s+Props\b'
    ;;
esac

case $kind in
  f) pattern=$f ;;
  t) pattern=$t ;;
esac

# search LABEL DIR RANK RG-ARGS…: each match in DIR as
# RANK<tab>LABEL+PATH:LINE: TEXT. RANK is 1 in the file and 2 in its package,
# whose entries show as ./NAME:LINE: TEXT.
# Sorted by path, so entries keep their order in the file. Paths are explicit
# (RG-ARGS end in -- PATHS): with none, rg reads stdin when it is not a
# terminal, and vis gives /dev/null. Tabs become spaces: fzy draws them raw
search() {
  local label=$1 dir=$2 rank=$3
  shift 3
  (
    cd "$dir" || exit 0
    rg --line-number --with-filename --no-heading --color never --sort path \
      "${ignore[@]}" "${globs[@]}" -e "$pattern" "$@" || true
  ) | awk -v label="$label" -v dir="$dir" -v rank="$rank" -v file="$file" -v pkg="$pkg" '
  # no regex per line: Odin core: and base: are 43k lines
  BEGIN {
    near = pkg != "" && (pkg == dir || index(pkg, dir "/") == 1)
    frel = file == "" ? "" : substr(file, length(dir) + 2)
    prel = pkg == dir ? "" : substr(pkg, length(dir) + 2) "/"
  }
  {
    i = index($0, ":")
    rel = substr($0, 1, i - 1)
    if (substr(rel, 1, 2) == "./")
      rel = substr(rel, 3)
    r = rank
    if (near) {
      if (frel != "" && rel == frel)
        r = 1
      else if (substr(rel, 1, length(prel)) == prel && index(substr(rel, length(prel) + 1), "/") == 0)
        r = 2
    }
    rest = substr($0, i + 1)
    j = index(rest, ":")
    code = substr(rest, j + 1)
    if (index(code, "\t"))
      gsub(/\t/, "    ", code)
    # a trailing comment would match too (raylib: GetTime "since InitWindow()")
    c = index(code, " //")
    if (c)
      code = substr(code, 1, c - 1)
    # keep the indent (a method under its type, a foreign proc), collapse the
    # alignment after it (raylib: "InitWindow               :: proc")
    n = 0
    while (substr(code, n + 1, 1) == " ")
      n++
    body = substr(code, n + 1)
    if (index(body, "  "))
      gsub(/  +/, " ", body)
    if (substr(body, length(body)) == " ")
      body = substr(body, 1, length(body) - 1)
    code = substr(code, 1, n) body
    # the space starts a word for fzy, as _ does: init in "11: init" then
    # scores like walker_init, and the tie keeps file > package > std.
    # fzy prefers short lines: the file and its package show as ./NAME
    shown = r <= 2 ? "./" substr(rel, length(prel) + 1) : label rel
    print r "\t" shown ":" substr(rest, 1, j - 1) ": " code
  }'
}

sources() {
  if [ -z "$wide" ]; then
    search "" "$root" 3 "${depth[@]}" -- "${paths[@]}"
    return
  fi
  if [ -n "$project" ]; then
    search "" "$project" 3 -- .
  fi
  for i in "${!std_dirs[@]}"; do
    search "${std_labels[i]}" "${std_dirs[i]}" $((4 + i)) "${std_args[@]}" -- .
  done
}

# a file, not a variable: Odin with vendor: is 120k lines, 10 MB, and bash
# takes half a second to hold and print that
candidates=$(mktemp)
trap 'rm -f "$candidates"' EXIT
tab=$(printf '\t')
sources | sort -s -n -t "$tab" -k1,1 | cut -f2- >"$candidates"
[ -s "$candidates" ] || die "nothing found ($lang -$kind) in ${target:-$PWD}"

if [ -n "$list" ]; then
  cat "$candidates"
  exit 0
fi

rows=$(stty size </dev/tty 2>/dev/null | cut -d' ' -f1) || rows=
if [ -z "$rows" ] || [ "$rows" -lt 5 ]; then
  rows=24
fi
pick=$(fzy -i -l $((rows - 2)) -p "api $lang -$kind> " <"$candidates") || exit 1

# back from LABEL+PATH:LINE: TEXT to a file: ./ is the package, no label the
# project (or root)
dir=${root:-$project}
case $pick in
  ./*)
    dir=$pkg
    pick=${pick#./}
    ;;
  *)
    for i in "${!std_labels[@]}"; do
      case $pick in
        "${std_labels[i]}"*)
          dir=${std_dirs[i]}
          pick=${pick#"${std_labels[i]}"}
          ;;
      esac
    done
    ;;
esac
path=${pick%%:*}
rest=${pick#*:}
line=${rest%%:*}
case $path in
  /*) ;;
  *) path=$dir/$path ;;
esac

if [ -t 1 ]; then
  # exec skips the EXIT trap
  rm -f "$candidates"
  exec vis "+$line" "$path"
fi
printf '%s:%s\n' "$path" "$line"
