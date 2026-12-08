{ pkgs, ... }:

# The desktop: river (Wayland) with rill as its window manager, started from tty1
# (home/river.nix), plus alacritty, vis, nnn, gitu, qutebrowser and wmenu. All stock,
# with one config file: rill's defaults bind no key that starts a program, so
# home/river.nix adds Super+Return (alacritty) and Super+p (wmenu-run) to rill's own
# default config
{
  # rill isn't in nixpkgs
  nixpkgs.overlays = [ (final: prev: { rill = final.callPackage ./pkgs/rill.nix { }; }) ];

  # nouveau keeps the atomic KMS ioctl to itself unless told otherwise; the Wayland
  # compositor that ran on this GPU before (Jay, on main) needed it
  boot.kernelParams = [ "nouveau.atomic=1" ];

  # The monitor hangs off the 4060 Ti (01:00.0), but the AMD iGPU (10:00.0) is the
  # boot VGA device, which wlroots would render on. home/river.nix points
  # WLR_DRM_DEVICES at the 4060 Ti; that variable is a colon-separated list, so the
  # card gets a name without by-path's colons (drm_minor: the card, not its connectors)
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", ENV{DEVTYPE}=="drm_minor", KERNELS=="0000:01:00.0", SYMLINK+="dri/nvidia-card"
  '';

  environment.systemPackages = with pkgs; [
    river
    rill
    alacritty
    vis
    nnn
    gitu
    qutebrowser
    wmenu
    # vis's filetype plugin runs `file --mime-type` on files it can't place by name;
    # without it the shell's error lands on top of vis's screen
    file
    # vis's + and * registers (the Wayland clipboard and selection) go through it
    wl-clipboard
  ];
  environment.variables.EDITOR = "vis";
}
