{ pkgs, ... }:

# The suckless desktop: dwm, st, dmenu, slstatus and slock on X11, started with
# startx from tty1 (home/xinit.nix); the browser is Firefox (home/firefox.nix).
# Every tool builds from its stock config.def.h unless a config.h sits next to
# this file; each config.h lists its deltas at the top. The only patches are st's
# two scrollback ones, from st.suckless.org
{
  nixpkgs.overlays = [
    (final: prev: {
      dwm = prev.dwm.override { conf = ./dwm/config.h; };
      dmenu = prev.dmenu.override { conf = ./dmenu/config.h; };
      slock = prev.slock.override { conf = builtins.readFile ./slock/config.h; };
      slstatus = prev.slstatus.override { conf = ./slstatus/config.h; };

      # vis: new windows (splits, LSP docs) open below the current one; the
      # cursor's line stays in the middle of the window (both ours). In this
      # order: center-cursor was made on split-below
      vis = prev.vis.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          ./vis/vis-split-below.diff
          ./vis/vis-center-cursor.diff
        ];
      });

      # fuzzy picker for bash's Ctrl+R / h (home/shell.nix) and vis's Space f
      # (home/vis/fzy-open.lua): matches in cyan, the teal accent, not yellow,
      # which st-monochrome would draw black like the rest; Tab / Shift+Tab
      # cycle through the matches as in dmenu (ours)
      fzy = prev.fzy.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./fzy/fzy-tabcycle.diff ];
        postPatch = (old.postPatch or "") + ''
          substituteInPlace src/config.def.h \
            --replace-fail 'TTY_COLOR_HIGHLIGHT TTY_COLOR_YELLOW' 'TTY_COLOR_HIGHLIGHT TTY_COLOR_CYAN'
        '';
      });

      # the two patches from st.suckless.org, as they are: scrollback binds
      # Shift+PageUp/PageDown, scrollback-mouse Shift+wheel. In this order: the
      # mouse one was made on top of the other
      st = prev.st.override {
        conf = builtins.readFile ./st/config.h;
        patches = [
          ./st/st-scrollback-0.9.2.diff
          ./st/st-scrollback-mouse-0.9.2.diff
        ];
      };
    })
  ];

  services.xserver = {
    enable = true;
    videoDrivers = [ "modesetting" ];
    # card1, the AMD iGPU (10:00.0), is the boot VGA device, but the monitor hangs
    # off the 4060 Ti (01:00.0)
    deviceSection = ''
      BusID "PCI:1:0:0"
    '';
    # no display manager: getty, then startx (home/xinit.nix)
    displayManager.startx.enable = true;
  };

  # the Magic Trackpad scrolls half as fast as libinput's default (15); tapping is
  # already off by default
  services.libinput.touchpad.additionalOptions = ''
    Option "ScrollPixelDistance" "30"
  '';

  # setuid wrapper; run slock from dmenu
  programs.slock.enable = true;

  environment.systemPackages = with pkgs; [
    dwm
    st
    dmenu
    slstatus
    vis
    fzy
    # vis's filetype plugin runs `file --mime-type` on files it can't place by name;
    # without it the shell's error lands on top of vis's screen
    file
    xclip
  ];
  environment.variables.EDITOR = "vis";
}
