#!/usr/bin/env bash
# Driver for super_rapid_fire: builds the game, launches it under a virtual
# display, drives it with real keypresses via xdotool, and screenshots each
# step. Run from anywhere; paths below are resolved relative to this script.
#
# Usage:
#   ./driver.sh build            # compile src/srf3.cpp -> release/game
#   ./driver.sh run <out_dir>    # launch, play for a few seconds, screenshot, quit
#   ./driver.sh all <out_dir>    # build + run
#
# Requires: g++, sdl2-config, Xvfb, xdotool, ImageMagick's `import`.
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SKILL_DIR/../../.." && pwd)"   # super_rapid_fire/
DISPLAY_NUM=":97"
XVFB_RES="1920x1080x24"

build() {
  cd "$PROJECT_DIR"
  # NOTE: `make` is broken — the Makefile wildcards every src/*.cpp into one
  # binary, but src/ holds four independent full-program variants (each with
  # its own main()). Two of them (sfpv3.cpp, srfv4.cpp) don't even compile.
  # src/srf3.cpp is the one that (a) compiles cleanly and (b) whose asset
  # references (player.png, enemy.png, background.png, shoot.wav,
  # explosion.wav, arial.ttf, powerup_speed/shot/health.png) all exist in
  # release/, so it's the variant this driver builds and runs.
  g++ -Wall -Wextra -std=c++17 $(sdl2-config --cflags) src/srf3.cpp \
    -o release/game $(sdl2-config --libs) \
    -lSDL2_image -lSDL2_ttf -lSDL2_mixer -lSDL2_gfx -lm
  echo "Built $PROJECT_DIR/release/game"
}

XVFB_PID=""
GAME_PID=""
cleanup() {
  [ -n "$GAME_PID" ] && kill "$GAME_PID" >/dev/null 2>&1 || true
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
  # The game must run with the release/ dir as its cwd — it loads all
  # images/fonts/audio via relative paths. Its stdout/stderr MUST be
  # redirected to a file, not inherited: if this script's own output is
  # piped by the caller (e.g. `driver.sh all out | tail`), an unredirected
  # background child keeps that pipe's write end open forever and the
  # caller hangs even after the child is killed.
  # `exec` replaces the subshell with the game binary itself, so $! below is
  # the real game PID (not a subshell wrapping it) — otherwise `kill
  # "$GAME_PID"` only kills the subshell and leaves an orphaned ./game
  # process attached to the display, which in turn can delay Xvfb's exit.
  ( cd "$PROJECT_DIR/release" && exec env SDL_AUDIODRIVER=dummy DISPLAY="$DISPLAY_NUM" ./game ) \
    >"$out_dir/game.log" 2>&1 &
  GAME_PID=$!
  sleep 2

  if ! kill -0 "$GAME_PID" 2>/dev/null; then
    echo "Game process exited early — check $out_dir for clues" >&2
    exit 1
  fi

  import -window root "$out_dir/01_start.png"

  # Drive it: move right, move left, fire.
  xdotool key --window "$(xdotool search --name 'Super Rapid Fire Clone' | head -1)" Right
  sleep 0.3
  xdotool keydown Right; sleep 0.6; xdotool keyup Right
  import -window root "$out_dir/02_moved_right.png"

  xdotool keydown Left; sleep 1.0; xdotool keyup Left
  import -window root "$out_dir/03_moved_left.png"

  for _ in 1 2 3 4 5; do
    xdotool key space
    sleep 0.15
  done
  sleep 0.5
  import -window root "$out_dir/04_firing.png"

  sleep 2
  import -window root "$out_dir/05_after_waves.png"

  kill "$GAME_PID" >/dev/null 2>&1 || true
  wait "$GAME_PID" 2>/dev/null || true
  kill "$XVFB_PID" >/dev/null 2>&1 || true
  GAME_PID=""
  XVFB_PID=""
  echo "Screenshots written to $out_dir"
}

case "${1:-}" in
  build) build ;;
  run) run "${2:-}" ;;
  all) build; run "${2:-}" ;;
  *) echo "Usage: $0 {build|run <out_dir>|all <out_dir>}" >&2; exit 1 ;;
esac
