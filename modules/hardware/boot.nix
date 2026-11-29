{ config, lib, ... }:

let
  cfg = config.modules.hardware.boot;
in {
  options.modules.hardware.boot.enable =
    lib.mkEnableOption "standard GRUB EFI bootloader configuration" // {
      default = true;
    };

  config = lib.mkIf cfg.enable {
    # Bootloader (Using GRUB as requested)
    boot.loader.grub = {
      enable = true;
      device = "nodev";
      efiSupport = true;
      configurationLimit = 5;
      splashImage = null;
    };
    boot.loader.timeout = 1;
    boot.loader.efi.canTouchEfiVariables = true;
  };
}
