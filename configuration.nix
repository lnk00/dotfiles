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
  # seconds the boot menu shows (stock: 5)
  boot.loader.timeout = 1;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot/efi";

  # nouveau keeps the atomic KMS ioctl to itself unless told otherwise; niri (as
  # Jay before it) drives the monitor with atomic modesetting when it can
  boot.kernelParams = [ "nouveau.atomic=1" ];

  hardware.enableRedistributableFirmware = true;

  networking.hostName = "nixos";
  networking.networkmanager.enable = true;

  services.tailscale = {
    enable = true;
    # UDP 41641, lets peers connect directly instead of via DERP relays
    openFirewall = true;
    # use the AWS/DO subnet routers; *.preview/staging.fullenrich.com
    # split DNS points at 10.10.x.x, unreachable without these routes
    # --operator lets lnk0 run tailscale without sudo
    extraSetFlags = [ "--accept-routes" "--operator=lnk0" ];
  };

  # compressed swap in RAM: there is no swap partition
  zramSwap.enable = true;

  # no /share/doc (130 MB); man pages stay
  documentation.doc.enable = false;

  time.timeZone = "America/Montevideo";

  users.users.lnk0 = {
    isNormalUser = true;
    uid = 1000;
    extraGroups = [ "wheel" "networkmanager" "video" "audio" ];
    hashedPasswordFile = "/var/lib/secrets/lnk0.hash";
  };

  # JetBrains Mono is fontconfig's monospace: foot and wmenu both ask for
  # "monospace" by default, so neither needs a font setting.
  # sans-serif and serif stay DejaVu
  fonts.packages = [ pkgs.jetbrains-mono ];
  fonts.fontconfig.defaultFonts.monospace = [ "JetBrains Mono" ];

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  # no text-to-speech: NixOS turns it on with any desktop, 730 MB, most of it voices
  services.speechd.enable = false;

  hardware.bluetooth = {
    enable = true;
    # exposes headset battery level over D-Bus (bluetoothctl info)
    settings.General.Experimental = true;
  };

  # onboard MediaTek BT (0e8d:0616) keeps logging "ACL packet for unknown connection
  # handle"; deauthorize it so the UGREEN dongle is the only controller
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", ATTR{idProduct}=="0616", ATTR{authorized}="0"
  '';

  # The desktop is niri (Wayland), started from tty1 (home/niri.nix); its config
  # and the programs it runs are in home/, one file a program. The module brings
  # niri's systemd units and its portals: screen sharing (Google Meet in
  # Ardia) goes through xdg-desktop-portal-gnome, which asks what to share
  # (a screen or a window) in its own dialog. The file chooser is GTK's own
  # (stock: Nautilus's, a whole GNOME file manager for one dialog)
  programs.niri = {
    enable = true;
    useNautilus = false;
  };

  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-tty;
  };

  # a loader at /lib64/ld-linux-x86-64.so.2 for prebuilt Linux binaries: Tern
  # (home/tern.nix) downloads omp, ovnfs and ABKit into ~/.local/share/tern and
  # keeps them updated itself (palette: Install omp / ovnfs / ABKit). omp and
  # ABKit need glibc and libstdc++ only, both in nix-ld's default libraries;
  # ovnfs is static
  programs.nix-ld.enable = true;

  # its udev rule hands the Keebart 3w6's hidraw nodes (serial vial:f64c2b3c) to the seat user
  services.udev.packages = [ vial ];

  # warpd and niri changes here: home-manager uses this pkgs (useGlobalPkgs)
  nixpkgs.overlays = [
    (final: prev: {
      # warpd draws its own cursor (the orange dot) but can't hide the real one on
      # Wayland (only the client under the pointer may). This patch: niri doesn't
      # draw the cursor while the last pointer event came from a virtual pointer
      # (warpd's moves, clicks, scrolls); moving the real mouse shows it again.
      # Built from source, no cache hit; delete these lines to go back to stock.
      # Second patch: upstream fix (niri PR #4918, after v26.04) for Ardia's page
      # freezing until refocus after a popup closes; drop it once niri > 26.04
      niri = prev.niri.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          ./niri-hide-virtual-pointer.patch
          ./niri-clear-unmap-snapshot.patch
        ];
      });
    })
    (final: prev: {
      # warpd 1.3.5 (nixpkgs) died at start on river: wlroots rejects its surface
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
