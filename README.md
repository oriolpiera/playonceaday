# Play Once a Day — Bolt Sort + Pipe Rotate

Godot 4.8 + GDScript daily puzzle platform prototype. Two games behind a shared shell
(home hub, schedule, per-game save/streak, practice, overlays, juice, placeholder SFX).

- Design: `docs/design/bolt-sort-slice.md`, `docs/design/pipe-rotate.md`
- Games: **Bolt Sort** (screw sort with locked colour boxes) and **Pipe Rotate** (grid rotate to connect water from the source).
- Daily mapping: `data/schedule.json` rotates games by date; registry in `core/game_registry.gd`.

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
godot --headless --path . -s tests/test_schedule.gd          # registry, schedule, seeds

# scene smoke tests (autoloads + real scenes)
godot --headless --path . tests/smoke_game.tscn              # bolt: full playthrough, locks, stuck, save
godot --headless --path . tests/smoke_pipe_game.tscn         # pipe: daily + practice playthrough, save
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
```

## Layout

```
core/                 daily_seed, daily_schedule, game_registry, game_session,
                      save_manager, audio_manager
games/bolt_sort/      generator, solver, validator, views, controller
games/pipe_rotate/    generator, validator, tile view, controller
scenes/               home.* (hub)
scripts/ui/           ui_style, win_overlay, stuck_overlay (shared)
scripts/fx/           juice.gd (shared)
data/                 schedule.json, bolt_sort/difficulty.json, pipe_rotate/difficulty.json
tests/                headless + scene smoke suites
tools/                dump_level, capture_preview
```
