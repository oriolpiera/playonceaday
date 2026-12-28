# Fifth Game — "Sand Sort"

Status: implemented (daily + practice, deterministic, headless tests). Game id `sand_sort`.
Inspired by *Sand Loop: Color Sort Puzzle* (Voodoo): sand artwork is collected by buckets on a
conveyor; bucket board has locked (face-down) buckets unlocked by adjacency. This adaptation
is turn-based and deterministic (no real-time belt, no per-grain physics).

## 1. Rules (exact)

1. **Artwork**: `columns` of coloured sand blocks. Each column is a bottom -> top stack;
   only the bottom block of each column is accessible. Block counts per colour equal the
   total capacity of that colour's buckets.
2. **Board buckets**: `grid_cols x grid_rows` buckets `{color, locked}`. A locked bucket cannot
   be sent; sending a bucket unlocks its orthogonal neighbours (becomes bright, padlock off).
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
  "bucket_capacity": 4,
  "conveyor_capacity": 5,
  "columns": [[0, 2, 1, ...], [1, 0, ...], ...],
  "grid_cols": 3,
  "grid_rows": 3,
  "buckets": [{ "color": 0, "locked": false }, { "color": 2, "locked": true }],
  "solution": [3, 0, 7, ...]
}
```

- `columns[w]`: colour indices bottom -> top.
- `buckets[i]`: board cell `y * grid_cols + x`.
- `solution`: bucket indices in send order (a valid playthrough).

## 3. Generation (seeded, deterministic, solver-verified)

`games/sand_sort/sand_generator.gd`:
1. Shuffle the block colour multiset (`per_color * capacity` blocks per colour) into
   `columns` random stacks with bounded heights (each column starts with 1 block, the rest
   distributed randomly up to `ceil(total/columns)+3`).
2. Shuffle bucket colours (`per_color` per colour) onto the bucket grid; lock a fraction
   (`locked_fraction`) of cells, always leaving at least one unlocked.
3. `SandSolver.solve` (DFS, node-limited, memoised on state key) searches for a send order
   that respects locks and never clogs the conveyor; move ordering prefers buckets whose
   colour is currently accessible. If no order is found the candidate is re-rolled
   (phase 2 drops locks as a fallback). Generation takes ~0-2 ms per level.
4. `solution` = found order. `SandValidator` checks schema, colour totals, lock legality,
   conveyor capacity and replays `solution` to full completion.

| d | colours | cap | buckets | grid | columns | locked | blocks |
|---:|---:|---:|---:|---|---:|---:|---:|
| 1 | 2 | 3 | 4 | 2x2 | 4 | 25% | 12 |
| 2 | 3 | 3 | 6 | 3x2 | 5 | 33% | 18 |
| 3 | 3 | 4 | 9 | 3x3 | 6 | 33% | 36 |
| 4 | 4 | 4 | 12 | 4x3 | 7 | 33% (daily + practice default) | 48 |
| 5 | 4 | 5 | 12 | 4x3 | 7 | 45% | 60 |
| 6 | 5 | 4 | 15 | 5x3 | 8 | 45% | 60 |

## 4. Files & verification

- `sand_rules.gd` (full_resolve, columns_empty, bottom_colors) — pure.
- `sand_solver.gd` (DFS with memo + node limit) — pure.
- `sand_generator.gd`, `sand_validator.gd` — pure.
- `sand_block_view.gd`, `sand_bucket_view.gd`, `sand_grain.gd`, `sand_sort_game.gd` — views/controller.
- `tests/test_sand_generator.gd`: rules (round-robin, blocked sand, leftovers), determinism,
  invariants, validator negatives, 150-seed sweep, 50-date daily sweep.
- `tests/smoke_sand_game.tscn`: daily solution playthrough, locked tap rejected, adjacency
  unlock + win on tiny level, stuck when conveyor clogs, practice run.
- Locked seed: `sand_sort` 2026-12-28 -> `1201531069`.

## 5. Out of scope

No real-time belt, no per-grain physics sand simulation (turn-based deterministic adaptation),
no accounts/ads/leaderboards/hints.
