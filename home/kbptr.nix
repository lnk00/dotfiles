{ lib, pkgs, ... }:

let
  eg = import ./earl-grey.nix pkgs;
  font = "JetBrainsMono Nerd Font Mono";

  # labels the buttons, links and fields OpenCV finds in the focused window, and clicks
  # the one whose label is typed. With no window focused it scans the whole screen.
  # Jay's position is the window's content, under its title
  kbptrWindow = pkgs.writeShellApplication {
    name = "kbptr-window";
    runtimeInputs = with pkgs; [ jay jq wl-kbptr ];
    text = ''
      args=(-o "modes=floating,click" -o mode_floating.source=detect)
      area=$(jay --json tree query match-windows -e 'focused = true' \
        | jq -r 'select(.position) | .position | "\(.width)x\(.height)+\(.x1)+\(.y1)"' \
        | head -n 1) || true
      if [ -n "$area" ]; then args+=(--restrict "$area"); fi
      # exec, so Jay sees comm = wl-kbptr and grants it its capabilities (jay.nix)
      exec wl-kbptr "''${args[@]}" "$@"
    '';
  };
in
{
  home.packages = [ pkgs.wl-kbptr kbptrWindow ];

  # Helix's earl_grey: labels are hx's jump labels (ui.virtual.jump-label), the part
  # already typed and the bisect marker are the cursor (ui.cursor), boxes are hx's
  # popups (ui.help) edged like a selection (ui.selection); what's ruled out sinks into
  # the background (ui.background)
  xdg.configFile."wl-kbptr/config".text = lib.generators.toINI { } {
    mode_tile = {
      label_color = "${eg.myrtle}ff";
      label_select_color = "${eg.earl}ff";
      unselectable_bg_color = "${eg.chaotica}aa";
      # the grid covers the whole screen, so it stays see-through
      selectable_bg_color = "${eg.deepspace}66";
      selectable_border_color = "${eg.lacquer}ff";
      label_font_family = font;
    };
    mode_floating = {
      label_color = "${eg.myrtle}ff";
      label_select_color = "${eg.earl}ff";
      unselectable_bg_color = "${eg.chaotica}aa";
      selectable_bg_color = "${eg.deepspace}cc";
      selectable_border_color = "${eg.lacquer}ff";
      label_font_family = font;
    };
    mode_bisect = {
      label_color = "${eg.myrtle}ff";
      label_font_family = font;
      pointer_color = "${eg.earl}ff";
      unselectable_bg_color = "${eg.chaotica}aa";
      even_area_bg_color = "${eg.deepspace}66";
      even_area_border_color = "${eg.lacquer}ff";
      odd_area_bg_color = "${eg.space}66";
      odd_area_border_color = "${eg.lacquer}ff";
      history_border_color = "${eg.grey}99";
    };
  };
}
