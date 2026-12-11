{ pkgs, ... }:

{
  home.packages = with pkgs; [
    vis
    # vis's filetype plugin runs `file --mime-type` on files it can't place by name;
    # without it the shell's error lands on top of vis's screen
    file
    # vis's + and * registers (the Wayland clipboard and selection) go through it
    wl-clipboard
    # Space e and Space g (config/visrc.lua) list with rg, from home/default.nix,
    # and pick with vis's own vis-menu
  ];
  home.sessionVariables.EDITOR = "vis";
  # vis-open's menu (Space e, :e *.c) one file a line, 20 high, not all side by side
  home.sessionVariables.VIS_OPEN_LINES = "20";

  # ~/.config/vis is config/, file for file. Its lexers/ comes before vis's own
  xdg.configFile."vis" = {
    source = ./config;
    recursive = true;
  };
}
