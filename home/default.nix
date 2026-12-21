{ pkgs, ... }:

{
  imports = [
    ./shell.nix
    ./git.nix
    ./niri.nix
    ./alacritty.nix
    ./nvim.nix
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
    # the browser (Chromium), from its own flake (flake.nix); ardia-cli drives it
    ardia
  ];

  xdg.mimeApps.enable = true;
  # Ardia is the browser: web links and pages from xdg-open, and screen recordings
  # (home/record.nix, gx in oil), as it plays h264 and is the only video player here
  xdg.mimeApps.defaultApplications = {
    "x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
    "text/html" = "ardia.desktop";
    "x-scheme-handler/http" = "ardia.desktop";
    "x-scheme-handler/https" = "ardia.desktop";
    "video/mp4" = "ardia.desktop";
  };
}
