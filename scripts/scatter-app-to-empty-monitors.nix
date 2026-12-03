{ pkgs }:

pkgs.writeShellApplication {
  name = "scatter-app-to-empty-monitors";
  runtimeInputs = [ pkgs.jq pkgs.libnotify ];
  # The single-quoted strings are jq programs.
  excludeShellChecks = [ "SC2016" ];
  text = import ./hypr-workspaces.nix { inherit pkgs; } + ''
    # Move every window of the focused app's class on the *current workspace*
    # to a distinct empty monitor (one whose active workspace has no windows).
    # Never creates new workspaces.
    class=$(hyprctl -j activewindow | jq -r '.class // empty')
    if [ -z "$class" ]; then
      notify-send -t 3000 "Hyprland" "No focused window"
      exit 1
    fi

    # First line: how many windows matched and how many monitors are free.
    # The rest: the Lua that moves them.
    {
      read -r found free
      mapfile -t lua
    } < <(hypr_query '
      focused as $m
      | [ $clients[]
          | select(.class == $class and .monitor == $m.id and .workspace.id == $m.activeWorkspace.id)
          | .address ] as $addrs
      | [ $monitors[] | .activeWorkspace.id | select(window_count(.) == 0) ] as $targets
      | ([ ($addrs | length), ($targets | length) ] | min) as $n
      | "\($addrs | length) \($targets | length)",
        if $n > 0 then (range($n) | move($addrs[.]; $targets[.])), focus_workspace($targets[$n - 1]) else empty end' --arg class "$class")

    if [ "$found" -eq 0 ]; then
      notify-send -t 3000 "Hyprland" "No $class windows on this workspace"
      exit 1
    fi
    if [ "$free" -eq 0 ]; then
      notify-send -t 3000 "Hyprland" "No empty monitors available"
      exit 1
    fi

    hyprctl eval "$(printf '%s\n' "''${lua[@]}")"

    moved=$(( ''${#lua[@]} - 1 ))
    leftover=$(( found - moved ))
    if [ "$leftover" -gt 0 ]; then
      notify-send -t 3000 "Hyprland" \
        "Moved $moved $class window(s) to empty monitors ($leftover left on this workspace)"
    else
      notify-send -t 2500 "Hyprland" \
        "Moved $moved $class window(s) to empty monitors"
    fi
  '';
}
