# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository purpose

This is **not a single application**. It's a personal archive of standalone game/graphics prototypes, most of them generated with Grok (and some with other AI assistants), as noted in the root `README.md` ("Grok and Super Grok generated code"). Each top-level directory is an independent, self-contained project — there is no shared build system, no shared source, and no cross-project dependencies. Treat every directory as its own mini-repo when working in it.

There is no root-level build, lint, or test tooling (no `package.json`, `CMakeLists.txt`, `requirements.txt`, or CI config) — each project directory defines (or implies) its own toolchain, described below.

## Project categories

**SDL2 C++ games (the majority of the repo).** Single- or few-file C++ programs using SDL2 (+ `SDL2_image`, `SDL2_ttf`, sometimes `SDL2_mixer`/`SDL2_gfx`/`SDL2_net`). Two layouts exist:

- *Loose single-file* projects: a bare `<name>.cpp` plus `readme.md` directly in the directory (e.g. `qix/`, `silkworm/`, `heli/`, `gta/`, `kong_elevator/`, `loadrunner/`, `evony/`, `pathfinder/`, `rick_dangerous/`, `starcraft/`, `storm_blade/`, `survival/`, `elevator_action/`, `MsPacman/`, `Espgaluda_II/`). These have no Makefile; compile manually with `g++` (see Commands below). Some readmes document the exact compile line and required libs/assets — check the project's `readme.md` first since dependencies vary (e.g. `starcraft` needs `SDL2_mixer`/`SDL2_net`, `qix` needs only `SDL2_image`/`SDL2_ttf`).
- *Makefile-based* projects: `driver/`, `grok_space/`, `seek_updatev2/`, `super_rapid_fire/`. Each has `src/*.cpp` (game logic), a `Makefile`, and a `release/` directory holding both the build output (`release/game`) and runtime assets (images, fonts, audio) that must sit next to the executable. Build with `make` from inside the project directory — see Commands below. `srf/` and `srf2/` are snapshots/variants of `super_rapid_fire/` nested one level deeper (`srf/super_rapid_fire/...`), not independent games.
- `super_rapid_fire/withnewdesc/` is a more decomposed variant of the same game split into per-system files (`player.cpp/h`, `enemy.cpp/h`, `bullet.cpp/h`, `level.cpp/h`, `audio.cpp/h`, `main.cpp`) but has no Makefile of its own — compile all `.cpp` files together manually.
- `untested/` is a dumping ground of many additional single-file SDL2 prototypes (arcade remakes: Defender, Galaga, Donkey Kong, Metal Slug, Outrun, Pitfall, Rally-X, Gauntlet, etc.) that, per its name, have not been verified to compile or run. Don't assume they build cleanly.

**Assembly.** `amiga/` (Motorola 68000 assembly, `a1200_sprites.s`, for Amiga 1200 hardware/emulator) and `raspberry_pi_5/` (ARM assembly, `arm_asm.s`, for graphics on a Raspberry Pi 5). These are not cross-compiled or tested in this repo; assemble/run on the respective target platform's toolchain.

**Web.** `Jun16/` is a plain HTML/JS project (`index.html`, `main.js`, `player.js`, `terrain.js`, `worldObjects.js`, `building.js`, `crafting.js`) — a browser-based crafting/world game. No bundler or package manager; open `index.html` directly or serve the directory statically.

**Python.** `June18th_stock/` contains standalone scripts (`stock.py`, `stock2.py`, `claude_version.py`) for a moving-average-crossover stock trading simulation built on `pandas`, `numpy`, `yfinance`, and `matplotlib`. Run scripts directly with `python3 <script>.py`; there's no shared entry point between the three files — they're iterative versions of the same idea.

**Design/planning notes.** `networkplay/` holds prose notes (`netork1.txt`, `network2.txt`) discussing how to turn a game into a networked two-player game — not code.

**Loose assets.** `warehouse1.webp`, `warehouse2.webp` at the repo root are standalone images, not tied to a specific project.

## Commands

There is no repo-wide build/test/lint command. Work inside the relevant project directory.

**Makefile-based SDL2 projects** (`driver/`, `grok_space/`, `seek_updatev2/`, `super_rapid_fire/`):
```
cd <project_dir>
make          # builds release/game from src/*.cpp
make run      # builds (if needed) and runs release/game
make clean    # removes object files and the binary
```
These Makefiles compile with `gcc` (linking as C++ via `-lstdc++`) using `-std=c11` and `` `sdl2-config --cflags` ``, and link `-lSDL2 -lSDL2_image -lSDL2_ttf -lSDL2_mixer -lSDL2_gfx`. Required system packages (Ubuntu/Debian): `libsdl2-dev libsdl2-image-dev libsdl2-ttf-dev libsdl2-mixer-dev libsdl2-gfx-dev`. The binary must be run from (or with its working directory set to) `release/`, since it loads images/fonts/audio via relative paths from that directory.

`driver/`'s `Makefile` builds cleanly as-is (`driver/.claude/skills/run-driver/driver.sh` wraps `make` plus an Xvfb/`xdotool` verification harness, same pattern as the other `run-*` skills below). `super_rapid_fire/`'s `make` is actually broken: its `src/` holds four independent full-program variants (each with its own `main()`), and the Makefile's `wildcard src/*.cpp` compiles+links all of them together, which fails outright (two of the four don't even compile individually). Use `super_rapid_fire/.claude/skills/run-super-rapid-fire/driver.sh build` instead — it compiles the one variant (`src/srf3.cpp`) that both builds clean and matches the assets present in `release/`. That skill also has a `run`/`all` mode that launches the game under Xvfb and drives it with `xdotool` for verification/screenshots — see its `SKILL.md` for details.

**Loose single-file SDL2 projects** (everything else with a bare `<name>.cpp`): compile manually, e.g.
```
g++ -o <name> <name>.cpp `sdl2-config --cflags --libs` -lSDL2_image -lSDL2_ttf
```
Add `-lSDL2_mixer` / `-lSDL2_net` / `-lSDL2_gfx` if the source `#include`s them (check the top of the `.cpp` file and the project's `readme.md`, which often documents the exact compile invocation and required assets). These projects typically expect image/font/audio assets in the working directory at runtime; missing assets will fail at init, not compile.

Some loose single-file projects (e.g. `qix/`) don't actually ship the assets their `readme.md` says to provide — the game compiles fine but exits immediately at runtime without them. `qix/.claude/skills/run-qix/driver.sh build` generates trivial placeholder assets (solid-color marker/spark PNGs, a copied system font) to work around this; see that skill's `SKILL.md` for why and for the `run`/`all` mode that launches under Xvfb and drives the game with `xdotool` for verification/screenshots.

**Python (`June18th_stock/`):**
```
pip install pandas numpy yfinance matplotlib
python3 stock.py
```

**Web (`Jun16/`):** open `index.html` in a browser, or serve statically, e.g. `python3 -m http.server` from within `Jun16/`.

There are no automated tests anywhere in this repo. "Verification" mentioned in some readmes (Valgrind runs, manual compile checks) was done ad hoc by the AI that generated the code and is not reproducible via a command — don't assume a test suite exists.

## Conventions and gotchas

- Most `readme.md` files are raw, lightly-edited AI chat output (compile instructions, "verification" notes, or feature changelogs) rather than curated documentation — read them for the specific compile/asset requirements of that project, but don't expect consistent formatting.
- Games rendering via SDL2 commonly define a fixed logical resolution (e.g. `SCREEN_WIDTH`/`SCREEN_HEIGHT` or `VIRTUAL_WIDTH`/`VIRTUAL_HEIGHT` constants near the top of the main `.cpp`) and expect fixed-size sprite assets (commonly 32x32 or similar, noted per-project in its readme) — check these constants before adding art assets.
- `.save`, `.save1`, `.save2`, `.witherrors`, `.working1`-style files inside some `src/` dirs (e.g. `grok_space/src/`, `seek_updatev2/src/`, `super_rapid_fire/src/`) are manual backups/snapshots of the AI generation process, not build artifacts or files referenced by the Makefile — the Makefile only compiles `src/*.cpp`.
- When multiple similarly-named directories exist for the same game (`super_rapid_fire/`, `srf/`, `srf2/`), they are successive iterations/snapshots rather than a single canonical source — check readmes/timestamps to determine which is most current before editing, and don't assume changes in one propagate to the others.
- Binary/media assets (`.png`, `.webp`, `.wav`, `.ttf`, `.bmp`, `.xcf`) are committed directly alongside source; there's no asset pipeline or generation step.
