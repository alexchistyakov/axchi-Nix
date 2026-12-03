{
  lib,
  username,
  host,
  config,
  pkgs,
  inputs,
  riceName,
  ...
}:

let
  variables = import ../hosts/${host}/variables.nix;
  inherit (variables)
    browser
    terminal
    extraMonitorSettings
    workspaceRules
    primaryMonitor
    startupApps
    keyboardLayout;
  rice = import ../rice { inherit lib config username pkgs variables riceName; };
  hyprlandPkgs = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system};
  dropdowns = import ../scripts/dropdowns.nix { inherit pkgs lib config rice; };
  modifier = "SUPER";

  # Hyprland >= 0.57 only reads a Lua config. home-manager renders every
  # `settings.<name>` entry as an `hl.<name>(...)` call; `_args` entries become
  # multi-argument calls and `mkLuaInline` values are emitted as raw Lua.
  lua = lib.generators.mkLuaInline;
  toLua = lib.generators.toLua { };

  # hl.bind(keys, dispatcher[, opts])
  bind = keys: dispatcher: { _args = [ keys (lua dispatcher) ]; };
  bindWith = opts: keys: dispatcher: { _args = [ keys (lua dispatcher) opts ]; };
  mouseBind = bindWith { mouse = true; };

  exec = cmd: "hl.dsp.exec_cmd(${toLua cmd})";
  focusWorkspace = ws: "hl.dsp.focus({ workspace = ${toLua ws} })";
  moveToWorkspace = ws: "hl.dsp.window.move({ workspace = ${toLua ws} })";
  focusDir = dir: "hl.dsp.focus({ direction = ${toLua dir} })";
  moveDir = dir: "hl.dsp.window.move({ direction = ${toLua dir} })";

  mod = keys: "${modifier} + ${keys}";

  # swayosd draws on every monitor unless told which one, so every OSD goes
  # through here instead of swayosd's libinput backend (which can't pick one).
  osd = args: ''
    function()
      local m = hl.get_monitor_at_cursor()
      local monitor = m ~= nil and (" --monitor " .. m.name) or ""
      hl.dispatch(hl.dsp.exec_cmd("swayosd-client" .. monitor .. " ${args}"))
    end'';

  osdKeys = {
    XF86AudioRaiseVolume = "--output-volume +5";
    XF86AudioLowerVolume = "--output-volume -5";
    XF86AudioMute = "--output-volume mute-toggle";
    XF86MonBrightnessDown = "--brightness -5";
    XF86MonBrightnessUp = "--brightness +5";
  };

  # The client reads the LED, which only flips once the key is down, so these
  # fire on release. An active lock counts as a held modifier, hence ignore_mods.
  osdLockKeys = {
    Caps_Lock = "--caps-lock";
    Num_Lock = "--num-lock";
    Scroll_Lock = "--scroll-lock";
  };

  # hl.env(name, value)
  env = name: value: { _args = [ name value ]; };

  # Window-rule move/size expressions are evaluated with muParser, so the old
  # `70% 5%` and `onscreen cursor` shorthands become arithmetic over
  # monitor_w/h, window_w/h and cursor_x/y. Each axis must not contain spaces.
  atCursorOnscreen = "min(max(cursor_x,0),monitor_w-window_w) min(max(cursor_y,0),monitor_h-window_h)";

  workspaceKeys = [ "1" "2" "3" "4" "5" "6" "7" "8" "9" "0" ];
  workspaceOf = key: if key == "0" then 10 else lib.toInt key;
  directionKeys = {
    left = "left";
    right = "right";
    up = "up";
    down = "down";
    h = "left";
    l = "right";
    k = "up";
    j = "down";
  };
in
with lib;
{
  wayland.windowManager.hyprland = lib.mkForce {
    enable = true;
    # Same builds as programs.hyprland, so hyprctl on PATH and the portal match
    # the running compositor instead of nixpkgs' release.
    package = hyprlandPkgs.hyprland;
    portalPackage = hyprlandPkgs.xdg-desktop-portal-hyprland;
    xwayland.enable = true;
    systemd = {
      enable = true;
      # Imported before hyprland-session.target starts, so its services see the full session env.
      variables = [ "--all" ];
    };
    configType = "lua";

    settings = {
      # Environment variables
      env = [
        (env "NIXOS_OZONE_WL" "1")
        (env "NIXPKGS_ALLOW_UNFREE" "1")
        #(env "LIBVA_DRIVER_NAME" "nvidia")
        (env "XDG_SESSION_TYPE" "wayland")
        #(env "GBM_BACKEND" "nvidia-drm")
        (env "NVD_BACKEND" "direct")
        #(env "__GLX_VENDOR_LIBRARY_NAME" "nvidia")
        (env "__GL_GSYNC_ALLOWED" "1")
        (env "__GL_VRR_ALLOWED" "1")
        (env "XCURSOR_SIZE" "24")
        (env "XDG_CURRENT_DESKTOP" "Hyprland")
        (env "GDK_BACKEND" "wayland,x11")
        (env "CLUTTER_BACKEND" "wayland")
        (env "QT_QPA_PLATFORM" "wayland;xcb")
        (env "QT_WAYLAND_DISABLE_WINDOWDECORATION" "1")
        (env "QT_AUTO_SCREEN_SCALE_FACTOR" "1")
        (env "SDL_VIDEODRIVER" "wayland")
        (env "ELECTRON_OZONE_PLATFORM_HINT" "auto")
        (env "MOZ_ENABLE_WAYLAND" "1")
        (env "__GL_THREADED_OPTIMIZATIONS" "1")
      ];

      on = [
      # Startup commands (replaces exec-once)
      {
        _args = [
          "hyprland.start"
          (lua ''
            function()
              -- Focusing a monitor leaves the pointer where it was, and hypr-session's
              -- prompt opens on the monitor under the pointer, so warp it too.
              local primary = hl.get_monitor(${toLua primaryMonitor})
              if primary ~= nil then
                -- width/height are the unrotated mode size
                local w, h = primary.width / primary.scale, primary.height / primary.scale
                if primary.transform % 2 == 1 then w, h = h, w end
                hl.dispatch(hl.dsp.focus({ monitor = ${toLua primaryMonitor} }))
                hl.dispatch(hl.dsp.cursor.move({ x = primary.x + w / 2, y = primary.y + h / 2 }))
              end
              hl.exec_cmd("hyprlock")
              hl.exec_cmd("waybar")
              hl.exec_cmd("dunst")
              hl.exec_cmd("nm-applet --indicator")
              hl.exec_cmd("albert")
              hl.exec_cmd("departure daemon")
              hl.exec_cmd("fix-monitor-transforms")
              ${concatMapStrings (cmd: "hl.exec_cmd(${toLua cmd})\n") startupApps}
            end'')
        ];
      }
      # A window mapped straight onto a hidden workspace isn't marked suspended
      # until it moves, so dropdowns open on a boot workspace and move from there.
      {
        _args = [
          "window.open"
          (lua ''
            function(w)
              local parked = ${toLua (listToAttrs (map (d: nameValuePair d.class "special:${d.name}") dropdowns))}
              local target = parked[w.class]
              if target ~= nil then
                hl.dispatch(hl.dsp.window.move({ window = "address:" .. w.address, workspace = target, follow = false }))
              end
            end'')
        ];
      }
      ];

      # Monitor configuration
      monitor = extraMonitorSettings;
      workspace_rule = workspaceRules;

      config = {
        general = rice.hyprland.general;
        decoration = rice.hyprland.decoration;
        animations.enabled = true;

        input = {
          kb_layout = keyboardLayout;
          kb_options = "grp:alt_shift_toggle,caps:super";
          follow_mouse = 1;
          touchpad = {
            natural_scroll = false;
            disable_while_typing = true;
            scroll_factor = 0.6;
          };
          sensitivity = 0.9;
          accel_profile = "flat";
        };

        cursor = {
          no_hardware_cursors = false;
          use_cpu_buffer = true;
        };

        xwayland = {
          force_zero_scaling = false;
          use_nearest_neighbor = true;
        };

        misc = {
          initial_workspace_tracking = 0;
          mouse_move_enables_dpms = true;
          key_press_enables_dpms = true;
          disable_splash_rendering = true;
          disable_hyprland_logo = true;
          vrr = 1;
        };
      };

      curve = rice.hyprland.curve;
      animation = rice.hyprland.animation;

      window_rule = rice.hyprland.window_rule ++ [
        { match.class = "^(nm-connection-editor)$"; float = true; }
        { match.class = "^(swayimg)$"; float = true; }
        { match.class = "^(vlc)$"; float = true; }
        { match.class = "^(Viewnior)$"; float = true; }
        { match.class = "^(nwg-look)$"; float = true; }
        { match.class = "^(qt5ct)$"; float = true; }
        { match.class = "^(mpv)$"; float = true; }
        { match.class = "^(zoom)$"; float = true; }
        # hypr-session centers and sizes it on the focused monitor once it maps.
        {
          match.class = "^(hypr-session-prompt)$";
          float = true;
          dim_around = true;
        }
        {
          match = { class = "^(Vncviewer)$"; title = "^(TigerVNC)$"; };
          float = true;
          dim_around = true;
          center = true;
          stay_focused = true;
        }
        {
          match.title = "(VNC authentication)";
          dim_around = true;
          center = true;
          stay_focused = true;
        }
        {
          match = { class = "^(steam)$"; title = "^()$"; };
          stay_focused = true;
          min_size = "1 1";
        }
        { match.title = "(Albert)"; xray = true; no_dim = true; }
        { match.title = "^(Albert)$"; no_shadow = true; }
        # Only cliphist-pick runs wofi as a normal window; the rest stay layer surfaces.
        {
          match.class = "^(wofi)$";
          float = true;
          center = true;
          dim_around = true;
          xray = true;
          no_dim = true;
          rounding = rice.albert.widgetsboxmodel.window_border_radius;
        }
        {
          match = { class = "^(.virt-manager-wrapped)$"; title = "^(Virtual Machine Manager)$"; };
          float = true;
          size = "516 449";
          move = "monitor_w*0.41 40";
        }
        {
          match = { class = "^(virt-viewer)$"; title = "^(MicroWin11 on QEMU/KVM)$"; };
          fullscreen = true;
        }
        # Fix for app popups to stay at cursor
        { match.class = "^(xdg-desktop-portal)$"; move = atCursorOnscreen; }
        { match.class = "^(xdg-desktop-portal-gtk)$"; move = atCursorOnscreen; }
        { match.class = "^(.*?)(.exe)$"; move = atCursorOnscreen; }
      ]
      ++ map (d: {
        match.class = "^(${escapeRegex d.class})$";
        float = true;
        workspace = "special:${d.name}-boot silent";
      }) dropdowns;

      layer_rule = rice.hyprland.layer_rule ++ [
        #{ match.namespace = "waybar"; blur = true; }
        {
          match.namespace = "notifications";
          animation = "slidefade 80%";
          blur = true;
          ignore_alpha = 0.5;
        }
        {
          match.namespace = "departure";
          blur = true;
          ignore_alpha = 0.5;
        }
        #{ match.namespace = "notifications"; xray = true; }
      ];

      # Gestures
      # 2-finger drag = move active window (mirrors SUPER + left-click drag).
      # 3-finger drag = resize active window (mirrors SUPER + right-click drag).
      gesture = [
        { fingers = 4; direction = "horizontal"; action = "workspace"; }
        { fingers = 2; direction = "swipe"; action = "move"; }
        { fingers = 3; direction = "swipe"; action = "resize"; }
      ];

      # Keybinds
      bind = [
        (bind (mod "Return") (exec terminal))
        (bind (mod "SPACE") (exec "albert toggle"))
        (bind (mod "SHIFT + W") (exec "web-search"))
        (bind (mod "W") ''
          function()
            hl.dispatch(${focusWorkspace "empty"})
            hl.dispatch(${exec "virt-viewer -f -c qemu:///system MicroWin11"})
          end'')
        (bind (mod "ALT + W") (exec "wallsetter"))
        (bind (mod "SHIFT + N") (moveToWorkspace "empty"))
        (bind (mod "B") (exec browser))
        (bind (mod "S") (exec "screenshootin"))
        (bind (mod "D") (exec "discord"))
        (bind (mod "O") (exec "obs"))
        (bind (mod "C") (exec "hyprpicker -a"))
        (bind (mod "G") (exec "gimp"))
        (bind (mod "Z") (exec "steam"))
        (bind (mod "SHIFT + G") (exec "godot4"))
        (bind (mod "SHIFT + escape") (exec "departure toggle"))
        (bind (mod "E") (exec "thunar"))
        (bind (mod "M") (exec "spotify"))
        (bind (mod "V") (exec "vncviewer"))
        (bind (mod "SHIFT + V") (exec "cliphist-pick"))
        # Resurfaced notifications have no timeout (sticky_history); Escape still reaches the focused app.
        (bindWith { non_consuming = true; } "escape" (exec "dunstctl close-all"))
        # Dropdown apps are kept running, so hide them instead of closing them
        (bind (mod "Q") ''
          function()
            local dropdowns = ${toLua (listToAttrs (map (d: nameValuePair d.class "${d.name}-dropdown") dropdowns))}
            local w = hl.get_active_window()
            if w ~= nil and dropdowns[w.class] ~= nil then
              hl.dispatch(hl.dsp.exec_cmd(dropdowns[w.class]))
            else
              hl.dispatch(hl.dsp.window.close())
            end
          end'')
        (bind (mod "P") "hl.dsp.window.pseudo()")
        (bind (mod "SHIFT + J") ''hl.dsp.layout("togglesplit")'')
        (bind (mod "F") "hl.dsp.window.fullscreen()")
        (bind (mod "T") "hl.dsp.window.float()")
        (bind (mod "SHIFT + C") "hl.dsp.exit()")
      ]
      # Move / focus windows with arrows and vim keys
      ++ mapAttrsToList (key: dir: bind (mod "SHIFT + ${key}") (moveDir dir)) directionKeys
      ++ mapAttrsToList (key: dir: bind (mod key) (focusDir dir)) directionKeys
      # Switch to / move to workspaces 1-10
      ++ map (key: bind (mod key) (focusWorkspace (workspaceOf key))) workspaceKeys
      ++ map (key: bind (mod "SHIFT + ${key}") (moveToWorkspace (workspaceOf key))) workspaceKeys
      ++ [
        (bind (mod "SHIFT + SPACE") (moveToWorkspace "special"))
        (bind (mod "CONTROL + right") (focusWorkspace "e+1"))
        (bind (mod "CONTROL + left") (focusWorkspace "e-1"))
        (bind (mod "mouse_down") (focusWorkspace "e+1"))
        (bind (mod "mouse_up") (focusWorkspace "e-1"))
        (bind (mod "TAB") (focusWorkspace "m+1"))
        (bind (mod "SHIFT + Tab") (focusWorkspace "m-1"))
        (bind (mod "N") (focusWorkspace "empty"))
        (bind (mod "ALT + N") (exec "new-workspace-on-monitor"))
        (bind (mod "ALT + SHIFT + N") (exec "move-to-empty-workspace"))
        (bind (mod "ALT + SHIFT + Return") (exec "scatter-app-windows"))
        (bind (mod "ALT + SHIFT + SPACE") (exec "scatter-app-to-empty-monitors"))
        (bind "ALT + Tab" ''
          function()
            hl.dispatch(hl.dsp.window.cycle_next())
            hl.dispatch(hl.dsp.window.bring_to_top())
          end'')
        (bind "XF86AudioPlay" (exec "playerctl play-pause"))
        (bind "XF86AudioPause" (exec "playerctl play-pause"))
        (bind "XF86AudioNext" (exec "playerctl next"))
        (bind "XF86AudioPrev" (exec "playerctl previous"))

        # Mouse binds (replaces bindm)
        (mouseBind (mod "mouse:272") "hl.dsp.window.drag()")
        (mouseBind (mod "mouse:273") "hl.dsp.window.resize()")
      ]
      ++ mapAttrsToList (key: args: bind key (osd args)) osdKeys
      ++ mapAttrsToList (key: args: bindWith {
        release = true;
        ignore_mods = true;
        non_consuming = true;
      } key (osd args)) osdLockKeys;
    };
  };

  home.packages = map (d: d.package) dropdowns;

  systemd.user.services = listToAttrs (map (d: nameValuePair "dropdown-${d.name}" {
    Unit = {
      Description = "${d.name} dropdown";
      PartOf = [ config.wayland.systemd.target ];
      After = [ config.wayland.systemd.target ];
    };
    Service = {
      ExecStart = d.command;
      Restart = "always";
      RestartSec = 1;
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  }) dropdowns);

  services.hyprpaper = {
    enable = true;
    settings = lib.mkForce rice.hyprpaper.settings;
  };

  programs.hyprlock = {
    enable = true;
    settings = lib.mkForce rice.hyprlock.settings;
  };
}
