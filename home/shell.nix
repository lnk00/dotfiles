{ lib, pkgs, ... }:

let
  # starship hides a group whose variables are all empty, so git_status uses
  # an invisible-but-present symbol: a dirty tree then shows a bare "*".
  zwsp = builtins.fromJSON ''"\u200b"'';
  # nf-linux-nixos from the Nerd Font foot uses
  nixos = builtins.fromJSON ''"\uf313"'';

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

  programs.fzf = {
    enable = true;
    # only the 16 ANSI colours, so it follows foot in both modes (theme.nix)
    defaultOptions = [ "--height 40%" "--layout reverse" "--border" "--color 16" ];
  };

  programs.zoxide = {
    enable = true;
    options = [ "--cmd" "cd" ];
  };

  # Only ANSI color names and the default foreground, so the prompt follows
  # foot's palette.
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
        symbol = nixos;
        style = "blue";
      };
    };
  };

  programs.bash = {
    enable = true;
    # /etc/nixos is owned by lnk0: evaluate as the user, sudo only to activate
    shellAliases.sys-rebuild = "nixos-rebuild switch --flake /etc/nixos#nixos --sudo";
    # bump every flake input (nixpkgs, home-manager, zen, hunk) in flake.lock, then switch
    shellAliases.sys-update = "nix flake update --flake /etc/nixos && nixos-rebuild switch --flake /etc/nixos#nixos --sudo";
    shellAliases.sys-edit = "hx /etc/nixos";
    shellAliases.cat = "bat";
    shellAliases.grep = "rg";
    shellAliases.gg = "lazygit";
    shellAliases.ff = "yazi";
    shellAliases.dd = "lazydocker";
    shellAliases.qq = "lazysql";
    # --operator lets lnk0 run tailscale without sudo afterwards;
    # `up` errors unless every non-default flag is repeated
    shellAliases.ts = "sudo tailscale up --operator=lnk0 --accept-routes";
    shellAliases.music = "cliamp --provider ytmusic";
    shellAliases.diff = "hunk diff";
    # the date and time, as Jay's bar shows them
    shellAliases.now = "date '+%A %-d %B %Y, %H:%M'";
    shellAliases.ls = "eza -l --git --icons";
    shellAliases.la = "eza -l -a --git --icons";
    shellAliases.tree = "eza -l --git --icons -T";
    shellAliases.history = "history | fzf";
    # the sequences foot.nix sends for Ctrl+i/k/h/l: history up/down, cursor left/right
    initExtra = ''
      bind '"\e[105;5u": history-search-backward'
      bind '"\e[107;5u": history-search-forward'
      bind '"\e[104;5u": backward-char'
      bind '"\e[108;5u": forward-char'
    '';
  };
}
