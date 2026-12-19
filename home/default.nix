{ pkgs, ... }:

{
  imports = [
    ./shell.nix
    ./git.nix
    ./niri.nix
    ./alacritty.nix
    ./nvim.nix
    ./qutebrowser.nix
    ./menus.nix
    ./passwords.nix
    ./record.nix
    ./mako.nix
  ];

  home.stateVersion = "26.05";

  home.packages = with pkgs; [
    ripgrep
    pfetch
    # keyboard mouse, Super+m (home/niri.nix)
    warpd
    # wl-paste on PATH: Claude Code reads pasted images through it
    wl-clipboard
  ];

  xdg.mimeApps.enable = true;
  xdg.mimeApps.defaultApplications."x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
  # screen recordings (home/record.nix) open in qutebrowser from xdg-open (gx in oil):
  # its QtWebEngine plays h264, and it is the only video player here
  xdg.mimeApps.defaultApplications."video/mp4" = "org.qutebrowser.qutebrowser.desktop";
}
