{ pkgs }:

# Shell prelude for the workspace scripts: `hypr_query EXPR [jq args...]` runs a
# jq expression over the current Hyprland state with the definitions below in
# scope, bound to $monitors, $workspaces, $clients and $rules.
let
  jqLib = pkgs.writeTextDir "hypr-workspaces.jq" ''
    def focused: first($monitors[] | select(.focused));

    def window_count($id): [$clients[] | select(.workspace.id == $id)] | length;

    # Regular workspaces that exist on the focused monitor and hold no windows.
    def empty_here:
      focused.id as $mid
      | $workspaces[]
      | select(.type != "special" and .monitorID == $mid and window_count(.id) == 0)
      | .id;

    # Unused IDs above every existing workspace, skipping those a workspace rule
    # binds to another monitor: creating one of those would open it over there.
    def fresh_ids:
      focused as $m
      | [ $rules[]
          | select(.monitor != null and .monitor != $m.name and .monitor != "desc:\($m.description)")
          | .workspaceString | tonumber? ] as $elsewhere
      | ([ $workspaces[].id | numbers ] | max // 0) as $top
      | range($top + 1; infinite)
      | select(IN($elsewhere[]) | not);

    def move($addr; $ws):
      "hl.dispatch(hl.dsp.window.move({ window = \"address:\($addr)\", workspace = \($ws), follow = false }))";

    def focus_workspace($ws): "hl.dispatch(hl.dsp.focus({ workspace = \($ws) }))";
  '';
in
''
  hypr_query() {
    local expr=$1
    shift
    jq -nr -L ${jqLib} \
      --argjson monitors "$(hyprctl -j monitors)" \
      --argjson workspaces "$(hyprctl -j workspaces)" \
      --argjson clients "$(hyprctl -j clients)" \
      --argjson rules "$(hyprctl -j workspacerules)" \
      "$@" "include \"hypr-workspaces\"; $expr"
  }
''
