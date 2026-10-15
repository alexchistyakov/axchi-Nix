{
  lib,
  config,
  username,
  pkgs,
  variables,
  ...
}:

let
  # Define rice-specific packages
  ricePackages = with pkgs; [
    bibata-cursors
    montserrat
    # Font packages
    noto-fonts-color-emoji
    noto-fonts-cjk-sans
    font-awesome
    # symbola  # Commented out as noted in original config
    material-icons
    pkgs.nerd-fonts.jetbrains-mono
    terminus_font  # For GRUB terminal font
    unifont       # For GRUB menu items
    powerline-fonts
    powerline-symbols
  ];
  
  # Define wallpaper path
  wallpaperPath = ./assets/wallpapers/mountain_saturated_geometric_down.jpg;
in
{
  # Package management for this rice
  packages = ricePackages;

  # Fonts configuration
  fonts = {
    packages = ricePackages;
  };

  starship = {
    settings = {
        add_newline = false;
        line_break = {
          disabled = true;
        };
        format = "$username $directory$git_branch$character";
        #format = "$username| $directory$git_branch|$character";
        #format = "$username$hostname| $directory$git_branch|$character";
      
        username = {
          format = "[ $user ](bg:white fg:black bold)";
          style_user = "white";
          show_always = true;
        };

        hostname = {
          format = "[ $hostname ](bg:cyan fg:white bold)";
          style = "white";
          ssh_only = false;
        };

        character = {
          success_symbol = "[❯❯](bold white)";
          error_symbol = "[❯](bold red)";
          vimcmd_symbol = "[❯](bold green)";
        };

        buf = {
          symbol = " ";
        };
        c = {
          symbol = " ";
        };
        directory = {
          read_only = " 󰌾";
        };
        docker_context = {
          symbol = " ";
        };
        fossil_branch = {
          symbol = " ";
        };
        git_branch = {
          symbol = " ";
        };
        golang = {
          symbol = " ";
        };
        hg_branch = {
          symbol = " ";
        };
        hostname = {
          ssh_symbol = " ";
        };
        lua = {
          symbol = " ";
        };
        memory_usage = {
          symbol = "󰍛 ";
        };
        meson = {
          symbol = "󰔷 ";
        };
        nim = {
          symbol = "󰆥 ";
        };
        nix_shell = {
          symbol = " ";
        };
        nodejs = {
          symbol = " ";
        };
        ocaml = {
          symbol = " ";
        };
        package = {
          symbol = "󰏗 ";
        };
        python = {
          symbol = " ";
        };
        rust = {
          symbol = " ";
        };
        swift = {
          symbol = " ";
        };
        zig = {
          symbol = " ";
        };
      };
    };

  # Hyprland styling configuration
  hyprland = {
    decoration = {
      rounding = 15;
      blur = {
        enabled = true;
        size = 6;
        passes = 3;
        new_optimizations = true;
        ignore_opacity = true;
        xray = false;
        brightness = 0.8;
      };
      active_opacity = 0.85;
      inactive_opacity = 0.77;
      fullscreen_opacity = 1.0;
      shadow = {
        enabled = true;
        range = 30;
        render_power = 3;
        color = "0x66000000";
      };
    };

    # hl.layer_rule({ ... }) entries
    layer_rule = [
      #{ match.namespace = "waybar"; blur = true; }
    ];

    # hl.window_rule({ ... }) entries
    window_rule = [
      { match.class = "^(google-chrome-stable)$"; opacity = "0.9 0.7"; }
      { match.class = "^(thunar)$"; opacity = "0.70 0.68"; }
      { match.class = "(Neovide)"; opacity = "1.0 0.9"; }
      { match.title = "(Albert)"; dim_around = true; }
    ];

    # hl.curve(name, { type = "bezier", points = { {x1, y1}, {x2, y2} } })
    curve = [
      { _args = [ "linear" { type = "bezier"; points = [ [ 0 0 ] [ 1 1 ] ]; } ]; }
      { _args = [ "md3_standard" { type = "bezier"; points = [ [ 0.2 0 ] [ 0 1 ] ]; } ]; }
      { _args = [ "md3_decel" { type = "bezier"; points = [ [ 0.05 0.7 ] [ 0.1 1 ] ]; } ]; }
      { _args = [ "md3_accel" { type = "bezier"; points = [ [ 0.3 0 ] [ 0.8 0.15 ] ]; } ]; }
      { _args = [ "overshot" { type = "bezier"; points = [ [ 0.05 0.9 ] [ 0.1 1.1 ] ]; } ]; }
      { _args = [ "crazyshot" { type = "bezier"; points = [ [ 0.1 1.5 ] [ 0.76 0.92 ] ]; } ]; }
      { _args = [ "hyprnostretch" { type = "bezier"; points = [ [ 0.05 0.9 ] [ 0.1 1.0 ] ]; } ]; }
      { _args = [ "fluent_decel" { type = "bezier"; points = [ [ 0.1 1 ] [ 0 1 ] ]; } ]; }
      { _args = [ "easeInOutCirc" { type = "bezier"; points = [ [ 0.85 0 ] [ 0.15 1 ] ]; } ]; }
      { _args = [ "easeOutCirc" { type = "bezier"; points = [ [ 0 0.55 ] [ 0.45 1 ] ]; } ]; }
      { _args = [ "easeOutExpo" { type = "bezier"; points = [ [ 0.16 1 ] [ 0.3 1 ] ]; } ]; }
      { _args = [ "myBezier" { type = "bezier"; points = [ [ 0.05 0.9 ] [ 0.1 1.00 ] ]; } ]; }
      { _args = [ "easeInOutQuint" { type = "bezier"; points = [ [ 0.83 0 ] [ 0.17 1 ] ]; } ]; }
      { _args = [ "easeOutQuint" { type = "bezier"; points = [ [ 0.22 1 ] [ 0.36 1 ] ]; } ]; }
      { _args = [ "wind" { type = "bezier"; points = [ [ 0 0.5 ] [ 0.5 1.0 ] ]; } ]; }
      { _args = [ "winIn" { type = "bezier"; points = [ [ 0.1 1.1 ] [ 0.1 1.1 ] ]; } ]; }
      { _args = [ "winOut" { type = "bezier"; points = [ [ 0.3 (-0.3) ] [ 0 1 ] ]; } ]; }
    ];

    # hl.animation({ leaf, enabled, speed, bezier, style })
    animation = [
      { leaf = "windows"; enabled = true; speed = 3.5; bezier = "wind"; style = "slide"; }
      { leaf = "windowsIn"; enabled = true; speed = 6; bezier = "winIn"; style = "slide"; }
      { leaf = "windowsOut"; enabled = true; speed = 5; bezier = "winOut"; style = "slide"; }
      { leaf = "windowsMove"; enabled = true; speed = 2; bezier = "wind"; style = "slide"; }
      { leaf = "border"; enabled = true; speed = 10; bezier = "default"; }
      { leaf = "fade"; enabled = true; speed = 10; bezier = "easeOutQuint"; }
      { leaf = "fadeDim"; enabled = true; speed = 10; bezier = "easeOutQuint"; }
      { leaf = "fadeSwitch"; enabled = true; speed = 10; bezier = "easeOutQuint"; }
      { leaf = "fadeShadow"; enabled = true; speed = 10; bezier = "easeOutQuint"; }
      { leaf = "workspaces"; enabled = true; speed = 6.2831; bezier = "easeOutExpo"; style = "slide"; }
      #{ leaf = "workspaces"; enabled = true; speed = 3.1415; bezier = "easeOutCirc"; style = "slide"; }
      { leaf = "specialWorkspace"; enabled = true; speed = 3; bezier = "md3_decel"; style = "slidevert"; }
    ];

    general = {
      gaps_in = 6;
      gaps_out = 8;
      border_size = 0;
      layout = "dwindle";
      resize_on_border = true;
      col = {
        active_border = {
          colors = [
            "rgb(${config.stylix.base16Scheme.base08})"
            "rgb(${config.stylix.base16Scheme.base0C})"
          ];
          angle = 45;
        };
        inactive_border = "rgb(${config.stylix.base16Scheme.base01})";
      };
    };
  };
  # GDM Styling 
  gdm = {
    background = wallpaperPath;
  };  
  # Hyprlock styling configuration
  hyprlock = {
    settings = {
      general = {
        disable_loading_bar = true;
        grace = 0;
        hide_cursor = true;
        no_fade_in = false;
      };
      background = {
        blur_passes = 3;
        blur_size = 8;
        path = "${wallpaperPath}";
      };
      input-field = {
        size = variables.hyprlockInputSize;
        outline_thickness = 0;
        dots_size = 0.25; # Scale of input-field height, 0.2 - 0.8
        dots_spacing = 0.15; # Scale of dots' absolute size, 0.0 - 1.0
        dots_center = true;
        dots_rounding = -1; # -1 default circle, -2 follow input-field rounding
        dots_fade_time = 100;
        outer_color = "rgb(151515)";
        inner_color = "rgb(FFFFFF)";
        font_color = "${config.stylix.base16Scheme.base00}";
        fade_on_empty = true;
        fade_timeout = 1000; # Milliseconds before fade_on_empty is triggered.
        placeholder_text = "Password"; # Text rendered in the input box when it's empty.
        hide_input = false;
        rounding = 10; # -1 means complete rounding (circle/oval)
        check_color = "rgba(150, 150, 150, 0.5)";
        fail_color = "rgb(250, 250, 250)"; # if authentication failed, changes outer_color and fail message color
        fail_text = "Incorrect"; # can be set to empty
        fail_transition = 300; # transition time in ms between normal outer_color and fail_color
        capslock_color = -1;
        numlock_color = -1;
        bothlock_color = -1; # when both locks are active. -1 means don't change outer color (same for above)
        invert_numlock = false; # change color if numlock is off
        swap_font_color = false; # see below
        position = "0, -20";
        halign = "center";
        valign = "center";
        monitor = variables.hyprlockMonitor;
      };
    };
  };

  # Hyprpaper configuration
  hyprpaper = {
    settings = {
      wallpaper = [
        {
          monitor = "";
          # Interpolate the path directly (not via toString) so the wallpaper
          # is copied to its own store path and kept alive across GC.
          path = "${wallpaperPath}";
        }
      ];
    };
  };

  # Fastfetch styling configuration
  fastfetch = {
    settings = {
      display = {
        color = {
          keys = "35";
          output = "90";
        };
      };
      logo = {
        # Commented out previous logo configuration for later use
        #type = "kitty-direct";
        type = "chafa";
        source = ./assets/nix.png;
        height = 15;
        width = 34;
        padding = {
          top = 0;
          left = 2;
        };
      };
      modules = [
        "break"
        {
            type = "custom";
            format = "┌──────────────────── Hardware ────────────────────┐";
        }
        {
            type = "cpu";
            key = "│  ";
        }
        {
            type = "gpu";
            key = "│ 󰍛 ";
        }
        {
            type = "memory";
            key = "│ 󰑭 ";
        }
        {
            "type"= "disk";
            "key"= "│ 󰋊 ";
        }
        {
            type = "custom";
            format = "└──────────────────────────────────────────────────┘";
        }
        {
            type = "custom";
            format = "┌──────────────────── Software ────────────────────┐";
        }
        {
            type = "custom";
            format = " OS -> NixOS (axchi-style)";
        }
        {
            type = "kernel";
            key = "│ ├ ";
        }
        {
            type = "packages";
            key = "│ ├󰏖 ";
        }
        {
            type = "shell";
            key = "│ └ ";
        }
        {
            type = "custom";
            format = "└──────────────────────────────────────────────────┘";
        }
        {
            type = "command";
            key = " ";
            text = #bash
            ''
              # Calculate age of system in days
              birth_install=$(stat -c %W /)
              current=$(date +%s)
              delta=$((current - birth_install))
              delta_days=$((delta / 86400))
              echo "Uptime: $(awk '{printf "%d hours, %d minutes\n", int($1/3600), int(($1%3600)/60)}' /proc/uptime) | Age: $delta_days days"
            '';
        }
        "break"
      ];
    };
  };

  # Global styling configuration
  stylix = {
    image = wallpaperPath;
    enable = true;
    polarity = "dark";
    opacity.terminal = 0.95;
    base16Scheme = {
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
    #base16Scheme = {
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
    cursor = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Ice";
      size = 24;
    };
    fonts = {
      monospace = {
        package = pkgs.nerd-fonts.jetbrains-mono ;
        name = "JetBrainsMono Nerd Font Mono";
      };
      sansSerif = {
        package = pkgs.montserrat;
        name = "Montserrat";
      };
      serif = {
        package = pkgs.montserrat;
        name = "Montserrat";
      };
      sizes = {
        applications = 12;
        terminal = 13;
        desktop = 11;
        popups = 12;
      };
    };
  };

  # GTK Theme Configuration
  gtk = {
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    gtk3.extraConfig = {
      gtk-application-prefer-dark-theme = 1;
    };
    gtk4 = {
      theme = config.gtk.theme;
      extraConfig = {
        gtk-application-prefer-dark-theme = 1;
      };
    };
  };

  # Qt Theme Configuration
  qt = {
    enable = true;
    #platformTheme.name = "gtk4";
  };

  # Terminal styling
  terminal = {
    kitty = {
      settings = {
        window_padding_width = 4;
        tab_bar_style = "fade";
        tab_fade = 1;
        active_tab_font_style = "bold";
        inactive_tab_font_style = "bold";
      };
    };
    alacritty = {
      settings = {
        window = {
          opacity = 1.0;
          padding = {
            x = 4;
            y = 4;
          };
        };
        font = {
          normal = {
            family = "JetBrainsMono Nerd Font Mono";
            style = "Regular";
          };
          bold = {
            family = "JetBrainsMono Nerd Font Mono";
            style = "Bold";
          };
          italic = {
            family = "JetBrainsMono Nerd Font Mono";
            style = "Italic";
          };
          bold_italic = {
            family = "JetBrainsMono Nerd Font Mono";
            style = "Bold Italic";
          };
          size = 13;
        };
      };
    };
  };

  # GRUB theme configuration
  grub = {
    theme = lib.mkForce ./assets/grub/vimix;
    fontSize = 16;
    font = lib.mkForce ./assets/grub/vimix/terminus-16.pf2;  # Default font
  };
  waybarOpacity = 0.5;
  waybarNotificationColor = "#c8d8f5";  # very light pale blue

  # Albert launcher look & feel (consumed by config/albert.nix)
  albert.widgetsboxmodel = {
    alwaysOnTop = true;
    clearOnHide = false;
    clientShadow = true;
    disable_input_method = true;
    displayScrollbar = false;
    followCursor = true;
    hideOnFocusLoss = true;
    historySearch = true;
    quitOnClose = false;
    showCentered = true;
    systemShadow = true;

    action_item_padding = 6;
    action_item_selection_border_radius = 8;
    action_item_selection_border_width = 0;

    input_border_radius = 8;
    input_font_size = 18;
    input_padding = 5;

    itemCount = 5;

    result_item_horizontal_spacing = 6;
    result_item_icon_size = 39;
    result_item_padding = 6;
    result_item_selection_border_radius = 8;
    result_item_selection_border_width = 0;
    result_item_subtext_font_size = 8;
    result_item_text_font_size = 13;
    result_item_vertical_spacing = 2;

    window_border_radius = 6;
    window_border_width = 1;
    window_padding = 7;
    window_shadow_offset = 0;
    window_shadow_size = 30;
    window_spacing = 7;
    window_width = 640;
  };
} 
