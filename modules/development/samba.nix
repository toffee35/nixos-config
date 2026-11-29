{ config, lib, ... }:

let
  cfg = config.modules.development.samba;
  user = config.modules.user.name;
  userHome = config.users.users.${user}.home;
  wgAddr = config.modules.hardware.wireguard.address;
in {
  options.modules.development.samba.enable =
    lib.mkEnableOption "sharing the user's home directory over SMB through WireGuard" // {
      default = true;
    };

  config = lib.mkIf cfg.enable {
    assertions = [
      { assertion = config.modules.development.docker.enable; message = "Samba requires modules.development.docker.enable."; }
      { assertion = config.modules.hardware.wireguard.enable; message = "Samba binds to WireGuard; enable it or disable Samba."; }
    ];
    virtualisation.oci-containers.containers.samba = {
      image = "ghcr.io/servercontainers/samba@sha256:57859789bd3425e6e929269fa13b16251cc8b8f939e4362ed7100aaf41a17122";

      # Bound to the WireGuard address only — same reasoning as the other
      # containers in ./docker.nix: Docker's published ports bypass the NixOS
      # firewall, so the bind address is the actual restriction. Port 445 must
      # never face the raw LAN, let alone a cafe network.
      ports = [ "${wgAddr}:445:445" ];

      volumes = [ "${userHome}:/shares/home" ];

      environment = {
        TZ = config.time.timeZone;

        # Map the SMB account onto the real user so files keep their ownership
        # instead of landing as root.
        "UID_${user}" = "1000";
        "GID_${user}" = "100";

        # The share itself. `valid users` keeps it off guest access.
        "SAMBA_VOLUME_CONFIG_home" = ''
          [home]
          path = /shares/home
          valid users = ${user}
          guest ok = no
          read only = no
          browseable = yes
        '';

        # No NetBIOS/WSD discovery: the tunnel has exactly one client, which
        # connects by address. Broadcast discovery would do nothing over wg0.
        WSDD2_DISABLE = "1";
        AVAHI_DISABLE = "1";
      };

      # ACCOUNT_<user>=<password> lives here rather than in `environment`,
      # because everything in this file is committed to a public repo. Create
      # it the same way as the WireGuard key and the portainer password:
      #   sudo install -d -m 700 /etc/samba
      #   printf 'ACCOUNT_n=1111\n' | sudo tee /etc/samba/container-env > /dev/null
      #   sudo chmod 600 /etc/samba/container-env
      environmentFiles = [ config.modules.secrets.paths.samba ];
    };

    # Binds to the wg0 address, so the tunnel has to exist first — same
    # dependency the other containers carry.
    systemd.services."docker-samba" = {
      after = [ "wireguard-wg0.service" ];
      requires = [ "wireguard-wg0.service" ];
    };
  };
}
