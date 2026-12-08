{ pkgs, ... }:

# The desktop: river (Wayland) with rill as its window manager, started from tty1
# (home/river.nix), plus alacritty, vis, nnn, gitu, qutebrowser and wmenu. All stock,
# with one config file: rill's defaults bind no key that starts a program, so
# home/river.nix adds Super+Return (alacritty) and Super+p (wmenu-run) to rill's own
# default config
{
  nixpkgs.overlays = [
    (final: prev: {
      # rill isn't in nixpkgs
      rill = final.callPackage ./pkgs/rill.nix { };

      # key repeat after 200 ms, 75 a second, as on the other setups (river's
      # default: 400 ms, 40 a second). river takes it only from a client through
      # river-input-management-v1, which rill doesn't use, so its built-in default
      # changes instead
      river = prev.river.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace river/Keyboard.zig \
            --replace-fail 'repeat_rate: u31 = 40,' 'repeat_rate: u31 = 75,' \
            --replace-fail 'repeat_delay: u31 = 400,' 'repeat_delay: u31 = 200,'
        '';
      });
    })
  ];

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

  # Screen sharing (Google Meet in qutebrowser): the page asks xdg-desktop-portal,
  # which hands it to xdg-desktop-portal-wlr (xdpw); river has the wlroots capture
  # protocols, for whole outputs and single windows. xdpw asks which one to share
  # with a menu on stdin; its built-in choice is already wmenu, run here with the
  # same github_light colours as Super+p (home/river.nix). xdpw needs WAYLAND_DISPLAY
  # in the systemd user environment: rill puts it there at startup (home/river.nix)
  xdg.portal = {
    wlr.enable = true;
    # river has no portals.conf of its own: wlr for every interface it implements
    # (ScreenCast, Screenshot)
    config.common.default = "wlr";
    wlr.settings.screencast = {
      chooser_type = "dmenu";
      # the wmenu command built into xdpw, plus the colours
      chooser_cmd = "${pkgs.wmenu}/bin/wmenu -p 'Select a source to share:' -l 10 -N ffffff -n 24292f -M 0366d6 -m ffffff -S 0366d6 -s ffffff";
    };
  };
}
