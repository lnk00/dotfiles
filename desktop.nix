{ pkgs, nwm, ... }:

# The desktop: nwm on X11, started with startx from tty1 (home/xinit.nix), with
# dmenu, vis, qutebrowser, alacritty and yazi. All stock, no patches, no config files,
# with two changes to nwm's default config.hpp: Super+Return opens alacritty, not
# kitty, and windows have 12px gaps (stock 0, which leaves Super+a, toggle_gap,
# with nothing to toggle)
let
  nwm' = nwm.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace src/default-config.hpp \
        --replace-fail '"kitty"' '"alacritty"' \
        --replace-fail 'GAP_SIZE            0' 'GAP_SIZE            12'
    '';
  });
in
{
  services.xserver = {
    enable = true;
    videoDrivers = [ "modesetting" ];
    # card1, the AMD iGPU (10:00.0), is the boot VGA device, but the monitor hangs
    # off the 4060 Ti (01:00.0)
    deviceSection = ''
      BusID "PCI:1:0:0"
    '';
    # no display manager: getty, then startx (home/xinit.nix)
    displayManager.startx.enable = true;
  };

  # the Magic Trackpad scrolls half as fast as libinput's default (15); tapping is
  # already off by default
  services.libinput.touchpad.additionalOptions = ''
    Option "ScrollPixelDistance" "30"
  '';

  environment.systemPackages = with pkgs; [
    nwm'
    dmenu
    vis
    qutebrowser
    alacritty
    # nixpkgs' yazi carries its preview and search helpers (ffmpeg, poppler, fd,
    # ripgrep, fzf, zoxide, chafa...) on its own PATH
    yazi
    # vis's filetype plugin runs `file --mime-type` on files it can't place by name;
    # without it the shell's error lands on top of vis's screen
    file
    # vis's + and * registers (the X clipboard and selection) go through it
    xclip
  ];
  environment.variables.EDITOR = "vis";
}
