---
name: run-qix
description: Build, run, and drive the qix SDL2 clone. Use when asked to run qix, build it, start the game, take a screenshot of it, or verify it launches/plays.
---

qix is a single-file C++/SDL2 area-claiming game (no Makefile — see the
project's own `readme.md` for the plain `g++` compile line). It has no
programmatic API — the only way to drive it is a real display + real
keyboard input, so this skill builds it, launches it under Xvfb, and
drives it with `xdotool` keypresses via
`.claude/skills/run-qix/driver.sh`.

All paths below are relative to `qix/` (this skill's grandparent directory).

## Prerequisites

```bash
sudo apt-get update
sudo apt-get install -y libsdl2-dev libsdl2-image-dev libsdl2-ttf-dev \
  Xvfb xdotool imagemagick fonts-dejavu-core
```

`imagemagick` provides both `convert` (placeholder asset generation, see
Gotchas) and `import` (screenshot from the X root window).

## Build

```bash
.claude/skills/run-qix/driver.sh build
```

Generates placeholder `marker.png`/`spark.png`/`font.ttf` in `qix/` (see
Gotchas — the repo ships none, and the game hard-exits without them),
then compiles `qix.cpp` with `g++`/`sdl2-config` into `./qix`.

## Run (agent path)

```bash
.claude/skills/run-qix/driver.sh all /tmp/qix_run
```

(`all` = `build` + `run`. Use `run <out_dir>` alone to skip rebuilding.)

Starts `Xvfb :96` at `800x600x24`, launches `./qix` against it with
`SDL_AUDIODRIVER=dummy`, then:

1. Screenshots the idle start state (marker centered on the perimeter box).
2. Sends `Right` keydown/up, screenshots the marker having moved along
   the border.
3. Sends `Up` keydown/up (moves the marker off the perimeter, starts
   drawing a stix line), screenshots mid-draw.
4. Sends `Down` keydown/up (heads back toward the perimeter to close the
   claim), waits, takes a final screenshot.
5. Kills the game and Xvfb and exits 0.

Output lands in `<out_dir>/`:

| file | what it shows |
|---|---|
| `01_start.png` | idle state right after launch |
| `02_moved_right.png` | marker moved along the perimeter |
| `03_drawing_stix.png` | marker off-perimeter, drawing a stix line |
| `04_after_claim_attempt.png` | after the claim attempt — HUD (score/lives/area) reflects live game state |
| `game.log`, `xvfb.log` | stderr/stdout of each process |

The whole `all` run takes about 6 seconds wall-clock.

**Important:** never pipe this script's stdout through another process
(e.g. `driver.sh all out | tail`) — see `super_rapid_fire`'s
`run-super-rapid-fire` skill for why (unredirected background children
hold the pipe open and hang the caller). Redirect to a file instead:
`driver.sh all out > driver.log 2>&1`.

## Run (human path)

```bash
./qix   # needs a real X display; window title "QIX Clone"; arrows to move, LSHIFT to slow down
```

Must be run with `qix/` as the working directory — it loads `marker.png`,
`spark.png`, and `font.ttf` via relative paths.

## Gotchas

- **The repo has no assets for this project**, unlike e.g.
  `super_rapid_fire/release/`. `qix.cpp`'s `init()` calls
  `IMG_LoadTexture`/`TTF_OpenFont` for `marker.png`, `spark.png`,
  `font.ttf` and hard-fails (`return false`, game exits before the
  window even shows) if any come back null. The project's own
  `readme.md` says to "provide assets" but never ships them. This
  driver generates trivial placeholders instead of committing binary
  art that isn't the project's actual content: an 8x8 white PNG for
  the marker, an 8x8 yellow PNG for the spark, and a copy of
  `DejaVuSans.ttf` for the font. **These are generated at build time
  and intentionally not committed to git** — `build` regenerates them
  if missing (`[ -f marker.png ] || convert ...`), so a `git status`
  after running this skill will show them as untracked; don't add them.
- **Kill the game before Xvfb, not simultaneously.** If Xvfb's process
  dies while the SDL client is still connected, the client hits a fatal
  XIO error (`XIO: fatal IO error 0 (Success) on X server`) and exits 1
  instead of a clean shutdown — a healthy run then looks like a crash
  in `game.log`. The driver's `cleanup()` kills+waits on `GAME_PID`
  first, then `XVFB_PID`.
- Same `exec`-in-subshell PID gotcha as `super_rapid_fire`'s driver
  applies here — see that skill's `SKILL.md` for the full explanation.

## Troubleshooting

- **`Asset load failed` in `game.log`, or the process exits within the
  first second**: one of `marker.png`/`spark.png`/`font.ttf` is missing
  from `qix/`. Rerun `driver.sh build` (or `all`) — it regenerates them.
- **`No TTF font found; install fonts-dejavu-core`**: neither
  `/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf` nor `fc-match`
  resolved a fallback. Install `fonts-dejavu-core` (Prerequisites) or
  point the `font_src` line in `driver.sh` at any TTF you have.
