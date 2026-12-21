{ pkgs, ... }:

# Small wmenu menus, run by name from wmenu-run (Super+p, then type clipboard,
# projects, bookmarks or bluetooth). Clipboard history also has its own key,
# Super+v (home/niri.nix). All four use the Neovim dark colours of Super+p
let
  # wmenu as Super+p runs it (home/niri.nix), case-insensitive, 15 lines a list
  menu = ''
    menu() {
      wmenu -i -l 15 -N 14161b -n e0e2ea -M a6dbff -m 14161b -S a6dbff -s 14161b "$@"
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
  # opens in Ardia. "add bookmark" saves the address on the clipboard (Ctrl+L,
  # Ctrl+C in Ardia copies the page's) under a name you type; "edit bookmarks"
  # opens the file in nvim, to rename or delete. Anything typed that matches
  # nothing opens as an address (with :// or a dot and no space, as qutebrowser
  # did; localhost over plain http), else as a Google search
  bookmarks = pkgs.writeShellApplication {
    name = "bookmarks";
    runtimeInputs = with pkgs; [ coreutils gnugrep jq wmenu wl-clipboard alacritty ardia ];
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
          exec alacritty -e nvim "$file" ;;
        'add bookmark')
          url=$(wl-paste --no-newline 2>/dev/null || true)
          if ! [[ $url =~ ^[a-z]+://[^[:space:]]+$ ]]; then
            echo 'no address on the clipboard: copy one first (Ctrl+L, Ctrl+C in Ardia)' \
              | menu -p bookmark > /dev/null || true
            exit 0
          fi
          name=$(menu -p "name for $url" < /dev/null) || exit 0
          echo "$name $url" >> "$file" ;;
        *)
          # a bookmark opens its address (the last word); typed text becomes an
          # address or a Google search here (qutebrowser did that itself). The
          # running Ardia opens it in a new tab
          if grep -qxF -- "$choice" "$file"; then
            choice=''${choice##* }
          elif [[ $choice =~ ^[a-z]+:// ]]; then
            :
          elif [[ $choice =~ ^(localhost|127\.0\.0\.1)([:/]|$) ]]; then
            choice=http://$choice
          elif [[ $choice == *.* && $choice != *' '* ]]; then
            choice=https://$choice
          else
            choice="https://www.google.com/search?q=$(jq -rn --arg q "$choice" '$q | @uri')"
          fi
          exec ardia "$choice" ;;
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
  # images, 500 entries), in the graphical session niri starts (home/niri.nix),
  # which has WAYLAND_DISPLAY. Only the clipboard: a selection isn't recorded until copied
  services.cliphist = {
    enable = true;
  };
}
