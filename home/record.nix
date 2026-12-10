{ pkgs, ... }:

let
  # records the screen to a dated mp4 in ~/Videos/Recordings, no sound;
  # rill runs it on Super+Ctrl+s (full screen) and Super+Ctrl+Shift+s (region)
  # (home/river.nix). Either key pressed during a recording stops it.
  # wf-recorder rounds an odd region size down to even by itself (libx264 needs it)
  record = pkgs.writeShellApplication {
    name = "record";
    runtimeInputs = with pkgs; [ wf-recorder slurp coreutils ];
    text = ''
      pidfile="''${XDG_RUNTIME_DIR:-/tmp}/record.pid"

      # a recording is running: SIGINT makes wf-recorder finish the file. The comm
      # check keeps a stale pidfile from hitting another process with the same pid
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
          # selection border in the blue of rill's focused border; slurp exits
          # non-zero on Esc
          geom=$(slurp -c '#0366d6ff') || exit 0
          args=(-g "$geom")
          ;;
        *)
          echo "usage: record [full|region]" >&2
          exit 1
          ;;
      esac

      # exec keeps this pid, so the pidfile names wf-recorder itself
      echo $$ > "$pidfile"
      exec wf-recorder "''${args[@]}" -f "$file"
    '';
  };
in
{
  home.packages = [ record ];
}
