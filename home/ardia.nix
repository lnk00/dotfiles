{ pkgs, ... }:

# Ardia, the browser (Chromium), from its own flake (flake.nix); ardia-cli drives
# it. Default browser: xdg.mimeApps in home/default.nix.
#
# Plus two plugins of my own:
# - ardia/modal: qutebrowser-style modes and plain keys (o, O, b/T, J/K, H/L,
#   d/u, r, yy, f/F link hints, gi, j/k, gg/G, Ctrl+d/u, i, Esc). A page script
#   catches the keys; plugins can't run Ardia's commands themselves, so main.js
#   runs each one through `ardia-cli call run` (the first time, Ardia asks
#   whether the ardia command may control it, and asks again after `nix flake
#   update ardia`). F opens links through ardia/tabs (the tabs capability).
# - ardia/tiles: with Top Tabs + Minimalism, draws each unpinned tab like the
#   pinned letter tiles, title in place of the letter (click switches, × on
#   hover closes; Ardia's own drag and tab menu are gone on those tabs), and
#   moves the strip 10 px left so the pinned tiles are 5 px from every edge.
{
  home.packages = [ pkgs.ardia ];

  # Each folder as one link to the store: Ardia refuses a plugin whose files are
  # links, but follows a linked folder. Approval goes with the capabilities in
  # plugin.json: change them and the plugin is off until approved again in
  # Settings › Plugins
  xdg.configFile."ardia/plugins/modal".source = ./ardia/modal;
  xdg.configFile."ardia/plugins/tiles".source = ./ardia/tiles;

  # Ardia's config files (Ardia only reads them; `ardia-cli config check`).
  # config.json picks the theme and nothing else; the theme squares every corner
  # a theme can reach: strip tabs and pinned tiles (row), sidebar pinned tiles
  # (pinned), list and menu rows, fields, cards (tile), chips and keys
  # (control), toolbar buttons (toolbar), popovers and menus (panel), the tab
  # switcher and large panels (sheet). Not the command bar's outer box: in
  # Minimalism it is the centred style, whose radius Ardia 0.2.52 fixes in code.
  xdg.configFile."ardia/config/config.json".text = builtins.toJSON { theme = "square"; };
  xdg.configFile."ardia/config/themes/square.json".text = builtins.toJSON {
    metrics.radius = {
      row = 0;
      pinned = 0;
      tile = 0;
      control = 0;
      toolbar = 0;
      panel = 0;
      sheet = 0;
    };
  };
}
