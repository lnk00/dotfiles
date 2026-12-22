{ config, pkgs, ... }:

let
  # Tern (stencil.so/tern), a GPU terminal whose panes live in a session daemon.
  # Not in nixpkgs: this is Stencil's prebuilt release, its hash taken from the
  # release's signed manifest (build.stencil.so/web/tern/<version>/
  # tern-build-manifest.txt). The store is read-only, so Tern can't update
  # itself: a new version is a new url + hash here
  tern = pkgs.stdenv.mkDerivation rec {
    pname = "tern";
    version = "1.0.2";

    src = pkgs.fetchurl {
      url = "https://build.stencil.so/d/tern/20261222-113618-2d7f515/Tern-${version}-linux-x86_64.tar.gz";
      hash = "sha256-NGXfcuDQF6ykElnilY/edklBXGs4fJDXm1Hfv5K0Bbo=";
    };

    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    # libstdc++ and libgcc_s, linked
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    # dlopened at runtime, so autoPatchelf puts them on the binary's RPATH
    runtimeDependencies = with pkgs; [
      vulkan-loader
      libGL
      wayland
      libxkbcommon
      libxcb
      alsa-lib
      libpulseaudio
      pam
    ];

    dontStrip = true;

    installPhase = ''
      install -Dm755 tern $out/bin/tern
    '';
  };
in
{
  home.packages = [ tern ];

  # commit messages and the like open in a file block; closing it returns to the
  # program. Where Tern won't start (a tty), nano is there: EDITOR=nano git commit
  home.sessionVariables = {
    EDITOR = "tern open --wait";
    VISUAL = "tern open --wait";
  };

  # Alacritty's Ctrl+Shift+O and Ctrl+Shift+Space as a plugin of my own
  # (tern/alacritty): URL and file hints and vi mode. `tern plugin test home/tern/alacritty`
  # runs its scenarios
  xdg.configFile."tern/plugins/alacritty".source = ./tern/alacritty;

  # Ctrl+Shift+E focuses the file tree it opens and folder blocks open as a list,
  # a plugin the same way (tern/files)
  xdg.configFile."tern/plugins/files".source = ./tern/files;

  # settings.json (only what differs from Tern's defaults) is tern/settings.json
  # in this repo, linked where it is rather than copied to the store: Tern's
  # Settings window writes it, and its changes show in git diff. Window sizes
  # and other device state go to ~/.local/state/tern/state.json instead.
  # Its keybinds run the alacritty plugin's two commands
  xdg.configFile."tern/settings.json".source =
    config.lib.file.mkOutOfStoreSymlink "/etc/nixos/home/tern/settings.json";

  # the themes, linked the same way: Tern watches the folder and shows an
  # edit within a second. nvim-dark-square (the dark theme in settings.json)
  # is nvim-dark with square panes. Themes `tern themes import` adds land
  # beside these, unversioned
  xdg.configFile."tern/themes/nvim-dark.json".source =
    config.lib.file.mkOutOfStoreSymlink "/etc/nixos/home/tern/themes/nvim-dark.json";
  xdg.configFile."tern/themes/nvim-dark-square.css".source =
    config.lib.file.mkOutOfStoreSymlink "/etc/nixos/home/tern/themes/nvim-dark-square.css";
}
