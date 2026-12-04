{ config, lib, pkgs, ... }:

let
  jay = lib.getExe pkgs.jay;
  palettes = import ./earl-grey.nix pkgs;
  coreutils = "${pkgs.coreutils}/bin";

  # new foot in the cwd of the focused foot's shell, else $HOME
  footHere = pkgs.writeShellApplication {
    name = "foot-here";
    runtimeInputs = with pkgs; [ foot jq procps coreutils ];
    text = ''
      dir=$HOME
      pid=$(${jay} --json tree query match-windows -e 'focused = true app-id = "foot"' \
        | jq -r '.client.pid // empty' | head -n 1) || true
      if [ -n "$pid" ] && child=$(pgrep -nP "$pid"); then
        dir=$(readlink "/proc/$child/cwd") || dir=$HOME
      fi
      [ -d "$dir" ] || dir=$HOME
      exec foot --working-directory="$dir"
    '';
  };

  # pick a window by app id and title, focus it
  windowPick = pkgs.writeShellApplication {
    name = "window-pick";
    runtimeInputs = with pkgs; [ fuzzel wlrctl ];
    text = ''
      # wlrctl lists "app_id: title" and matches both exactly; fuzzel exits non-zero on Esc
      entry=$(wlrctl toplevel list | fuzzel --dmenu --prompt "window ") || exit 0
      wlrctl toplevel focus "app_id:''${entry%%: *}" "title:''${entry#*: }"
    '';
  };

  # start Zen unless it already has a main window (a Little Zen one doesn't count);
  # the windows rule puts it on the overlay
  zenLaunch = pkgs.writeShellApplication {
    name = "zen-launch";
    text = ''
      # the query prints nothing (and exits 0) when no window matches
      [ -n "$(${jay} tree query match-windows -e 'app-id = "zen-beta"
      not.title-regex = "Little Zen$"')" ] || exec zen-beta
    '';
  };

  exec = cmd: { type = "exec"; exec = cmd; };

  # what mouse mode (SUPER+M) does outside Jay's mode stack. Jay shows nothing when a
  # mode is on, so a notification stays up while it is, and says when a selection holds
  # the button. The hide-cursor patch (configuration.nix) can't see modes either, so the
  # pin file keeps the cursor up; a zero move through the virtual pointer brings it back
  # at once if it was hidden.
  # Selecting holds the left button down through ydotoold (configuration.nix): Jay lets
  # go of a virtual pointer's buttons when its client exits, and wlrctl exits after each
  # command. Jay drags with a button from one device and moves from another
  mouseMode = pkgs.writeShellApplication {
    name = "mouse-mode";
    runtimeInputs = with pkgs; [ coreutils libnotify mako wlrctl ydotool ];
    text = ''
      pin="$XDG_RUNTIME_DIR/jay-cursor-pinned"
      id="$XDG_RUNTIME_DIR/mouse-mode-note"
      export YDOTOOL_SOCKET=/run/ydotoold/socket
      keys="hjkl move (shift finer, ctrl scrolls) · f d s click left right middle · v selects · Esc leaves"

      # shows the note in place of the one already up
      note() {
        local replace=()
        if [ -f "$id" ]; then replace=(-r "$(cat "$id")"); fi
        notify-send -p -t 0 "''${replace[@]}" "$@" > "$id.new"
        mv "$id.new" "$id"
      }

      case "''${1:-}" in
        on)
          touch "$pin"
          wlrctl pointer move 0 0 || true
          note "Mouse mode" "$keys"
          ;;
        # ydotool's 0x40 is the left button down, 0x80 up
        select)
          ydotool click 0x40
          note "Mouse mode · selecting" "hjkl extend the selection · v or f let go · Esc leaves"
          ;;
        release)
          ydotool click 0x80
          note "Mouse mode" "$keys"
          ;;
        off)
          # Esc can leave mid-selection; the kernel drops a release of a button that isn't down
          ydotool click 0x80 || true
          if [ -f "$id" ]; then
            makoctl dismiss -n "$(cat "$id")" || true
            rm -f "$id"
          fi
          rm -f "$pin"
          ;;
      esac
    '';
  };
  mouseModeDo = arg: exec [ "${mouseMode}/bin/mouse-mode" arg ];
  enterMouseMode = [ { type = "push-mode"; name = "mouse"; } (mouseModeDo "on") ];
  leaveMouseMode = [ "pop-mode" (mouseModeDo "off") ];

  # the keys that leave mouse mode. Jay matches shortcuts before wl-kbptr gets a key, so
  # its labels would hit mouse mode's keys: SUPER+C and SUPER+SHIFT+C leave it first
  mouseModeExits = {
    Escape = leaveMouseMode;
    logo-m = leaveMouseMode;
    logo-c = leaveMouseMode ++ [ (exec [ "kbptr" "window" ]) ];
    logo-shift-c = leaveMouseMode ++ [ (exec [ "kbptr" "screen" ]) ];
  };

  # Jay has no action that moves the pointer; wlrctl does it through the virtual-pointer
  # protocol (clients below)
  pointer = args: exec ([ "${pkgs.wlrctl}/bin/wlrctl" "pointer" ] ++ args);

  # in mouse mode h/j/k/l move the pointer 20px a step, 4px with shift, and with ctrl
  # scroll 20px instead; held, they repeat at the keyboard's rate (75 a second)
  mouseMoves = lib.concatMapAttrs
    (key: d:
      let
        x = builtins.elemAt d 0;
        y = builtins.elemAt d 1;
        held = action: { inherit action; repeat = true; };
        by = n: [ (toString (n * x)) (toString (n * y)) ];
      in
      {
        ${key} = held (pointer ([ "move" ] ++ by 20));
        "shift-${key}" = held (pointer ([ "move" ] ++ by 4));
        # wlrctl takes the vertical amount first
        "ctrl-${key}" = held (pointer ([ "scroll" ] ++ lib.reverseList (by 20)));
      })
    { h = [ (-1) 0 ]; j = [ 0 1 ]; k = [ 0 (-1) ]; l = [ 1 0 ]; };

  # SUPER+1..5 shows a workspace, SUPER+SHIFT+1..5 sends the focused window there
  workspaceKeys = lib.listToAttrs (lib.concatMap
    (i:
      let n = toString i; in [
        (lib.nameValuePair "logo-${n}" { type = "show-workspace"; name = n; })
        (lib.nameValuePair "logo-shift-${n}" { type = "move-to-workspace"; name = n; })
      ])
    (lib.range 1 5));

  # Jay switches VTs itself; without these ctrl-alt-Fn does nothing
  vts = lib.listToAttrs (map
    (i: lib.nameValuePair "ctrl-alt-F${toString i}" { type = "switch-to-vt"; num = i; })
    (lib.range 1 12));

  # A config file replaces Jay's built-in one entirely, so everything is spelled out.
  # One per mode; theme.nix links the current one in and Jay reloads it
  settings = mode: let eg = palettes.${mode}; in {
    # a mode switch or a rebuild renames a new link over config.toml (theme.nix)
    auto-reload = true;
    repeat-rate = { rate = 75; delay = 200; };
    # focus follows clicks only
    focus-follows-mouse = false;
    # the screen never blanks
    idle.minutes = 0;
    cursor-size = config.home.pointerCursor.size;

    # card1, the AMD iGPU, is the boot VGA device, but the monitor hangs off the 4060 Ti
    render-device.pci-vendor = 4318; # 0x10de, NVIDIA

    # Helix's earl_grey, each colour taken from the Helix element it stands in for.
    # The bar draws every workspace label in focused-title-text-color, so the screen-shared
    # and attention titles must stay as dark as it is light, and the other way round. In
    # dark mode they keep Jay's dark red and purple: the palette has nothing that dark in
    # those hues. In light mode they are blush and myrtle at 20% (10%) over white
    theme = lib.optionalAttrs (mode == "light") {
      captured-focused-title-bg-color = "#ead7d9";
      captured-unfocused-title-bg-color = "#f4ebec";
      attention-requested-bg-color = "#e2d6de";
    } // {
      # the desktop, which has no wallpaper (ui.background)
      bg-color = eg.chaotica;
      # the bar is a statusline (ui.statusline)
      bar-bg-color = eg.deepspace;
      # white like the workspace labels next to it (ui.text.focus)
      bar-status-text-color = eg.snow;
      # where hx keeps its statusline
      bar-position = "bottom";
      # titles are a menu: the focused one ui.menu.selected, the rest ui.statusline.inactive
      focused-title-bg-color = eg.lacquer;
      focused-title-text-color = eg.snow;
      unfocused-title-bg-color = eg.deepspace;
      unfocused-title-text-color = eg.grey;
      # the visible tab of an unfocused container: ui.highlight, ui.text
      focused-inactive-title-bg-color = eg.space;
      focused-inactive-title-text-color = eg.silver;
      # split lines (ui.window)
      separator-color = eg.space;
      border-color = eg.space;
      # drop targets and picked windows, see-through like Jay's default
      highlight-color = "${eg.earl}7f";
    };

    # the date and time on the right of the bar, like the shell's `now`; a line a minute,
    # on the minute
    status = {
      format = "plain";
      exec.shell = ''
        while :; do
          ${coreutils}/date '+%A %-d %B %Y, %H:%M'
          ${coreutils}/sleep $((60 - $(${coreutils}/date +%-S)))
        done
      '';
    };

    # the browser lives on an overlay, a workspace drawn over the normal one, so the
    # normal workspaces hold only terminals. Every Zen window goes there, floating,
    # centred at 16:10 like a MacBook Air
    workspaces.browser.type = "overlay";
    windows = [
      {
        match.app-id = "zen-beta";
        initial-tile-state = "floating";
        initial-floating-size = { width = 1920; height = 1200; };
      }
      # Zen opens straight into the overlay when SUPER+B showed it first; started any
      # other way (fuzzel, a link) it lands on a normal workspace and is moved over.
      # The overlay is shown first, as a hidden one has no output and squashes the
      # window to 8x18. The move waits a main-loop iteration (just-mapped = false):
      # until then Jay hasn't recorded the 1920x1200 and moves it at half the screen.
      # Little Zen (links from other apps) stays on the workspace it opened on, next to
      # the app the link came from: its title already ends in "Little Zen" when it maps
      {
        match = {
          app-id = "zen-beta";
          just-mapped = false;
          not.title-regex = "Little Zen$";
        };
        action = [
          { type = "show-overlay"; name = "browser"; }
          { type = "move-to-workspace"; name = "browser"; }
        ];
      }
    ];

    on-graphics-initialized = [
      (exec [ "${pkgs.wl-clipboard}/bin/wl-paste" "--watch" "${pkgs.cliphist}/bin/cliphist" "store" ])
      # Jay starts graphical-session.target but never stops it, so voxtype outlives a
      # logout. Its recording card then reconnects while the next Jay is still starting,
      # finds no GPU and stays up without ever drawing. Restarting it here, once
      # graphics are up, brings the card back on the new session. The model reloads in ~3 s
      (exec [ "systemctl" "--user" "restart" "voxtype.service" ])
    ];

    shortcuts = {
      # new windows open in the browser overlay while it's up, so it goes away first
      logo-t = [
        { type = "hide-overlay"; name = "browser"; }
        (exec "${footHere}/bin/foot-here")
      ];
      logo-d = "close";
      logo-f = "toggle-fullscreen";
      # shows or hides the browser overlay, and starts Zen if it isn't running
      logo-b = [
        { type = "toggle-overlay"; name = "browser"; }
        (exec "${zenLaunch}/bin/zen-launch")
      ];
      # mouse mode, see modes.mouse; Jay has no quit key (`jay quit` from a shell)
      logo-m = enterMouseMode;
      logo-h = "focus-left";
      logo-j = "focus-down";
      logo-k = "focus-up";
      logo-l = "focus-right";
      logo-shift-h = "move-left";
      logo-shift-j = "move-down";
      logo-shift-k = "move-up";
      logo-shift-l = "move-right";
      # new windows go beside the focused one; this stacks them instead (and back)
      logo-e = "toggle-split";
      # subgroups: N wraps the focused window in a new container (stacked, or side by side
      # with shift), so the next window opens inside it; A selects the whole container,
      # so move / mono / toggle-split act on the group
      logo-n = "split-vertical";
      logo-shift-n = "split-horizontal";
      logo-a = "focus-parent";
      # tabs: G shows one window of the container at a time (or all again), Y/O step through it
      logo-g = "toggle-mono";
      logo-y = "focus-left";
      logo-o = "focus-right";
      # dark / light mode for the whole desktop (theme.nix)
      logo-shift-t = exec [ "theme" "toggle" ];
      logo-s = exec [ "screenshot" "full" ];
      logo-shift-s = exec [ "screenshot" "region" ];
      logo-space = exec "fuzzel";
      logo-v = exec "clipboard-pick";
      logo-Tab = exec "${windowPick}/bin/window-pick";
      # dictation (voxtype.nix): hold SUPER+R and speak, the text is typed on release.
      # voxtype reads that chord from the keyboard itself; it's bound only so apps never
      # see it. SUPER+W starts and stops a hands-free take
      logo-r = "consume";
      logo-w = exec [ "voxtype" "record" "toggle" ];
      # keyboard pointer (kbptr.nix). C labels what's clickable in the focused window and
      # clicks the one typed. SHIFT+C narrows a grid over the whole screen down to a point:
      # Enter moves the pointer there, g / h / b click left / right / middle.
      # Backspace steps back, Esc cancels. Neither works over the browser overlay
      logo-c = exec [ "kbptr" "window" ];
      logo-shift-c = exec [ "kbptr" "screen" ];
    } // workspaceKeys // vts;

    # width in steps of 5% of the 2560px screen, split between both edges, held to repeat
    complex-shortcuts = {
      logo-ctrl-h = { action = { type = "resize"; dx1 = 64; dx2 = -64; }; repeat = true; };
      logo-ctrl-l = { action = { type = "resize"; dx1 = -64; dx2 = 64; }; repeat = true; };
    };

    # mouse mode: the keyboard drives the pointer until Esc or SUPER+M. h/j/k/l move
    # (mouseMoves above), f / d / s click left / right / middle, w warps the pointer to
    # the middle of the focused window, v starts a selection (mouse-select below).
    # Every other key goes to the app as usual and the SUPER shortcuts still work
    modes.mouse = {
      shortcuts = {
        f = pointer [ "click" "left" ];
        d = pointer [ "click" "right" ];
        s = pointer [ "click" "middle" ];
        w = "warp-mouse-to-focus";
        v = [ { type = "push-mode"; name = "mouse-select"; } (mouseModeDo "select") ];
      } // mouseModeExits;
      complex-shortcuts = mouseMoves;
    };

    # the left button stays down while mouse mode's keys move the pointer, so it drags:
    # it selects text, and moves sliders, scrollbars and files. v or f lets go and
    # stays in mouse mode; the keys that leave mouse mode let go too
    modes.mouse-select = {
      parent = "mouse";
      shortcuts =
        let release = [ "pop-mode" (mouseModeDo "release") ];
        in { v = release; f = release; }
          // lib.mapAttrs (_: action: [ "pop-mode" ] ++ action) mouseModeExits;
    };

    # touchpads (the Magic Trackpad): slower scrolling, and a press (not a tap) to click
    inputs = [
      {
        match.is-gesture = true;
        px-scroll-multiplier = 0.5;
        tap-enabled = false;
      }
    ];

    # Jay hides privileged protocols from clients unless a rule grants them; without one
    # these tools don't error, they hang or do nothing. A matching rule replaces the
    # default grant (layer-shell), so slurp gets it back explicitly
    clients = [
      # cliphist's watcher, clipboard-pick, helix and Claude Code. nixpkgs wraps wl-copy,
      # and the kernel cuts .wl-copy-wrapped to 15 characters
      {
        match.any = [ { comm = "wl-copy"; } { comm = ".wl-copy-wrappe"; } { comm = "wl-paste"; } ];
        capabilities = [ "data-control" ];
      }
      # screenshot.nix
      {
        match.any = [ { comm = "grim"; } { comm = "slurp"; } ];
        capabilities = [ "screencopy" "layer-shell" ];
      }
      # voxtype types its text with wtype
      {
        match.comm = "wtype";
        capabilities = [ "virtual-keyboard" ];
      }
      # window-pick, and mouse mode's pointer moves and clicks
      {
        match.comm = "wlrctl";
        capabilities = [ "foreign-toplevel-manager" "virtual-pointer" ];
      }
      # kbptr.nix: wl-kbptr draws its labels on a layer, moves and clicks the pointer,
      # and captures the screen to find what's clickable
      {
        match.comm = "wl-kbptr";
        capabilities = [ "layer-shell" "virtual-pointer" "screencopy" ];
      }
      # screen sharing (configuration.nix): it captures through ext-image-copy-capture and
      # lists windows through ext-foreign-toplevel-list. nixpkgs wraps it
      {
        match.exe-regex = "/\\.?xdg-desktop-portal-wlr(-wrapped)?$";
        capabilities = [ "screencopy" "foreign-toplevel-list" ];
      }
    ];
  };
in
{
  # ~/.config/jay/config.toml links to the current one; theme.nix makes the link, as Jay
  # only notices a new config when the link itself is replaced
  theme.files."jay.toml" = lib.genAttrs [ "dark" "light" ] (mode:
    (pkgs.formats.toml { }).generate "jay-${mode}.toml" (settings mode));

  # Jay draws no pointer without a cursor theme, and the system ships none; it falls back
  # to ~/.icons/default, which this links to Adwaita
  home.pointerCursor = {
    enable = true;
    package = pkgs.adwaita-icon-theme;
    name = "Adwaita";
    size = 24;
  };
}
