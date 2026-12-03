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
    displayBattery;
  # Import the rice configuration to get the opacity
  rice = import ../rice { inherit lib config username pkgs variables riceName; };
  # The Mono variant squeezes icons into one cell and they draw over the following
  # space; Propo gives them their real width so a single space separates them.
  icon = glyph: "<span font_family='JetBrainsMono Nerd Font Propo'>${glyph}</span>";
  bell = glyph: "<span font_family='JetBrainsMono Nerd Font Propo' size='large'>${glyph}</span>";

  # Prints the state for custom/notification at start, then again each time dunst
  # signals a change to its queue lengths or pause state.
  dunstStatus = pkgs.writeShellApplication {
    name = "waybar-dunst-status";
    runtimeInputs = [ config.services.dunst.package pkgs.jq pkgs.dbus ];
    # The single-quoted strings are a jq program and a D-Bus match rule.
    excludeShellChecks = [ "SC2016" ];
    text = ''
      status() {
        jq -nc --argjson count "$(dunstctl count history)" --argjson paused "$(dunstctl is-paused)" '
          (if $paused then "paused" elif $count > 0 then "notification" else "none" end) as $state
          | { text: ($count | tostring), alt: $state, class: $state,
              tooltip: (if $paused then "Notifications paused" else "\($count) in history" end) }'
      }

      status
      dbus-monitor --session "type='signal',path='/org/freedesktop/Notifications',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged'" |
        while read -r line; do
          case $line in
            *member=PropertiesChanged*) status ;;
          esac
        done
    '';
  };
in
with lib;
{
  # Configure & Theme Waybar
  programs.waybar = {
    enable = true;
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
          "group/hardware"
          "pulseaudio"
          "bluetooth"
          "network"
        ] ++ (if displayBattery then [ "battery" ] else []) ++ [ "custom/notification" "clock" ];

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
          format = if clock24h == true then ''{:L%H:%M}'' else ''{:L%I:%M %p}'';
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
          on-click = "stats-dropdown";
          format = "${icon ""} {}%";
          tooltip = true;
        };
        "cpu" = {
          interval = 5;
          on-click = "stats-dropdown";
          format = "${icon ""} {usage}%";
          tooltip = true;
        };
        "disk" = {
          on-click = "stats-dropdown";
          format = "${icon ""} {free}";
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
          format-wifi = "󰤨  {signalStrength}%";
          format-disconnected = "󰤮";
          tooltip-format = "{ifname} via {gwaddr}";
          tooltip-format-wifi = "{essid} ({signalStrength}%)";
          tooltip-format-ethernet = "{ifname}";
          tooltip-format-disconnected = "Disconnected";
          on-click = "network-dropdown";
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
          format = "  {status}";
          format-disabled = "";
          format-off = "";
          on-click = "bluetooth-dropdown";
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
            headphone =" ";
            hands-free =" ";
            headset = "0";
            phone =" ";
            portable =" ";
            car =" ";
            default = [
              ""
              ""
              ""
            ];
          };
          on-click = "pavu-dropdown";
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
          tooltip = true;
          format = "{icon}";
          format-icons = {
            notification = bell "<span foreground='${rice.waybarNotificationColor}'>󰂚</span>";
            none = bell "󰂜";
            paused = bell "󰂛";
          };
          return-type = "json";
          exec = lib.getExe dunstStatus;
          # Only reached if dunst or the bus goes away; the script itself never exits.
          restart-interval = 5;
          on-click = "dunstctl history-pop";
          on-click-right = "dunstctl set-paused toggle";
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
          font-size: 14px;
        }

        #memory, #disk, #cpu, #pulseaudio, #bluetooth, #network,
        #battery, #custom-notification, #tray, #clock {
          margin: 0px;
          padding: 0px 8px;
        }

        /* GTK centres the label on its ink, which leaves the bell's body high */
        #custom-notification {
          padding-top: 2px;
        }

        /* The icon-only network glyphs draw past their advance width */
        #network.ethernet, #network.disconnected {
          font-size: 18px;
          padding-top: 1px;
          padding-right: 12px;
        }

        #window {
          font-size: 16px;
          color: #FFFFFF;
          font-weight: bold;
        } 

        #disk,#memory,#cpu {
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
        }
        #clock {
          font-weight: bold;
          background: rgba(0,0,0,0);
          color: #FFFFFF;
          margin-right: 12px;
        }
      ''
    ];
  };
}
