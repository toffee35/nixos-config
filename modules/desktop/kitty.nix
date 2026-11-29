{ config, lib, ... }:

let
  cfg = config.modules.desktop.kitty;

  # Tokyo Night Dark palette
  palette = {
    bg = "#1a1b26";
    bg-dark = "#1f2335";
    fg = "#a9b1d6";
    fg-bright = "#c0caf5";
    accent = "#7aa2f7";
    accent2 = "#bb9af7";
    muted = "#414868";
    selection-bg = "#283457";
    red = "#f7768e";
    green = "#9ece6a";
    yellow = "#e0af68";
    cyan-alt = "#7db9f5";
    teal = "#73daca";
    inactive-tab-bg = "#353749";
  };
in {
  options.modules.desktop.kitty.enable =
    lib.mkEnableOption "Kitty terminal emulator with Tokyo Night theme" // {
      default = true;
    };

  config = lib.mkIf cfg.enable {
    home-manager.users.${config.modules.user.name} = {
      programs.kitty = {
        enable = true;
        font = {
          name = "JetBrainsMono Nerd Font";
          size = 11;
        };
        settings = {
          scrollback_lines = 10000;
          enable_audio_bell = false;
          update_check_interval = 0;
          confirm_os_window_close = 0;

          # kitty remembers the size of the last window it had, and since 0.49
          # that includes a maximized state: every new terminal then opened
          # maximized instead of normal-sized. Verified by elimination: this
          # option alone fixes it, start_as=normal does not.
          remember_window_size = "no";

          # Tokyo Night Dark color scheme
          background = palette.bg;
          foreground = palette.fg;
          selection_background = palette.selection-bg;
          selection_foreground = palette.fg-bright;
          url_color = palette.teal;
          cursor = palette.fg-bright;

          # Tab bar
          tab_bar_style = "powerline";
          active_tab_background = palette.accent;
          active_tab_foreground = palette.bg-dark;
          inactive_tab_background = palette.inactive-tab-bg;
          inactive_tab_foreground = palette.fg;

          # 16 Colors
          # black
          color0 = palette.muted;
          color8 = palette.muted;
          # red
          color1 = palette.red;
          color9 = palette.red;
          # green
          color2 = palette.green;
          color10 = palette.green;
          # yellow
          color3 = palette.yellow;
          color11 = palette.yellow;
          # blue
          color4 = palette.accent;
          color12 = palette.accent;
          # magenta
          color5 = palette.accent2;
          color13 = palette.accent2;
          # cyan
          color6 = palette.cyan-alt;
          color14 = palette.cyan-alt;
          # white
          color7 = palette.fg;
          color15 = palette.fg-bright;
        };
      };
    };
  };
}
