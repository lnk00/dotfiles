{ pkgs, ... }:

let
  # the wallpaper (wallhaven q2r82d, a classical painting of waves, 2925x1693)
  wallpaper = pkgs.fetchurl {
    url = "https://w.wallhaven.cc/full/q2/wallhaven-q2r82d.png";
    hash = "sha256-+vgLVHIa9LjpctbWcsfU/qhvj3XfZLr3rqsaTpG8yQU=";
  };

  # niri's own default config (resources/default-config.kdl in its source, the
  # file niri writes on first start) with these changes:
  # - key repeat after 200 ms, 75 a second (stock: 600 ms, 25 a second)
  # - the focused column is always centred (stock: never)
  # - new windows open 70% wide: stock 50% plus two presses of Super+l (+10%)
  # - no focus ring; a 2 px border instead (stock 4), one grey for every window,
  #   focused or not: #4f5258 from Neovim's dark palette (home/alacritty.nix)
  # - rounded windows, 16 px: Ardia's own window radius (DEFAULT_WINDOW_CORNER_RADIUS
  #   in its source). Stock example rule, turned on: niri clips each window to
  #   the radius and rounds its border, as Ardia draws square corners whenever
  #   niri says it is tiled
  # - the wallpaper above, drawn by swaybg (niri has no wallpaper of its own),
  #   and niri's blur behind alacritty (90% opaque, home/alacritty.nix): a window
  #   rule, as alacritty only asks for blur through KDE's protocol, which niri
  #   doesn't speak
  # - no waybar at startup (there is no bar), and windows are asked to leave out
  #   their own title bar (prefer-no-csd), which alacritty draws
  # - the pointer hides on any key press and comes back when the mouse moves
  #   (hide-when-typing; stock: always shown). niri has no action to toggle it
  # - Adwaita cursors (stock theme "default" isn't installed: niri fell back to
  #   one built-in arrow for every shape)
  # - keys, added at the top of binds: Super+Return alacritty, Super+p wmenu-run
  #   (stock Super+d: fuzzel), Super+v clipboard, Super+Shift+p passwords,
  #   Super+s / Super+Shift+s niri's screenshot of the screen / of a region,
  #   Super+Ctrl+s / Super+Ctrl+Shift+s record, Super+m warpd. The stock binds of
  #   three of those keys get Ctrl: Super+Ctrl+v floating, Super+Ctrl+m maximize
  #   to edges, Super+Ctrl+p monitors off. Super+Alt+l (swaylock) is gone
  # - the keys of rill as it was set: Super+j/k focus the next/previous column,
  #   Super+h/l make it narrower/wider (by 10%, as Super+-/=), Super+Shift+j/k
  #   move it to the next/previous position (stock: h/l focus left/right, j/k
  #   the window below/above in the column, now on Super+Down/Up only;
  #   Super+Shift+j/k the monitor below/above)
  # - the overview backdrop (Super+o, and between workspaces when switching) in
  #   the background #14161b of Neovim's dark palette (stock #262626)
  # - render on the 4060 Ti, without the cursor plane (debug, at the end)
  # `niri validate` fails the build if it doesn't parse
  niriConfig = pkgs.runCommand "niri-config.kdl" { nativeBuildInputs = [ pkgs.niri ]; } ''
    cp ${pkgs.niri.src}/resources/default-config.kdl config.kdl
    chmod u+w config.kdl
    substituteInPlace config.kdl \
      --replace-fail '        numlock' '        numlock

            // added (home/niri.nix): stock is 600 ms, 25 a second
            repeat-delay 200
            repeat-rate 75' \
      --replace-fail 'center-focused-column "never"' 'center-focused-column "always"' \
      --replace-fail 'default-column-width { proportion 0.5; }' '// changed (home/niri.nix): 0.7, as 0.5 and Super+l (+10%) twice
        default-column-width { proportion 0.7; }' \
      --replace-fail '        // Uncomment this line to disable the focus ring.
            // off' '        // changed (home/niri.nix): off, the border below shows the windows
            off' \
      --replace-fail '        off

            width 4
            active-color "#ffc87f"
            inactive-color "#505050"' '        // changed (home/niri.nix): on, one grey #4f5258 for every window,
            // focused or not, 2 px wide (stock: off, 4 px, orange focused,
            // grey unfocused)
            width 2
            active-color "#4f5258"
            inactive-color "#4f5258"' \
      --replace-fail '/-window-rule {
        geometry-corner-radius 12' '// changed (home/niri.nix): on, 16 px as Ardia rounds its own windows
    // (stock: commented out, 12 px)
    window-rule {
        geometry-corner-radius 16' \
      --replace-fail 'spawn-at-startup "waybar"' '// changed (home/niri.nix): no bar
    // spawn-at-startup "waybar"

    // added (home/niri.nix): the wallpaper, cropped to fill the screen
    spawn-at-startup "swaybg" "-m" "fill" "-i" "${wallpaper}"' \
      --replace-fail '// prefer-no-csd' '// changed (home/niri.nix): uncommented
    prefer-no-csd

    // added (home/niri.nix): any key hides the pointer, moving the mouse shows it.
    // Adwaita cursors (home.packages below); stock is "default", which no package
    // here provides, so niri drew its built-in arrow for every shape
    cursor {
        xcursor-theme "Adwaita"
        hide-when-typing
    }' \
      --replace-fail '    Mod+D hotkey-overlay-title="Run an Application: fuzzel" { spawn "fuzzel"; }
        Super+Alt+L hotkey-overlay-title="Lock the Screen: swaylock" { spawn "swaylock"; }' \
        '    // added (home/niri.nix), in place of Mod+D fuzzel and Super+Alt+L swaylock
        Mod+Return { spawn "alacritty"; }
        // wmenu-run in the Neovim dark colours of alacritty (wmenu has no config file):
        // text #e0e2ea on #14161b, prompt and selection dark on light blue #a6dbff
        Mod+P hotkey-overlay-title="Run a Program: wmenu-run" { spawn "wmenu-run" "-N" "14161b" "-n" "e0e2ea" "-M" "a6dbff" "-m" "14161b" "-S" "a6dbff" "-s" "14161b"; }
        // clipboard history (home/menus.nix), Bitwarden passwords (home/passwords.nix)
        Mod+V hotkey-overlay-title="Clipboard History" { spawn "clipboard"; }
        Mod+Shift+P hotkey-overlay-title="Passwords" { spawn "passwords"; }
        // niri saves to ~/Pictures/Screenshots, copies, and sends a notification
        // with the shot (home/mako.nix); Super+Shift+s picks a region
        Mod+S { screenshot-screen; }
        Mod+Shift+S { screenshot; }
        // record the whole screen / a region; either key again stops (home/record.nix)
        Mod+Ctrl+S { spawn "record" "full"; }
        Mod+Ctrl+Shift+S { spawn "record" "region"; }
        // keyboard mouse (warpd normal mode, stock keys); Super+m again or Esc leaves
        Mod+M { spawn-sh "pkill -x warpd || exec warpd --normal"; }' \
      --replace-fail '    Mod+M { maximize-window-to-edges; }' \
        '    // changed (home/niri.nix): Mod+M is warpd
        Mod+Ctrl+M { maximize-window-to-edges; }' \
      --replace-fail '    Mod+V       { toggle-window-floating; }' \
        '    // changed (home/niri.nix): Mod+V is the clipboard
        Mod+Ctrl+V  { toggle-window-floating; }' \
      --replace-fail '    Mod+Shift+P { power-off-monitors; }' \
        '    // changed (home/niri.nix): Mod+Shift+P is passwords
        Mod+Ctrl+P { power-off-monitors; }' \
      --replace-fail '    Mod+H     { focus-column-left; }
        Mod+J     { focus-window-down; }
        Mod+K     { focus-window-up; }
        Mod+L     { focus-column-right; }' \
        '    // changed (home/niri.nix), as rill was set: J/K focus the next/previous
        // column, H/L make it narrower/wider (stock: focus left/down/up/right)
        Mod+H     { set-column-width "-10%"; }
        Mod+J     { focus-column-right; }
        Mod+K     { focus-column-left; }
        Mod+L     { set-column-width "+10%"; }' \
      --replace-fail '    Mod+Shift+J     { focus-monitor-down; }
        Mod+Shift+K     { focus-monitor-up; }' \
        '    // changed (home/niri.nix), as rill was set: move the column to the
        // next/previous position (stock: focus the monitor below/above)
        Mod+Shift+J     { move-column-right; }
        Mod+Shift+K     { move-column-left; }'
    cat >> config.kdl <<'EOF'

    // added (home/niri.nix): blur the wallpaper behind alacritty, which is 90%
    // opaque (home/alacritty.nix). Stock blur settings; xray, the default, blurs
    // only the wallpaper, not the windows below
    window-rule {
        match app-id="^Alacritty$"

        background-effect {
            blur true
        }
    }

    // added (home/niri.nix): the overview backdrop in the background of
    // Neovim's dark palette, as alacritty and wmenu (stock #262626)
    overview {
        backdrop-color "#14161b"
    }

    // added (home/niri.nix): the monitor hangs off the 4060 Ti (01:00.0), but the
    // AMD iGPU (10:00.0) is the boot VGA device, which niri would render on.
    // No cursor plane: on nouveau it showed a block of garbage pixels stuck to
    // the cursor over qutebrowser; the cursor is drawn with the frame instead
    debug {
        render-drm-device "/dev/dri/by-path/pci-0000:01:00.0-render"
        disable-cursor-plane
    }
    EOF
    niri validate -c config.kdl
    cp config.kdl "$out"
  '';
in
{
  # niri itself comes from programs.niri (configuration.nix). wmenu for wmenu-run
  # on Super+p; xwayland-satellite for X11 programs (Vial): niri starts it when
  # one connects, if it is in PATH; the Adwaita cursor theme of the cursor block;
  # swaybg for the wallpaper
  home.packages = with pkgs; [ wmenu xwayland-satellite adwaita-icon-theme swaybg ];

  # log in on tty1 and niri starts, as a systemd user service with the graphical
  # session (niri-session); any other tty stays a plain console, to fix things
  # from if niri won't come up. -l: niri-session would otherwise run itself
  # again through a login shell, which reads this file again
  programs.bash.profileExtra = ''
    if [ -z "$WAYLAND_DISPLAY" ] && [ "$(tty)" = /dev/tty1 ]; then
      exec niri-session -l
    fi
  '';

  xdg.configFile."niri/config.kdl".source = niriConfig;

  # GTK's dialogs dark too, as the rest: the screen-share picker (libadwaita,
  # reads color-scheme) and the file chooser (GTK 3, reads the theme name)
  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-dark";
    gtk-theme = "Adwaita-dark";
  };
}
