{
  lib,
  config,
  username,
  pkgs,
  variables,
  ...
}:

let
  # Define wallpaper path
  wallpaperPath = ./assets/wallpapers/adwaita-l.jpg;

  common = import ../common.nix {
    inherit lib config pkgs variables wallpaperPath;
    assets = ./assets;
    thunarOpacity = "0.7 0.62";
    borderSpeed = 12;
    workspacesSpeed = 6.3831;
    fastfetchGutter = " ";
  };
in
lib.recursiveUpdate common {
  starship.settings = {
    format = "$username $directory$git_branch$character";
    username = {
      format = "[ $user ](bg:white fg:black bold)[](fg:white bg:black)";
    };
  };

  hyprland.decoration = {
    blur = {
      size = 8;
      passes = 8;
      ignore_opacity = false;
    };
    active_opacity = 0.9;
    inactive_opacity = 0.75;
    shadow = {
      render_power = 4; # max accepted by Hyprland
      color = "0x11000000";
    };
  };

  stylix.base16Scheme = {
    base00 = "0E060F"; # background
    base01 = "712336"; # color1
    base02 = "7d95ab"; # color2
    base03 = "4F5099"; # color3
    base04 = "7C4268"; # color4
    base05 = "dec0ba"; # foreground
    base06 = "90272E"; # color6
    base07 = "d19e94"; # color7
    base08 = "db1435"; # color8
    base09 = "712336"; # color9
    base0A = "c4a55c"; # color10
    base0D = "5b5ec7"; # color11
    base0C = "bd7333"; # color12
    base0B = "8d8dcc"; # color13
    base0E = "cc6f47"; # color14
    base0F = "d19e94"; # color15
  };

  qt.platformTheme.name = "gtk4";

  terminal.alacritty.settings.window.opacity = 0.95;

  waybarOpacity = 0.6;  # Adjust this value as needed (0.0 to 1.0)
  waybarNotificationColor = "#f5c8c8";  # very light pale red

  albert.widgetsboxmodel = {
    action_item_selection_border_radius = 11;
    input_border_radius = 11;
    result_item_selection_border_radius = 11;
    window_border_radius = 10;
  };
}
