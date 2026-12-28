# Play Once a Day — Bolt Sort + Pipe Rotate + Lights Out + Pixel Pop

Godot 4.8 + GDScript daily puzzle platform prototype. Four games behind a shared shell
(home hub, schedule, per-game save/streak, practice, overlays, juice, placeholder SFX).

- Design: `docs/design/bolt-sort-slice.md`, `docs/design/pipe-rotate.md`, `docs/design/lights-out.md`, `docs/design/pixel-pop.md`
- Games:
  - **Bolt Sort** — screw sort with locked colour boxes until a box completes (can get stuck).
  - **Pipe Rotate** — rotate grid tiles to connect water from the source; moves vs par.
  - **Lights Out** — tap to toggle crosses of lights, turn everything off; exact par.
  - **Pixel Pop** — Pixel Flow-style: send shooters from queue/bench to peel a pixel picture layer by layer; bench capacity, hard pixels, moves vs achievable par.
- Daily mapping: `data/schedule.json` rotates the four games by date; registry in `core/game_registry.gd`.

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
godot --headless --path . -s tests/test_schedule.gd          # registry, schedule, locked seeds

# scene smoke tests (autoloads + real scenes)
godot --headless --path . tests/smoke_game.tscn              # bolt: full playthrough, locks, stuck, save
godot --headless --path . tests/smoke_pipe_game.tscn         # pipe: daily + practice playthrough, save
godot --headless --path . tests/smoke_lights_game.tscn       # lights: daily solved at par + practice, save
godot --headless --path . tests/smoke_pixel_game.tscn        # pixel: daily solution replay, illegal send, stuck, practice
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

## Layout

```
core/                 daily_seed, daily_schedule, game_registry, game_session,
                      save_manager, audio_manager
games/bolt_sort/      generator, solver, validator, views, controller
games/pipe_rotate/    generator, validator, tile view, controller
games/lights_out/     generator, GF(2) solver, validator, tile view, controller
games/pixel_pop/      rules (exposure/lap), generator, validator, views, controller
scenes/               home.* (hub)
scripts/ui/           ui_style, win_overlay, stuck_overlay (shared)
scripts/fx/           juice.gd (shared)
data/                 schedule.json + <game>/difficulty.json for each game
tests/                headless + scene smoke suites
tools/                dump_level, capture_preview
```
