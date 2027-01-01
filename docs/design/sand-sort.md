# Fifth Game — "Sand Sort"

Status: implemented (daily + practice, deterministic, headless tests). Game id `sand_sort`.
Inspired by *Sand Loop: Color Sort Puzzle* (Voodoo): sand artwork is collected by buckets on a
conveyor; bucket board has locked (face-down) buckets unlocked by adjacency. This adaptation
is turn-based and deterministic (no real-time belt, no per-grain physics).

## 1. Rules (exact)

1. **Artwork**: a 30x30 pixel-art picture (`columns` of 30 pixels, bottom -> top colour
   stacks). Only the bottom pixel of each column is accessible. Block counts per colour
   equal the total fill of that colour's buckets: each picture colour count is a multiple
   of 6, and `color_capacities[c] = pixels_of_colour[c] / per_color`.
2. **Board buckets**: `grid_cols x grid_rows` buckets `{color, locked}`. Only the
   **top row** is selectable: each column compacts upward when a bucket is sent, so its
   next bucket slides into the top row. A locked bucket cannot be sent; sending a bucket
   unlocks its current orthogonal neighbours (top-row left/right and the bucket directly
   below, which rises into the freed slot).
3. **Conveyor**: ordered list of at most `conveyor_capacity = 5` buckets.
4. **Send**: tap a face-up bucket -> it moves to the conveyor (needs a free slot) and the
   conveyor resolves automatically.
5. **Resolve** (`SandRules.full_resolve`): round-robin passes. On each pass each conveyor
   bucket (in order) collects one accessible block (bottom of the leftmost column with its
   colour); buckets whose remaining capacity hits 0 leave the conveyor immediately.
   Passes repeat until one pass collects nothing.
6. **Win**: all buckets sent, conveyor empty and artwork empty (guaranteed together by the
   colour totals). **Stuck**: after resolution the conveyor is full (5) while buckets remain
   on the board -> `STUCK!` overlay (retry same board / home).
7. No par: every bucket is sent exactly once, so moves = bucket count. Score is time; daily
   recorded only on win; practice keeps best time per game.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "sand_sort",
  "seed": 1201531069,
  "difficulty": 3,
  "colors": 3,
  "per_color": 3,
  "color_capacities": [126, 35, 100],
  "conveyor_capacity": 5,
  "picture": "flower_field_30",
  "columns": [[0, 2, 1, ...], [1, 0, ...], ...],
  "grid_cols": 3,
  "grid_rows": 3,
  "buckets": [{ "color": 0, "locked": false }, { "color": 2, "locked": true }],
  "solution": [3, 0, 7, ...]
}
```

- `columns[w]`: colour indices bottom -> top (30 columns, each 30 pixels tall).
- `picture`: name of the 30x30 sand artwork matrix in `sand_pictures.gd`.
- `color_capacities[c]`: fill needed by each bucket of colour `c` (legacy levels may use a
  uniform `bucket_capacity` instead).
- `buckets[i]`: board cell `y * grid_cols + x`.
- `solution`: bucket indices in send order (a valid playthrough).

## 3. Generation (seeded, deterministic, solver-verified)

`games/sand_sort/sand_generator.gd`:
1. `SandPictures.pick(seed, colors)` chooses a curated 30x30 pixel-art picture using the
   first `colors` palette entries (2–5 colours). Every colour count is a multiple of 6.
2. The picture matrix becomes 30 columns (bottom -> top); bucket capacity per colour is
   `pixels_of_colour / per_color`, so every bucket fills exactly and the whole picture drains.
3. Shuffle bucket colours (`per_color` per colour) onto the bucket grid; lock a fraction
   (`locked_fraction`) of cells, always leaving at least one unlocked.
4. `SandSolver.solve` (DFS, node-limited, memoised on state key) searches for a send order
   that only picks top-row buckets, respects locks and never clogs the conveyor; move
   ordering prefers buckets whose colour is currently accessible. If no order is found the
   candidate is re-rolled (phase 2 drops locks as a fallback).
5. `solution` = found order. `SandValidator` checks schema, colour totals, per-colour
   capacities, lock legality, conveyor capacity and replays `solution` to full completion.

| d | colours | per colour | buckets | grid | picture | locked |
|---:|---:|---:|---:|---|---|---:|
| 1 | 2 | 2 | 4 | 2x2 | 30x30 | 25% |
| 2 | 3 | 2 | 6 | 3x2 | 30x30 | 33% |
| 3 | 3 | 3 | 9 | 3x3 | 30x30 | 33% |
| 4 | 4 | 3 | 12 | 4x3 | 30x30 | 33% (daily + practice default) |
| 5 | 4 | 3 | 12 | 4x3 | 30x30 | 45% |
| 6 | 5 | 3 | 15 | 5x3 | 30x30 | 45% |

## 3.5 Visual rendering (granular mosaic)

The puzzle logic stays pixel-based; the artwork is a 30x30 sand drawing (minimum 25x25
for every level, low levels included).
- `sand_pictures.gd` holds hand-drawn 30x30 picture matrices: `sunset_sea_30`,
  `flower_power_30` (2 colours), `flower_field_30`, `watermelon_picnic_30` (3),
  `beach_day_30`, `sailboat_30` (4), `crab_beach_30`, `jellyfish_sea_30` (5).
- `sand_art_view.gd` renders every logic pixel as a 6x6 mosaic of sand grains (30x30
  pixels -> 180x180 grains, no gaps between grains) with per-grain shade ramps, mineral
  flecks and a light/dark bevel, cached as small grain textures so draining stays smooth.
  The view keeps its own copy of the columns: `_animate_send` calls `play_drain` so
  blocks disappear progressively (with a short settle-down motion) instead of vanishing in
  one frame, and emits `block_drained` for every removed block to spawn a slow grain
  stream falling into the receiving bucket. The bucket gauge fills smoothly over the same
  drain time (`SandBucketView.animate_collected`).
- `sand_grain.gd` is a tiny square pixel grain.
- `sand_bucket_view.gd` loads the ComfyUI bucket sprites (one per palette colour,
  transparent PNG) and overlays the count/padlock; it keeps the dithered vector
  bucket as fallback if a sprite is missing. The Sand Sort screen uses a
  beach-coloured backdrop (`ArcadeBackdrop.use_beach_field` →
  `ArcadeStyle.beach_field`) while the rest of the app keeps its indigo background.

## 4. Files & verification

- `sand_rules.gd` (full_resolve, columns_empty, bottom_colors, top-row board helpers) — pure.
- `sand_pictures.gd` (curated 30x30 artwork matrices) — pure.
- `sand_solver.gd` (DFS with memo + node limit) — pure.
- `sand_generator.gd`, `sand_validator.gd` — pure.
- `sand_art_view.gd`, `sand_bucket_view.gd` (ComfyUI sprites in
  `assets/sand_sort/bucket_red.png`, `bucket_yellow.png`, `bucket_green.png`,
  `bucket_blue.png`, `bucket_violet.png`, generated locally with Flux.2 Klein +
  BiRefNet alpha, vector fallback), `sand_grain.gd`, `sand_sort_game.gd` —
  views/controller. The Sand Sort screen uses a beach-coloured backdrop
  (`ArcadeBackdrop.use_beach_field` → `ArcadeStyle.beach_field`) while the rest of the app
  keeps its indigo background.
- `tests/test_sand_generator.gd`: rules (round-robin, blocked sand, leftovers, top-row
  gating), determinism, 30x30 artwork + per-colour capacities, validator negatives,
  180-seed sweep, 50-date daily sweep.
- `tests/smoke_sand_game.tscn`: daily solution playthrough, locked tap rejected, adjacency
  unlock + win on tiny level, stuck when conveyor clogs, practice run.
- Locked seed: `sand_sort` 2026-12-28 -> `1201531069`.

## 5. Out of scope

No real-time belt, no per-grain physics sand simulation (turn-based deterministic adaptation),
no accounts/ads/leaderboards/hints.
