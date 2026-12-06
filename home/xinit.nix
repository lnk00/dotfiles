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
    # the screen stays on: X blanks it after 10 idle minutes (screen saver) and
    # then powers the monitor off (DPMS) unless told not to. slock (dmenu) locks
    xset s off -dpms
    # the teal accent (st's cyan) behind the windows (the gaps, an empty tag), so
    # the white windows and the bar stand out from it
    ${pkgs.xsetroot}/bin/xsetroot -solid '#008080'
    # dwm's status text
    slstatus &
    # keyboard mouse, stock keynavrc: Ctrl+; starts, h/j/k/l narrow, space clicks
    keynav &
    # hides the pointer while typing
    xbanish &
    # clipboard history for clipmenu (Super+v), in $XDG_RUNTIME_DIR: private, and
    # gone at logout. Copies only, not every mouse selection (PRIMARY)
    CM_SELECTIONS=clipboard clipmenud &
    # dictation: Super+R held to talk, Super+W hands-free (home/voxtype.nix).
    # xinit hangs up on this script's process group at logout, which ends it
    voxtype daemon &
    exec dwm
  '';

  home.packages = with pkgs; [ keynav xbanish ];
}
