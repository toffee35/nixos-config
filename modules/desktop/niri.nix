{ config, pkgs, lib, ... }:

# niri (scrollable-tiling Wayland compositor) with Dux Shell (DMS, by Dux Labs)
# as the desktop shell: bar, launcher, notifications, lock screen, idle,
# wallpaper, polkit agent and control center all come from DMS.
#
# Everything a fresh machine needs is declared here, so a new host gets the
# same desktop from the flake alone:
#   - ./niri/config.kdl: compositor config (binds, layout, window rules),
#     validated by niri at build time; per-host outputs come from
#     modules.desktop.niri.outputs.
#   - dmsSettings: the DMS settings this config owns (bar layout, ...), written
#     to ~/.config/dms/config.d/. DMS merges that over its own settings.json,
#     so anything not declared here stays editable in the DMS settings UI.
#   - niri-pip-follow: keeps picture-in-picture windows on the focused
#     workspace, since niri has no sticky windows.
let
  cfg = config.modules.desktop.niri;
  user = config.modules.user.name;

  configFile = pkgs.writeText "niri-config.kdl" (
    builtins.replaceStrings
      [ "// @outputs@" "@pipTitleRegex@" ]
      [ ("// Per-host outputs\n" + cfg.outputs) cfg.pipTitleRegex ]
      (builtins.readFile ./niri/config.kdl)
  );
  validated = pkgs.runCommand "niri-config-validated" { } ''
    export XDG_RUNTIME_DIR="$TMPDIR"
    ${lib.getExe cfg.package} validate -c ${configFile}
    cp ${configFile} "$out"
  '';

  dmsSettings = {
    # The bar shows what the old waybar did: workspaces and the window title on
    # the left, the clock in the middle, system stats on the right. Volume,
    # network and Bluetooth live in the control-center button; the GPU
    # widget is left out on purpose, see the note below.
    barConfigs = [
      {
        id = "default";
        name = "Main Bar";
        enabled = true;
        position = 0;
        screenPreferences = [ "all" ];
        showOnLastDisplay = true;
        leftWidgets = [ "launcherButton" "workspaceSwitcher" "focusedWindow" ];
        centerWidgets = [ "music" "clock" ];
        rightWidgets = [
          "systemTray"
          "keyboard_layout_name"
          "cpuUsage"
          "memUsage"
          "cpuTemp"
          # No "gpuTemp": DMS warns it keeps the NVIDIA GPU awake on hybrid
          # laptops, which costs battery.
          "battery"
          "notificationButton"
          "controlCenterButton"
        ];
        spacing = 4;
        innerPadding = 4;
        bottomGap = 0;
        transparency = 1;
        widgetTransparency = 1;
        squareCorners = false;
        noBackground = false;
        borderEnabled = false;
        fontScale = 1;
        autoHide = false;
        visible = true;
        popupGapsAuto = true;
        followInterfaceStyle = true;
        widgetFollowInterfaceStyle = true;
      }
    ];
    barElevationEnabled = false;
  };
  dmsSettingsFile = pkgs.writeText "dms-nix-settings.json" (builtins.toJSON dmsSettings);
  managedKeys = builtins.toJSON (builtins.attrNames dmsSettings);

  dmsDropManagedKeys = pkgs.writeShellScript "dms-drop-managed-keys" ''
    set -eu
    f="$1"
    [ -f "$f" ] && [ ! -L "$f" ] || exit 0
    # Skip rewriting when settings.json does not contain any managed keys.
    ${lib.getExe pkgs.jq} -e --argjson keys '${managedKeys}' \
      '. as $r | any($keys[]; $r | has(.))' "$f" >/dev/null || exit 0

    tmp=$(${pkgs.coreutils}/bin/mktemp "$f.XXXXXX")
    if ${lib.getExe pkgs.jq} --argjson keys '${managedKeys}' \
         'reduce $keys[] as $k (.; del(.[$k]))' "$f" > "$tmp"; then
      ${pkgs.coreutils}/bin/mv "$tmp" "$f"
    else
      ${pkgs.coreutils}/bin/rm -f "$tmp"
      exit 1
    fi
  '';

  pipFollow = pkgs.writeShellScriptBin "niri-pip-follow" ''
    exec ${pkgs.python3}/bin/python3 ${../../pkgs/niri-pip-follow.py} \
      ${lib.escapeShellArg cfg.pipTitleRegex} ${lib.getExe cfg.package}
  '';
in
{
  options.modules.desktop.niri = {
    enable = lib.mkEnableOption "niri with Dux Shell (DMS)" // {
      default = true;
    };
    package = lib.mkOption {
      type = lib.types.package;
      # nixpkgs carries the latest GitHub release (26.04 at the time of writing).
      default = pkgs.niri;
      description = "niri package.";
    };
    outputs = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        KDL `output` blocks for this host, appended to the niri config.
        Empty means every output uses its preferred mode.
      '';
    };
    pipTitleRegex = lib.mkOption {
      type = lib.types.str;
      # Chrome/Chromium ("Picture in picture", "Картинка в картинке") and
      # Firefox ("Picture-in-Picture").
      default = "^(Picture[- ]in[- ][Pp]icture|Картинка в картинке)$";
      description = "Window titles that follow the focused workspace.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.niri = {
      enable = true;
      package = cfg.package;
      # Thunar is the file manager here; use the GTK file chooser instead of
      # pulling in Nautilus for the GNOME portal.
      useNautilus = false;
    };

    environment.systemPackages = [
      # niri runs X11 apps (Steam, games, some IDEs) through
      # xwayland-satellite, which it starts on demand when it is on PATH.
      pkgs.xwayland-satellite
      # DMS reads CPU, memory and temperature through dgop (dux-gop); without it
      # those bar widgets are disabled.
      pkgs.dux-gop
    ];

    programs.dux-shell = {
      enable = true;
      systemd.target = "niri.service";
    };

    # DMS reads battery charge/status over UPower D-Bus (bar widget & control
    # center). power-profiles-daemon stays disabled because TLP owns CPU policy.
    services.upower.enable = true;

    home-manager.users.${user} = { lib, ... }: {
      xdg.configFile."niri/config.kdl".source = validated;
      xdg.configFile."dms/config.d/10-nix.json" = {
        source = dmsSettingsFile;
        # DMS permanently unloads its config.d FolderListModel if ~/.config/dms/config.d
        # did not exist at startup (which happens on a first switch when system user
        # units restart before Home Manager links files). Restarting dms.service on
        # changes ensures 10-nix.json is always loaded.
        onChange = ''
          if ${pkgs.systemd}/bin/systemctl --user is-active --quiet dms.service 2>/dev/null; then
            ${pkgs.systemd}/bin/systemctl --user restart dms.service || true
          fi
        '';
      };

      # Drop the keys owned by config.d/10-nix.json from DMS's own writable
      # settings.json, so an older value saved there cannot shadow them.
      home.activation.dmsDropManagedKeys = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${dmsDropManagedKeys} "$HOME/.config/dms/settings.json"
      '';

      systemd.user.services.niri-pip-follow = {
        Unit = {
          Description = "Keep picture-in-picture windows on the focused workspace";
          PartOf = [ "graphical-session.target" ];
          After = [ "niri.service" "graphical-session.target" ];
          ConditionEnvironment = "NIRI_SOCKET";
        };
        Service = {
          ExecStart = lib.getExe pipFollow;
          Restart = "on-failure";
          RestartSec = 2;
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };
    };
  };
}
