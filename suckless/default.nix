{ pkgs, ... }:

# The suckless desktop: dwm, st, dmenu, slstatus and slock on X11, started with
# startx from tty1 (home/xinit.nix); the browser is Firefox (home/firefox.nix).
# Every tool builds from its stock config.def.h unless a config.h sits next to
# this file; each config.h lists its deltas at the top. Everything is black on white
{
  nixpkgs.overlays = [
    (final: prev: {
      dwm = prev.dwm.override {
        conf = ./dwm/config.h;
        # in this order: each later patch was made on top of the ones before
        patches = [
          ./dwm/dwm-colorbar-rebased.diff
          ./dwm/dwm-fullgaps-6.4.diff
          ./dwm/dwm-barborder.diff
          ./dwm/dwm-cfacts-rebased.diff
        ];
      };
      dmenu = prev.dmenu.override {
        conf = ./dmenu/config.h;
        # Tab / Shift+Tab cycle through the matches; a line along the top, as on
        # dwm's bar (both ours). In this order: barborder was made on tabcycle
        patches = [
          ./dmenu/dmenu-tabcycle.diff
          ./dmenu/dmenu-barborder.diff
        ];
      };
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

      # scrollback binds Shift+PageUp/PageDown and Shift+wheel; monochrome (ours)
      # draws every colour as black or white but the teal accent (cyan in
      # config.h), so programs' own colours can't break the black on white;
      # externalpipe + history (ours) hand the whole scrollback to
      # st-scrollback on Alt+Space. In this order: each later
      # patch was made on top of the ones before
      st = prev.st.override {
        conf = builtins.readFile ./st/config.h;
        patches = [
          ./st/st-scrollback-0.9.2.diff
          ./st/st-scrollback-mouse-0.9.2.diff
          ./st/st-monochrome.diff
          ./st/st-externalpipe-rebased.diff
          ./st/st-externalpipe-history.diff
        ];
      };

      # st's Alt+Space pipes the scrollback and the screen in; this opens it in vis,
      # in a new st window, at the last line. vis keeps only its last +command, so
      # the .scrollback suffix is what tells home/vis.nix to make y copy to the
      # clipboard in that window
      st-scrollback = final.writeShellApplication {
        name = "st-scrollback";
        runtimeInputs = [ final.coreutils final.st final.vis ];
        text = ''
          f=$(mktemp --suffix=.scrollback)
          trap 'rm -f "$f"' EXIT
          cat > "$f"
          st -e vis '+$' "$f"
        '';
      };

      # st's Alt+u pipes the same text in; this lists its links in dmenu, newest
      # first and each once, and opens the one picked in Firefox (from PATH:
      # Home Manager's, with Tridactyl). A quote ends a link; trailing
      # punctuation is dropped, and closing brackets the link doesn't open
      st-urls = final.writeShellApplication {
        name = "st-urls";
        runtimeInputs = with final; [ coreutils gnugrep gnused gawk dmenu ];
        text = ''
          # the backquote and $ in these patterns are meant literally
          # shellcheck disable=SC2016
          urls=$(grep -Eo '(https?|ftp)://[^][:space:]<>"`{}|\\^]+|www\.[^][:space:]<>"`{}|\\^]+' \
            | sed "s/'.*//" \
            | awk '{
                u = $0
                for (;;) {
                  if (u ~ /[.,;:!?]$/) u = substr(u, 1, length(u) - 1)
                  else if (u ~ /\)$/ && gsub(/\)/, ")", u) > gsub(/\(/, "(", u)) u = substr(u, 1, length(u) - 1)
                  else break
                }
                print u
              }' \
            | tac | awk '!seen[$0]++') || true
          if [ -z "$urls" ]; then
            echo 'no links in this terminal' | dmenu -l 1 -p url > /dev/null || true
            exit 0
          fi
          url=$(printf '%s\n' "$urls" | dmenu -i -l 10 -p url) || exit 0
          [ -n "$url" ] || exit 0
          exec firefox "$url"
        '';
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
    st-scrollback
    st-urls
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
