{ config, pkgs, lib, inputs, ... }:

let
  cfg = config.modules.apps.antigravity;
  agy = inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system};
in {
  options.modules.apps.antigravity.enable =
    lib.mkEnableOption "Google Antigravity apps (orchestrator, ide, cli)" // {
      default = true;
    };

  config = lib.mkIf (cfg.enable && config.modules.apps.enable) {
    home-manager.users.${config.modules.user.name}.home.packages = [
      agy.google-antigravity
      agy.google-antigravity-ide
      agy.google-antigravity-cli
    ];
  };
}
