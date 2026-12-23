# The colours of pearl, Tern's light theme (without the #), and wmenu in them, for the
# files that need either: `pearl = import ./pearl.nix;`. Not a module: not in
# default.nix's imports
rec {
  background = "f9f9fc";
  text = "28242c";
  blue = "5e6e8d";
  grey = "a09ca8";
  red = "9c5c5c";

  # start of a script: menu() is wmenu as Super+p runs it (niri.nix),
  # case-insensitive, 15 lines a list
  menu = ''
    menu() {
      wmenu -i -l 15 -N ${background} -n ${text} -M ${blue} -m ${background} -S ${blue} -s ${background} "$@"
    }
  '';
}
