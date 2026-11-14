{
  pkgs,
  lib,
  host,
  config,
  username,
  riceName,
  ...
}:

let
  betterTransition = "all 0.3s cubic-bezier(.55,-0.68,.48,1.682)";
  variables = import ../hosts/${host}/variables.nix;
  inherit (variables)
    clock24h
    terminal
    displayBattery;
  # Import the rice configuration to get the opacity
  rice = import ../rice { inherit lib config username pkgs variables riceName; };
in
with lib;
{
  # Configure & Theme Waybar
  programs.waybar = {
    enable = true;
    # Waybar 0.15.0 still sends legacy `dispatch workspace N` on click, which the
    # Lua-config Hyprland rejects. Backport Alexays/Waybar#5013 until it's released.
    package = pkgs.waybar.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ map (p: pkgs.fetchpatch (p // {
        # 0.15.0's scroll handler predates the hunk in workspaces.cpp; scrolling is
        # covered by on-scroll-up/down below.
        excludes = [ "test/*" "src/modules/hyprland/workspaces.cpp" ];
      })) [
        {
          url = "https://github.com/Alexays/Waybar/commit/e17c0d9f0a73acc370df60ec8c532b1ed2385c73.patch";
          hash = "sha256-QsPcxs6B8YPIPE3IzBuxER+12Ur+3JoshouDm/3T3xE=";
        }
        {
          url = "https://github.com/Alexays/Waybar/commit/97917db59369b66ef412a87f90cfdbda3ad55225.patch";
          hash = "sha256-hYmT4jHxRvAnljaWrsIUQB2KJ9VOSjzJUfRodfJHAH8=";
        }
      ];
    });
    settings = [
      {
        layer = "top";
        position = "top";
        modules-center = [ "hyprland/window" ];
        modules-left = [
          #"custom/startmenu"
          "custom/power"
          "hyprland/workspaces"
        ];
        modules-right = [
          "custom/notification"
          "group/hardware"
          "pulseaudio"
          "bluetooth"
          "network"
        ] ++ (if displayBattery then [ "battery" ] else []) ++ [ "clock" ];

        "hyprland/workspaces" = {
          format = "{name}";
          format-icons = {
            default = " ";
            active = " ";
            urgent = " ";
          };
          on-scroll-up = "hyprctl dispatch 'hl.dsp.focus({ workspace = \"e+1\" })'";
          on-scroll-down = "hyprctl dispatch 'hl.dsp.focus({ workspace = \"e-1\" })'";
        };
        "clock" = {
          format = if clock24h == true then ''{:L%H:%M} '' else ''{:L%I:%M %p} '';
          tooltip = true;
          tooltip-format = "<big>{:%A, %d %B %Y }</big>\n<tt><small>{calendar}</small></tt>";
        };
        "hyprland/window" = {
          max-length = 100;
          separate-outputs = false;
          rewrite = {
            "" = "empty screen, do something";
          };
        };
        "memory" = {
          interval = 5;
          format = "  {}%";
          tooltip = true;
        };
        "cpu" = {
          interval = 5;
          format = " {usage:2}%";
          tooltip = true;
        };
        "disk" = {
          format = " {free}";
          tooltip = true;
        };
        "network" = {
          format-icons = [
            "󰤯"
            "󰤟"
            "󰤢"
            "󰤥"
            "󰤨"
          ];
          format-ethernet = "󰈀";
          format-wifi = "󰤨  {signalStrength}% ";
          format-disconnected = "󰤮 ";
          tooltip-format = "{ifname} via {gwaddr}";
          tooltip-format-wifi = "{essid} ({signalStrength}%)";
          tooltip-format-ethernet = "{ifname}";
          tooltip-format-disconnected = "Disconnected";
          on-click = "${terminal} --class nmtui -e nmtui";
        };
        "group/hardware" = {
          orientation = "inherit";
          drawer = {
            transition-duration = 300;
            children-class = "not-memory";
            transition-left-to-right = false;
          };
          modules = [
            "memory"
            "disk"
            "cpu"
          ];
        };
        "bluetooth" = {
          format = " {status}";
          format-disabled = "";
          format-off = "";
          interval = 30;
          on-click = "blueman-manager";
          format-no-controller = "";
        };
        
        "tray" = {
          spacing = 12;
        };
        "pulseaudio" = {
          format = "{icon}   {volume}%";
          format-bluetooth = "{volume}% {icon} {format_source}";
          format-bluetooth-muted = " {icon} {format_source}";
          format-muted = " {format_source}";
          format-source = "{volume}% ";
          format-source-muted = "";
          format-icons = {
            headphone = " ";
            hands-free = " ";
            headset = "0 ";
            phone = " ";
            portable = " ";
            car = " ";
            default = [
              ""
              ""
              ""
            ];
          };
          on-click = "pavucontrol";
        };
        "custom/power" = {
          tooltip = true;
          tooltip-format = "Power menu";
          format = " ⏻";
          on-click = "departure toggle";
        };
        "custom/startmenu" = {
          tooltip = false;
          format = "  ";
          on-click = "albert toggle";
        };
        "custom/hyprbindings" = {
          tooltip = false;
          format = "󱕴";
          on-click = "sleep 0.1 && list-hypr-bindings";
        };
        "custom/notification" = {
          tooltip = false;
          format = "{}";
          format-icons = {
            notification = "<span foreground='${rice.waybarNotificationColor}'></span>";
            none = "";
          };
          return-type = "json";
          exec-if = "which dunstctl";
          exec = "dunstctl count | jq -R '{\"text\":\"\",\"class\":(if . == \"0\" then \"none\" else \"notification\" end)}'";
          on-click = "dunstctl history-pop";
          on-click-right = "dunstctl set-paused toggle";
          escape = true;
        };
        "battery" = {
          states = {
            warning = 30;
            critical = 15;
          };
          format = "{icon} {capacity}%";
          format-charging = "󰂄 {capacity}%";
          format-plugged = "󱘖 {capacity}%";
          format-icons = [
            "󰁺"
            "󰁻"
            "󰁼"
            "󰁽"
            "󰁾"
            "󰁿"
            "󰂀"
            "󰂁"
            "󰂂"
            "󰁹"
          ];
          on-click = "";
          tooltip = false;
        };
      }
    ];
    # TODO hardcoded background image. Use a variable
    style = concatStrings [
      ''
        @define-color backgroundlight #FFFFFF;
        @define-color backgrounddark #FFFFFF;
        @define-color workspacesbackground1 #FFFFFF;
        @define-color workspacesbackground2 #CCCCCC;
        @define-color bordercolor #FFFFFF;
        @define-color textcolor1 #000000;
        @define-color textcolor2 #000000;
        @define-color textcolor3 #FFFFFF;
        @define-color iconcolor #FFFFFF;

        * {
          font-family: "Fira Sans semibold", FontAwesome, Roboto, Helvetica, Arial, sans-serif;
        
          border: none;
          border-radius: 0px;
        }

        window#waybar {
            background-color: rgba(0,0,0,${toString rice.waybarOpacity});
            transition-property: background-color;
            transition-duration: .5s;
        }

        #workspaces {
            margin: 3px 10px 3px 3px;
            border: 0px;
            font-size: 14px;
            color: @textcolor1;
            background: rgba(0,0,0,0.2);
            border-radius: 6px;
        }

        #workspaces button {
            border: 0px;
            margin:4px 5px 4px 4px;
            padding:0px 4px 0px 4px;
            color: @textcolor3;
            transition: all 0.5s ease-in-out;
        }

        #workspaces button.active {
            color: @textcolor1;
            background-color: #FFFFFF;
            border-radius: 5px;
        }

        #workspaces button:hover {
            color: @textcolor1;
            background: @workspacesbackground2;
            border-radius: 15px;
        }

        /* Same specificity as stylix's urgent rule so this one wins */
        .modules-left #workspaces button.urgent {
            color: #FFFFFF;
            background-color: alpha(@base08, 0.35);
            border-bottom: none;
            border-radius: 5px;
            box-shadow: inset 0 0 0 1px alpha(@base08, 0.75);
        }

        .modules-left #workspaces button.urgent:hover {
            background-color: alpha(@base08, 0.55);
            border-radius: 15px;
        }

        .modules-left {
          margin-left: 7px;
        }

        #custom-startmenu {
          font-size: 28px;
          background: rgba(16,16,16,0.3);
          background-image: url("/home/axchi/zaneyos/config/nix.png");
          background-position: center;
          background-repeat: no-repeat;
          background-size: contain;
          color: #FFFFFF;
          margin-right: 10px;
          margin-left: 5px;
          padding: 5px 10px 5px 10px;
          min-width: 25px;
          min-height: 25px;
          transition: all 0.2s ease-in-out;
          border-radius: 0px 0px 15px 15px;
        }
        #custom-startmenu:hover {
          color: rgba(153,213,255,1);
        }
        #pulseaudio,
        #custom-hyprbindings, #network, #battery,
        #custom-notification, #tray {
          background: rgba(0,0,0,0);
          color: #FFFFFF;
          margin-right: 5px;
          font-size: 14px;
        }

        #window {
          font-size: 16px;
          color: #FFFFFF;
          font-weight: bold;
        } 

        #pulseaudio {
          font-size: 14px;
          color: #FFFFFF;
          margin-right: 10px;
        }
        #disk,#memory,#cpu {
          margin:0px;
          padding:0px 5px 0px 5px;
          font-size:14px;
          color:#FFFFFF;
        }
        #custom-power {
          font-size: 16px;
          color: #FFFFFF;
          margin-right: 10px;
          margin-left: 5px;
        }
        #custom-power:hover {
          color: rgba(255,120,120,1);
        }
        #bluetooth, #bluetooth.on, #bluetooth.connected {
          font-size: 14px;
          color: @textcolor;
          border-radius: 15px;
          margin: 0px 5px 0px 0px;
        }
        #clock {
          font-weight: bold;
          background: rgba(0,0,0,0);
          color: #FFFFFF;
          padding: 0px 7px 0px 0px;
          margin-right: 8px;
        }
      ''
    ];
  };
}
