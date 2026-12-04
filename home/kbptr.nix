{ config, lib, pkgs, ... }:

let
  palettes = import ./earl-grey.nix pkgs;
  font = "JetBrainsMono Nerd Font Mono";

  # `kbptr window` labels the buttons, links and fields OpenCV finds in the focused
  # window and clicks the one whose label is typed (the whole screen when nothing is
  # focused; Jay's position is the window's content, under its title). `kbptr screen`
  # is wl-kbptr's own grid over the whole screen.
  # Jay paints overlay workspaces above every layer-shell surface, wl-kbptr's included
  # (its book, overlays.md), so while the browser overlay is up the labels would sit
  # under Zen with the keyboard grabbed. It says so instead; in Zen, Tridactyl's hints
  # (f) do the job
  kbptr = pkgs.writeShellApplication {
    name = "kbptr";
    runtimeInputs = with pkgs; [ jay jq wl-kbptr libnotify ];
    text = ''
      if [ -n "$(jay tree query match-windows -e 'workspace = "browser" visible = true')" ]; then
        notify-send wl-kbptr "Can't draw over the browser overlay. In Zen, use Tridactyl's f"
        exit 0
      fi
      # exec, so Jay sees comm = wl-kbptr and grants it its capabilities (jay.nix)
      case "''${1:-}" in
        window)
          args=(-o "modes=floating,click" -o mode_floating.source=detect)
          area=$(jay --json tree query match-windows -e 'focused = true' \
            | jq -r 'select(.position) | .position | "\(.width)x\(.height)+\(.x1)+\(.y1)"' \
            | head -n 1) || true
          if [ -n "$area" ]; then args+=(--restrict "$area"); fi
          exec wl-kbptr "''${args[@]}"
          ;;
        screen) exec wl-kbptr ;;
        *)
          echo "usage: kbptr window|screen" >&2
          exit 1
          ;;
      esac
    '';
  };
in
{
  home.packages = [ pkgs.wl-kbptr kbptr ];

  # the current mode's file (theme.nix), read on every launch
  xdg.configFile."wl-kbptr/config".source =
    config.lib.file.mkOutOfStoreSymlink "${config.theme.current}/wl-kbptr.ini";

  # Helix's earl_grey: labels are hx's jump labels (ui.virtual.jump-label), the part
  # already typed and the bisect marker are the cursor (ui.cursor), boxes are hx's
  # popups (ui.help) edged like a selection (ui.selection); what's ruled out sinks into
  # the background (ui.background)
  theme.files."wl-kbptr.ini" = lib.mapAttrs (mode: eg: pkgs.writeText "wl-kbptr-${mode}.ini" (lib.generators.toINI { } {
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
  })) palettes;
}
