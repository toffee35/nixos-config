{ config, lib, ... }:

let
  cfg = config.modules.hardware.avahi;
in {
  options.modules.hardware.avahi = {
    enable = lib.mkEnableOption "mDNS publishing (<hostname>.local) on physical LAN interfaces" // {
      default = true;
    };

    allowInterfaces = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Physical interfaces Avahi is allowed to advertise on (empty leaves Avahi's default).";
    };
  };

  config = lib.mkIf cfg.enable {
    services.avahi = {
      enable = true;
      settings = {
        publish = {
          disable-publishing = false;
          publish-addresses = true;
          publish-workstation = true;
        };
        # Restrict to physical NICs when configured so docker0 / veth addresses
        # are not advertised off-host.
        server = lib.optionalAttrs (cfg.allowInterfaces != [ ]) {
          allow-interfaces = cfg.allowInterfaces;
        };
      };
      # Resolve other .local names from this machine too (nsswitch integration).
      nssmdns4 = true;
      openFirewall = true; # UDP 5353
    };
  };
}
