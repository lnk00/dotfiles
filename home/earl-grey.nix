# Helix's earl_grey palette ("#rrggbb" by name: chaotica, deepspace, earl, …), read from
# the theme file Helix itself loads, so foot and Jay follow Helix when it changes.
# nixpkgs copies the themes straight from the source, so evaluating fetches it if the
# weekly gc took it.
#
# { dark; light; }, switched by theme.nix. light keeps every name on the same job
# (chaotica is still the background, snow still the brightest text), so a mapping
# written once serves both. On its pure white, each grey and hue has the contrast it has
# on chaotica; hues keep their OKLCH hue and chroma (maple's chroma is cut to fit sRGB)
pkgs:
let
  dark = (builtins.fromTOML (builtins.readFile "${pkgs.helix-unwrapped.src}/runtime/themes/earl_grey.toml")).palette;
in
{
  inherit dark;
  light = dark // {
    # text drawn on the accent, like the cursor's
    black = "#ffffff";
    chaotica = "#ffffff";
    deepspace = "#f4f4f4";
    space = "#dfdfe3";
    lacquer = "#c2c2c2";
    darkgrey = "#a9a9a9";
    grey = "#727272";
    silver = "#525252";
    snow = "#1e1e1e";
    white = "#000000";
    blush = "#95393f";
    jade = "#2d533d";
    earl = "#573d92";
    sky = "#294767";
    myrtle = "#6f345c";
    maple = "#493400";
  };
}
