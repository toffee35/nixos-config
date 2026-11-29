{ config, pkgs, lib, ... }:

let
  cfg = config.modules.desktop.sddm;

  # Show the actual login name (e.g. "n") instead of the account's GECOS
  # description ("NixOS User"), which is what UseRealName displays by default.
  sddmTheme = pkgs.sddm-astronaut.override {
    themeConfig = {
      UseRealName = "false";
    };
  };
in {
  options.modules.desktop.sddm.enable =
    lib.mkEnableOption "SDDM display manager with astronaut theme" // {
      default = true;
    };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ sddmTheme ];

    services.xserver.enable = true;

    # The default session (niri) is set by ./niri.nix (via programs.niri).

    services.displayManager.sddm = {
      enable = true;
      wayland.enable = true;
      theme = "sddm-astronaut-theme";
      extraPackages = [ sddmTheme ];
      settings = {
        Users = {
          RememberLastUser = true;
          RememberLastSession = true;
        };
        Theme = {
          Current = "sddm-astronaut-theme";
        };
      };
    };
  };
}
