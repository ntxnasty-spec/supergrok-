---
name: run-super-rapid-fire
description: Build, run, and drive the super_rapid_fire SDL2 shooter. Use when asked to run super_rapid_fire, build it, start the game, take a screenshot of it, or verify it launches/plays.
---

super_rapid_fire is a single-binary C++/SDL2 vertical shooter. It has no
programmatic API — the only way to drive it is a real display + real
keyboard input, so this skill builds it, launches it under Xvfb, and
drives it with `xdotool` keypresses via
`.claude/skills/run-super-rapid-fire/driver.sh`.

All paths below are relative to `super_rapid_fire/` (this skill's
grandparent directory).

## Prerequisites

```bash
sudo apt-get update
sudo apt-get install -y libsdl2-dev libsdl2-image-dev libsdl2-ttf-dev \
  libsdl2-mixer-dev libsdl2-gfx-dev Xvfb xdotool imagemagick
```

`imagemagick` provides `import` (screenshot from the X root window).
`libsdl2-gfx-dev` is required because the `Makefile`'s (unused, see
Gotchas) `LDFLAGS` link `-lSDL2_gfx`.

## Build

```bash
.claude/skills/run-super-rapid-fire/driver.sh build
```

This compiles `src/srf3.cpp` directly with `g++`/`sdl2-config` into
`release/game`. **Do not run `make`** — see Gotchas, it's broken for
this project.

## Run (agent path)

```bash
.claude/skills/run-super-rapid-fire/driver.sh all /tmp/srf_run
```

(`all` = `build` + `run`. Use `run <out_dir>` alone to skip rebuilding.)

This starts `Xvfb :97` at `1920x1080x24`, launches `release/game` against
it with `SDL_AUDIODRIVER=dummy` (no real audio device needed), then:

1. Screenshots the idle start state.
2. Sends `Right` keydown/up via `xdotool`, screenshots the player ship
   having moved.
3. Sends `Left` keydown/up, screenshots again.
4. Taps `space` five times (fires), screenshots mid-fight.
5. Waits 2s for enemy waves to advance, takes a final screenshot.
6. Kills the game and Xvfb and exits 0.

Output lands in `<out_dir>/`:

| file | what it shows |
|---|---|
| `01_start.png` | idle state right after launch |
| `02_moved_right.png` | after Right keypress |
| `03_moved_left.png` | after Left keypress |
| `04_firing.png` | after firing — multiple bullets on screen, health bar shows damage taken |
| `05_after_waves.png` | 2s later — enemy positions advanced |
| `game.log`, `xvfb.log` | stderr/stdout of each process |

The whole `all` run takes about 10 seconds wall-clock.

**Important:** never pipe this script's stdout through another process
(e.g. `driver.sh all out | tail`). The game's own stdout is redirected
to `game.log` internally for exactly this reason, but if you additionally
pipe the *driver's* stdout, any of its background children that aren't
redirected will hold that pipe open and the caller hangs forever even
after the children are killed. Redirect to a file instead:
`driver.sh all out > driver.log 2>&1`.

## Run (human path)

```bash
cd release && SDL_AUDIODRIVER=dummy ./game   # needs a real X display; Ctrl-C to quit
```

Must be run with `release/` as the working directory — the binary loads
`player.png`, `enemy.png`, `background.png`, `arial.ttf`, `shoot.wav`,
`explosion.wav`, etc. via relative paths.

## Gotchas

- **`make` is broken.** The `Makefile` does `SRCS := $(wildcard
  src/*.cpp)` and compiles+links *all* of them into one `release/game`.
  But `src/` holds four independent full programs (`sfpv3.cpp`,
  `srf2.cpp`, `srf3.cpp`, `srfv4.cpp`), each with its own `main()` —
  and two of them (`sfpv3.cpp`, `srfv4.cpp`) don't even compile cleanly
  under current g++ (real type errors: `std::min(float&, int)`, an
  undeclared `startX`, a non-constexpr used in a `switch case`). `make`
  fails outright. This skill bypasses the Makefile and compiles
  `src/srf3.cpp` directly — it's the only variant that both compiles
  clean and has all its referenced assets (`player.png`, `enemy.png`,
  `background.png`, `powerup_speed/shot/health.png`, `shoot.wav`,
  `explosion.wav`, `arial.ttf`) present in `release/`.
- **Killing the game process must use `exec`.** Launching it as
  `(cd release && cmd) &` makes `$!` the subshell's PID, not the game's;
  `kill "$!"` then only kills the subshell and leaves the actual
  `./game` process (and its X connection) orphaned, which can delay
  Xvfb's shutdown. The driver launches with `(cd release && exec env
  ... ./game) &` so `$!` is the real game PID.
- **Backgrounded children need their own log redirection**, independent
  of whatever redirection the driver script itself gets — see the "never
  pipe" note above. This isn't optional; it's what caused the first
  version of this driver to hang for a full minute in testing.

## Troubleshooting

- **`sdl2-config: command not found`**: `libsdl2-dev` isn't installed —
  rerun the Prerequisites `apt-get install` line.
- **Driver exits 1 with "Game process exited early"**: check
  `<out_dir>/game.log`. In testing this only happened when `release/`
  was missing an asset file the binary references (see Gotchas above
  for the exact list `srf3.cpp` needs).
- **Script hangs instead of exiting**: you piped its stdout through
  another process (`| tail`, `| less`, …). Redirect to a file instead —
  see the "Important" note under Run (agent path).
