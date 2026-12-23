{ pkgs, ... }:

let
  pearl = import ./pearl.nix;

  # records the screen to a dated mp4 in ~/Videos/Recordings, no sound;
  # niri runs it on Super+Ctrl+s (full screen) and Super+Ctrl+Shift+s (region)
  # (home/niri.nix). Either key pressed during a recording stops it.
  # wf-recorder rounds an odd region size down to even by itself (libx264 needs it)
  #
  # While it records, a red "● REC m:ss" notification (home/mako.nix) counts the
  # time. It is tied to the recording: clicking it stops the recording, and the
  # recording stopping closes it. No indicator means no recording
  record = pkgs.writeShellApplication {
    name = "record";
    runtimeInputs = with pkgs; [ wf-recorder slurp coreutils libnotify mako ];
    text = ''
      pidfile="''${XDG_RUNTIME_DIR:-/tmp}/record.pid"

      # a recording is running: SIGINT makes wf-recorder finish the file, and the
      # instance that started it closes the indicator. The comm check keeps a stale
      # pidfile from hitting another process with the same pid
      if [ -f "$pidfile" ]; then
        pid=$(cat "$pidfile")
        rm -f "$pidfile"
        if [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = wf-recorder ]; then
          kill -INT "$pid"
          exit 0
        fi
      fi

      dir="$HOME/Videos/Recordings"
      mkdir -p "$dir"
      file="$dir/$(date +%Y-%m-%d_%H-%M-%S).mp4"

      case "''${1:-full}" in
        full) args=() ;;
        region)
          # selection border in the blue of pearl (Tern's theme); slurp exits
          # non-zero on Esc
          geom=$(slurp -c '#${pearl.blue}ff') || exit 0
          args=(-g "$geom")
          ;;
        *)
          echo "usage: record [full|region]" >&2
          exit 1
          ;;
      esac

      wf-recorder "''${args[@]}" -f "$file" &
      rec=$!
      echo "$rec" > "$pidfile"
      SECONDS=0

      hint="click or Super+Ctrl+s to stop"
      # --wait keeps notify-send running until the notification closes (a click
      # closes it); --print-id writes the id at once, before waiting
      idfile=$(mktemp)
      notify-send -a record -u critical -t 0 -p -w "● REC 0:00" "$hint" > "$idfile" &
      note=$!
      id=
      for _ in $(seq 50); do
        id=$(head -n 1 "$idfile")
        [ -n "$id" ] && break
        kill -0 "$note" 2>/dev/null || break
        sleep 0.1
      done
      # no indicator (no notification daemon): never record without it
      if [ -z "$id" ]; then
        kill -INT "$rec" 2>/dev/null || true
        wait "$rec" || true
        rm -f "$file" "$idfile" "$pidfile"
        echo "record: the REC notification did not show, not recording" >&2
        exit 1
      fi

      # once a second, while both run: update the time in place (same id). An id
      # that was just clicked away gets a new notification with a new id instead:
      # close that one and stop
      while kill -0 "$rec" 2>/dev/null && kill -0 "$note" 2>/dev/null; do
        sleep 1
        kill -0 "$rec" 2>/dev/null || break
        t=$(printf '%d:%02d' $((SECONDS / 60)) $((SECONDS % 60)))
        new=$(notify-send -a record -u critical -t 0 -p -r "$id" "● REC $t" "$hint") || break
        if [ "$new" != "$id" ]; then
          makoctl dismiss -n "$new" || true
          break
        fi
      done
      t=$(printf '%d:%02d' $((SECONDS / 60)) $((SECONDS % 60)))

      # stop whichever side is still running: the recording (the indicator was
      # clicked) or the indicator (the key stopped the recording)
      kill -INT "$rec" 2>/dev/null || true
      wait "$rec" || true
      makoctl dismiss -n "$id" 2>/dev/null || true
      kill "$note" 2>/dev/null || true
      wait "$note" || true
      rm -f "$idfile"
      # the stop key removed the pidfile; remove it here if it is still this one
      if [ "$(cat "$pidfile" 2>/dev/null)" = "$rec" ]; then rm -f "$pidfile"; fi

      if [ -s "$file" ]; then
        notify-send -a record "Recording saved" "$(basename "$file") · $t"
      else
        rm -f "$file"
        notify-send -a record -u critical -t 5000 "Recording failed" "no file written"
      fi
    '';
  };
in
{
  home.packages = [ record ];
}
