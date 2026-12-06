{ pkgs, ... }:

{
  imports = [
    ./shell.nix
    ./git.nix
    ./xinit.nix
    ./firefox.nix
    ./menus.nix
    ./passwords.nix
    ./voxtype.nix
    ./vis.nix
    ./hunk.nix
    ./screenshot.nix
  ];

  home.stateVersion = "26.05";

  home.packages = with pkgs; [
    ripgrep
    # file manager, from suckless.org/rocks
    nnn
  ];

  xdg.mimeApps.enable = true;
  xdg.mimeApps.defaultApplications."x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
}
