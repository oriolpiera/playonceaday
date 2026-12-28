# Play Once a Day — Bolt Sort slice

Godot 4.8 + GDScript prototype of a daily screw-sort puzzle ("Bolt Sort").
Design: `docs/design/bolt-sort-slice.md`.

## Run

```bash
godot --path .            # play (Home -> Daily / Practice)
```

Requires Godot 4.8 (binary installed at `~/.local/bin/godot`).

## Tests

```bash
godot --headless --path . -s tests/test_level_generator.gd   # generator + validator, 1200 seeds
godot --headless --path . tests/smoke_game.tscn              # full playthrough + save/streak logic
```

## Dev tools

```bash
# Dump a generated level as JSON
godot --headless --path . -s tools/dump_level.gd -- --date 2026-12-28
godot --headless --path . -s tools/dump_level.gd -- --seed 42 --difficulty 3

# Render preview PNGs (needs a display)
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --date 2026-12-28 --out /tmp/board.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --home --out /tmp/home.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --win --out /tmp/win.png
```

## Layout

```
core/                 daily_seed, save_manager, audio_manager, game_session (autoloads)
games/bolt_sort/      pure generator/validator + views + board controller + win overlay
scenes/               home.tscn
scripts/ui/           shared UI style helpers
data/bolt_sort/       difficulty table
tests/                headless test suites
tools/                dump_level, capture_preview
```
