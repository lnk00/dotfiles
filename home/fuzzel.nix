{ config, lib, pkgs, ... }:

let
  palettes = import ./earl-grey.nix pkgs;

  # Helix's earl_grey, drawn like hx's own menus (ui.menu, ui.menu.selected); matches
  # and the prompt take the accent, earl. fuzzel wants rrggbbaa
  colors = mode: palette:
    let c = lib.mapAttrs (_: hex: "${lib.removePrefix "#" hex}ff") palette; in
    pkgs.writeText "fuzzel-${mode}.ini" (lib.generators.toINI { } {
      colors = {
        background = c.deepspace;
        text = c.snow;
        input = c.snow;
        message = c.silver;
        placeholder = c.grey;
        counter = c.grey;
        prompt = c.earl;
        match = c.earl;
        selection = c.lacquer;
        selection-text = c.snow;
        selection-match = c.earl;
        # like Jay's split lines (ui.window)
        border = c.space;
      };
    });
in
{
  # read on every launch, so a switch needs no reload
  theme.files."fuzzel.ini" = lib.mapAttrs colors palettes;

  programs.fuzzel = {
    enable = true;
    # for .desktop entries with Terminal=true
    settings.main.terminal = "foot";
    # the colours of the current mode (theme.nix)
    settings.main.include = "${config.theme.current}/fuzzel.ini";
    # square corners, like the rest of the desktop
    settings.border.radius = 0;
  };
}
