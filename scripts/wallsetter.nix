{ pkgs }:

pkgs.writeShellApplication {
  name = "wallsetter";
  runtimeInputs = [ pkgs.coreutils pkgs.findutils pkgs.libnotify ];
  text = ''
    # Show a random image from ~/Pictures/Wallpapers on every monitor, never the
    # one picked last time. Runs once per press; nothing is left running.
    dir="$HOME/Pictures/Wallpapers"
    last="''${XDG_STATE_HOME:-$HOME/.local/state}/wallsetter/last"

    # Extensions hyprpaper 0.8 loads by name; hyprctl splits its argument on commas.
    mapfile -t walls < <(find -L "$dir" -maxdepth 1 -type f -regextype posix-extended \
      -iregex '.*\.(jpe?g|png|bmp|webp|svg)' ! -name '*,*' 2>/dev/null | sort)

    if [ "''${#walls[@]}" -eq 0 ]; then
      notify-send -t 5000 "wallsetter" "No images in $dir"
      exit 1
    fi

    previous=$(cat "$last" 2>/dev/null || true)
    candidates=()
    for wall in "''${walls[@]}"; do
      if [ "$wall" != "$previous" ]; then
        candidates+=("$wall")
      fi
    done
    if [ "''${#candidates[@]}" -eq 0 ]; then
      candidates=("''${walls[@]}")
    fi

    pick=$(shuf -n 1 -e "''${candidates[@]}")

    # An empty monitor replaces the fallback wallpaper, which is what every
    # monitor shows (the rice config only sets the fallback).
    if ! err=$(hyprctl hyprpaper wallpaper ",$pick" 2>&1); then
      notify-send -t 5000 "wallsetter" "$err"
      exit 1
    fi

    mkdir -p "$(dirname "$last")"
    printf '%s\n' "$pick" > "$last"
  '';
}
