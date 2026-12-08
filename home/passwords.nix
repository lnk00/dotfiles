{ pkgs, ... }:

# Bitwarden from wmenu: Super+Shift+p (home/river.nix), or `passwords` from
# Super+p. Pick an entry, then password, code (TOTP) or username: it goes on the
# clipboard for 45 seconds, and never into cliphist's history (home/menus.nix).
#
# rbw is the Bitwarden client: its agent keeps the vault unlocked for an hour
# (lock_timeout) and syncs it hourly (sync_interval, or `rbw sync`). It asks for
# the master password, and the emailed login code, with pinentry-wmenu (below).
# The server and the email live in rbw's own config (~/.config/rbw), asked on
# the first run, so they stay out of git
let
  # wmenu as Super+p runs it (home/river.nix), case-insensitive, 15 lines a list
  menu = ''
    menu() {
      wmenu -i -l 15 -N ffffff -n 24292f -M 0366d6 -m ffffff -S 0366d6 -s ffffff "$@"
    }
  '';

  # a pinentry for rbw: the pinentry (Assuan) protocol on stdin/stdout, with
  # wmenu as the prompt. What you type shows in clear, by choice: wmenu -P would
  # show asterisks, but then a typo can't be seen. rbw sends SETTITLE,
  # SETPROMPT, SETDESC, SETERROR after a wrong try, then GETPIN; Escape
  # answers "cancelled". The prompt is rbw's: Master Password, Email Code...
  pinentry-wmenu = pkgs.writeShellApplication {
    name = "pinentry-wmenu";
    runtimeInputs = [ pkgs.wmenu ];
    text = menu + ''
      echo 'OK Pleased to meet you'
      prompt=
      error=
      while IFS= read -r line; do
        cmd=''${line%% *}
        arg=''${line#"$cmd"}
        arg=''${arg# }
        case $cmd in
          SETPROMPT) prompt=''${arg%:}; echo OK ;;
          SETERROR) error=$arg; echo OK ;;
          GETPIN)
            if pin=$(menu -p "''${error:+$error, }''${prompt:-password}" < /dev/null); then
              # the protocol's escapes: % and line breaks
              pin=''${pin//%/%25}
              pin=''${pin//$'\r'/%0D}
              pin=''${pin//$'\n'/%0A}
              if [ -n "$pin" ]; then
                printf 'D %s\n' "$pin"
              fi
              echo OK
            else
              echo 'ERR 83886179 Operation cancelled'
            fi
            error= ;;
          BYE) echo OK; exit 0 ;;
          *) echo OK ;;
        esac
      done
    '';
  };

  passwords = pkgs.writeShellApplication {
    name = "passwords";
    runtimeInputs = with pkgs; [ coreutils gawk jq wmenu rbw wl-clipboard ];
    text = menu + ''
      # a message, on a line of its own so a long rbw error still fits
      say() { printf '%s\n' "$1" | menu -l 1 -p passwords > /dev/null || true; }

      # first run: the account goes into rbw's config, not into git
      if [ -z "$(rbw config show 2> /dev/null | jq -r '.email // empty')" ]; then
        url=$(menu -p 'bitwarden server (https://...)' < /dev/null) || exit 0
        email=$(menu -p 'bitwarden email' < /dev/null) || exit 0
        [ -n "$email" ] || exit 0
        if [ -n "$url" ]; then
          rbw config set base_url "$url"
        fi
        rbw config set email "$email"
      fi
      # set only when it differs: rbw config set also locks the vault. By name:
      # the agent finds it in PATH (home.packages), a store path would go stale
      if [ "$(rbw config show | jq -r .pinentry)" != pinentry-wmenu ]; then
        rbw config set pinentry pinentry-wmenu
      fi

      # logs in the first time (master password, then the emailed code)
      if ! rbw unlocked 2> /dev/null && ! err=$(rbw unlock 2>&1); then
        case $err in
          *'pinentry cancelled'*) ;;
          *) say "$(printf '%s\n' "$err" | tail -n 1)" ;;
        esac
        exit 0
      fi

      # logins: folder/name, then the username; the id stays out of sight
      entries=$(rbw list --fields id,type,folder,name,user | awk -F '\t' '
        $2 == "Login" {
          d = ($3 == "" ? "" : $3 "/") $4
          if ($5 != "") d = d "  " $5
          print $1 "\t" d
        }')
      choice=$(printf '%s\n' "$entries" | cut -f 2- | menu -p password) || exit 0
      id=$(printf '%s\n' "$entries" \
        | c=$choice awk -F '\t' '$2 == ENVIRON["c"] { print $1; exit }')
      [ -n "$id" ] || exit 0

      # what the entry has; no second menu when it's only a password
      fields=$(rbw get --raw "$id" | jq -r '.data
        | (if .password then "password" else empty end),
          (if .totp then "code" else empty end),
          (if .username then "username" else empty end)')
      case $fields in
        "") say 'nothing to copy in this entry'; exit 0 ;;
        *$'\n'*) field=$(printf '%s\n' "$fields" | menu -p "''${choice%%  *}") || exit 0 ;;
        *) field=$fields ;;
      esac
      case $field in
        password) secret=$(rbw get "$id") ;;
        code) secret=$(rbw code "$id") ;;
        username) secret=$(rbw get --field username "$id") ;;
        *) exit 0 ;;
      esac

      # onto the clipboard marked sensitive, which cliphist doesn't record; after
      # 45 seconds, back to the text that was there before (like pass -c), or
      # empty when there was none (an image isn't put back). Emptied with
      # zero-size data, not --clear: cliphist answers a clear by deleting its
      # newest entry, which here isn't the secret
      prev=$(wl-paste --no-newline --type text 2> /dev/null || true)
      printf '%s' "$secret" | wl-copy --sensitive
      (
        sleep 45
        [ "$(wl-paste --no-newline 2> /dev/null)" = "$secret" ] || exit 0
        if [ -n "$prev" ]; then
          printf '%s' "$prev" | wl-copy
        else
          wl-copy < /dev/null
        fi
      ) > /dev/null 2>&1 &
    '';
  };
in
{
  home.packages = [ passwords pinentry-wmenu pkgs.rbw ];
}
