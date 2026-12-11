{ pkgs, ... }:

{
  home.packages = with pkgs; [
    vis
    # vis's filetype plugin runs `file --mime-type` on files it can't place by name;
    # without it the shell's error lands on top of vis's screen
    file
    # vis's + and * registers (the Wayland clipboard and selection) go through it
    wl-clipboard
    # Space e and Space g pickers (config/project.lua); their rg and git come from
    # home/default.nix and home/git.nix
    fzy
  ];
  home.sessionVariables.EDITOR = "vis";

  # ~/.config/vis is config/, file for file. Its lexers/ comes before vis's own
  xdg.configFile."vis" = {
    source = ./config;
    recursive = true;
  };
}
