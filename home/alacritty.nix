{ pkgs, ... }:

{
  home.packages = [ pkgs.alacritty ];

  # stock alacritty with two changes:
  # - the github_light theme, from nixpkgs' alacritty-theme (the same file as
  #   alacritty-theme's themes/github_light.toml)
  # - Super+Shift+Return: a new alacritty in this one's folder, the cwd of what
  #   runs in it (the shell, nvim). niri's Super+Return opens it in ~,
  #   and niri leaves Super+Shift+Return unbound
  xdg.configFile."alacritty/alacritty.toml".text = ''
    [general]
    import = ["${pkgs.alacritty-theme}/share/alacritty-theme/github_light.toml"]

    [keyboard]
    bindings = [
      { key = "Return", mods = "Super|Shift", action = "SpawnNewInstance" },
    ]
  '';
}
