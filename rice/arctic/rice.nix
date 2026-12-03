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
  wallpaperPath = ./assets/wallpapers/mountain_saturated_geometric_down.jpg;

  common = import ../common.nix {
    inherit lib config pkgs variables wallpaperPath;
    assets = ./assets;
    thunarOpacity = "0.70 0.68";
    borderSpeed = 10;
    workspacesSpeed = 6.2831;
    fastfetchGutter = "│";
  };
in
lib.recursiveUpdate common {
  starship.settings = {
    format = "$username $directory$git_branch$character";
    username = {
      format = "[ $user ](bg:white fg:black bold)";
    };
  };

  hyprland.decoration = {
    blur = {
      size = 6;
      passes = 3;
      ignore_opacity = true;
      brightness = 0.8;
    };
    active_opacity = 0.85;
    inactive_opacity = 0.77;
    shadow = {
      render_power = 3;
      color = "0x66000000";
    };
  };

  stylix.base16Scheme = {
    base00 = "191b27";
    base01 = "374284";
    base02 = "4467b8";
    base03 = "7b9fd9";
    base04 = "3cc8ec";
    base05 = "cfe6f4";
    base06 = "c0fbf9";
    base07 = "bffbfc";
    base08 = "c338fa";
    base09 = "249ada";
    base0A = "7b8fce";
    base0B = "158ee6";
    base0C = "5093e2";
    base0D = "6d94bd";
    base0E = "7b90c9";
    base0F = "2ad186";
  };
  #stylix.base16Scheme = {
    #base00 = "0E060F";
    #base01 = "712336";
    #base02 = "312E50";
    #base03 = "3A3B63";
    #base04 = "533351";
    #base05 = "44446C";
    #base06 = "90272E";
    #base07 = "d19e94";
    #base08 = "926e67";
    #base09 = "712336";
    #base0A = "312e50";
    #base0B = "3a3b63";
    #base0C = "533351";
    #base0D = "44446C";
    #base0E = "f6c177";
    #base0F = "d19e94";
  #};

  #qt.platformTheme.name = "gtk4";

  terminal.alacritty.settings.window.opacity = 1.0;

  waybarOpacity = 0.5;
  waybarNotificationColor = "#c8d8f5";  # very light pale blue

  albert.widgetsboxmodel = {
    action_item_selection_border_radius = 8;
    input_border_radius = 8;
    result_item_selection_border_radius = 8;
    window_border_radius = 6;
  };
}
