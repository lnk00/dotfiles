{ pkgs, ... }:

{
  home.packages = [ pkgs.alacritty ];

  # stock alacritty with four changes:
  # - Neovim's dark colours, from nixpkgs' alacritty-theme (the same file as
  #   alacritty-theme's themes/nvim_dark.toml); nvim sees the dark background
  #   and uses its own default theme, the same colours
  # - 90% opaque, over niri's blur (home/niri.nix). Every cell background too,
  #   not only the default one: nvim paints its own #14161b, which would
  #   otherwise stay opaque (the text stays opaque either way)
  # - 9 px around the text, as Ardia insets its page: niri rounds the windows
  #   at 16 px (home/niri.nix), which would cut into the corner cells below
  #   5 px. dynamic_padding spreads the space left over from whole cells
  #   evenly (stock: all of it right and bottom), so all four sides match
  # - Super+Shift+Return: a new alacritty in this one's folder, the cwd of what
  #   runs in it (the shell, nvim). niri's Super+Return opens it in ~,
  #   and niri leaves Super+Shift+Return unbound
  xdg.configFile."alacritty/alacritty.toml".text = ''
    [general]
    import = ["${pkgs.alacritty-theme}/share/alacritty-theme/nvim_dark.toml"]

    [window]
    opacity = 0.9
    padding = { x = 9, y = 9 }
    dynamic_padding = true

    [colors]
    transparent_background_colors = true

    [keyboard]
    bindings = [
      { key = "Return", mods = "Super|Shift", action = "SpawnNewInstance" },
    ]
  '';
}
