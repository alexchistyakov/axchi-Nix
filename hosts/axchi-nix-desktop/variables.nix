rec {
  # Git Configuration ( For Pulling Software Repos )
  gitUsername = "alex_chistyakov";
  gitEmail = "ax.chistyakov@gmail.com";

  # Hyprland Settings
  # Matched by monitor serial rather than connector name: the GPU hands out
  # DP-1/DP-2/DP-3/HDMI-A-1 in a different order across reboots, which
  # otherwise swaps the rotated and landscape configs onto the wrong panels.
  # Each entry becomes an hl.monitor({ ... }) call.
  extraMonitorSettings = [
    # Center, primary
    { output = "desc:Samsung Electric Company Odyssey G8 HCNX101674"; mode = "3840x2160@240"; position = "0x1080"; scale = 1; transform = 0; }
    # Above center
    { output = "desc:Samsung Electric Company C32R50x H1AK500000"; mode = "1920x1080@60"; position = "960x0"; scale = 1; transform = 0; }
    # Left, portrait
    { output = "desc:Samsung Electric Company LF27T450F HCNY201361"; mode = "1920x1080@60"; position = "-1080x1201"; scale = 1; transform = 3; }
    # Right, portrait
    { output = "desc:Samsung Electric Company LF27T35 HCNRA17146"; mode = "1920x1080@60"; position = "3840x1201"; scale = 1; transform = 1; }
  ];

  # Focused (with the cursor) at login
  primaryMonitor = "desc:Samsung Electric Company Odyssey G8 HCNX101674";

  # Each entry becomes an hl.workspace_rule({ ... }) call.
  workspaceRules = [
    { workspace = "1"; monitor = "desc:Samsung Electric Company LF27T450F HCNY201361"; default = true; }
    { workspace = "2"; monitor = "desc:Samsung Electric Company Odyssey G8 HCNX101674"; default = true; }
    { workspace = "3"; monitor = "desc:Samsung Electric Company C32R50x H1AK500000"; default = true; }
    { workspace = "4"; monitor = "desc:Samsung Electric Company LF27T35 HCNRA17146"; default = true; }
    { workspace = "5"; monitor = "desc:Samsung Electric Company Odyssey G8 HCNX101674"; }
    { workspace = "6"; monitor = "desc:Samsung Electric Company Odyssey G8 HCNX101674"; }
  ];

  # Run once after login, after the base session services.
  # Restores the last saved session (falling back to work-setup) and keeps saving it.
  startupApps = [ "hypr-session autostart work-setup" ];

  # Waybar Settings
  clock24h = false;

  # Program Options
  browser = "google-chrome-stable --disable-features=WaylandWpColorManagerV1"; # Set Default Browser (google-chrome-stable for google-chrome)
  terminal = "alacritty"; # Set Default System Terminal
  keyboardLayout = "us";
  displayBattery = false;

  # Hyprlock Settings
  hyprlockInputSize = "250, 50"; # Standard input field size
  hyprlockMonitor = primaryMonitor;
}
