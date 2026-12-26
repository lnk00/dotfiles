---
name: update-preview
description: Preview a system update of the NixOS config (/etc/nixos) - which packages change version, the big changes in their release notes, and whether the update still builds - then apply it if asked. Use when the user asks what an update would change, how to update the system or its packages, whether an update is safe, or to update or bump Tern.
---

# Update preview

The preview changes nothing in the repo or the system. The lock file, the config and
`home/tern.nix` change only when the user asks for the update ("do it", "update").

Run the snippets in the `bash` tool. Downloads can take minutes: give them a `timeout`
of 1800 and `wait` if they go to the background.

## 1. Preview

```bash
# preview
cd /etc/nixos && mkdir -p /tmp/upd || exit 1
nix flake update --output-lock-file /tmp/upd/flake.lock || exit 1
for i in $(jq -r '.nodes.root.inputs | keys[]' flake.lock); do
  for f in flake.lock /tmp/upd/flake.lock; do
    jq -r --arg i "$i" '.nodes[$i].locked | "\($i) \(.rev[:10]) \(.lastModified | todate)"' "$f"
  done
done
sys=.#nixosConfigurations.nixos.config.system.build.toplevel
lock="--reference-lock-file /tmp/upd/flake.lock --no-write-lock-file"
nix build --dry-run $lock "$sys" > /tmp/upd/dry.log 2>&1 || { tail -n 15 /tmp/upd/dry.log; exit 1; }
grep -E 'will be (built|fetched)' /tmp/upd/dry.log
python3 .omp/skills/update-preview/closure-diff.py "$(nix eval --raw $lock "$sys.drvPath")"
```

- It fails to evaluate: `sys-update` would fail too, after writing the new lock file.
  Look first at what the error names in this repo: the overlays and overrides of
  `configuration.nix`, `home/tern.nix`. Read the package in the old and the new nixpkgs,
  and check whether the override is still needed at all. Try the fix in a checkout
  (`ovnfs new --name update-preview`, the new lock copied in), then `ovnfs rm` it.
- niri and warpd build from source here, so they rebuild even at the same version. A niri
  newer than 26.04: the patch `niri-clear-unmap-snapshot.patch` can probably go.

## 2. Tern

Pinned by hand in `home/tern.nix`, so no lock file moves it.

```bash
# tern
cd /etc/nixos && grep -m1 'version =' home/tern.nix
v=$(gh api repos/stencil-hq/tern/releases/latest --jq '.tag_name | ltrimstr("v")') || exit 1
hex=$(curl -fsSL "https://build.stencil.so/web/tern/$v/tern-build-manifest.txt" |
  awk -v f="Tern-$v-linux-x86_64.tar.gz" '$1 == "file" && $5 == f { print $2 }')
[ -n "$hex" ] || { echo "no $v in the manifest"; exit 1; }
curl -fsSIL -o /dev/null -w '%{url_effective}\n' https://build.stencil.so/d/tern/latest/linux-x86_64
echo "$v $(nix hash convert --hash-algo sha256 --to sri "$hex")"
```

The link must name the same version. For the config, keep the `build.stencil.so/d/tern/`
form and take its build folder (`<date>-<time>-<commit>`) from the link.

omp, ovnfs and ABKit are updated by Tern itself, not by Nix.

## 3. Release notes

Read the notes of every version in between, for what the user runs directly: Ardia,
Chromium, Claude Code, Tern, gh, Tailscale, niri, Mesa, the kernel, nix. Libraries: only a
major version that could break something here.

- GitHub: `gh api repos/<owner>/<repo>/releases/tags/<tag> --jq .body`. Claude Code:
  `CHANGELOG.md` in `anthropics/claude-code`. Ardia's latest releases are engine builds:
  ask for the tag `v<version>`.
- Look for: security fixes, changed defaults or keys, something to do by hand, a fix for a
  bug that `configuration.nix` or `home/` works around.
- A note you didn't read: say so, never guess it.

## 4. Apply, when asked

1. `cp /tmp/upd/flake.lock flake.lock`: the versions the user was told about, not newer ones.
2. Make the fixes from the preview, and `version`, `url` and `hash` in `home/tern.nix`.
3. Build and compare:

```bash
# build
cd /etc/nixos && out=$(nix build --no-link --print-out-paths .#nixosConfigurations.nixos.config.system.build.toplevel) &&
  nix store diff-closures /run/current-system "$out"
```

4. Start what lost an override from its new store path, to see that it runs. From `~`: an
   AppImage's sandbox (Vial) can't start in `/etc/nixos`.
5. Commit only if asked, with the `commit-push` skill.

## Reply

- First: whether `sys-update` works as it is, and if not, why.
- A table: package, old and new version, what matters, with a link to the notes. The rest
  in one line. Then the download size, what builds from source, and Tern.
- What the user has to do or will notice (changed keys, defaults, a reboot for the kernel).
- After Apply: `sys-rebuild` is the user's to run (sudo asks for a password), not
  `sys-update`, which would move the lock file again. To undo:
  `sudo nixos-rebuild switch --rollback`, or the previous generation in the boot menu.
