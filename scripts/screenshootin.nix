{ pkgs }:

pkgs.writeShellApplication {
  name = "screenshootin";
  runtimeInputs = [ pkgs.grim pkgs.slurp pkgs.swappy ];
  text = ''
    # Cancelling the selection exits quietly instead of handing swappy no image.
    geometry=$(slurp) || exit 0
    grim -g "$geometry" - | swappy -f -
  '';
}
