{ pkgs, ... }:

{
  home.packages = [ pkgs.alacritty ];

  # stock alacritty with one change: the github_light theme, from nixpkgs'
  # alacritty-theme (the same file as alacritty-theme's themes/github_light.toml)
  xdg.configFile."alacritty/alacritty.toml".text = ''
    [general]
    import = ["${pkgs.alacritty-theme}/share/alacritty-theme/github_light.toml"]
  '';
}
