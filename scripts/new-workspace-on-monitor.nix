{ pkgs }:

pkgs.writeShellApplication {
  name = "new-workspace-on-monitor";
  runtimeInputs = [ pkgs.jq ];
  text = import ./hypr-workspaces.nix { inherit pkgs; } + ''
    # Switch to a new workspace on the focused monitor (never reuse an empty one).
    target=$(hypr_query 'first(fresh_ids)')
    hyprctl dispatch "hl.dsp.focus({ workspace = $target })"
  '';
}
