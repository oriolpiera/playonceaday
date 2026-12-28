# Second Game + Shared Core Extraction — "Pipe Rotate"

Status: implemented (daily + practice, deterministic, headless tests). Working title **Pipe Rotate**.

## 1. Why this second game

Chosen to force the real extraction: different input (tap-to-rotate on a grid) and different
win logic (flood fill) from Bolt Sort's plates/screws/boxes. No fail state; challenge is
efficiency (moves vs par), like a Wordle-style daily metric.

## 2. Rules

1. Grid `size x size` (4x4 .. 8x8 by difficulty). One border cell is the **source**.
2. Each tile has 1..4 pipe connectors (N/E/S/W). Together they form a spanning tree rooted
   at the source, so the solved board connects every cell.
3. Tap a tile → rotates 90° clockwise (animated 0.12 s).
4. Water flows from the source through matching connectors. Progress shown as `wet / total`.
5. Win when all `size²` tiles are wet (equivalent connectivity is allowed: e.g. a straight
   pipe rotated 180° still counts).
6. Each tile starts needing `1..scramble_max` clockwise taps to reach its solved rotation;
   `par` = sum of those needs. Result line shows `Moves / Par` and `PERFECT!` if `moves <= par`.
7. No fail state. Daily recorded only on win; practice keeps best time per game.

## 3. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "pipe_rotate",
  "seed": 20261228,
  "difficulty": 3,
  "size": 6,
  "source": 21,
  "par": 58,
  "tiles": [
    { "mask": 5, "rot": 3 }
  ]
}
```

- `source`: cell index `y * size + x`, guaranteed on the border.
- `mask`: 4-bit connectors in the solved orientation: bit0=N, bit1=E, bit2=S, bit3=W.
- `rot`: initial clockwise quarter-turns applied to `mask`; tiles need `(4 - rot) % 4` taps.
- `par`: sum of needed taps over all tiles.

## 4. Generation (seeded, deterministic)

1. `seed = DailySeed.for_date("pipe_rotate", date)`; difficulty params from
   `data/pipe_rotate/difficulty.json`.
2. Pick random border cell as source.
3. Grow a spanning tree with randomized DFS; set connector bits on both ends of each edge.
4. Scramble: per tile pick `need ∈ [1, scramble_max]`, `rot = (4 - need) % 4`; resample if
   the initial board is already fully connected (validator checks this too).
5. Validator (pure): schema, size, source on border, tile masks/rot ranges, par match,
   solved state connects every cell, initial state is not solved.

| d | size | tiles | par range (measured) | scramble_max |
|---:|---:|---:|---:|---:|
| 1 | 4 | 16 | 16 | 1 |
| 2 | 5 | 25 | 31–44 | 2 |
| 3 | 6 | 36 | 58–85 (practice default) | 3 |
| 4 | 7 | 49 | 86–122 (daily default) | 3 |
| 5 | 8 | 64 | 112–144 | 3 |

## 5. Shared core extraction (what game #2 forced)

Created/moved to `core/` and `scripts/` so both games use the same shell:

- `core/game_registry.gd` — `GameRegistry`: id → {title, scene, practice_difficulty}.
- `core/daily_schedule.gd` + `data/schedule.json` — `DailySchedule.game_for_date(date)`:
  rotates `rotation` list by day number, optional `overrides` map.
- `core/daily_seed.gd` — `DailySeed.for_date(game_id, date)`; bolt's seed is unchanged
  (`"bolt_sort:"` prefix preserved), pipe uses `"pipe_rotate:"`.
- `core/save_manager.gd` — v2 shape `{version:2, games:{<id>:{...}}}`; all functions take
  `game_id`; results/practice best isolated per game; auto-migrates v1 bolt-only saves.
- `core/game_session.gd` — adds `game_id`; difficulty 0 means "controller default".
- `scripts/ui/win_overlay.gd` — generic: `setup({game_id, mode, title, time_ms, lines})`.
- `scripts/ui/stuck_overlay.gd` — generic deadlock overlay (used by Bolt Sort).
- `scripts/fx/juice.gd` — `GameJuice` (shake, dust, confetti) shared.
- `scenes/home.gd` — hub: today's game from schedule + streak/CTA, plus practice per game.

Still game-specific (correctly): generators/validators/controllers/views/board layouts.
`DailyGameManager` still not needed: schedule + registry cover two games.

## 6. Out of scope

No accounts, ads, IAP, hints, leaderboards, cloud saves, art pipeline, editor.
