{ pkgs, ... }:

{
  imports = [
    ./shell.nix
    ./git.nix
    ./river.nix
    ./alacritty.nix
    ./vis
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
    pfetch
    # keyboard mouse, Super+m (home/river.nix)
    warpd
  ];

  xdg.mimeApps.enable = true;
  xdg.mimeApps.defaultApplications."x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
  # screen recordings (home/record.nix) open in qutebrowser from nnn / xdg-open:
  # its QtWebEngine plays h264, and it is the only video player here
  xdg.mimeApps.defaultApplications."video/mp4" = "org.qutebrowser.qutebrowser.desktop";
}
