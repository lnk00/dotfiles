{ pkgs, ... }:

{
  home.packages = [ pkgs.alacritty ];

  # stock alacritty with two changes:
  # - Neovim's dark colours, from nixpkgs' alacritty-theme (the same file as
  #   alacritty-theme's themes/nvim_dark.toml); nvim sees the dark background
  #   and uses its own default theme, the same colours
  # - Super+Shift+Return: a new alacritty in this one's folder, the cwd of what
  #   runs in it (the shell, nvim). niri's Super+Return opens it in ~,
  #   and niri leaves Super+Shift+Return unbound
  xdg.configFile."alacritty/alacritty.toml".text = ''
    [general]
    import = ["${pkgs.alacritty-theme}/share/alacritty-theme/nvim_dark.toml"]

    [keyboard]
    bindings = [
      { key = "Return", mods = "Super|Shift", action = "SpawnNewInstance" },
    ]
  '';
}
