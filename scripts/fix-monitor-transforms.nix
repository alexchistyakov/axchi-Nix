{ pkgs }:

pkgs.writeShellScriptBin "fix-monitor-transforms" ''
  # Hyprland sometimes records a rotated monitor's transform at startup without
  # ever applying it to the output, which leaves the panel showing a landscape
  # framebuffer on a portrait screen with the remainder black. hyprctl still
  # reports the intended transform, so the mismatch is only visible in the
  # geometry the compositor actually hands out. Detect that and force a modeset
  # on the outputs that did not take.
  set -u

  JQ=${pkgs.jq}/bin/jq
  GRIM=${pkgs.grim}/bin/grim
  PGREP=${pkgs.procps}/bin/pgrep

  # The session comes up locked and screencopy is unavailable until it clears.
  while $PGREP -x hyprlock >/dev/null 2>&1; do sleep 1; done
  sleep 2

  while IFS=$'\t' read -r name w h rr x y scale transform; do
    case "$transform" in
      1 | 3) ;;
      *) continue ;;
    esac

    # Only the two header lines; reading into the pixel data drags in NULs.
    header=$($GRIM -o "$name" -t ppm - 2>/dev/null | head -2 | tr '\n' ' ' || true)
    actual_w=$(awk '{print $2}' <<< "$header")
    actual_h=$(awk '{print $3}' <<< "$header")
    [ -n "$actual_w" ] && [ -n "$actual_h" ] || continue

    # A quarter turn has to swap the mode's dimensions.
    [ "$actual_w" = "$h" ] && [ "$actual_h" = "$w" ] && continue

    hyprctl eval "hl.monitor({ output = \"$name\", disabled = true })" >/dev/null
    sleep 2
    hyprctl eval "hl.monitor({ output = \"$name\", disabled = false, mode = \"''${w}x''${h}@$rr\", position = \"''${x}x$y\", scale = $scale, transform = $transform })" >/dev/null
    sleep 2
  done < <(
    hyprctl monitors -j |
      $JQ -r '.[] | select(.disabled == false)
              | [.name, .width, .height, (.refreshRate | round), .x, .y, .scale, .transform]
              | @tsv'
  )
''
