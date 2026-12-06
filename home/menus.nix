{ pkgs, ... }:

# Small dmenu menus, run by name from dmenu itself (Super+p, then type
# projects, links or bluetooth). Clipboard history is clipmenu on Super+v
# (suckless/dwm/config.h), with clipmenud started in ~/.xinitrc (home/xinit.nix)
let
  # a git repository under ~/Projects, opened in st
  projects = pkgs.writeShellApplication {
    name = "projects";
    runtimeInputs = with pkgs; [ coreutils findutils gnused dmenu st ];
    text = ''
      root=$HOME/Projects
      dir=$(find "$root" -maxdepth 3 -name .git -printf '%h\n' \
        | sed "s|^$root/||" | sort | dmenu -i -l 15 -p project) || exit 0
      [ -d "$root/$dir" ] || exit 0
      cd "$root/$dir"
      exec st
    '';
  };

  # ~/.config/links, a plain file you edit: one link a line, a name and then the
  # address (or just the address); # starts a comment. The last entry opens the
  # file in vis. Anything typed that isn't in the list goes to Firefox as is
  # (an address)
  links = pkgs.writeShellApplication {
    name = "links";
    # firefox from PATH: Home Manager's, with the policies (Tridactyl and all)
    runtimeInputs = with pkgs; [ coreutils gnugrep dmenu st vis ];
    text = ''
      file=''${XDG_CONFIG_HOME:-$HOME/.config}/links
      if [ ! -e "$file" ]; then
        printf '%s\n' \
          '# one link a line: a name, then the address (or just the address)' \
          'nixos options https://search.nixos.org/options' \
          'home manager options https://home-manager-options.extranix.com' > "$file"
      fi
      choice=$( { grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$file" || true
                  echo 'edit links'; } | dmenu -i -l 15 -p link) || exit 0
      if [ "$choice" = 'edit links' ]; then
        exec st -e vis "$file"
      fi
      exec firefox "''${choice##* }"
    '';
  };

  # paired devices; picking one connects it, or disconnects it when it's
  # connected. A failed connect says so in dmenu (Escape closes it)
  bluetooth = pkgs.writeShellApplication {
    name = "bluetooth";
    runtimeInputs = with pkgs; [ coreutils dmenu bluez ];
    text = ''
      connected() { [[ $(bluetoothctl info "$1") == *'Connected: yes'* ]]; }
      choice=$(bluetoothctl devices Paired | while read -r _ mac name; do
        if connected "$mac"; then
          printf '%s (connected)  %s\n' "$name" "$mac"
        else
          printf '%s  %s\n' "$name" "$mac"
        fi
      done | dmenu -i -l 10 -p bluetooth) || exit 0
      mac=''${choice##* }
      if connected "$mac"; then
        bluetoothctl disconnect "$mac" > /dev/null
      elif ! bluetoothctl connect "$mac" > /dev/null; then
        echo "could not connect to ''${choice%  *}" | dmenu -p bluetooth > /dev/null || true
      fi
    '';
  };
in
{
  home.packages = [ projects links bluetooth pkgs.clipmenu ];
}
