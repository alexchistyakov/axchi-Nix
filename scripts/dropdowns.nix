{ pkgs, lib, config, rice }:

# Apps that drop down below the bar, centered on the cursor (the waybar module
# that was clicked). Each runs as a systemd user service (dropdown-<name>) that
# a window rule parks on a hidden special workspace, so opening is instant and
# an app that quits comes back hidden; `<name>-dropdown` toggles it. It slides and fades out from under the bar on show, and back under it on
# hide.
let
  scheme = config.stylix.base16Scheme;
  hex = base: "#${scheme.${base}}";

  terminalConfig = (pkgs.formats.toml { }).generate "dropdown-alacritty.toml" (
    lib.recursiveUpdate rice.terminal.alacritty.settings {
      env.TERM = "alacritty-direct";
      window.opacity = 1.0;
      colors = {
        primary = {
          background = hex "base00";
          foreground = hex "base05";
        };
        normal = {
          black = hex "base00";
          red = hex "base08";
          green = hex "base0B";
          yellow = hex "base0A";
          blue = hex "base0D";
          magenta = hex "base0E";
          cyan = hex "base0C";
          white = hex "base05";
        };
        bright = {
          black = hex "base03";
          red = hex "base08";
          green = hex "base0B";
          yellow = hex "base0A";
          blue = hex "base0D";
          magenta = hex "base0E";
          cyan = hex "base0C";
          white = hex "base07";
        };
      };
    }
  );
  inTerminal = class: command:
    "${lib.getExe config.programs.alacritty.package} --config-file ${terminalConfig} --class ${class} -e ${command}";

  # newt only takes palette names, which the terminal above maps to the rice
  nmtui = pkgs.writeShellScript "nmtui-rice" ''
    export NEWT_COLORS='root=lightgray,black;border=blue,black;window=lightgray,black;shadow=black,black;title=blue,black;button=black,blue;actbutton=black,cyan;compactbutton=lightgray,black;checkbox=lightgray,black;actcheckbox=black,blue;entry=white,gray;disentry=gray,black;label=lightgray,black;listbox=lightgray,black;actlistbox=black,blue;sellistbox=black,cyan;actsellistbox=black,cyan;textbox=lightgray,black;acttextbox=black,blue;emptyscale=,gray;fullscale=,blue;helpline=lightgray,black;roottext=lightgray,black'
    exec ${pkgs.networkmanager}/bin/nmtui
  '';

  mkDropdown = { name, class, command, width, height }: {
    inherit name class command;
    package = pkgs.writeShellScriptBin "${name}-dropdown" ''
      set -uo pipefail

      JQ=${pkgs.jq}/bin/jq
      CLASS=${lib.escapeShellArg class}
      HIDDEN="special:${name}"
      W=${toString width}
      H=${toString height}
      GAP=8
      # The window's opacity follows the fadeSwitch animation; by then it's close
      # enough to transparent that parking it on the hidden workspace isn't visible.
      HIDE_DELAY=0.3
      # no_anim is read when animations tick, not when a dispatcher runs, so a snap
      # needs a tick to pass before animations are turned back on.
      TICK=0.02

      find_window() {
        hyprctl clients -j | $JQ -c --arg c "$CLASS" 'first(.[] | select(.class == $c)) // empty'
      }

      # One IPC call, so every dispatcher lands in the same frame.
      dispatch() {
        hyprctl eval "$(printf 'hl.dispatch(%s)\n' "$@")" >/dev/null
      }
      prop() {
        printf 'hl.dsp.window.set_prop({ window = "address:%s", prop = "%s", value = "%s" })' "$addr" "$1" "$2"
      }
      place() {
        printf 'hl.dsp.window.move({ window = "address:%s", x = %d, y = %d, relative = false })' "$addr" "$1" "$2"
      }
      move_to_ws() {
        printf 'hl.dsp.window.move({ window = "address:%s", workspace = %s, follow = false })' "$addr" "$1"
      }

      monitors=$(hyprctl -j monitors)
      win=$(find_window)
      if [ -z "$win" ]; then
        systemctl --user start dropdown-${name}.service
        for _ in $(seq 50); do
          win=$(find_window)
          [ -n "$win" ] && break
          sleep 0.1
        done
        [ -n "$win" ] || exit 1
      fi
      addr=$($JQ -r .address <<< "$win")

      # Visible means its workspace is shown on some monitor, so a copy left on an
      # unshown workspace gets dropped down instead of "hidden" a second time.
      if $JQ -e --argjson w "$win" --arg h "$HIDDEN" \
          '$w.workspace.name != $h and any(.[]; .activeWorkspace.id == $w.workspace.id or .specialWorkspace.id == $w.workspace.id)' \
          <<< "$monitors" >/dev/null; then
        my=$($JQ -r --argjson w "$win" '.[] | select(.id == $w.monitor) | .y' <<< "$monitors")
        dispatch "$(prop opacity 0)" "$(prop opacity_inactive 0)" "$(place "$($JQ -r '.at[0]' <<< "$win")" "$my")"
        sleep "$HIDE_DELAY"
        dispatch "$(move_to_ws "\"$HIDDEN\"")"
        exit 0
      fi

      read -r cx cy < <(hyprctl -j cursorpos | $JQ -r '"\(.x | floor) \(.y | floor)"')
      # Layout-space rectangle of the monitor under the cursor, plus its top reserved area (the bar).
      read -r mx my mw top ws < <($JQ -r --argjson x "$cx" --argjson y "$cy" '
        map(. + (if .transform % 2 == 1
                 then { lw: (.height / .scale), lh: (.width / .scale) }
                 else { lw: (.width / .scale), lh: (.height / .scale) } end))
        | (first(.[] | select($x >= .x and $x < .x + .lw and $y >= .y and $y < .y + .lh))
           // first(.[] | select(.focused)))
        | "\(.x) \(.y) \(.lw | floor) \(.reserved[1]) \(.activeWorkspace.id)"' <<< "$monitors")

      x=$(( cx - W / 2 ))
      (( x < mx + GAP )) && x=$(( mx + GAP ))
      (( x > mx + mw - W - GAP )) && x=$(( mx + mw - W - GAP ))
      y=$(( my + top + GAP ))

      # Make it transparent while still hidden, snap it to the top edge of the
      # monitor where the bar covers it, then let the move and opacity animations
      # carry it down into place. The opacity is an override so the rice's
      # active/inactive opacity doesn't scale it below 100%.
      dispatch "$(prop no_anim 1)" "$(prop opacity_override 1)" "$(prop opacity_inactive_override 1)" \
        "$(prop opacity 0)" "$(prop opacity_inactive 0)" \
        "hl.dsp.window.resize({ window = \"address:$addr\", x = $W, y = $H, relative = false })"
      sleep "$TICK"
      dispatch "$(move_to_ws "$ws")" "$(place "$x" "$my")"
      sleep "$TICK"
      dispatch "$(prop no_anim unset)" "$(place "$x" "$y")" \
        "$(prop opacity 1)" "$(prop opacity_inactive 1)" \
        "hl.dsp.focus({ window = \"address:$addr\" })"
    '';
  };
in
map mkDropdown [
  {
    name = "pavu";
    class = "org.pulseaudio.pavucontrol";
    command = lib.getExe pkgs.pavucontrol;
    width = 720;
    height = 820;
  }
  {
    name = "network";
    class = "dropdown-network";
    command = inTerminal "dropdown-network" nmtui;
    width = 720;
    height = 560;
  }
  {
    name = "bluetooth";
    class = "blueman-manager";
    command = "${pkgs.blueman}/bin/blueman-manager";
    width = 720;
    height = 560;
  }
  {
    name = "stats";
    class = "io.missioncenter.MissionCenter";
    command = "${import ../packages/mission-center { inherit pkgs; }}/bin/missioncenter";
    width = 1200;
    height = 800;
  }
]
