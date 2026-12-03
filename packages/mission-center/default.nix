{ pkgs }:

# Backports from upstream main; drop once a release includes them.
pkgs.mission-center.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [
    # 1.2.0 panics on start on CPUs whose first reading arrives incomplete
    # (mission-center#542): 9ffdbd88 and graph-widget 8aadf1cd
    ./dynamic-cores.patch
    # Skips process and service polling while the window is hidden (22b4cfb9);
    # the stats dropdown keeps it running on a hidden workspace
    ./reduce-hidden-activity.patch
  ];
})
