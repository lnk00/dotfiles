{ pkgs, ... }:

{
  imports = [
    ./shell.nix
    ./git.nix
    ./river.nix
    ./alacritty.nix
    ./vis.nix
    ./api.nix
    ./qutebrowser.nix
    ./menus.nix
    ./passwords.nix
    ./screenshot.nix
    ./record.nix
    ./mako.nix
  ];

  home.stateVersion = "26.05";

  home.packages = with pkgs; [
    ripgrep
  ];

  xdg.mimeApps.enable = true;
  xdg.mimeApps.defaultApplications."x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
}
