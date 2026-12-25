{ config, lib, ... }:

let
  cfg = config.modules.hardware.cloudflare-warp;
in {
  options.modules.hardware.cloudflare-warp.enable =
    lib.mkEnableOption "Cloudflare WARP (1.1.1.1) VPN daemon and CLI/GUI client" // {
      default = true;
    };

  config = lib.mkIf cfg.enable {
    # Installs cloudflare-warp (warp-svc, warp-cli, warp-taskbar), starts the
    # system daemon, and opens UDP 2408 in the firewall.
    services.cloudflare-warp.enable = true;

    # Strict rp_filter drops return packets on fwmark/tunnel-routed VPNs like
    # WARP when the default route moves to the CloudflareWARP interface.
    networking.firewall.checkReversePath = "loose";
  };
}
