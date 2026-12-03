{ pkgs }:

pkgs.writeShellApplication {
  name = "move-to-empty-workspace";
  runtimeInputs = [ pkgs.jq pkgs.libnotify ];
  # The single-quoted strings are jq programs.
  excludeShellChecks = [ "SC2016" ];
  text = import ./hypr-workspaces.nix { inherit pkgs; } + ''
    # Move the active window to an empty workspace on the focused monitor only.
    # Never uses Hyprland's global "empty" keyword (that can jump monitors).
    addr=$(hyprctl -j activewindow | jq -r '.address // empty')
    if [ -z "$addr" ]; then
      notify-send -t 3000 "Hyprland" "No focused window to move"
      exit 1
    fi

    # Prefer an existing empty workspace other than the one being looked at.
    hyprctl eval "$(hypr_query '
      focused.activeWorkspace.id as $here
      | first((empty_here | select(. != $here)), empty_here, fresh_ids) as $ws
      | move($addr; $ws), focus_workspace($ws)' --arg addr "$addr")"
  '';
}
