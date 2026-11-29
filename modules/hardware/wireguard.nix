{ config, lib, ... }:

let
  cfg = config.modules.hardware.wireguard;
in {
  options.modules.hardware.wireguard = {
    enable = lib.mkEnableOption "a local WireGuard VPN server for LAN-only access" // {
      default = true;
    };

    address = lib.mkOption {
      type = lib.types.str;
      default = "10.100.0.1";
      description = "Server IPv4 address on the wg0 interface";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 51820;
      description = "UDP port WireGuard listens on";
    };
  };

  config = lib.mkIf cfg.enable {
    networking.firewall.allowedUDPPorts = [ cfg.port ];

    # Peers connected over wg0 get full access to whatever's listening on the
    # host (SSH, Docker admin UIs, etc.) — not a per-port allowlist.
    # Doesn't affect Docker's own published ports (those bypass this firewall
    # entirely; they're restricted by which IP they're bound to instead, see
    # modules/development/docker.nix).
    networking.firewall.trustedInterfaces = [ "wg0" ];

    # The private key is generated on-machine and kept outside the (public)
    # git repo — see modules/hardware/wireguard.nix's neighboring README note.
    # Generate it with:
    #   sudo install -d -m 700 /etc/wireguard
    #   wg genkey | sudo tee /etc/wireguard/private.key > /dev/null
    #   sudo chmod 600 /etc/wireguard/private.key
    networking.wireguard.interfaces.wg0 = {
      ips = [ "${cfg.address}/24" ];
      listenPort = cfg.port;
      privateKeyFile = config.modules.secrets.paths.wireguard;

      # Add one entry per client device.
      peers = [
        {
          # phone
          publicKey = "ednHQ85SH5bUQbypz9FHErlEioGLMzVXjoYF8rRzyh8=";
          allowedIPs = [ "10.100.0.2/32" ];
        }
      ];
    };
  };
}
