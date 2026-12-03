{ pkgs }:

pkgs.writeShellApplication {
  name = "scatter-app-windows";
  runtimeInputs = [ pkgs.jq pkgs.libnotify ];
  # The single-quoted strings are jq programs.
  excludeShellChecks = [ "SC2016" ];
  text = import ./hypr-workspaces.nix { inherit pkgs; } + ''
    # Move every window of the focused app's class on the *current workspace*
    # to its own new empty workspace (same monitor). Ignores same app on other workspaces.
    class=$(hyprctl -j activewindow | jq -r '.class // empty')
    if [ -z "$class" ]; then
      notify-send -t 3000 "Hyprland" "No focused window"
      exit 1
    fi

    mapfile -t lua < <(hypr_query '
      focused as $m
      | [ $clients[]
          | select(.class == $class and .monitor == $m.id and .workspace.id == $m.activeWorkspace.id)
          | .address ] as $addrs
      | [ limit($addrs | length; empty_here, fresh_ids) ] as $targets
      | if $addrs == [] then empty
        else (range($addrs | length) | move($addrs[.]; $targets[.])), focus_workspace($targets[-1])
        end' --arg class "$class")

    if [ "''${#lua[@]}" -eq 0 ]; then
      notify-send -t 3000 "Hyprland" "No $class windows on this workspace"
      exit 1
    fi

    hyprctl eval "$(printf '%s\n' "''${lua[@]}")"
    notify-send -t 2500 "Hyprland" "Scattered $(( ''${#lua[@]} - 1 )) $class window(s) from this workspace"
  '';
}
