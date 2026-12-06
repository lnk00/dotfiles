{ lib, pkgs, ... }:

let
  # starship hides a group whose variables are all empty, so git_status uses
  # an invisible-but-present symbol: a dirty tree then shows a bare "*".
  zwsp = builtins.fromJSON ''"​"'';

  # nix develop on the nearest flake above $PWD: a personal, git-untracked
  # .flake/ (path: skips git, which would hide it) wins over a root flake.nix
  dev = pkgs.writeShellApplication {
    name = "dev";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      dir=$PWD
      while :; do
        if [ -f "$dir/.flake/flake.nix" ]; then
          exec nix develop "path:$dir/.flake" "$@"
        fi
        if [ -f "$dir/flake.nix" ]; then
          exec nix develop "$dir" "$@"
        fi
        [ "$dir" = / ] && break
        dir=$(dirname "$dir")
      done
      echo "dev: no flake.nix or .flake/flake.nix above $PWD" >&2
      exit 1
    '';
  };
in
{
  home.packages = [ dev ];

  # main's prompt: the directory, the git branch, "*" on a dirty tree, ❄ in a
  # nix shell, then ❯ (inverted after a failed command). Only ANSI colour names,
  # which st-monochrome draws black. ❄ replaces
  # main's Nerd Font NixOS logo (no Nerd Font here; st takes ❄ ❯ ≡ from
  # DejaVu Sans Mono)
  programs.starship = {
    enable = true;
    settings = {
      add_newline = false;
      format = lib.concatStrings [
        "$directory"
        "$git_branch"
        "$git_state"
        "$git_status"
        "$nix_shell"
        "$character"
      ];
      directory.style = "bold";
      character = {
        success_symbol = "[❯](bold)";
        # main's red ❯ comes out black here, and st draws this fallback glyph
        # the same bold or not: inverted (a black cell) keeps a failure visible
        error_symbol = "[❯](inverted)";
        vimcmd_symbol = "[❮](green)";
      };
      git_branch = {
        format = "[$branch]($style)";
        truncation_length = 24;
        style = "bright-black";
      };
      git_status = {
        format = "[[(*$conflicted$untracked$modified$staged$renamed$deleted)](bold) ($ahead_behind$stashed)]($style)";
        style = "bold";
        conflicted = zwsp;
        untracked = zwsp;
        modified = zwsp;
        staged = zwsp;
        renamed = zwsp;
        deleted = zwsp;
        stashed = "≡";
      };
      git_state = {
        format = "\\([$state( $progress_current/$progress_total)]($style)\\) ";
        style = "bright-black";
      };
      nix_shell = {
        format = "[$symbol]($style) ";
        symbol = "❄";
        style = "blue";
      };
    };
  };

  programs.bash = {
    enable = true;
    # /etc/nixos is owned by lnk0: evaluate as the user, sudo only to activate
    shellAliases.sys-rebuild = "nixos-rebuild switch --flake /etc/nixos#nixos --sudo";
    # bump every flake input (nixpkgs, home-manager, hunk) in flake.lock, then switch
    shellAliases.sys-update = "nix flake update --flake /etc/nixos && nixos-rebuild switch --flake /etc/nixos#nixos --sudo";
    # nnn -e opens text files in $EDITOR (vis)
    shellAliases.sys-edit = "nnn -e /etc/nixos";
    # --operator lets lnk0 run tailscale without sudo afterwards;
    # `up` errors unless every non-default flag is repeated
    shellAliases.ts = "sudo tailscale up --operator=lnk0 --accept-routes";
    shellAliases.now = "date '+%A %-d %B %Y, %H:%M'";
    shellAliases.e = "vis";
    shellAliases.g = "gitu";
    shellAliases.f = "nnn";
    # hides the diff command at the prompt (scripts still get it); \diff a b
    # or `hunk diff --files a b` compare two files
    shellAliases.diff = "hunk diff";
  };
}
