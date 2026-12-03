{
  pkgs,
  lib,
  config,
  host,
  username,
  riceName,
  ...
}:
let
  variables = import ../hosts/${host}/variables.nix;
  rice = import ../rice { inherit lib config username pkgs variables riceName; };
  scheme = config.stylix.base16Scheme;
  rounding = toString rice.hyprland.decoration.rounding;
in
{
  services.swayosd = {
    enable = true;
    stylePath = pkgs.writeText "swayosd.css" ''
      window#osd {
        border-radius: ${rounding}px;
        border: none;
        background: #${scheme.base00};
      }
      window#osd #container {
        margin: 16px;
      }
      window#osd image,
      window#osd label {
        color: #${scheme.base05};
      }
      window#osd progressbar:disabled,
      window#osd image:disabled {
        opacity: 0.5;
      }
      window#osd progressbar,
      window#osd segmentedprogress {
        min-height: 6px;
        border-radius: 3px;
        background: transparent;
        border: none;
      }
      window#osd trough,
      window#osd segment {
        min-height: inherit;
        border-radius: inherit;
        border: none;
        background: alpha(#${scheme.base05}, 0.25);
      }
      window#osd progress,
      window#osd segment.active {
        min-height: inherit;
        border-radius: inherit;
        border: none;
        background: #${scheme.base05};
      }
      window#osd segment {
        margin-left: 8px;
      }
      window#osd segment:first-child {
        margin-left: 0;
      }
    '';
  };
}
