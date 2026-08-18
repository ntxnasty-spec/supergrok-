#!/usr/bin/env bash
# Driver for qix: generates placeholder assets, builds the game, launches it
# under a virtual display, drives it with real keypresses via xdotool, and
# screenshots each step. Run from anywhere; paths are resolved relative to
# this script.
#
# Usage:
#   ./driver.sh build            # generate assets + compile qix.cpp -> qix
#   ./driver.sh run <out_dir>    # launch, play for a few seconds, screenshot, quit
#   ./driver.sh all <out_dir>    # build + run
#
# Requires: g++, sdl2-config, Xvfb, xdotool, ImageMagick (`convert`, `import`),
# and a TrueType font (uses DejaVuSans if present).
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SKILL_DIR/../../.." && pwd)"   # qix/
DISPLAY_NUM=":96"
XVFB_RES="800x600x24"

build() {
  cd "$PROJECT_DIR"
  # qix.cpp requires marker.png (8x8), spark.png (8x8), and font.ttf in its
  # cwd at runtime (see readme.md) — none are committed to the repo, and
  # init() hard-fails (returns false, game exits immediately) if any are
  # missing. This repo has no real art for this project, so we generate
  # minimal placeholders here rather than committing binary assets that
  # aren't the project's actual art. They are NOT checked into git — build
  # regenerates them every time.
  [ -f marker.png ] || convert -size 8x8 xc:white marker.png
  [ -f spark.png ] || convert -size 8x8 xc:yellow spark.png
  if [ ! -f font.ttf ]; then
    font_src="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
    [ -f "$font_src" ] || font_src="$(fc-match -f '%{file}' sans 2>/dev/null || true)"
    [ -n "$font_src" ] && [ -f "$font_src" ] || { echo "No TTF font found; install fonts-dejavu-core" >&2; exit 1; }
    cp "$font_src" font.ttf
  fi

  g++ -Wall -Wextra -std=c++17 $(sdl2-config --cflags) qix.cpp \
    -o qix $(sdl2-config --libs) -lSDL2_image -lSDL2_ttf
  echo "Built $PROJECT_DIR/qix"
}

XVFB_PID=""
GAME_PID=""
cleanup() {
  # Kill the game BEFORE Xvfb: if Xvfb dies first, the still-connected SDL
  # client hits a fatal XIO error and exits 1 instead of a clean SIGTERM,
  # which makes a healthy run look like a crash in game.log.
  [ -n "$GAME_PID" ] && kill "$GAME_PID" >/dev/null 2>&1 || true
  [ -n "$GAME_PID" ] && wait "$GAME_PID" 2>/dev/null || true
  [ -n "$XVFB_PID" ] && kill "$XVFB_PID" >/dev/null 2>&1 || true
}
trap cleanup EXIT

run() {
  local out_dir="${1:?usage: driver.sh run <out_dir>}"
  mkdir -p "$out_dir"

  Xvfb "$DISPLAY_NUM" -screen 0 "$XVFB_RES" >"$out_dir/xvfb.log" 2>&1 &
  XVFB_PID=$!
  sleep 1

  export DISPLAY="$DISPLAY_NUM"
  # `exec` replaces the subshell with the game binary itself, so $! below is
  # the real game PID (see super_rapid_fire's driver.sh for why this matters
  # for clean kill). stdout/stderr MUST be redirected to a file, not
  # inherited, or an unredirected background child can hang a caller that
  # pipes this script's own output.
  ( cd "$PROJECT_DIR" && exec env SDL_AUDIODRIVER=dummy DISPLAY="$DISPLAY_NUM" ./qix ) \
    >"$out_dir/game.log" 2>&1 &
  GAME_PID=$!
  sleep 2

  if ! kill -0 "$GAME_PID" 2>/dev/null; then
    echo "Game process exited early — check $out_dir/game.log" >&2
    exit 1
  fi

  import -window root "$out_dir/01_start.png"

  # Drive it: draw a stix line out from the perimeter and back (Right then
  # Up moves the marker off the border and back onto it, claiming area).
  xdotool keydown Right; sleep 0.8; xdotool keyup Right
  import -window root "$out_dir/02_moved_right.png"

  xdotool keydown Up; sleep 0.5; xdotool keyup Up
  import -window root "$out_dir/03_drawing_stix.png"

  xdotool keydown Down; sleep 0.5; xdotool keyup Down
  sleep 0.5
  import -window root "$out_dir/04_after_claim_attempt.png"

  echo "Screenshots written to $out_dir"
}

case "${1:-}" in
  build) build ;;
  run) run "${2:-}" ;;
  all) build; run "${2:-}" ;;
  *) echo "Usage: $0 {build|run <out_dir>|all <out_dir>}" >&2; exit 1 ;;
esac
