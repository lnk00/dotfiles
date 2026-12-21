{ pkgs, ... }:

{
  home.packages = [ pkgs.alacritty ];

  # stock alacritty with three changes:
  # - Neovim's dark colours, from nixpkgs' alacritty-theme (the same file as
  #   alacritty-theme's themes/nvim_dark.toml); nvim sees the dark background
  #   and uses its own default theme, the same colours
  # - 90% opaque, over niri's blur (home/niri.nix). Every cell background too,
  #   not only the default one: nvim paints its own #14161b, which would
  #   otherwise stay opaque (the text stays opaque either way)
  # - Super+Shift+Return: a new alacritty in this one's folder, the cwd of what
  #   runs in it (the shell, nvim). niri's Super+Return opens it in ~,
  #   and niri leaves Super+Shift+Return unbound
  xdg.configFile."alacritty/alacritty.toml".text = ''
    [general]
    import = ["${pkgs.alacritty-theme}/share/alacritty-theme/nvim_dark.toml"]

    [window]
    opacity = 0.9

    [colors]
    transparent_background_colors = true

    [keyboard]
    bindings = [
      { key = "Return", mods = "Super|Shift", action = "SpawnNewInstance" },
    ]
  '';
}
