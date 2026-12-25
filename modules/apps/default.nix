{ config, pkgs, lib, ... }:

let
  cfg = config.modules.apps;

  # Runs a program inside a systemd scope with a soft memory cap, by replacing
  # the binaries in the profile rather than wrapping the autostart line: a cap
  # in niri's spawn-at-startup would be bypassed by the launcher, by the .desktop entry
  # and by launching from a terminal. The .desktop files call these by name
  # (Exec=Discord, Exec=Telegram), so all paths go through the cap.
  #
  # MemoryHigh throttles instead of killing: above the limit the kernel
  # reclaims the app's idle pages into zram. MemoryMax would kill it instead.
  capMemory = { pkg, bins, high }:
    pkgs.symlinkJoin {
      name = "${pkg.pname or pkg.name}-capped";
      paths = [ pkg ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = lib.concatMapStrings (b: ''
        rm -f $out/bin/${b}
        makeWrapper ${pkgs.systemd}/bin/systemd-run $out/bin/${b} \
          --add-flags "--user --scope --collect --property=MemoryHigh=${high}" \
          --add-flags "${pkg}/bin/${b}"
      '') bins;
    };
in {
  options.modules.apps.enable =
    lib.mkEnableOption "standard user applications and nix-ld" // {
      default = true;
    };

  config = lib.mkIf cfg.enable {
    # Lutris still bundles GTK2 for legacy game runtimes. New nixpkgs marks
    # GTK2 broken due to deprecation; keep this one compatibility dependency
    # available until Lutris drops it, without allowing broken packages broadly.
    nixpkgs.config.problems.handlers."gtk+".broken = "warn";

    # AppImages bundle their own libxkbcommon, which looks for keyboard layouts
    # in /usr/share/X11/xkb (absent on NixOS) and then segfaults inside GTK.
    # Point it at the system data; NixOS's own libxkbcommon reads the same files.
    environment.sessionVariables.XKB_CONFIG_ROOT = "${pkgs.xkeyboard-config}/share/X11/xkb";

    # Enable nix-ld to run unpatched dynamic binaries (important for precompiled CLI tools, etc.)
    programs.nix-ld = {
      enable = true;
      libraries = with pkgs; [
        stdenv.cc.cc
        # Nvidia driver userspace libs (libcuda.so.1 etc.) - lets unpatched binaries
        # (e.g. pip/uv-installed PyTorch wheels) find CUDA without manual LD_LIBRARY_PATH.
        # Kept in sync with the driver package used in modules/hardware/nvidia.nix.
        config.hardware.nvidia.package
      ] ++ lib.optionals config.modules.development.cuda.enable [
        # CUDA runtime (libcudart, libcublas, ...) for prebuilt wheels such as
        # llama-cpp-python's cu130 build, which link libcudart.so.13 directly.
        config.modules.development.cuda.package
      ] ++ [
        zlib
        fuse3
        # Not bundled by linuxdeploy-built AppImages (YummyWatch, Tauri apps),
        # which expect them from the host system.
        e2fsprogs # libcom_err
        fribidi
        libgbm
        gmp
        libgpg-error
        harfbuzz
        pipewire
        pipewire.jack # libjack, routed to PipeWire
        wayland
        alsa-lib
        at-spi2-atk
        atk
        cairo
        cups
        dbus
        expat
        fontconfig
        freetype
        gdk-pixbuf
        glib
        gtk3
        libGL
        libappindicator-gtk3
        libdrm
        libnotify
        libpulseaudio
        libuuid
        libusb1
        libice
        libsm
        libx11
        libxscrnsaver
        libxcomposite
        libxcursor
        libxdamage
        libxext
        libxfixes
        libxi
        libxrandr
        libxrender
        libxtst
        libxcb
        libxshmfence
        libxkbfile
        libxxf86vm
        libxkbcommon
        openssl
        systemd
      ];
    };

    home-manager.users.${config.modules.user.name} = {
      home.packages = with pkgs; [
        google-chrome
        chromium
        (capMemory { pkg = telegram-desktop; bins = [ "Telegram" ]; high = "600M"; })
        # Measured by PSS, Discord sat on 1347 MB, most of it idle, so it is
        # capped like Telegram above. Electron/Chromium also spawns its own
        # `app-discord-<pid>.scope`, which escapes `systemd-run --scope`, so a
        # matching scope prefix drop-in below enforces the same MemoryHigh.
        (capMemory {
          pkg = discord;
          bins = [ "discord" "Discord" ];
          high = "900M";
        })
        obsidian
        obs-studio
        blender
        ffmpeg
        zoom-us
        vlc
        lutris
        opencode
        claude-code
        deepseek-harness
        codex
        (callPackage ../../pkgs/kimi-code { }) # Kimi Code CLI, `kimi`
        grok-build
        imv
        xdg-utils
      ];

      home.sessionVariables = {
        BROWSER = "google-chrome";
        EDITOR = "zeditor --wait";
        VISUAL = "zeditor";
        TERMINAL = "kitty";
      };

      systemd.user.services.dsh-web = {
        Unit = {
          Description = "DeepSeek Harness Web UI";
          After = [ "network-online.target" ];
        };
        Service = {
          ExecStart = "${pkgs.deepseek-harness}/bin/dsh web --no-open";
          WorkingDirectory = "%h";
          Environment = [
            "PATH=/etc/profiles/per-user/${config.modules.user.name}/bin:/run/current-system/sw/bin"
          ];
          Restart = "on-failure";
          RestartSec = 2;
        };
        Install.WantedBy = [ "default.target" ];
      };

      # Electron moves Discord into `app-discord-<pid>.scope` via D-Bus, leaving
      # the `systemd-run --scope` wrapper with MemoryHigh=infinity. A dash-prefix
      # drop-in applies MemoryHigh=900M to every `app-discord-*.scope`.
      xdg.configFile."systemd/user/app-discord-.scope.d/memory.conf".text = ''
        [Scope]
        MemoryHigh=900M
      '';

      # Automatically manage and create standard XDG user directories (Downloads, Documents, etc.)
      xdg.userDirs = {
        enable = true;
        createDirectories = true;
      };

      # Configure default applications for various MIME types
      xdg.mimeApps = {
        enable = true;
        defaultApplications = {
          # Web & Documents
          "text/html" = "google-chrome.desktop";
          "text/xml" = "google-chrome.desktop";
          "x-scheme-handler/http" = "google-chrome.desktop";
          "x-scheme-handler/https" = "google-chrome.desktop";
          "x-scheme-handler/about" = "google-chrome.desktop";
          "x-scheme-handler/unknown" = "google-chrome.desktop";
          "application/pdf" = "google-chrome.desktop";

          # File Manager
          "inode/directory" = "thunar.desktop";

          # Text & Code Editing
          "text/plain" = "dev.zed.Zed.desktop";
          "text/markdown" = "dev.zed.Zed.desktop";
          "application/json" = "dev.zed.Zed.desktop";

          # Images
          "image/png" = "imv.desktop";
          "image/jpeg" = "imv.desktop";
          "image/gif" = "imv.desktop";
          "image/webp" = "imv.desktop";

          # Video & Audio
          "video/mp4" = "vlc.desktop";
          "video/mpeg" = "vlc.desktop";
          "video/quicktime" = "vlc.desktop";
          "video/x-matroska" = "vlc.desktop";
          "audio/mpeg" = "vlc.desktop";
          "audio/ogg" = "vlc.desktop";
          "audio/wav" = "vlc.desktop";
        };
      };
    };
  };
}
