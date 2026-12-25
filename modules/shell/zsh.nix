{ config, pkgs, lib, ... }:

let
  cfg = config.modules.shell.zsh;
  user = config.modules.user.name;
  flakeDir = "${config.users.users.${user}.home}/nixos-config";
in {
  options.modules.shell.zsh.enable =
    lib.mkEnableOption "Zsh shell with plugins and completions" // {
      default = true;
    };

  config = lib.mkIf cfg.enable {
    # Set default shell for user
    users.users.${user}.shell = pkgs.zsh;
    programs.zsh.enable = true; # Needed for system shell capabilities

    home-manager.users.${user} = {
      programs.zsh = {
        enable = true;
        enableCompletion = true;
        autosuggestion.enable = true;
        syntaxHighlighting.enable = true;

        oh-my-zsh = {
          enable = true;
          theme = "robbyrussell";
          plugins = [ "git" "sudo" "docker" ];
        };

        shellAliases = {
          ll = "ls -la";
          rbld = "sudo nixos-rebuild switch --flake ${flakeDir}#laptop";
          rbld-boot = "sudo nixos-rebuild boot --flake ${flakeDir}#laptop";
          updt = "nix flake update --flake ${flakeDir}";
          pwr  = "systemctl poweroff";
          rbt  = "systemctl reboot";
        };
      };
    };
  };
}
