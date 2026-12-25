# Explicit imports: helper derivations belong in pkgs/, not in this list.
{ ... }:
{
  imports = [
    ./apps/antigravity.nix
    ./apps/default.nix
    ./apps/minecraft.nix
    ./apps/steam.nix
    ./desktop/easyeffects.nix
    ./desktop/gnome-keyring.nix
    ./desktop/graceful-shutdown.nix
    ./desktop/kitty.nix
    ./desktop/niri.nix
    ./desktop/sddm.nix
    ./desktop/session-tools.nix
    ./desktop/theme-gtk.nix
    ./desktop/thunar.nix
    ./development/cuda.nix
    ./development/docker.nix
    ./development/languages.nix
    ./development/samba.nix
    ./hardware/audio.nix
    ./hardware/avahi.nix
    ./hardware/battery-notify.nix
    ./hardware/battery.nix
    ./hardware/boot.nix
    ./hardware/cloudflare-warp.nix
    ./hardware/legion-rgb.nix
    ./hardware/nvidia.nix
    ./hardware/quadcast-rgb.nix
    ./hardware/virtual-camera.nix
    ./hardware/wireguard.nix
    ./nix-settings.nix
    ./secrets.nix
    ./shell/zsh.nix
    ./user.nix
  ];
}
