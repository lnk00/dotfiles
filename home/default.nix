{ pkgs, ... }:

{
  imports = [
    ./shell.nix
    ./git.nix
    ./niri.nix
    ./menus.nix
    ./passwords.nix
    ./record.nix
    ./mako.nix
    ./ardia.nix
    ./tern.nix
  ];

  home.stateVersion = "26.05";

  home.packages = with pkgs; [
    ripgrep
    # the wallpaper skill (.omp/skills/wallpaper) reads wallhaven's API with it
    jq
    # a spare terminal, stock, for when Tern (tern.nix) won't start: foot from Super+p
    foot
    # keyboard mouse, Super+m (home/niri.nix)
    warpd
    # a second browser, stock; links still open in Ardia (xdg.mimeApps below)
    chromium
    # wl-paste on PATH: Claude Code reads pasted images through it
    wl-clipboard
    bun
    python3
  ];

  xdg.mimeApps.enable = true;
  # Ardia is the browser: web links and pages from xdg-open, and screen recordings
  # (home/record.nix), as it plays h264 and is the only video player here
  xdg.mimeApps.defaultApplications = {
    "x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
    "text/html" = "ardia.desktop";
    "x-scheme-handler/http" = "ardia.desktop";
    "x-scheme-handler/https" = "ardia.desktop";
    "video/mp4" = "ardia.desktop";
  };
}
