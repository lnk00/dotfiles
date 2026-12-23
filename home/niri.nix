{ pkgs, ... }:

let
  pearl = import ./pearl.nix;

  # the wallpaper (wallhaven 2y9q6x, Monet's haystacks in lavender mist, close to
  # the greys of pearl, 3663x2594)
  wallpaper = pkgs.fetchurl {
    url = "https://w.wallhaven.cc/full/2y/wallhaven-2y9q6x.jpg";
    hash = "sha256-OMVIuFf/wFwiqF/WkvxFCwLvgKSJ1jWpHJJwdsDt56A=";
  };

  # niri's own default config (resources/default-config.kdl in its source, the
  # file niri writes on first start) with these changes:
  # - key repeat after 200 ms, 75 a second (stock: 600 ms, 25 a second)
  # - the focused column is always centred (stock: never)
  # - new windows open 70% wide: stock 50% plus two presses of Super+l (+10%)
  # - no focus ring; a 2 px border instead (stock 4), one grey for every window,
  #   focused or not: #a09ca8 from pearl, Tern's light theme
  # - window corners rounded by 10 px, as Tern's panes in its built-in themes
  #   (stock: square)
  # - the wallpaper above, drawn by swaybg (niri has no wallpaper of its own)
  # - no waybar at startup (there is no bar), and windows are asked to leave out
  #   their own title bar (prefer-no-csd)
  # - the pointer hides on any key press and comes back when the mouse moves
  #   (hide-when-typing; stock: always shown). niri has no action to toggle it
  # - Adwaita cursors (stock theme "default" isn't installed: niri fell back to
  #   one built-in arrow for every shape)
  # - keys, added at the top of binds: Super+Return Tern, Super+p wmenu-run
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
  #   the background #f9f9fc of pearl (stock #262626)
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
            inactive-color "#505050"' '        // changed (home/niri.nix): on, one grey #a09ca8 for every window,
            // focused or not, 2 px wide (stock: off, 4 px, orange focused,
            // grey unfocused)
            width 2
            active-color "#${pearl.grey}"
            inactive-color "#${pearl.grey}"' \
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
        Mod+Return { spawn "tern"; }
        // wmenu-run in the colours of pearl, the Tern theme (wmenu has no config file):
        // text #28242c on #f9f9fc, prompt and selection light on blue #5e6e8d
        Mod+P hotkey-overlay-title="Run a Program: wmenu-run" { spawn "wmenu-run" "-N" "${pearl.background}" "-n" "${pearl.text}" "-M" "${pearl.blue}" "-m" "${pearl.background}" "-S" "${pearl.blue}" "-s" "${pearl.background}"; }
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

    // added (home/niri.nix): the overview backdrop in the background of
    // pearl, as Tern and wmenu (stock #262626)
    overview {
        backdrop-color "#${pearl.background}"
    }

    // added (home/niri.nix): every window with rounded corners, its content cut
    // to them; the border follows the radius (stock: square). 10 is the radius
    // of Tern's panes in its built-in themes: max(10px, 16px - edge_gap), with
    // the edge_gap 8 of home/tern/settings.json
    window-rule {
        geometry-corner-radius 10
        clip-to-geometry true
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

  # the system theme, light: apps that ask for the preference and the
  # screen-share picker (libadwaita) read color-scheme, the file chooser (GTK 3)
  # the theme name
  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-light";
    gtk-theme = "Adwaita";
  };
}
