# Seventh Game — "Long Arrows"

Status: implemented (daily + practice, deterministic, headless tests). Game id `long_arrows`.
Inspired by the white-cube long-arrow puzzle shown by the user (*Arrow Cube 3D* / *Arrow
Free 3D* style): a white cube covered in thick black arrow paths, many of them several
cells long and bent around corners. Pure 2D orthographic projection (no Godot 3D nodes);
drag to rotate the cube.

## 1. Rules (exact)

1. **Cube**: 6 faces, each a `size x size` grid of cells.
2. **Arrows**: each arrow is a contiguous orthogonal path of cells (tail -> head), stored
   as `{"face", "dir", "cells"}` where `cells` is ordered tail to head and `dir` is the exit
   direction at the head (`0 = up`, `1 = right`, `2 = down`, `3 = left`). A single face cell
   belongs to at most one arrow; some cells may stay empty.
3. **Removal**: an arrow can leave when every cell from its head to the face edge in `dir`
   is empty. Any arrow cell on that ray blocks it, including its own body; blockers only
   matter on the arrow's own face.
4. **Monotonicity**: removing an arrow only frees cells, never blocks another arrow. So a
   board is solvable iff greedy removal clears it, and any legal move order works.
5. **Rotation**: drag rotates the cube (yaw free, pitch clamped); tap picks the visible face
   cell under the pointer and resolves the arrow occupying that cell. Tapping a blocked
   arrow flashes it red and shakes the cube.
6. **Win**: every arrow on all 6 faces is freed. **Stuck**: no arrow has a clear exit while
   arrows remain (only possible on injected/malformed levels; generated levels are
   guaranteed solvable) -> `STUCK!` overlay.
7. No par: moves always equal the arrow count. Score is time; daily recorded only on win;
   practice keeps best time per game.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "long_arrows",
  "seed": 323322781,
  "difficulty": 4,
  "size": 4,
  "min_len": 2,
  "max_len": 5,
  "arrows": [
    {"face": 0, "dir": 1, "cells": [0, 1]},
    {"face": 0, "dir": 0, "cells": [4, 5, 2]}
  ],
  "solution": [1, 0]
}
```

- `arrows[i].cells`: local row-major cell indices, tail -> head.
- `solution`: arrow ids in a legal removal order.

## 3. Generation (seeded, deterministic, constructive)

`games/long_arrows/long_arrows_generator.gd` builds each face without search:
1. Cell state is `0` free, `1` claimed by an already placed arrow, `2` reserved because an
   earlier arrow's exit ray crosses it.
2. Grow a random self-avoiding path of length `min_len..max_len` over free cells; its last
   step gives `dir`. Reject the path if its own body lies on the head ray.
3. Place it: mark its cells `1`; every free cell on its head ray becomes `2`. The ray may
   cross cells of already placed arrows (they leave earlier) and reserved/empty cells, but
   never future arrows, so earlier arrows stay removable. Placement order is a valid
   solution by construction (confirmed with `LongArrowsRules.solve`).
4. Generate `CANDIDATES = 24` layouts per face and keep the highest coverage (tie: most
   arrows).
5. `LongArrowsValidator` checks schema, arrow count, bounds, overlap, path adjacency,
   head-direction consistency, and replays `solution` verifying each arrow is unblocked
   when it leaves.

| d | size | len | arrows | coverage | daily / practice |
|---:|---:|---|---:|---:|---|
| 1 | 3 | 2–3 | 21–24 | 94–100% | |
| 2 | 3 | 2–4 | 19–24 | 96–100% | |
| 3 | 4 | 2–4 | 31–36 | 90–98% | practice default |
| 4 | 4 | 2–5 | 28–34 | 93–98% | daily default |
| 5 | 5 | 2–5 | 38–47 | 86–93% | |
| 6 | 6 | 3–6 | 41–48 | 83–89% | |

Generation takes ~3–13 ms per level; the solver-free construction makes rejection sampling
unnecessary.

## 4. Files & verification

- `long_arrows_rules.gd` (direction_between, ray_cells, build_occupancy, is_arrow_removable,
  clear_arrow, solve, has_any_move) — pure.
- `long_arrows_generator.gd`, `long_arrows_validator.gd` — pure.
- `long_arrows_view.gd` (orthographic white cube, long-arrow path/arrowhead geometry,
  rotation, hit-testing, drawing) and `long_arrows_fly.gd` (slide-out animation) — views.
- `long_arrows_game.gd` — controller (input, drag/tap, progress, save/win/stuck).
- `tests/test_long_arrows_generator.gd`: rules (rays, blocked/free bent arrows, self-block,
  cycle), determinism, invariants (length/coverage), validator negatives, 180-seed sweep,
  50-date daily sweep.
- `tests/smoke_long_arrows_game.tscn`: daily solution playthrough + save, drag rotation,
  blocked bent arrow tap + red flash, freed arrow tap + win on a tiny level, stuck cycle,
  practice run.
- Locked seed: `long_arrows` 2026-12-28 -> `323322781`.

## 5. Out of scope

No arrows wrapping across cube edges (each arrow lives on one face), no 3D meshes/Godot 3D
nodes, no undo/hints, no accounts/ads/leaderboards.
