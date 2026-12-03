rec {
  # Git Configuration ( For Pulling Software Repos )
  gitUsername = "alex_chistyakov";
  gitEmail = "ax.chistyakov@gmail.com";

  # Hyprland Settings
  # Each entry becomes an hl.monitor({ ... }) call.
  extraMonitorSettings = [
    { output = "eDP-1"; mode = "3840x2400@59.99"; position = "0x1080"; scale = 1.333333; }
  ];

  # Focused (with the cursor) at login
  primaryMonitor = "eDP-1";

  # Each entry becomes an hl.workspace_rule({ ... }) call.
  workspaceRules = [ ];

  # Run once after login, after the base session services
  startupApps = [ ];

  # Waybar Settings
  clock24h = false;

  # Program Options
  browser = "google-chrome-stable"; # Set Default Browser (google-chrome-stable for google-chrome)
  terminal = "alacritty"; # Set Default System Terminal
  keyboardLayout = "us";
  displayBattery = true;

  # Hyprlock Settings
  hyprlockInputSize = "350, 60"; # Larger input field for laptop's high DPI screen
  hyprlockMonitor = primaryMonitor;
}
