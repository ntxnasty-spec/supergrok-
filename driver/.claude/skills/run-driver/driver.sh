#!/usr/bin/env bash
# Driver (harness) for the `driver` project: builds the game via its own
# Makefile, launches it under a virtual display, drives it with real
# keypresses via xdotool, and screenshots each step. Run from anywhere;
# paths are resolved relative to this script.
#
# Usage:
#   ./driver.sh build            # `make` -> release/game
#   ./driver.sh run <out_dir>    # launch, drive for a few seconds, screenshot, quit
#   ./driver.sh all <out_dir>    # build + run
#
# Requires: make, gcc, sdl2-config, Xvfb, xdotool, ImageMagick's `import`.
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SKILL_DIR/../../.." && pwd)"   # driver/
DISPLAY_NUM=":95"
XVFB_RES="1920x1080x24"

build() {
  cd "$PROJECT_DIR"
  # Unlike super_rapid_fire's Makefile, this one is NOT broken — src/ holds
  # exactly one driver.cpp, so the wildcard-all-sources approach works fine.
  make
  echo "Built $PROJECT_DIR/release/game"
}

XVFB_PID=""
GAME_PID=""
cleanup() {
  # Kill the game before Xvfb — if Xvfb dies first, the still-connected SDL
  # client hits a fatal XIO error and exits 1 instead of a clean shutdown.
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
  # The game must run with release/ as its cwd — it loads arial.ttf via a
  # relative path. `exec` replaces the subshell with the game binary itself
  # so $! is the real game PID (needed for a clean kill — see Gotchas in
  # SKILL.md). stdout/stderr MUST be redirected to a file, not inherited, or
  # an unredirected background child can hang a caller that pipes this
  # script's own output.
  ( cd "$PROJECT_DIR/release" && exec env SDL_AUDIODRIVER=dummy DISPLAY="$DISPLAY_NUM" ./game ) \
    >"$out_dir/game.log" 2>&1 &
  GAME_PID=$!
  sleep 2

  if ! kill -0 "$GAME_PID" 2>/dev/null; then
    echo "Game process exited early — check $out_dir/game.log" >&2
    exit 1
  fi

  import -window root "$out_dir/01_start.png"

  # Drive it: accelerate (W), turn (D), fire (space).
  xdotool keydown w; sleep 1.0; xdotool keyup w
  import -window root "$out_dir/02_accelerated.png"

  xdotool keydown d; sleep 0.5; xdotool keyup d
  import -window root "$out_dir/03_turned.png"

  for _ in 1 2 3; do
    xdotool key space
    sleep 0.2
  done
  sleep 0.3
  import -window root "$out_dir/04_firing.png"

  echo "Screenshots written to $out_dir"
}

case "${1:-}" in
  build) build ;;
  run) run "${2:-}" ;;
  all) build; run "${2:-}" ;;
  *) echo "Usage: $0 {build|run <out_dir>|all <out_dir>}" >&2; exit 1 ;;
esac
