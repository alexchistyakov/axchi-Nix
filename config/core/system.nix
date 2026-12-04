{
  lib,
  username,
  config,
  pkgs,
  host,
  inputs,
  options,
  riceName,
  ...
}:
let
  variables = import ../../hosts/${host}/variables.nix;
  inherit (variables) keyboardLayout gitUsername;
  rice = import ../../rice { inherit lib config username pkgs variables riceName; };
in
{
  imports = [
    ./programs.nix
    ./packages.nix
    ../../modules/amd-drivers.nix
    ../../modules/nvidia-drivers.nix
    ../../modules/nvidia-prime-drivers.nix
    ../../modules/intel-drivers.nix
    ../../modules/vm-guest-services.nix
    ../../modules/local-hardware-clock.nix
    ../../modules/azure-vpn-client.nix
  ];

  nixpkgs.config.cudaSupport = true;
  nixpkgs.config.allowUnfree = true;

  boot = {
    kernelPackages = pkgs.linuxPackages_zen;
    consoleLogLevel = 3;
    kernelModules = [
      "v4l2loopback"
    ];
    kernelParams = [
      "quiet"
      "loglevel=3"
    ];
    extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];
    plymouth.enable = false;
    kernel.sysctl = {
      "vm.max_map_count" = 2147483642;
    };
    loader = {
      timeout = -1;
      grub = {
        enable = true;
        device = "nodev";
        useOSProber = true;
        efiSupport = true;
        theme = rice.grub.theme;
        # Comma-separated with no spaces — GRUB fails to parse the mode list
        # otherwise and falls back to the firmware's native (4K) mode, which
        # the 1080p top screen can't display.
        gfxmodeEfi = "1920x1080,auto";
        font = rice.grub.font;
        fontSize = rice.grub.fontSize;
      };
      efi.canTouchEfiVariables = true;
    };
    tmp = {
      useTmpfs = true;
      tmpfsSize = "50%";
    };
    binfmt.registrations.appimage = {
      wrapInterpreterInShell = false;
      interpreter = "${pkgs.appimage-run}/bin/appimage-run";
      recognitionType = "magic";
      offset = 0;
      mask = ''\xff\xff\xff\xff\x00\x00\x00\x00\xff\xff\xff'';
      magicOrExtension = ''\x7fELF....AI\x02'';
    };
  };

  stylix = rice.stylix;

  vm.guest-services.enable = false;
  local.hardware-clock.enable = false;

  networking.networkmanager.enable = true;
  networking.hostName = host;
  networking.timeServers = options.networking.timeServers.default ++ [ "pool.ntp.org" ];

  time.timeZone = "America/Denver";

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  users.mutableUsers = true;
  users.users.${username} = {
    homeMode = "755";
    isNormalUser = true;
    description = gitUsername;
    extraGroups = [
      "networkmanager"
      "wheel"
      "libvirtd"
      "scanner"
      "lp"
      "video"
      "gdm"
      "gamemode"
    ];
    shell = pkgs.bash;
    ignoreShellProgramCheck = true;
  };

  # At boot the dconf step runs on a throwaway bus with no XDG_RUNTIME_DIR, so GIO
  # starts gvfs there and its FUSE daemon mounts ~/.gvfs, then dies with the bus and
  # leaves a dead mount that breaks file managers ("Connection refused").
  systemd.services."home-manager-${username}".environment.GIO_USE_VFS = "local";

  environment.variables = {
    AXCHIOS_VERSION = "0.0.1";
    AXCHIOS = "true";
    NIXOS_OZONE_WL = "1";
  };

  # The Hyprland module adds its own portal and portals.conf
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  };

  services = {
    xserver = {
      enable = true;
      xkb = {
        layout = "${keyboardLayout}";
        variant = "";
      };
    };
    displayManager = {
      autoLogin = {
        enable = true;
        user = "${username}";
      };
      defaultSession = "hyprland";
    };
    smartd = {
      enable = false;
      autodetect = true;
    };
    libinput.enable = true;
    fstrim.enable = true;
    gvfs.enable = true;
    openssh.enable = true;
    flatpak.enable = false;
    printing = {
      enable = true;
      drivers = [
      ];
    };
    gnome.gnome-keyring.enable = true;
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
    ipp-usb.enable = true;
    syncthing = {
      enable = false;
      user = "${username}";
      dataDir = "/home/${username}";
      configDir = "/home/${username}/.config/syncthing";
    };
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
    pulseaudio.enable = false;
    rpcbind.enable = false;
    nfs.server.enable = false;
    mysql = {
      enable = true;
      package = pkgs.mariadb;
    };
    blueman.enable = true;
    tailscale.enable = true;
    # Lets the video group write backlight brightness for swayosd
    udev.packages = [ pkgs.swayosd ];
  };

  hardware = {
    sane = {
      enable = true;
      extraBackends = [ pkgs.sane-airscan ];
      disabledDefaultBackends = [ "escl" ];
    };
    bluetooth = {
      enable = true;
      powerOnBoot = true;
    };
    graphics = {
      enable = true;
      enable32Bit = true;
    };
  };

  # Neither host has disk swap; oomd needs a slice to watch or it never acts
  zramSwap.enable = true;
  systemd.oomd.enableUserSlices = true;

  security.rtkit.enable = true;
  security.polkit.enable = true;
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (
        subject.isInGroup("users")
          && (
            action.id == "org.freedesktop.login1.reboot" ||
            action.id == "org.freedesktop.login1.reboot-multiple-sessions" ||
            action.id == "org.freedesktop.login1.power-off" ||
            action.id == "org.freedesktop.login1.power-off-multiple-sessions"
          )
        )
      {
        return polkit.Result.YES;
      }
    })
  '';
  # hyprlock authenticates against /etc/pam.d/hyprlock
  security.pam.services.hyprlock = { };

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      substituters = [ "https://hyprland.cachix.org" ];
      trusted-public-keys = [ "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc=" ];
      cores = 0;
      max-jobs = "auto";
    };
    # Scheduled instead of auto-optimise-store, which hardlinks during every build
    optimise.automatic = true;
  };

  console.keyMap = "${keyboardLayout}";

  system.stateVersion = "23.11";
}
