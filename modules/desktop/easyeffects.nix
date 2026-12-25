{ config, pkgs, lib, ... }:

let
  cfg = config.modules.desktop.easyeffects;
in {
  options.modules.desktop.easyeffects = {
    enable = lib.mkEnableOption "EasyEffects audio effects for PipeWire" // {
      default = true;
    };

    excludedOutputDevices = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = lib.optional (config.modules.hardware.audio.speakerNode != null) config.modules.hardware.audio.speakerNode;
      description = "Output devices that bypass automatic EasyEffects processing.";
    };
  };

  config = lib.mkIf (cfg.enable && config.modules.hardware.audio.enable) {
    home-manager.users.${config.modules.user.name} = { config, ... }: let
      settingsFile = "${config.xdg.configHome}/easyeffects/db/easyeffectsrc";
      configureOutputs = pkgs.writeShellScript "easyeffects-output-routing" ''
        set -eu
        ${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg (builtins.dirOf settingsFile)}
        ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 \
          --file ${lib.escapeShellArg settingsFile} \
          --group EffectsPipelines --key outputSinkBlocklist \
          ${lib.escapeShellArg (lib.concatStringsSep "," cfg.excludedOutputDevices)}
      '';
    in {
      # Keep presets writable in the GUI. Only enforce output routing before
      # startup: the built-in speakers crackled through the output pipeline,
      # even with its filter bypassed, while direct playback was clean.
      services.easyeffects.enable = true;
      systemd.user.services.easyeffects.Service.ExecStartPre = [ "${configureOutputs}" ];
    };
  };
}
