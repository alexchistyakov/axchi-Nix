{
  lib,
  username,
  config,
  pkgs,
  host,
  inputs,
  riceName,
  ...
}:
let
  variables = import ../../hosts/${host}/variables.nix;
  rice = import ../../rice { inherit lib config username pkgs variables riceName; };

  departure = pkgs.rustPlatform.buildRustPackage rec {
    pname = "departure";
    version = "0.1.0";

    src = inputs.departure;

    cargoHash = "sha256-E0adax+V1e6bmx5TYTCNHPo60r+cYE4QOLXB10lfalo=";

    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [
      pkgs.gtk4
      pkgs.gtk4-layer-shell
    ];

    meta = {
      description = "Flexible Wayland logout menu with Material You theming";
      homepage = "https://github.com/mpalatsi/departure";
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
      mainProgram = "departure";
    };
  };
in
{
  environment.systemPackages =
    rice.packages
    ++ (with pkgs; [
      vim
      wget
      killall
      eza
      git
      cmatrix
      lolcat
      htop
      lxqt.lxqt-policykit
      lm_sensors
      unzip
      unrar
      libnotify
      v4l-utils
      ydotool
      duf
      ncdu
      wl-clipboard
      pciutils
      ffmpeg
      socat
      cowsay
      ripgrep
      lshw
      bat
      pkg-config
      meson
      hyprpicker
      ninja
      brightnessctl
      swappy
      appimage-run
      networkmanagerapplet
      yad
      inxi
      playerctl
      nh
      nixfmt
      discord
      grim
      slurp
      file-roller
      imv
      mpv
      gimp
      pavucontrol
      tree
      spotify
      neovide
      albert
      code-cursor
      google-chrome
      fish
      tigervnc
      hyprpaper
      hyprlang
      conda
      alacritty
      papirus-icon-theme
      guestfs-tools
      telegram-desktop
      nodejs
      kdePackages.kolourpaint
      solaar
      mission-center
      godot
      zoom
      slack
      audacity
      zip
      graphviz
      libreoffice
      freerdp
      remmina
      gnumake
      awscli2
      azure-cli
      uv
      openrgb-with-all-plugins
      databricks-cli
      claude-code
      departure
      bitwig-studio
      cargo
      rustc
    ]);
}
