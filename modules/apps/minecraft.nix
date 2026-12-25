{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.modules.apps.minecraft;
  bedrockRaw = inputs.bedrock-on-linux.packages.${pkgs.stdenv.hostPlatform.system}.default;
  bedrockWrapped =
    if config.modules.hardware.nvidia.enable then
      pkgs.symlinkJoin {
        name = "${bedrockRaw.name}-nvidia";
        paths = [ bedrockRaw ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          rm -f $out/bin/bedrock-on-linux
          makeWrapper ${bedrockRaw}/bin/bedrock-on-linux $out/bin/bedrock-on-linux \
            --set __NV_PRIME_RENDER_OFFLOAD 1 \
            --set __NV_PRIME_RENDER_OFFLOAD_PROVIDER NVIDIA-G0 \
            --set __GLX_VENDOR_LIBRARY_NAME nvidia \
            --set __VK_LAYER_NV_optimus NVIDIA_only
        '';
      }
    else
      bedrockRaw;
in
{
  options.modules.apps.minecraft = {
    enable = lib.mkEnableOption "PollyMC Continued Minecraft launcher" // {
      default = true;
    };
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../../pkgs/pollymc-continued.nix {
        withNvidiaOffload = config.modules.hardware.nvidia.enable;
      };
      description = "Minecraft launcher package.";
    };
    bedrock = {
      enable = lib.mkEnableOption "BedrockOnLinux (Minecraft Bedrock GDK launcher)" // {
        default = true;
      };
      package = lib.mkOption {
        type = lib.types.package;
        default = bedrockWrapped;
        description = "Minecraft Bedrock launcher package.";
      };
    };
  };
  config = lib.mkIf (cfg.enable && config.modules.apps.enable) {
    home-manager.users.${config.modules.user.name} = {
      home.packages = [ cfg.package ] ++ lib.optional cfg.bedrock.enable cfg.bedrock.package;
    };
  };
}
