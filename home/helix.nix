{ config, lib, pkgs, ... }:

let
  palettes = import ./earl-grey.nix pkgs;
in
{
  # earl_grey_live inherits from whichever theme fits the current mode (theme.nix).
  # SIGUSR1 makes a running hx reload its config, and the theme with it
  theme.files."helix.toml" = {
    dark = pkgs.writeText "helix-dark.toml" ''inherits = "earl_grey"'';
    light = pkgs.writeText "helix-light.toml" ''inherits = "earl_grey_light"'';
  };
  theme.reload = ''
    pkill -USR1 -x '\.?hx(-wrapped)?' || true
  '';
  xdg.configFile."helix/themes/earl_grey_live.toml".source =
    config.lib.file.mkOutOfStoreSymlink "${config.theme.current}/helix.toml";

  programs.helix = {
    enable = true;
    defaultEditor = true;
    # earl_grey with the light palette (earl-grey.nix): same names on the same jobs
    themes.earl_grey_light = {
      inherits = "earl_grey";
      palette = palettes.light;
    };
    settings = {
      # foot and Jay take their colours from it (earl-grey.nix)
      theme = "earl_grey_live";
      editor = {
        true-color = true;
        color-modes = true;
        indent-guides.render = true;
        # capped at half the window height, so this keeps the cursor on the middle line
        scrolloff = 999;
        statusline.mode = { normal = "NORMAL"; insert = "INSERT"; select = "SELECT"; };
      };
      # space-leader stays on the thumb on the 3w6; x = "execute".
      keys.normal.space = {
        # default recipe in the background; output pops up when it exits
        x = ":sh just";
        # pick a recipe with fzf and watch it live in a tiled foot window
        X = ":sh foot -H just --choose";
        # replaces the space-w window menu; ctrl-w still opens it
        w = ":write";
        q = ":quit";
      };
      # replaces goto window center
      keys.normal.g.c = ":buffer-close";
      # a j not followed by k is still typed, just held until the next key
      keys.insert.j.k = "normal_mode";
    };
  };
}
