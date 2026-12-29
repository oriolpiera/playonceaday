# Play Once a Day — 14 daily games

Godot 4.8 + GDScript daily game platform prototype. Fourteen games behind a shared shell
(home hub, schedule, per-game save/streak, practice, overlays, juice, placeholder SFX):
thirteen daily puzzles plus the Farm Tycoon tick-driven resource mini-game.
A hamburger menu (top-right, hub and every game) opens a drawer with the difficulty
selector: Default (each game's own daily/practice levels) or a global Level 1..6 override
(clamped to each game's max). The choice is persisted in `progress.json` (`settings.difficulty`)
and applies to daily and practice; changing it in a game restarts the current board.

Difficulty defaults are calibrated for 1–3 minute sessions (Level 1–2 remain quick warm-ups):

| Game | Daily default | Practice default | Daily board |
|---|---:|---:|---|
| Bolt Sort | 6 | 5 | 30 screws, 10 colours, 5 of 10 boxes open, 10–12 plates |
| Pipe Rotate | 4 | 3 | 7x7 (par ~86–122) / practice 6x6 (par ~58–85) |
| Lights Out | 4 | 4 | 6x6, par ~12–18 |
| Pixel Pop | 4 | 4 | 6x6, 4 colours, 20% hard pixels |
| Sand Sort | 4 | 4 | 12 buckets (4x3), 48 blocks, 7 columns |
| Cube Arrows | 4 | 3 | 6 faces 4x4, 72% filled (~54–75 arrows) |
| Long Arrows | 4 | 3 | 6 faces 4x4, long bent + cross-face arrow paths (~22–28 arrows) |
| Nonogram | 4 | 3 | 8x8 picture logic / practice 7x7 |
| Parking Jam | 4 | 3 | 8x8 lot, 12 vehicles (3 buses), 5 cone obstacles |
| Water Sort | 4 | 3 | 5 colours, capacity 4, 7 bottles (2 empty), 20 liquid units |
| Block Jam | 4 | 3 | 8x8, 8 blocks, 5 colours, 4 walls |
| Goods Sort | 4 | 3 | 6 shelves x 5 slots, 27 goods (9 triples), 5 kinds, 3 shuffle moves |
| Sushi Skewers | 4 | 3 | 5 skewer rows, 10 orders (~50 pieces), 5 ingredients, 3 active customers, belt capacity 5 |
| Farm Tycoon | 4 | 3 | goal 1700 coins, 7→11 chickens, 2 coop upgrades, ref ~104 s |

- Design: `docs/design/bolt-sort-slice.md`, `docs/design/pipe-rotate.md`, `docs/design/lights-out.md`, `docs/design/pixel-pop.md`, `docs/design/sand-sort.md`, `docs/design/cube-arrows.md`, `docs/design/long-arrows.md`, `docs/design/nonogram.md`, `docs/design/parking-jam.md`, `docs/design/water-sort.md`, `docs/design/block-jam.md`, `docs/design/goods-sort.md`, `docs/design/sushi-skewers.md`, `docs/design/farm.md`
- Games:
  - **Bolt Sort** — screw sort with locked colour boxes until a box completes (can get stuck).
  - **Pipe Rotate** — rotate grid tiles to connect water from the source; moves vs par.
  - **Lights Out** — tap to toggle crosses of lights, turn everything off; exact par.
  - **Pixel Pop** — Pixel Flow-style: simple pixel-art picture boards, 3 parallel shooter queues + bench, peel layers, hard pixels, moves vs achievable par.
  - **Sand Sort** — Sand Loop-style: send buckets onto a 5-slot conveyor to collect layered sand artwork; locked buckets unlock by adjacency; conveyor can clog (stuck).
  - **Cube Arrows** — rotate a 3D cube and tap arrows that can slide out along their face without hitting another arrow.
  - **Long Arrows** — white cube covered in long, bendable black arrow paths (some wrap across cube edges); rotate, free arrows whose head-to-edge ray is clear, and watch them snake out along their path.
  - **Nonogram** — picture-logic grid with row/column clue chips; tap cycles empty/fill/X, drag paints, solved picture reveals in colour.
  - **Parking Jam** — top-down parking lot of cars and buses; tap a vehicle to drive it out if its lane to the border is clear.
  - **Water Sort** — tap-tap bottle pouring: move contiguous top colour runs into empty or matching bottles, sort every colour, avoid deadlocks.
  - **Block Jam** — slide coloured blocks to matching border gates through walls and blockers; can get stuck.
  - **Goods Sort** — move exposed goods between limited shelves; three identical goods clear with a pop (can get stuck).
  - **Sushi Skewers** — tap the top piece of 5 skewer rows to place sushi on a circular conveyor table with limited belt slots; active customers take matching pieces in recipe order and a full belt jams the kitchen.
  - **Farm Tycoon** — 100 ms tick-driven farm resource mini-game: tap eggs into the tray and sell them, buy feed and chickens, hire the farmer (auto-collect + restock) and the seller (auto-sell), and upgrade the coop for more chickens, ground slots and tray room; deadlocks (stuck) if the farm runs out of feed and coins.
- Daily mapping: `data/schedule.json` rotates the fourteen games by date; registry in `core/game_registry.gd`.

## Run

```bash
godot --path .            # hub -> today's daily (or practice any game)
```

Requires Godot 4.8 (binary installed at `~/.local/bin/godot`).

## Tests

```bash
# pure / headless
godot --headless --path . -s tests/test_level_generator.gd   # bolt: generator+validator+solver, 1200 seeds
godot --headless --path . -s tests/test_pipe_generator.gd    # pipe: generator+validator, 750 seeds
godot --headless --path . -s tests/test_lights_generator.gd  # lights: GF(2) solver vs BFS, generator+validator, 600 seeds
godot --headless --path . -s tests/test_pixel_generator.gd   # pixel: exposure/laps, generator+validator+solution replay, 500 seeds
godot --headless --path . -s tests/test_sand_generator.gd    # sand: rules, DFS solver, generator+validator, 150 seeds
godot --headless --path . -s tests/test_cube_generator.gd    # cube: rules, generator+validator, 180 seeds
godot --headless --path . -s tests/test_long_arrows_generator.gd  # long arrows: rules, constructive generator+validator, 180 seeds
godot --headless --path . -s tests/test_nonogram_generator.gd  # nonogram: pictures, solver, generator+validator, 360 seeds
godot --headless --path . -s tests/test_parking_jam_generator.gd  # parking jam: rules, constructive generator+validator, 360 seeds
godot --headless --path . -s tests/test_water_sort_generator.gd   # water sort: rules, reverse-pour generator+validator+solver, 360 seeds
godot --headless --path . -s tests/test_block_jam_generator.gd  # block jam: rules, solver, generator+validator, 360 seeds
godot --headless --path . -s tests/test_goods_sort_generator.gd # goods sort: rules, solver, generator+validator, 360 seeds
godot --headless --path . -s tests/test_sushi_skewers_generator.gd  # sushi skewers: rules, closure, generator+validator, 360 seeds
godot --headless --path . -s tests/test_farm_generator.gd    # farm: rules, policy, generator+validator, 360 seeds
godot --headless --path . -s tests/test_schedule.gd          # registry, schedule, locked seeds

# scene smoke tests (autoloads + real scenes)
godot --headless --path . tests/smoke_game.tscn              # bolt: full playthrough, locks, stuck, save
godot --headless --path . tests/smoke_pipe_game.tscn         # pipe: daily + practice playthrough, save
godot --headless --path . tests/smoke_lights_game.tscn       # lights: daily solved at par + practice, save
godot --headless --path . tests/smoke_pixel_game.tscn        # pixel: daily solution replay, illegal send, stuck, practice
godot --headless --path . tests/smoke_sand_game.tscn         # sand: daily solution, locked tap, unlock, stuck, practice
godot --headless --path . tests/smoke_cube_game.tscn         # cube: daily solution, rotation, blocked tap, stuck cycle, practice
godot --headless --path . tests/smoke_long_arrows_game.tscn  # long arrows: daily solution, bent arrow tap, rotation, stuck, practice
godot --headless --path . tests/smoke_nonogram_game.tscn     # nonogram: daily solution, X cycle, wrong line, menu restart, practice
godot --headless --path . tests/smoke_parking_jam_game.tscn  # parking jam: daily solution, blocked tap, stuck, practice, menu
godot --headless --path . tests/smoke_water_sort_game.tscn   # water sort: daily solution, illegal pour, stuck, practice, menu restart
godot --headless --path . tests/smoke_block_jam_game.tscn    # block jam: daily solution, blocked moves, stuck, practice, menu
godot --headless --path . tests/smoke_goods_sort_game.tscn     # goods sort: daily solution, triple clear, illegal/stuck, practice, menu restart
godot --headless --path . tests/smoke_sushi_skewers_game.tscn  # sushi skewers: daily solution, tap serve, belt buffer, stuck, practice, menu
godot --headless --path . tests/smoke_farm_game.tscn           # farm: daily solution replay, taps/buttons, coop upgrade, farmer/seller automation, stuck, practice, menu
godot --headless --path . tests/smoke_menu.tscn              # hamburger difficulty menu: drawer, save, resolve, restart plumbing
```

## Dev tools

```bash
# Dump a generated level as JSON (bolt)
godot --headless --path . -s tools/dump_level.gd -- --date 2026-12-28
godot --headless --path . -s tools/dump_level.gd -- --seed 42 --difficulty 3

# Render preview PNGs (needs a display)
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --home --out /tmp/hub.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game bolt_sort --date 2026-12-28 --out /tmp/bolt.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game pipe_rotate --date 2026-12-28 --out /tmp/pipe.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game pipe_rotate --win --out /tmp/pipe_win.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game lights_out --date 2026-12-28 --out /tmp/lights.png
```

## Android release (signed APK)

Full runbook: `docs/release-android.md`. Short version:

```bash
# local: needs Godot 4.8 export templates + Android SDK (platforms;android-36, build-tools;36.1.0) + JDK 17
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/.android-keys/playonceaday-release.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="playonceaday"
tools/build_android_release.sh --bump --version-name 1.0.1   # prompts password, verifies signature

# remote: one command does test gate, version bump commit, push main, tag, CI watch, verify
tools/publish_release.sh 1.0.1

# (manual alternative) push a tag; GitHub Actions builds and attaches the APK to the Release
git tag v1.0.0 && git push origin v1.0.0
```

CI secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`.

## Layout

```
core/                 daily_seed, daily_schedule, game_registry, game_session,
                      save_manager, audio_manager
games/bolt_sort/      generator, solver, validator, views, controller
games/pipe_rotate/    generator, validator, tile view, controller
games/lights_out/     generator, GF(2) solver, validator, tile view, controller
games/pixel_pop/      rules (exposure/lap), picture library, generator, validator, views, controller
games/sand_sort/      rules (conveyor resolve), DFS solver, generator, validator, views, controller
games/cube_arrows/    rules (removal), generator, validator, orthographic cube view, fly view, controller
games/long_arrows/    surface geometry, rules (long path rays), constructive generator, validator, white cube view, snake fly view, controller
games/nonogram/       picture library, clues, solver, generator, validator, cell/clue/board views, controller
games/parking_jam/    rules (ray-clear exits), constructive generator, validator, top-down lot/view, controller
games/water_sort/     rules (pour/top run), reverse-pour generator, solver, validator, bottle view, stream view, controller
games/block_jam/      rules (slide/exit), iterative solver, generator, validator, board/gate/block views, controller
games/goods_sort/     rules (triples), DFS solver, reverse-deal generator, validator, shelf/item views, controller
games/sushi_skewers/  rules (belt closure), pick-sequence generator, validator, ingredient/skewer/order/belt views, controller
games/farm/           rules (tick sim), greedy reference policy, generator, validator, scene/chicken/egg/worker views, controller
scenes/               home.* (hub)
scripts/ui/           arcade_style, arcade_backdrop, arcade_surface (shared glossy look),
                      ui_style, win_overlay, stuck_overlay, hamburger_menu, menu_button
scripts/fx/           juice.gd (shared)
data/                 schedule.json + <game>/difficulty.json for each game
tests/                headless + scene smoke suites
tools/                dump_level, capture_preview, build_android_release.sh, publish_release.sh
export_presets.cfg    Android export preset (no secrets)
.github/workflows/    android-release.yml (tag-triggered signed APK + GitHub Release)
```
