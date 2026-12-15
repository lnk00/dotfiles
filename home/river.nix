{ pkgs, ... }:

let
  # rill's own default config (config.zon in its source) with these changes:
  # - the focused stack is always centred (stock: never)
  # - Super+j/k focus the next/previous stack and Super+h/l make it narrower/wider
  #   by rill's own Super+-/= step (stock: focus the adjacent output, and there is
  #   one); Super+Shift+j/k move the stack to the next/previous position (stock:
  #   move it to the adjacent output)
  # - eight bindings at the top of .keybindings: its defaults bind no key that starts
  #   a program
  # - the colours of alacritty's github_light (home/alacritty.nix): one border colour
  #   for every window, bright white #d1d5da, focused or not (stock: green focused,
  #   grey unfocused; the focused stack is always centred, so it needs no colour of
  #   its own), and swaybg filling the background with its #ffffff at startup (rill
  #   and river draw no background)
  # A config file replaces rill's built-in default list of keybindings, so it starts
  # from the whole default file. `rill validate` fails the build if it doesn't parse
  rillConfig = pkgs.runCommand "rill-config.zon" { nativeBuildInputs = [ pkgs.rill ]; } ''
    cp ${pkgs.rill.src}/config.zon config.zon
    chmod u+w config.zon
    substituteInPlace config.zon \
      --replace-fail '.center_focused_stack = .never,' '.center_focused_stack = .always,' \
      --replace-fail '        // Focus output in the given direction' \
        '        // changed (home/river.nix): j/k focus the next/previous stack, h/l resize it (stock: focus output)' \
      --replace-fail '.action = .{ .focus_output = .left },' '.action = .{ .adjust_stack_proportion = -0.1 },' \
      --replace-fail '.action = .{ .focus_output = .right },' '.action = .{ .adjust_stack_proportion = 0.1 },' \
      --replace-fail '.action = .{ .focus_output = .up },' '.action = .{ .focus = .left },' \
      --replace-fail '.action = .{ .focus_output = .down },' '.action = .{ .focus = .right },' \
      --replace-fail '        // Move the focused stack to output in the given direction' \
        '        // Move the focused stack to output in the given direction; changed (home/river.nix): Shift+j/k move it to the next/previous position' \
      --replace-fail '.action = .{ .move_stack_to_output = .up },' '.action = .{ .move_stack = .left },' \
      --replace-fail '.action = .{ .move_stack_to_output = .down },' '.action = .{ .move_stack = .right },' \
      --replace-fail '.focused_color = .{ .r = 141, .g = 214, .b = 0, .a = 1.0 },' \
        '.focused_color = .{ .r = 209, .g = 213, .b = 218, .a = 1.0 },' \
      --replace-fail '.unfocused_color = .{ .r = 160, .g = 160, .b = 160, .a = 1.0 },' \
        '.unfocused_color = .{ .r = 209, .g = 213, .b = 218, .a = 1.0 },' \
      --replace-fail '        // .{ "command", "to", "run" },' \
        '        .{ "${pkgs.swaybg}/bin/swaybg", "-c", "#ffffff" },'
    substituteInPlace config.zon --replace-fail '    .keybindings = .{' '    .keybindings = .{
            // added (home/river.nix): Super+Return opens alacritty, Super+p wmenu-run
            .{ .key = "Return", .modifiers = .{ .mod4 = true }, .action = .{ .spawn = .{ "alacritty" } } },
            // wmenu-run in the github_light colours of alacritty (wmenu has no config file):
            // text #24292f on #ffffff, prompt and selection white on blue #0366d6
            .{ .key = "p", .modifiers = .{ .mod4 = true }, .action = .{ .spawn = .{ "wmenu-run", "-N", "ffffff", "-n", "24292f", "-M", "0366d6", "-m", "ffffff", "-S", "0366d6", "-s", "ffffff" } } },
            // Super+v: clipboard history in wmenu (home/menus.nix)
            .{ .key = "v", .modifiers = .{ .mod4 = true }, .action = .{ .spawn = .{ "clipboard" } } },
            // Super+Shift+p: Bitwarden passwords in wmenu (home/passwords.nix)
            .{ .key = "p", .modifiers = .{ .mod4 = true, .shift = true }, .action = .{ .spawn = .{ "passwords" } } },
            // Super+s: screenshot of the whole screen, Super+Shift+s: of a region (home/screenshot.nix)
            .{ .key = "s", .modifiers = .{ .mod4 = true }, .action = .{ .spawn = .{ "screenshot", "full" } } },
            .{ .key = "s", .modifiers = .{ .mod4 = true, .shift = true }, .action = .{ .spawn = .{ "screenshot", "region" } } },
            // Super+Ctrl+s: record the whole screen, Super+Ctrl+Shift+s: a region; either key again stops (home/record.nix)
            .{ .key = "s", .modifiers = .{ .mod4 = true, .ctrl = true }, .action = .{ .spawn = .{ "record", "full" } } },
            .{ .key = "s", .modifiers = .{ .mod4 = true, .ctrl = true, .shift = true }, .action = .{ .spawn = .{ "record", "region" } } },
            // Super+m: keyboard mouse (warpd normal mode, stock keys); Super+m again or Esc leaves
            .{ .key = "m", .modifiers = .{ .mod4 = true }, .action = .{ .spawn = .{ "sh", "-c", "pkill -x warpd || exec warpd --normal" } } },
    '
    rill validate config.zon
    cp config.zon "$out"
  '';

  # river's init command (-c), run with WAYLAND_DISPLAY set: start the systemd
  # graphical session, then rill. The screen-sharing portal (configuration.nix) is a
  # systemd user service that runs only in a graphical session
  # (Requisite=graphical-session.target) and needs the Wayland socket; started from
  # a tty, river gives it neither. Stop first, so a new river restarts the portal
  # with its new socket
  riverInit = pkgs.writeShellScript "river-init" ''
    systemctl --user stop river-session.target
    ${pkgs.dbus}/bin/dbus-update-activation-environment --systemd WAYLAND_DISPLAY
    systemctl --user start river-session.target
    exec rill
  '';
in
{
  # river with the key-repeat patch, and rill (both from the overlay in
  # configuration.nix); wmenu for wmenu-run on Super+p
  home.packages = with pkgs; [ river rill wmenu ];

  # log in on tty1 and river starts, with rill as its window manager; any other tty
  # stays a plain console, to fix things from if river won't come up
  programs.bash.profileExtra = ''
    if [ -z "$WAYLAND_DISPLAY" ] && [ "$(tty)" = /dev/tty1 ]; then
      # render on the 4060 Ti, which drives the monitor (configuration.nix)
      export WLR_DRM_DEVICES=/dev/dri/nvidia-card
      exec river -c ${riverInit}
    fi
  '';

  # graphical-session.target can't be started by hand; this target pulls it in
  # (as Home Manager's sway-session.target does)
  systemd.user.targets.river-session.Unit = {
    Description = "river session";
    BindsTo = [ "graphical-session.target" ];
    Wants = [ "graphical-session-pre.target" ];
    After = [ "graphical-session-pre.target" ];
  };

  xdg.configFile."rill/config.zon".source = rillConfig;
}
