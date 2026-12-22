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

  # dev-lsp SERVER [ARGS]: a language server from that devshell, for an editor
  # that talks to it over stdio (Tern's lsp.custom_commands). nix develop runs
  # the shellHook first: its echo goes to stderr, not into the LSP stream
  dev-lsp = pkgs.writeShellApplication {
    name = "dev-lsp";
    runtimeInputs = [ dev ];
    text = ''
      exec 3>&1 1>&2
      # shellcheck disable=SC2016
      exec dev --command sh -c 'exec "$@" >&3 3>&-' dev-lsp "$@"
    '';
  };
in
{
  # bat for the cat alias below
  home.packages = [ dev dev-lsp pkgs.bat ];

  # main's prompt before 2026-12-05 (git 0fcfd4f): the directory, the git
  # branch, "*" on a dirty tree, ❄ in a nix shell, then ❯ (red after a failed
  # command). Only ANSI colour names, so it follows alacritty's palette.
  # ❄ replaces the Nerd Font NixOS logo: no Nerd Font is installed any more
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
        error_symbol = "[❯](red)";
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
    # bump every flake input (nixpkgs, home-manager) in flake.lock, then switch
    shellAliases.sys-update = "nix flake update --flake /etc/nixos && nixos-rebuild switch --flake /etc/nixos#nixos --sudo";
    # --operator lets lnk0 run tailscale without sudo afterwards;
    # `up` errors unless every non-default flag is repeated
    shellAliases.ts = "sudo tailscale up --operator=lnk0 --accept-routes";
    shellAliases.now = "date '+%A %-d %B %Y, %H:%M'";
    shellAliases.e = "nvim";
    # the current directory in oil (home/nvim.nix)
    shellAliases.f = "nvim .";
    # revdiff (git.nix): diff, diff --staged, diff main, diff HEAD~1 HEAD.
    # Two plain files: \diff a b (coreutils) or git diff --no-index a b (delta)
    shellAliases.diff = "revdiff";
    # piped or redirected, bat prints plain text like cat; \cat is coreutils
    shellAliases.cat = "bat";
  };
}
