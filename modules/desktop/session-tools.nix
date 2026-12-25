{ config, pkgs, lib, ... }:

# Desktop helpers that do not depend on the compositor: audio keys, the
# WirePlumber restart, and the everyday Wayland utilities.
let
  cfg = config.modules.desktop.session-tools;

  # Every capture node, not just the default one. The default source is
  # EasyEffects' virtual easyeffects_source, which Discord records from, while
  # EasyEffects itself reads the QuadCast directly — so muting only the
  # default left the physical mic live and its level meter moving, and read as
  # "the mic ignores the key". It also let the two drift apart: the QuadCast
  # was found sitting muted on its own. Driving them all to one state fixes
  # both.
  set-all-sources = pkgs.writeShellScript "set-all-sources" ''
    state="$1"
    ${pkgs.pipewire}/bin/pw-dump \
      | ${pkgs.jq}/bin/jq -r '.[]
          | select(.type == "PipeWire:Interface:Node")
          | select((.info.props["media.class"] // "") | startswith("Audio/Source"))
          | .id' \
      | while read -r id; do
          ${pkgs.wireplumber}/bin/wpctl set-mute "$id" "$state"
        done
  '';

  # Fn+F4. The key and the binding were fine all along; see set-all-sources
  # for why it looked broken. Also notifies, since neither the QuadCast LED
  # (hardware mute only) nor Discord shows the software state.
  mic-toggle = pkgs.writeShellScriptBin "mic-toggle" ''
    if ${pkgs.wireplumber}/bin/wpctl get-volume @DEFAULT_AUDIO_SOURCE@ | ${pkgs.gnugrep}/bin/grep -q MUTED; then
      ${set-all-sources} 0
      ${pkgs.libnotify}/bin/notify-send -t 1500 -a "System" "Microphone" "Unmuted"
    else
      ${set-all-sources} 1
      ${pkgs.libnotify}/bin/notify-send -t 1500 -a "System" "Microphone" "Muted"
    fi
  '';

  # Fn+F1: toggle the speakers, then drive every mic to the same state, so one
  # key always yields one consistent state instead of two that drift apart.
  mute-all = pkgs.writeShellScriptBin "mute-all" ''
    ${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle

    if ${pkgs.wireplumber}/bin/wpctl get-volume @DEFAULT_AUDIO_SINK@ | ${pkgs.gnugrep}/bin/grep -q MUTED; then
      ${set-all-sources} 1
      ${pkgs.libnotify}/bin/notify-send -t 1500 -a "System" "Audio" "Speakers and microphone muted"
    else
      ${set-all-sources} 0
      ${pkgs.libnotify}/bin/notify-send -t 1500 -a "System" "Audio" "Speakers and microphone on"
    fi
  '';

  # The whole PipeWire session has twice got stuck: no playback started on any
  # device, formats renegotiated in a loop, and only restarting the session
  # manager brought it back. The cause is still unknown, so this is the cure,
  # not a fix: it restarts WirePlumber and nothing else -- no mute, codec or
  # profile is touched, so whatever state the devices were put in by hand stays.
  sound-restart = pkgs.writeShellScriptBin "sound-restart" ''
    ${pkgs.systemd}/bin/systemctl --user restart wireplumber
    ${pkgs.libnotify}/bin/notify-send -t 2000 -a "System" "Audio" "WirePlumber restarted"
  '';
in
{
  options.modules.desktop.session-tools.enable =
    lib.mkEnableOption "desktop audio/portal helpers and everyday Wayland utilities" // {
      default = true;
    };

  config = lib.mkIf cfg.enable {
    environment.sessionVariables = {
      # Electron/Chromium apps (Discord, VS Code) on native Wayland; also needed
      # for Discord's screen share to find the portal.
      NIXOS_OZONE_WL = "1";
    };

    home-manager.users.${config.modules.user.name} = {
      # A system switch can restart PipeWire after the portals, leaving their
      # capture connection stale. Restart them with PipeWire, after it is ready.
      xdg.configFile = lib.genAttrs [
        "systemd/user/xdg-desktop-portal.service.d/pipewire.conf"
        "systemd/user/xdg-desktop-portal-gnome.service.d/pipewire.conf"
      ] (_: {
        text = ''
          [Unit]
          Requires=pipewire.service
          After=pipewire.service
          PartOf=pipewire.service
        '';
      });

      home.packages = with pkgs; [
        pavucontrol
        wl-clipboard
        wf-recorder
        libnotify
        fastfetch
        btop
        brightnessctl
        mute-all
        mic-toggle
        sound-restart
      ];
    };
  };
}
