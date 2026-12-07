{ ... }:

{
  # log in on tty1 and X starts; any other tty stays a plain console, to fix
  # things from if X won't come up
  programs.bash.profileExtra = ''
    if [ -z "$DISPLAY" ] && [ "$(tty)" = /dev/tty1 ]; then
      exec startx
    fi
  '';

  # startx runs this: nwm is the whole session
  home.file.".xinitrc".text = ''
    # key repeat after 200 ms, 75 a second (X's default: 660 ms, 25 a second)
    xset r rate 200 75
    exec nwm
  '';
}
