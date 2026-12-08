{ pkgs, ... }:

{
  home.packages = [ pkgs.alacritty ];

  # stock alacritty with two changes:
  # - the github_light theme, from nixpkgs' alacritty-theme (the same file as
  #   alacritty-theme's themes/github_light.toml)
  # - Super+Shift+Return: a new alacritty in this one's folder, the cwd of what
  #   runs in it (the shell, nnn, vis). rill's Super+Return can't know it (no IPC
  #   to ask for the focused window), and rill leaves Super+Shift+Return unbound
  xdg.configFile."alacritty/alacritty.toml".text = ''
    [general]
    import = ["${pkgs.alacritty-theme}/share/alacritty-theme/github_light.toml"]

    [keyboard]
    bindings = [
      { key = "Return", mods = "Super|Shift", action = "SpawnNewInstance" },
    ]
  '';
}
