{ pkgs, ... }:

# The suckless desktop: dwm, st, dmenu, slstatus, slock, tabbed and surf on X11,
# started with startx from tty1 (home/xinit.nix). Every tool builds from its stock
# config.def.h unless a config.h sits next to this file; each config.h lists its
# deltas at the top. Everything is black on white; slstatus is fully stock
{
  nixpkgs.overlays = [
    (final: prev: {
      dwm = prev.dwm.override {
        conf = ./dwm/config.h;
        # in this order: barborder was made on top of the other two
        patches = [
          ./dwm/dwm-colorbar-rebased.diff
          ./dwm/dwm-fullgaps-6.4.diff
          ./dwm/dwm-barborder.diff
        ];
      };
      dmenu = prev.dmenu.override { conf = ./dmenu/config.h; };
      tabbed = prev.tabbed.override { customConfig = builtins.readFile ./tabbed/config.h; };
      slock = prev.slock.override { conf = builtins.readFile ./slock/config.h; };

      # scrollback binds Shift+PageUp/PageDown and Shift+wheel; monochrome (ours)
      # draws every colour as black or white, so programs' own colours can't
      # break the black on white
      st = prev.st.override {
        conf = builtins.readFile ./st/config.h;
        patches = [
          ./st/st-scrollback-0.9.2.diff
          ./st/st-scrollback-mouse-0.9.2.diff
          ./st/st-monochrome.diff
        ];
      };

      # nixpkgs' surf takes patches but no config, so config.h is copied in after
      # them; the Makefile only makes config.h when it's missing
      surf = (prev.surf.override {
        patches = [
          ./surf/surf-searchengines-rebased.diff
          ./surf/surf-clipboard-20200112-a6a8878.diff
        ];
      }).overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          cp ${./surf/config.h} config.h
        '';
      });
    })
  ];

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

  # setuid wrapper; run slock from dmenu
  programs.slock.enable = true;

  environment.systemPackages = with pkgs; [
    dwm
    st
    dmenu
    slstatus
    tabbed
    surf
    vis
    xclip
  ];
  environment.variables.EDITOR = "vis";
}
