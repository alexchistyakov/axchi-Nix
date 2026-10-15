{
  config,
  pkgs,
  ...
}:
# Departure logout menu (https://github.com/mpalatsi/departure).
# Colors follow the active Stylix rice; rebuild to apply theme changes.
let
  scheme = config.stylix.base16Scheme;
  hex = c: "#${c}";
  hexAlpha = c: a: "#${c}${a}";
in
{
  xdg.configFile."departure/config.json".source =
    (pkgs.formats.json { }).generate "departure-config.json" {
      theme = {
        source = "manual";
        manual_colors = {
          # Semi-transparent themed background so the compositor blur reads as a
          # dimmed, blurred wallpaper instead of a flat transparent (washed-out) layer.
          background = hexAlpha scheme.base00 "99";
          primary = hex scheme.base05;
          secondary = hex scheme.base05;
          text = hex scheme.base05;
          danger = hex scheme.base05;
        };
        file_path = null;
        command = null;
        watch_file = false;
      };
      layout = {
        layout_type = "horizontal";
        button_size = 100;
        button_spacing = 20;
        margin = 50;
        columns = 6;
      };
      effects = {
        blur = true;
        animations = true;
        hover_effects = false;
        transition_duration = 10;
      };
      # Square, constant-size buttons (long labels ellipsize instead of resizing),
      # with the colored outer glow disabled. Requires the alexchistyakov fork.
      button = {
        size = 150;
        glow = false;
        border_radius = 16;
        border_width = 2;
        icon_size = 56;
        font_size = 14;
        padding = 16;
        label_spacing = 8;
        max_label_chars = 12;
      };
      actions = [
        {
          name = "Lock";
          command = "sleep 0.5 && hyprlock";
          icon = "system-lock-screen";
          keybind = "l";
          confirm = false;
          danger = false;
        }
        {
          name = "Logout";
          command = "hyprctl dispatch 'hl.dsp.exit()'";
          icon = "system-log-out";
          keybind = "e";
          confirm = true;
          danger = false;
        }
        {
          name = "Reboot";
          command = "systemctl reboot";
          icon = "system-reboot";
          keybind = "r";
          confirm = true;
          danger = false;
        }
        {
          name = "Shutdown";
          command = "systemctl poweroff";
          icon = "system-shutdown";
          keybind = "p";
          confirm = true;
          danger = false;
        }
      ];
    };
}
