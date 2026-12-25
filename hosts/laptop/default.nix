{ config, pkgs, inputs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules                       # All modules auto-imported (each has enable = true by default)
  ];

  # ── Display ────────────────────────────────────────────────────────────────

  # Built-in CSOT MNG007DA1-1 panel, 2560x1600 at 165 Hz. niri ignores the
  # panel's BT.2020/HDR claims (it has no colour management), which is what the
  # panel's plain-sRGB primaries want anyway.
  modules.desktop.niri.package =
    inputs.niri-unstable.packages.${pkgs.stdenv.hostPlatform.system}.default;

  modules.desktop.niri.outputs = ''
    output "eDP-1" {
        mode "2560x1600@165.019"
        scale 1
        position x=0 y=0
    }
  '';

  # ── Boot & Kernel ──────────────────────────────────────────────────────────

  # These packages install .ko files directly, bypassing the kernel's new
  # kmodigest signing step. The combined module tree requires their certificates.
  boot.kernelPackages = pkgs.linuxPackages.extend (_final: prev:
    let
      signModules = package: package.overrideAttrs (old: {
        postFixup = (old.postFixup or "") + ''
          find "$out/lib/modules" -type f -name '*.ko' \
            -exec ${pkgs.kmodigest}/bin/kmodigest {} \;
        '';
      });
    in {
      lenovo-legion-module = signModules prev.lenovo-legion-module;
      zenpower = signModules prev.zenpower;
    });

  # Lenovo Legion kernel driver for advanced fan control and power profile monitoring.
  # Installed under updates/legion-laptop.ko.xz, which takes precedence over any
  # in-tree module in depmod's search order. `force=1` is required because this
  # model is not on LenovoLegionLinux's hardcoded allowlist; without it the
  # module loads without registering its hwmon/fan-control interface.
  boot.extraModulePackages = [ config.boot.kernelPackages.lenovo-legion-module ];
  boot.kernelModules = [ "legion_laptop" ];
  boot.extraModprobeConfig = ''
    options legion_laptop force=1
  '';

  # ── Networking ─────────────────────────────────────────────────────────────
  networking.hostName = "0NLaptopLegion";
  networking.networkmanager.enable = true;

  # Host-specific hardware identifiers for shared modules.
  modules.hardware.avahi.allowInterfaces = [ "wlp4s0" "eno1" ];
  modules.hardware.audio.speakerNode = "alsa_output.pci-0000_05_00.6.analog-stereo";

  # Periodic checksum verification for the encrypted Btrfs filesystem (/, /home, /nix).
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/" ];
  };

  # ── Locale ─────────────────────────────────────────────────────────────────
  time.timeZone = "Europe/Belgrade";
  i18n.defaultLocale = "en_US.UTF-8";

  # No swap of any kind existed — no partition, no file, no zram — so a spike
  # had nowhere to go but the OOM killer, and systemd-oomd manages no slice
  # here either. zram is compressed swap inside RAM: it never touches the SSD,
  # and zstd gets roughly 3:1 on anonymous pages, so half the RAM offered as
  # zram buys back several gigabytes of headroom rather than 13.
  #
  # Sized at 50% because that is the upper bound of what is useful: zram pages
  # still occupy RAM once compressed, and a larger pool mostly displaces the
  # page cache.
  # Default is 60, tuned for swap on a spinning disk: the kernel prefers to
  # drop the page cache over swapping. With zram the trade flips — writing a
  # cold anonymous page costs microseconds of zstd, whereas re-reading a
  # dropped cache page costs a real SSD round trip. 150 leans on zram first,
  # which is the point of having it.
  boot.kernel.sysctl."vm.swappiness" = 150;

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  # ── Hardware: Power Management ─────────────────────────────────────────────
  powerManagement.enable = true;

  # Charge limiting lives in modules/hardware/battery.nix (limit + toggle).

  # One owner for CPU/EPP/boost; amd-pstate still adjusts frequency with load.
  services.auto-cpufreq.enable = false;
  services.tlp = {
    enable = true;
    settings = {
      CPU_SCALING_GOVERNOR_ON_AC = "powersave";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 0;
    };
  };

  # ── User Account ───────────────────────────────────────────────────────────
  users.users.${config.modules.user.name} = {
    isNormalUser = true;
    description = "NixOS User";
    # `input` lets DMS's evdev manager read CapsLock/NumLock state for its OSD.
    extraGroups = [ "networkmanager" "wheel" "audio" "video" "input" ];

    # Phone SSH keys. Only the PUBLIC halves live here — safe to commit; private
    # keys live on the phone alone and are never stored in this repo.
    # Password auth is off (see services.openssh below). Remove `~/.ssh/authorized_keys`
    # after switching so this list is the single source of truth.
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILrzYIFt3FDb89y0repJSLZrO/gmTnPWr+POb1S14urq phone@0NLaptopLegion"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHp2w1weXzLyroePMbPFRvCC4OPrmLc3H6Zi2Gu7haC0 termux-phone"
    ];
  };

  # ── System Packages (bare minimum) ────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    vim
    curl
    wget
    lenovo-legion
  ];

  # ── Services ───────────────────────────────────────────────────────────────
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  system.stateVersion = "26.05";
}
