{
  lib,
  config,
  username,
  pkgs,
  variables,
  riceName ? null,
  ...
}:
let
  # The default rice theme, used when no rice is passed to the rebuild
  # (e.g. plain `fr` / `fu`). Pass one with `fr <rice>` / `fu <rice>`.
  defaultRice = "kindleflame";
  activeRice = if riceName == null then defaultRice else riceName;
in
import ./${activeRice}/rice.nix { inherit lib config username pkgs variables; }
