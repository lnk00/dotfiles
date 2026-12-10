{ pkgs, ... }:

let
  # copies to the clipboard and keeps a dated png in ~/Pictures/Screenshots;
  # rill runs it on Super+s (full screen) and Super+Shift+s (region) (home/river.nix)
  screenshot = pkgs.writeShellApplication {
    name = "screenshot";
    runtimeInputs = with pkgs; [ grim slurp wl-clipboard coreutils libnotify ];
    text = ''
      dir="$HOME/Pictures/Screenshots"
      mkdir -p "$dir"
      file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

      case "''${1:-full}" in
        full) grim "$file" ;;
        region)
          # selection border in the blue of rill's focused border; slurp exits
          # non-zero on Esc
          geom=$(slurp -c '#0366d6ff') || exit 0
          grim -g "$geom" "$file"
          ;;
        *)
          echo "usage: screenshot [full|region]" >&2
          exit 1
          ;;
      esac

      wl-copy --type image/png < "$file"
      # the shot itself is the icon, so mako (home/mako.nix) shows a thumbnail
      notify-send -a screenshot -i "$file" "Screenshot" "Saved and copied"
    '';
  };
in
{
  home.packages = [ screenshot ];
}
