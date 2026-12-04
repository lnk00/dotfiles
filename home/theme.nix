{ config, lib, pkgs, ... }:

# Dark and light mode, switched live with `theme toggle` (SUPER+SHIFT+T in jay.nix).
# Each program module puts its colour file for both modes in theme.files; they are
# gathered into one store directory per mode, and ~/.local/state/theme/current links
# to the active one. Configs read their colours through that link (include= or an
# out-of-store symlink), so one link flip switches every file, and theme.reload pokes
# the programs that are already running. The mode itself is in ~/.local/state/theme/mode
let
  cfg = config.theme;
  modes = [ "dark" "light" ];
  state = "${config.xdg.stateHome}/theme";

  dirs = lib.genAttrs modes (mode:
    pkgs.linkFarm "theme-${mode}" (lib.mapAttrs (_: f: f.${mode}) cfg.files));

  theme = pkgs.writeShellApplication {
    name = "theme";
    runtimeInputs = with pkgs; [ coreutils procps dconf systemd ];
    text = ''
      state=${lib.escapeShellArg state}
      mode=$(cat "$state/mode" 2>/dev/null || echo dark)
      case "''${1:-toggle}" in
        toggle) if [ "$mode" = dark ]; then mode=light; else mode=dark; fi ;;
        dark | light) mode=$1 ;;
        # Home Manager's activation: point the links at this generation, signal nothing
        link) ;;
        *)
          echo "usage: theme [toggle|dark|light|link]" >&2
          exit 1
          ;;
      esac

      mkdir -p "$state" "$HOME/.config/jay"
      echo "$mode" > "$state/mode"
      case "$mode" in
        dark) dir=${dirs.dark} ;;
        *) dir=${dirs.light} ;;
      esac
      ln -sfn "$dir" "$state/current.new"
      mv -fT "$state/current.new" "$state/current"

      # Jay watches only for renames and writes in ~/.config/jay, not for links that
      # change further down the path, so its config is a link renamed into place each
      # time; auto-reload then reads the new colours
      ln -sfn "$state/current/jay.toml" "$HOME/.config/jay/.config.toml.new"
      mv -fT "$HOME/.config/jay/.config.toml.new" "$HOME/.config/jay/config.toml"

      [ "''${1:-toggle}" = link ] && exit 0

      ${cfg.reload}
    '';
  };
in
{
  options.theme = {
    files = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = lib.genAttrs modes (mode: lib.mkOption {
          type = lib.types.path;
          description = "The file (or directory) used in ${mode} mode.";
        });
      });
      default = { };
      description = "Files under ~/.local/state/theme/current, one per mode.";
    };
    reload = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Shell run after a switch, with $mode set to dark or light.";
    };
    current = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = "${state}/current";
      description = "The link to the active mode's files.";
    };
  };

  config = {
    home.packages = [ theme ];

    # GTK apps, and Zen through the gtk portal (org.freedesktop.appearance
    # color-scheme), which drives prefers-color-scheme on websites
    theme.reload = ''
      dconf write /org/gnome/desktop/interface/color-scheme "'prefer-$mode'" || true
    '';

    # after linkGeneration, which removes the config.toml link earlier generations made
    home.activation.theme = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${theme}/bin/theme link
    '';
  };
}
