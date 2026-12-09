{ pkgs, ... }:

let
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
  # nnn, gitu and bat for the f, g and cat aliases below
  home.packages = [ dev pkgs.nnn pkgs.gitu pkgs.bat ];

  programs.bash = {
    enable = true;
    # the prompt is NixOS's stock one (programs.bash.promptInit, /etc/bashrc, read
    # before this file) without its \n, the empty line above every prompt. It is
    # the first character, except with TERM=xterm, where a title escape comes first
    initExtra = ''
      PS1=''${PS1/\\n/}
    '';
    # /etc/nixos is owned by lnk0: evaluate as the user, sudo only to activate
    shellAliases.sys-rebuild = "nixos-rebuild switch --flake /etc/nixos#nixos --sudo";
    # bump every flake input (nixpkgs, home-manager) in flake.lock, then switch
    shellAliases.sys-update = "nix flake update --flake /etc/nixos && nixos-rebuild switch --flake /etc/nixos#nixos --sudo";
    # --operator lets lnk0 run tailscale without sudo afterwards;
    # `up` errors unless every non-default flag is repeated
    shellAliases.ts = "sudo tailscale up --operator=lnk0 --accept-routes";
    shellAliases.now = "date '+%A %-d %B %Y, %H:%M'";
    shellAliases.e = "vis";
    shellAliases.f = "nnn";
    shellAliases.g = "gitu";
    # git diff, through diff-highlight (core.pager in git.nix). Outside a repo
    # `diff a b` still compares two files (git diff --no-index); \diff is coreutils
    shellAliases.diff = "git diff";
    # piped or redirected, bat prints plain text like cat; \cat is coreutils
    shellAliases.cat = "bat";
  };
}
