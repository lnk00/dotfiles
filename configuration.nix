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
    ./desktop.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot/efi";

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

  # onboard MediaTek BT (0e8d:0616) keeps logging "ACL packet for unknown connection handle";
  # deauthorize it so the UGREEN dongle is the only controller
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", ATTR{idProduct}=="0616", ATTR{authorized}="0"
  '';

  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-tty;
  };

  # its udev rule hands the Keebart 3w6's hidraw nodes (serial vial:f64c2b3c) to the seat user
  services.udev.packages = [ vial ];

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
