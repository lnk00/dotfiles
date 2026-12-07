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
    exec nwm
  '';
}
