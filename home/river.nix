{ pkgs, ... }:

let
  # rill's own default config (config.zon in its source) with two changes:
  # - the focused stack is always centred (stock: never)
  # - two bindings at the top of .keybindings: its defaults bind no key that starts
  #   a program
  # A config file replaces rill's built-in default list of keybindings, so it starts
  # from the whole default file. `rill validate` fails the build if it doesn't parse
  rillConfig = pkgs.runCommand "rill-config.zon" { nativeBuildInputs = [ pkgs.rill ]; } ''
    cp ${pkgs.rill.src}/config.zon config.zon
    chmod u+w config.zon
    substituteInPlace config.zon \
      --replace-fail '.center_focused_stack = .never,' '.center_focused_stack = .always,'
    substituteInPlace config.zon --replace-fail '    .keybindings = .{' '    .keybindings = .{
            // added (home/river.nix): Super+Return opens alacritty, Super+p wmenu-run
            .{ .key = "Return", .modifiers = .{ .mod4 = true }, .action = .{ .spawn = .{ "alacritty" } } },
            .{ .key = "p", .modifiers = .{ .mod4 = true }, .action = .{ .spawn = .{ "wmenu-run" } } },
    '
    rill validate config.zon
    cp config.zon "$out"
  '';
in
{
  # log in on tty1 and river starts, with rill as its window manager; any other tty
  # stays a plain console, to fix things from if river won't come up
  programs.bash.profileExtra = ''
    if [ -z "$WAYLAND_DISPLAY" ] && [ "$(tty)" = /dev/tty1 ]; then
      # render on the 4060 Ti, which drives the monitor (desktop.nix)
      export WLR_DRM_DEVICES=/dev/dri/nvidia-card
      exec river -c rill
    fi
  '';

  xdg.configFile."rill/config.zon".source = rillConfig;
}
