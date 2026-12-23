---
name: wallpaper
description: Preview, find or set the desktop wallpaper (swaybg in niri, set in home/niri.nix) from wallhaven. Use when the user gives a wallhaven link, asks to change or try a wallpaper, asks for one that suits the theme, or says "keep it" after a preview.
---

# Wallpaper

A link is previewed on screen, with no edit. `home/niri.nix` changes only when the
user keeps the image ("keep it", "set", "change the wallpaper to"). Asked for one
with no link: start at Find.

Run the snippets in the `bash` tool: `jq` is built into it and not installed.

## Preview

Set `id` to the last part of the link (`https://wallhaven.cc/w/<id>`).

```bash
# preview
id=REPLACE
meta=$(curl -sSf "https://wallhaven.cc/api/v1/w/$id") || exit 1
jq -c '.data | {path, resolution, purity, tags: [.tags[].name]}' <<<"$meta"
json=$(nix store prefetch-file --json "$(jq -r .data.path <<<"$meta")") || exit 1
echo "$json"
img=$(jq -r .storePath <<<"$json")
[ -s "$img" ] || exit 1
export NIRI_SOCKET=${NIRI_SOCKET:-$(ls "$XDG_RUNTIME_DIR"/niri.*.sock | head -1)}
old=$(pgrep swaybg)  # not -x: nixpkgs names the process .swaybg-wrapped
niri msg action spawn -- swaybg -m fill -i "$img"
sleep 1.5
new=$(pgrep swaybg | grep -vxF "${old:-none}")
[ -n "$new" ] || { echo "swaybg did not start, old wallpaper kept"; exit 1; }
for p in $old; do kill "$p"; done
sleep 0.5
pgrep -a swaybg
```

- One swaybg line, with the new image: it worked. The JSON has the `hash` for Keep.
- `read` the store path to see the image. `fill` scales it to cover the screen
  (2560x1440) and crops what sticks out, centred. Say so if that cuts the subject,
  leaves paper margins or a canvas edge, or if the image is smaller than the screen.
- To go back, preview the id in the `url` of `home/niri.nix`.

## Find

The theme is pearl, light: background `#f9f9fc`, text `#28242c`, borders `#a09ca8`
(mauve grey), blue `#5e6e8d`, rose `#9c5c5c`, sage `#567556`. Pale, cool, soft
images suit it. Popular results are mostly dark, so rank by brightness.

```bash
# find
mkdir -p /tmp/wp && cd /tmp/wp || exit 1
for q in "painting" "classical art" "oil painting"; do for c in cccccc 999999 ffffff; do
  curl -sSf -G https://wallhaven.cc/api/v1/search --data-urlencode "q=$q" -d colors=$c \
    -d purity=100 -d categories=100 -d atleast=2560x1440 -d ratios=landscape -d sorting=favorites |
    jq -c '.data[] | {id, resolution, ratio, thumb: .thumbs.large}'
  sleep 1
done; done > all.jsonl
jq -sr 'unique_by(.id) | .[] | select((.ratio | tonumber) >= 1.4 and (.ratio | tonumber) <= 2.4) | "\(.id) \(.thumb)"' all.jsonl > c.txt
while read -r i u; do curl -sSf -o "$i.jpg" "$u"; done < c.txt
font=$(find "$(nix build --no-link --print-out-paths nixpkgs#dejavu_fonts)" -name DejaVuSans.ttf | head -1)
export font
nix shell nixpkgs#imagemagick -c bash -c '
  for f in ??????.jpg; do
    echo "${f%.jpg} $(magick "$f" -colorspace HCL -format "%[fx:mean.b] %[fx:mean.g]" info:)"
  done | sort -k2 -nr | awk "\$2 > 0.55 && \$3 < 0.3" | head -48 > pick.txt
  montage -font "$font" -label "%t" $(awk "{print \$1 \".jpg\"}" pick.txt) -tile 6x -geometry 250x160+4+4 sheet.jpg'
wc -l c.txt pick.txt
```

Change the queries to what the user asked for. `read` /tmp/wp/sheet.jpg, preview
the best one and name two others, each with its link and its drawback. Then
`rm -r /tmp/wp`.

## Keep

1. In `home/niri.nix`, edit the comment (id, what it shows, resolution), `url` and
   `hash` of `wallpaper`.
2. Build; the wallpaper should be the only change:

```bash
# build
cd /etc/nixos && out=$(nix build --no-link --print-out-paths .#nixosConfigurations.nixos.config.system.build.toplevel) &&
  nix store diff-closures /run/current-system "$out"
```

3. Not on screen yet? Preview it.
4. Commit only if asked, with the `commit-push` skill.

## Reply

What is on screen, whether it is a preview or in the config, and any crop or
margin problem. After Keep: `sys-rebuild` is the user's to run (sudo asks for a
password); until then a restart of niri brings the old wallpaper back.
