{ pkgs, ... }:

# Small wmenu menus, run by name from wmenu-run (Super+p, then type clipboard,
# projects, bookmarks or bluetooth). Clipboard history also has its own key,
# Super+v (home/river.nix). All four use the github_light colours of Super+p
let
  # wmenu as Super+p runs it (home/river.nix), case-insensitive, 15 lines a list
  menu = ''
    menu() {
      wmenu -i -l 15 -N ffffff -n 24292f -M 0366d6 -m ffffff -S 0366d6 -s ffffff "$@"
    }
  '';

  # what cliphist (below) has recorded, newest first; the pick goes back on the
  # clipboard, to paste as usual (Ctrl+Shift+v in alacritty)
  clipboard = pkgs.writeShellApplication {
    name = "clipboard";
    runtimeInputs = with pkgs; [ wmenu cliphist wl-clipboard ];
    text = menu + ''
      choice=$(cliphist list | menu -p clipboard) || exit 0
      printf '%s' "$choice" | cliphist decode | wl-copy
    '';
  };

  # a git repository under ~/Projects, or /etc/nixos; alacritty opens in it
  projects = pkgs.writeShellApplication {
    name = "projects";
    runtimeInputs = with pkgs; [ coreutils findutils gnused wmenu alacritty ];
    text = menu + ''
      root=$HOME/Projects
      dir=$( { find "$root" -maxdepth 3 -name .git -printf '%h\n' 2>/dev/null \
                 | sed "s|^$root/||" | sort
               echo /etc/nixos; } | menu -p project) || exit 0
      case $dir in
        /*) path=$dir ;;
        *) path=$root/$dir ;;
      esac
      [ -d "$path" ] || exit 0
      exec alacritty --working-directory "$path"
    '';
  };

  # ~/.config/bookmarks, a plain file (kept out of git): one bookmark a line, a
  # name and then the address (or just the address); # starts a comment. A pick
  # opens in qutebrowser. "add bookmark" saves the address on the clipboard (yy in
  # qutebrowser copies the page's) under a name you type; "edit bookmarks" opens
  # the file in vis, to rename or delete. Anything typed that matches nothing goes
  # to qutebrowser as is: an address, or a Google search
  bookmarks = pkgs.writeShellApplication {
    name = "bookmarks";
    runtimeInputs = with pkgs; [ coreutils gnugrep wmenu wl-clipboard alacritty vis ];
    text = menu + ''
      file=''${XDG_CONFIG_HOME:-$HOME/.config}/bookmarks
      if [ ! -e "$file" ]; then
        echo '# one bookmark a line: a name, then the address (or just the address)' > "$file"
      fi
      choice=$( { grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$file" || true
                  echo 'add bookmark'
                  echo 'edit bookmarks'; } | menu -p bookmark) || exit 0
      case $choice in
        'edit bookmarks')
          exec alacritty -e vis "$file" ;;
        'add bookmark')
          url=$(wl-paste --no-newline 2>/dev/null || true)
          if ! [[ $url =~ ^[a-z]+://[^[:space:]]+$ ]]; then
            echo 'no address on the clipboard: copy one first (yy in qutebrowser)' \
              | menu -p bookmark > /dev/null || true
            exit 0
          fi
          name=$(menu -p "name for $url" < /dev/null) || exit 0
          echo "$name $url" >> "$file" ;;
        *)
          # a bookmark opens its address (the last word), typed text goes whole;
          # qutebrowser from PATH: the running one opens it in a new tab
          if grep -qxF -- "$choice" "$file"; then
            choice=''${choice##* }
          fi
          exec qutebrowser "$choice" ;;
      esac
    '';
  };

  # paired devices; picking one connects it, or disconnects it when it's
  # connected. A failed connect says so in wmenu (Escape closes it)
  bluetooth = pkgs.writeShellApplication {
    name = "bluetooth";
    runtimeInputs = with pkgs; [ coreutils wmenu bluez ];
    text = menu + ''
      connected() { [[ $(bluetoothctl info "$1") == *'Connected: yes'* ]]; }
      choice=$(bluetoothctl devices Paired | while read -r _ mac name; do
        if connected "$mac"; then
          printf '%s (connected)  %s\n' "$name" "$mac"
        else
          printf '%s  %s\n' "$name" "$mac"
        fi
      done | menu -p bluetooth) || exit 0
      mac=''${choice##* }
      if connected "$mac"; then
        bluetoothctl disconnect "$mac" > /dev/null
      elif ! bluetoothctl connect "$mac" > /dev/null; then
        echo "could not connect to ''${choice%  *}" | menu -p bluetooth > /dev/null || true
      fi
    '';
  };
in
{
  home.packages = [ clipboard projects bookmarks bluetooth ];

  # clipboard history: wl-paste --watch hands every copy to cliphist (text and
  # images, 500 entries), from river's session (home/river.nix), which gives it
  # WAYLAND_DISPLAY. Only the clipboard: a selection isn't recorded until copied
  services.cliphist = {
    enable = true;
    systemdTargets = [ "river-session.target" ];
  };
}
