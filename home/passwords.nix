{ pkgs, ... }:

# Bitwarden from dmenu: Super+Shift+p (suckless/dwm/config.h), or `passwords`
# from Super+p. Pick an entry, then password, code (TOTP) or username: it goes
# on the clipboard for 45 seconds, and never into clipmenu's history.
#
# rbw is the Bitwarden client: its agent keeps the vault unlocked for an hour
# (lock_timeout) and syncs it hourly (sync_interval, or `rbw sync`). It asks
# for the master password, and the emailed login code, with pinentry-dmenu.
# The server and the email live in rbw's own config (~/.config/rbw), asked on
# the first run, so they stay out of git
let
  # Ctrl+r in the prompt shows the typed master password, and hides it again
  # (hidden at first: it could pop up while sharing the screen)
  pinentry-dmenu = pkgs.pinentry-dmenu.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./pinentry-dmenu-showpin.diff ];
  });

  passwords = pkgs.writeShellApplication {
    name = "passwords";
    runtimeInputs = with pkgs; [
      coreutils gawk jq dmenu rbw xsel clipmenu pinentry-dmenu
    ];
    text = ''
      # a message, on a line of its own so a long rbw error still fits
      say() { printf '%s\n' "$1" | dmenu -l 1 -p passwords > /dev/null || true; }

      # first run: the account goes into rbw's config, not into git
      if [ -z "$(rbw config show 2> /dev/null | jq -r '.email // empty')" ]; then
        url=$(dmenu -p 'bitwarden server (https://...)' < /dev/null) || exit 0
        email=$(dmenu -p 'bitwarden email' < /dev/null) || exit 0
        [ -n "$email" ] || exit 0
        if [ -n "$url" ]; then
          rbw config set base_url "$url"
        fi
        rbw config set email "$email"
      fi
      # set only when it differs: rbw config set also locks the vault
      if [ "$(rbw config show | jq -r .pinentry)" != pinentry-dmenu ]; then
        rbw config set pinentry pinentry-dmenu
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
      choice=$(printf '%s\n' "$entries" | cut -f 2- | dmenu -i -l 15 -p password) || exit 0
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
        *$'\n'*) field=$(printf '%s\n' "$fields" | dmenu -i -p "''${choice%%  *}") || exit 0 ;;
        *) field=$fields ;;
      esac
      case $field in
        password) secret=$(rbw get "$id") ;;
        code) secret=$(rbw code "$id") ;;
        username) secret=$(rbw get --field username "$id") ;;
        *) exit 0 ;;
      esac

      # onto the clipboard with clipmenu paused, so it stays out of the
      # history; after 45 seconds, back to what was there before (like pass -c)
      prev=$(xsel -b -o 2> /dev/null || true)
      clipctl disable > /dev/null 2>&1 || true
      printf '%s' "$secret" | xsel -b -i
      sleep 0.2
      clipctl enable > /dev/null 2>&1 || true
      (
        sleep 45
        [ "$(xsel -b -o 2> /dev/null)" = "$secret" ] || exit 0
        if [ -n "$prev" ]; then
          printf '%s' "$prev" | xsel -b -i
        else
          xsel -b -c
        fi
      ) > /dev/null 2>&1 &
    '';
  };
in
{
  home.packages = [ passwords pkgs.rbw pinentry-dmenu ];

  # the master password prompt, black on white and at the bottom like dmenu (rbw runs it; gpg
  # keeps pinentry-tty)
  home.file.".gnupg/pinentry-dmenu.conf".text = ''
    asterisk = "*";
    bottom = true;
    font = "monospace:size=10";
    prompt_bg = "#000000";
    prompt_fg = "#ffffff";
    normal_bg = "#ffffff";
    normal_fg = "#000000";
    select_bg = "#000000";
    select_fg = "#ffffff";
    desc_bg = "#ffffff";
    desc_fg = "#000000";
  '';
}
