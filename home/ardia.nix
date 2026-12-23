{ pkgs, ... }:

# Ardia, the browser (Chromium), from its own flake (flake.nix); ardia-cli drives
# it. Default browser: xdg.mimeApps in home/default.nix.
#
# Plus a plugin of my own:
# - ardia/modal: qutebrowser-style modes and plain keys (o, O, b/T, J/K, H/L,
#   d/u, r, yy, f/F link hints, gi, j/k, gg/G, Ctrl+d/u, i, Esc). A page script
#   catches the keys; plugins can't run Ardia's commands themselves, so main.js
#   runs each one through `ardia-cli call run` (the first time, Ardia asks
#   whether the ardia command may control it, and asks again after `nix flake
#   update ardia`). F opens links through ardia/tabs (the tabs capability).
{
  home.packages = [ pkgs.ardia ];

  # The folder as one link to the store: Ardia refuses a plugin whose files are
  # links, but follows a linked folder. Approval goes with the capabilities in
  # plugin.json: change them and the plugin is off until approved again in
  # Settings › Plugins
  xdg.configFile."ardia/plugins/modal".source = ./ardia/modal;

  # Ardia's config files (Ardia only reads them; `ardia-cli config check`).
  # theme null is Ardia's own look; without the key Ardia would keep the last
  # theme it was given. tabCornerRadius (Settings › Tab corners) rounds the
  # strip's tabs and pinned tiles; Ardia 0.2.52 kept the value chosen in Settings
  # over this one, so change it there too.
  xdg.configFile."ardia/config/config.json".text = builtins.toJSON {
    theme = null;
    settings.tabCornerRadius = 10;
  };
}
