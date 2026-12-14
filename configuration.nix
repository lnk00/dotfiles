{ lib, pkgs, ... }:

let
  # nixpkgs' AppImage sandbox lacks libgpg-error, so Qt's xcb plugin fails and Vial exits at launch
  vial = pkgs.vial.override {
    appimageTools = pkgs.appimageTools // {
      wrapType2 = args: pkgs.appimageTools.wrapType2 (args // { extraPkgs = p: [ p.libgpg-error ]; });
    };
  };
in
{
  imports = [
    ./hardware-configuration.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot/efi";

  # nouveau keeps the atomic KMS ioctl to itself unless told otherwise; the Wayland
  # compositor that ran on this GPU before (Jay) needed it
  boot.kernelParams = [ "nouveau.atomic=1" ];

  hardware.enableRedistributableFirmware = true;
  hardware.graphics.enable = true;

  networking.hostName = "nixos";
  networking.networkmanager.enable = true;

  services.tailscale = {
    enable = true;
    # UDP 41641, lets peers connect directly instead of via DERP relays
    openFirewall = true;
    # use the AWS/DO subnet routers; *.preview/staging.fullenrich.com
    # split DNS points at 10.10.x.x, unreachable without these routes
    extraSetFlags = [ "--accept-routes" ];
  };

  time.timeZone = "America/Montevideo";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";

  users.users.lnk0 = {
    isNormalUser = true;
    uid = 1000;
    extraGroups = [ "wheel" "networkmanager" "video" "audio" ];
    hashedPasswordFile = "/var/lib/secrets/lnk0.hash";
  };

  programs.dconf.enable = true;

  fonts.enableDefaultPackages = true;
  # JetBrains Mono is fontconfig's monospace: alacritty, wmenu and qutebrowser's own
  # bars all ask for "monospace" by default, so none of them needs a font setting.
  # sans-serif and serif stay DejaVu
  fonts.packages = [ pkgs.jetbrains-mono ];
  fonts.fontconfig.defaultFonts.monospace = [ "JetBrains Mono" ];

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    # exposes headset battery level over D-Bus (bluetoothctl info)
    settings.General.Experimental = true;
  };

  # 1. onboard MediaTek BT (0e8d:0616) keeps logging "ACL packet for unknown connection
  #    handle"; deauthorize it so the UGREEN dongle is the only controller
  # 2. the monitor hangs off the 4060 Ti (01:00.0), but the AMD iGPU (10:00.0) is the
  #    boot VGA device, which wlroots would render on. home/river.nix points
  #    WLR_DRM_DEVICES at the 4060 Ti; that variable is a colon-separated list, so the
  #    card gets a name without by-path's colons (drm_minor: the card, not its connectors)
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", ATTR{idProduct}=="0616", ATTR{authorized}="0"
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", ENV{DEVTYPE}=="drm_minor", KERNELS=="0000:01:00.0", SYMLINK+="dri/nvidia-card"
  '';

  # Screen sharing (Google Meet in qutebrowser): the page asks xdg-desktop-portal,
  # which hands it to xdg-desktop-portal-wlr (xdpw); river has the wlroots capture
  # protocols, for whole outputs and single windows. xdpw asks which one to share
  # with a menu on stdin; its built-in choice is already wmenu, run here with the
  # same github_light colours as Super+p (home/river.nix). The portals are systemd
  # user services that need a graphical session: river starts one (home/river.nix)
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

  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-tty;
  };

  # its udev rule hands the Keebart 3w6's hidraw nodes (serial vial:f64c2b3c) to the seat user
  services.udev.packages = [ vial ];

  # The desktop is river (Wayland) with rill as its window manager, started from tty1;
  # it and its programs are installed and configured in home/, one file a program.
  # These two packages change here: home-manager uses this pkgs (useGlobalPkgs)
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

      # warpd 1.3.5 (nixpkgs) dies at start on river: wlroots rejects its surface
      # teardown ("surface was destroyed before its role object") and it then spins
      # at 100% CPU. Upstream rewrote the Wayland code after 1.3.5 without tagging
      # a release; this is its last commit (warpd issue #252), same default keys.
      # Wayland only: its X backend no longer compiles (a struct typo GCC 14+
      # rejects), and warpd picks Wayland whenever WAYLAND_DISPLAY is set anyway
      warpd = (prev.warpd.override { withX = false; }).overrideAttrs {
        version = "1.3.5-unstable-2023-06-03";
        src = prev.fetchFromGitHub {
          owner = "rvaiya";
          repo = "warpd";
          rev = "01650eabf70846deed057a77ada3c0bbb6d97d6e";
          hash = "sha256-61+kJvOi4oog0+tGucc1rWemdx2vp15wlluJE+1PzTs=";
        };
      };
    })
  ];

  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "claude-code" ];
  environment.systemPackages = with pkgs; [
    git
    curl
    claude-code
    vial
  ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "hm-bak";
    users.lnk0 = import ./home;
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # configurationLimit only trims the boot menu; this is what frees the store
  nix.gc = {
    automatic = true;
    dates = [ "weekly" ];
    options = "--delete-older-than 14d";
  };
  nix.optimise = {
    automatic = true;
    dates = [ "weekly" ];
  };

  system.stateVersion = "26.05";
}
