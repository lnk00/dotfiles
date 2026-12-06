{ pkgs, ... }:

# Dictation under dwm. Super+R held to talk (voxtype reads it from the
# keyboard), Super+W hands-free (dwm runs `voxtype record toggle`), and the dwm
# bar shows "● rec" / "○ ..." (voxtype-bar, run by slstatus). The daemon starts
# with the session in ~/.xinitrc (home/xinit.nix) and ends with it.
let
  # the ONNX build: plain voxtype has Whisper only, and Whisper is too slow on
  # CPU while the 4060 Ti is on nouveau (no CUDA)
  voxtype = pkgs.voxtype-onnx;

  # voxtype's X11 typing drivers (dotool, ydotool) press keys of the keyboard
  # layout, so on this us layout é, à and ñ would be dropped. xdotool types any
  # character, but voxtype can't drive it, so it runs as voxtype's post-process
  # hook: it types the text where the focus is and hands it back unchanged for
  # voxtype's own output, a file (below). --clearmodifiers lifts a still-held
  # Super for the length of the typing, so the text can't fire dwm's keys
  voxtype-type = pkgs.writeShellApplication {
    name = "voxtype-type";
    runtimeInputs = [ pkgs.xdotool ];
    text = ''
      text=$(cat)
      if [ -n "$text" ]; then
        printf '%s' "$text" | xdotool type --clearmodifiers --file -
      fi
      printf '%s' "$text"
    '';
  };

  # slstatus prints "n/a" for a command with no output, hence the space
  voxtype-bar = pkgs.writeShellApplication {
    name = "voxtype-bar";
    text = ''
      f=''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/voxtype/state
      state=
      if [ -r "$f" ]; then
        state=$(< "$f")
      fi
      case $state in
        recording | streaming) echo '● rec  ' ;;
        transcribing) echo '○ ...  ' ;;
        *) echo ' ' ;;
      esac
    '';
  };
in
{
  home.packages = [ voxtype voxtype-bar ];

  # Parakeet v3 is multilingual (fr/es/en, detected per take) and transcribes
  # 11s of speech in ~0.4s on the 7600X. Its model lives outside the store,
  # fetched once with
  #   voxtype setup --download --model parakeet-tdt-0.6b-v3
  # It stays loaded (~2.6 GB) so a take never waits on a load. The daemon reads
  # this file only when it starts: log in again (or restart it) after a change
  xdg.configFile."voxtype/config.toml".text = ''
    engine = "parakeet"

    # Super+R, held to talk, read straight from the keyboards (the input
    # group, configuration.nix): dwm only sees key presses, and the take ends
    # on R's release whatever is still held. R goes by its kernel keycode
    # (letters have no name here), and the 3w6 sends its Super as RIGHTMETA
    [hotkey]
    enabled = true
    key = "EVTEST_19"
    modifiers = ["RIGHTMETA"]

    [audio]
    # ALSA's default is PipeWire, so this follows the default source in wpctl
    device = "default"
    sample_rate = 16000
    # room for a long hands-free take (Super+W)
    max_duration_secs = 300

    [parakeet]
    model = "parakeet-tdt-0.6b-v3"

    # the typing is voxtype-type's (above); voxtype itself only writes the
    # last take to a file in the session's runtime dir (lnk0 is uid 1000)
    [output]
    mode = "file"
    file_path = "/run/user/1000/voxtype/last-take.txt"
    file_mode = "overwrite"

    [output.post_process]
    command = "${voxtype-type}/bin/voxtype-type"
    # a five-minute take is a lot of text to type
    timeout_ms = 120000

    # no notification daemon here, and the bar shows the state
    [output.notification]
    on_transcription = false
    on_no_speech = false

    # the recording card is a Wayland one
    [osd]
    enabled = false
  '';
}
