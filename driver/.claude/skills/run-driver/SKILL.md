---
name: run-driver
description: Build, run, and drive the `driver` top-down racing/combat SDL2 game. Use when asked to run driver, build it, start the game, take a screenshot of it, or verify it launches/plays.
---

`driver` is a Makefile-based top-down car racing game rendered with SDL2
primitives (SDL_gfx, no image textures — only a TTF font). It has no
programmatic API — the only way to drive it is a real display + real
keyboard input, so this skill builds it via its own `Makefile`, launches it
under Xvfb, and drives it with `xdotool` keypresses via
`.claude/skills/run-driver/driver.sh`.

All paths below are relative to `driver/` (this skill's grandparent
directory).

## Prerequisites

```bash
sudo apt-get update
sudo apt-get install -y libsdl2-dev libsdl2-image-dev libsdl2-ttf-dev \
  libsdl2-mixer-dev libsdl2-gfx-dev Xvfb xdotool imagemagick
```

`imagemagick` provides `import` (screenshot from the X root window).

## Build

```bash
.claude/skills/run-driver/driver.sh build
```

Just runs `make` — unlike `super_rapid_fire`, this project's `Makefile`
works correctly as-is (`src/` holds exactly one `.cpp`, so the
`wildcard src/*.cpp` build doesn't hit the multi-`main()` problem
documented in `run-super-rapid-fire`'s `SKILL.md`). Produces
`release/game`; expect harmless `-Wnarrowing` warnings (int→float in
struct initializers, double→float in `cos`/`sin` calls), not errors.

## Run (agent path)

```bash
.claude/skills/run-driver/driver.sh all /tmp/driver_run
```

(`all` = `build` + `run`. Use `run <out_dir>` alone to skip rebuilding.)

Starts `Xvfb :95` at `1920x1080x24`, launches `release/game` against it
with `SDL_AUDIODRIVER=dummy`, then:

1. Screenshots the idle start state (oval track, HUD showing `Lap: 0/3`,
   `Place: 1/4`).
2. Sends `w` keydown/up (accelerate), screenshots the car having moved.
3. Sends `d` keydown/up (turn), screenshots again.
4. Taps `space` three times (fire), screenshots — bullets visible in flight.
5. Kills the game and Xvfb and exits 0.

Output lands in `<out_dir>/`:

| file | what it shows |
|---|---|
| `01_start.png` | idle state right after launch |
| `02_accelerated.png` | after `w` — car moved along the track |
| `03_turned.png` | after `d` — car's heading changed |
| `04_firing.png` | after firing — bullet projectiles on screen |
| `game.log`, `xvfb.log` | stderr/stdout of each process |

The whole `all` run takes about 6 seconds wall-clock.

**Important:** never pipe this script's stdout through another process
(e.g. `driver.sh all out | tail`) — see `super_rapid_fire`'s
`run-super-rapid-fire` skill for why (unredirected background children
hold the pipe open and hang the caller). Redirect to a file instead:
`driver.sh all out > driver.log 2>&1`.

## Run (human path)

```bash
cd release && SDL_AUDIODRIVER=dummy ./game   # needs a real X display; Ctrl-C to quit
```

Must be run with `release/` as the working directory — it loads
`arial.ttf` via a relative path. Controls: `W`/`S` accelerate/brake,
`A`/`D` turn, `Space` fire.

## Gotchas

- **Kill the game before Xvfb, not simultaneously.** If Xvfb dies while
  the SDL client is still connected, the client hits a fatal XIO error
  and exits 1 instead of a clean shutdown — a healthy run then looks
  like a crash in `game.log`. The driver's `cleanup()` kills+waits on
  `GAME_PID` first, then `XVFB_PID`. (Same issue documented in
  `run-qix`'s `SKILL.md`.)
- **`exec` inside the launch subshell is required**, not cosmetic:
  `(cd release && cmd) &` makes `$!` the subshell's PID, not the game's,
  so `kill "$!"` only kills the subshell and orphans the actual `./game`
  process. The driver uses `(cd release && exec env ... ./game) &`.
- **`make` reports "Nothing to be done"** if `release/game` is already
  newer than `src/driver.cpp` (e.g. from a previous manual build) — this
  is normal `make` behavior, not a failure; `driver.sh build` still
  reports success and the existing binary is used as-is.

## Troubleshooting

- **`sdl2-config: command not found`**: `libsdl2-dev` isn't installed —
  rerun the Prerequisites `apt-get install` line.
- **Driver exits 1 with "Game process exited early"**: check
  `<out_dir>/game.log`.
