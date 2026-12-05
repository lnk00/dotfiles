{ pkgs, ... }:

{
  # log in on tty1 and X starts; any other tty stays a plain console, to fix
  # things from if X won't come up
  programs.bash.profileExtra = ''
    if [ -z "$DISPLAY" ] && [ "$(tty)" = /dev/tty1 ]; then
      exec startx
    fi
  '';

  # the dwm README way: start what the session needs, then exec dwm
  home.file.".xinitrc".text = ''
    # D-Bus-activated programs and systemd user services get the display
    dbus-update-activation-environment --systemd DISPLAY XAUTHORITY
    # repeat after 200 ms, 75 a second
    xset r rate 200 75
    # dwm's status text
    slstatus &
    # keyboard mouse, stock keynavrc: Ctrl+; starts, h/j/k/l narrow, space clicks
    keynav &
    # hides the pointer while typing
    xbanish &
    exec dwm
  '';

  home.packages = with pkgs; [ keynav xbanish ];

  # links from other programs (claude-code /login, git hosts) open in a new surf window
  xdg.desktopEntries.surf = {
    name = "surf";
    exec = "surf %u";
    terminal = false;
    mimeType = [ "text/html" "x-scheme-handler/http" "x-scheme-handler/https" ];
  };
  xdg.mimeApps.defaultApplications = {
    "text/html" = "surf.desktop";
    "x-scheme-handler/http" = "surf.desktop";
    "x-scheme-handler/https" = "surf.desktop";
  };
}
