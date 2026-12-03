{ pkgs, cliphist, albert }:

let
  px = n: "${toString n}px";

  # Light-mode take on the Albert box model so both popups read as one family.
  style = pkgs.writeText "cliphist-pick.css" ''
    * {
      all: unset;
      color: #1f2024;
      font-size: ${px albert.result_item_text_font_size};
    }

    #window {
      background-color: #fbfbfc;
      border: ${px albert.window_border_width} solid rgba(0, 0, 0, 0.10);
      border-radius: ${px albert.window_border_radius};
    }

    #outer-box {
      padding: ${px albert.window_padding};
    }

    #input {
      margin-bottom: ${px albert.window_spacing};
      padding: ${px albert.input_padding} ${px (albert.input_padding * 2)};
      border-radius: ${px albert.input_border_radius};
      background-color: #eef0f3;
      font-size: ${px albert.input_font_size};
      caret-color: #1f2024;
    }

    #input image {
      color: #8a8d96;
      margin-right: ${px albert.input_padding};
    }

    #input selection {
      background-color: rgba(0, 0, 0, 0.15);
    }

    #entry {
      padding: ${px albert.result_item_padding};
      border-radius: ${px albert.result_item_selection_border_radius};
    }

    #entry:selected {
      background-color: rgba(0, 0, 0, 0.07);
    }
  '';

  conf = pkgs.writeText "cliphist-pick.conf" ''
    normal_window=true
    close_on_focus_loss=true
    width=${toString albert.window_width}
    lines=8
    hide_scroll=true
    insensitive=true
  '';
in
pkgs.writeShellApplication {
  name = "cliphist-pick";
  runtimeInputs = [ cliphist pkgs.wofi pkgs.wl-clipboard pkgs.procps ];
  text = ''
    # Toggle: a second press closes the open picker instead of stacking another.
    if pkill -f -- "--conf ${conf}"; then
      exit 0
    fi

    # Pick an entry from the clipboard history and put it back on the clipboard.
    entry=$(cliphist list | wofi --dmenu --conf ${conf} --style ${style} --prompt "Clipboard") || exit 0
    [[ -n "$entry" ]] || exit 0
    cliphist decode <<< "$entry" | wl-copy
  '';
}
