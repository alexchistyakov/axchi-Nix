{
  pkgs,
  username,
  config,
  lib,
  host,
  inputs,
  riceName,
  ...
}:
let
  variables = import ../../hosts/${host}/variables.nix;
  inherit (variables) gitUsername gitEmail;
  rice = import ../../rice { inherit lib config username pkgs variables riceName; };
  sleepMode = import ../../scripts/sleep-mode.nix { inherit pkgs; };
  wakeMode = import ../../scripts/wake-mode.nix { inherit pkgs; };
  lockCmd = "${pkgs.procps}/bin/pidof hyprlock || ${lib.getExe config.programs.hyprlock.package}";
in
{
  # Home Manager Settings
  home.username = "${username}";
  home.homeDirectory = "/home/${username}";
  home.stateVersion = "23.11";

  programs.starship.settings = rice.starship.settings;

  # Import Program Configurations
  imports = [
    #inputs.hyprland.nixosModules.default
    ../fastfetch
    ../hypr.nix
    ../neovim.nix
    ../dunst.nix
    ../terminal.nix
    ../waybar.nix
    ../departure.nix
    ../albert.nix
    ../swayosd.nix
  ];

  programs.swappy = {
    enable = true;
    settings.Default = {
      save_dir = "/home/${username}/Pictures/Screenshots";
      save_filename_format = "swappy-%Y%m%d-%H%M%S.png";
      show_panel = false;
      line_size = 5;
      text_size = 20;
      text_font = "Ubuntu";
      paint_mode = "brush";
      early_exit = true;
      fill_shape = false;
    };
  };

  # Install & Configure Git
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "${gitUsername}";
        email = "${gitEmail}";
      };
    };
  };

  # Create XDG Dirs
  xdg = {
    userDirs = {
      enable = true;
      createDirectories = true;
      setSessionVariables = true;
    };
  };

  dconf.settings = {
    "org/virt-manager/virt-manager/connections" = {
      autoconnect = [ "qemu:///system" ];
      uris = [ "qemu:///system" ];
    };
  };

  # Enable Qt (styling is handled in rice)
  gtk = lib.mkForce rice.gtk;
  qt = lib.mkForce rice.qt;


  # Scripts
  home.packages = [
    (import ../../scripts/squirtle.nix { inherit pkgs; })
    (import ../../scripts/wallsetter.nix { inherit pkgs; })
    (import ../../scripts/web-search.nix { inherit pkgs; })
    (import ../../scripts/screenshootin.nix { inherit pkgs; })
    sleepMode
    wakeMode
    (import ../../scripts/cliphist-pick.nix {
      inherit pkgs;
      cliphist = config.services.cliphist.package;
      albert = rice.albert.widgetsboxmodel;
    })
    (import ../../scripts/move-to-empty-workspace.nix { inherit pkgs; })
    (import ../../scripts/new-workspace-on-monitor.nix { inherit pkgs; })
    (import ../../scripts/fix-monitor-transforms.nix { inherit pkgs; })
    (import ../../scripts/scatter-app-windows.nix { inherit pkgs; })
    (import ../../scripts/scatter-app-to-empty-monitors.nix { inherit pkgs; })
    (import ../../scripts/hypr-session.nix {
      inherit pkgs;
      inherit (variables) browser;
      ignoredClasses = map (d: d.class) (import ../../scripts/dropdowns.nix { inherit pkgs lib config rice; });
    })
  ];

  services = {
    hypridle = {
      enable = true;
      settings = {
        general = {
          after_sleep_cmd = lib.getExe wakeMode;
          ignore_dbus_inhibit = false;
          lock_cmd = lockCmd;
          };
        listener = [
          {
            timeout = 900;
            on-timeout = lockCmd;
          }
          {
            timeout = 1200;
            on-timeout = lib.getExe sleepMode;
            on-resume = lib.getExe wakeMode;
          }
        ];
      };
    };
    cliphist = {
      enable = true;
      allowImages = true;
    };
    hyprpolkitagent.enable = true;
  };

  programs = {
    gh.enable = true;
    btop = {
      enable = true;
      settings = {
        vim_keys = true;
      };
    };
    home-manager.enable = true;
  };

  # The NixOS-level stylix target already themes fish for every user.
  stylix.targets.fish.enable = false;
  # Rofi is not enabled; stylix's rofi module still sets the renamed programs.rofi.font.
  stylix.targets.rofi.enable = false;
} 
