{ pkgs, ... }:

let
  # copies to the clipboard and keeps a dated png in ~/Pictures/Screenshots;
  # dwm runs it on MODKEY+s (full) and MODKEY+Shift+s (region)
  screenshot = pkgs.writeShellApplication {
    name = "screenshot";
    runtimeInputs = with pkgs; [ maim xclip coreutils ];
    text = ''
      dir="$HOME/Pictures/Screenshots"
      mkdir -p "$dir"
      file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

      case "''${1:-full}" in
        full) maim "$file" ;;
        # maim exits non-zero when the selection is cancelled
        region) maim -s "$file" || exit 0 ;;
        *)
          echo "usage: screenshot [full|region]" >&2
          exit 1
          ;;
      esac

      xclip -selection clipboard -t image/png -i "$file"
    '';
  };
in
{
  home.packages = [ screenshot ];
}
