{ config, pkgs, lib, ... }:

let
  cfg = config.modules.desktop.thunar;
  dockerBookmarks = pkgs.writeShellScript "thunar-docker-bookmarks" ''
    set -eu
    config_dir="''${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0"
    ${pkgs.coreutils}/bin/mkdir -p "$config_dir"
    bookmarks="$config_dir/bookmarks"
    ${pkgs.coreutils}/bin/touch "$bookmarks"
    if [ -s "$bookmarks" ] && [ -n "$(${pkgs.coreutils}/bin/tail -c 1 "$bookmarks")" ]; then
      printf '\n' >> "$bookmarks"
    fi

    # Keep bookmarks editable in Thunar and preserve the user's other entries.
    for entry in \
      'admin:///var/lib/docker Docker (admin)' \
      'admin:///var/lib/docker/volumes Docker volumes (admin)'; do
      uri="''${entry%% *}"
      if ! ${pkgs.gnugrep}/bin/grep -Eq "^$uri( |$)" "$bookmarks"; then
        printf '%s\n' "$entry" >> "$bookmarks"
      fi
    done
  '';
in {
  options.modules.desktop.thunar.enable =
    lib.mkEnableOption "Thunar file manager" // {
      default = true;
    };

  config = lib.mkIf cfg.enable {
    programs.thunar = {
      enable = true;
      plugins = with pkgs; [
        thunar-archive-plugin
        thunar-volman
      ];
    };

    # thunar-archive-plugin above only adds the "Extract here" / "Create
    # archive" menu entries; it hands the actual work to an external archiver,
    # and none was installed, so the entries had nothing to call. xarchiver in
    # turn shells out to the format tools, hence zip/unzip/7z alongside it.
    environment.systemPackages = with pkgs; [
      xarchiver
      zip
      unzip
      p7zip
    ];

    services.gvfs.enable = true;

    # Polkit's agent alone is not enough: recent NixOS defaults leave the
    # setuid pkexec wrapper disabled. GVfs admin:// needs that wrapper.
    security.polkit = {
      enable = true;
      enablePkexecWrapper = true;
    };

    services.tumbler.enable = true;

    home-manager.users.${config.modules.user.name} = { lib, ... }:
      lib.mkIf config.modules.development.docker.enable {
        # GVfs elevates file operations through polkit; Thunar itself stays in
        # the user's session. Docker's on-disk ownership and modes stay intact.
        home.activation.dockerBookmarks = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          run ${dockerBookmarks}
        '';

        xdg.desktopEntries.docker-files = {
          name = "Файлы Docker";
          comment = "Открыть хранилище Docker с правами администратора";
          exec = "${config.programs.thunar.finalPackage}/bin/thunar admin:///var/lib/docker";
          icon = "folder-system";
          terminal = false;
          categories = [ "System" "FileManager" ];
        };

        # gvfs's admin:// backend (Thunar as root) asks polkit, and polkit needs
        # an authentication agent to show the prompt. Dux Shell (DMS) runs one
        # in the niri session; see ./niri.nix.
      };
  };
}
