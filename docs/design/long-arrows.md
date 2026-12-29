# Seventh Game — "Long Arrows"

Status: implemented (daily + practice, deterministic, headless tests). Game id `long_arrows`.
Inspired by the white-cube long-arrow puzzle shown by the user (*Arrow Cube 3D* / *Arrow
Free 3D* style): a white cube covered in thick black arrow paths, many of them several
cells long, bent around corners, and some wrapping across cube edges onto another face.
Pure 2D orthographic projection (no Godot 3D nodes); drag to rotate the cube.

## 1. Rules (exact)

1. **Cube**: 6 faces, each a `size x size` grid of cells. Cells are addressed by a global
   index `face * size * size + local_row_major_index`; boundary cells connect across cube
   edges to the adjacent face (`LongArrowsSurface.neighbor`).
2. **Arrows**: each arrow is a contiguous orthogonal path of global cells on the cube
   surface (tail -> head), stored as `{"dir", "cells"}`. Paths may cross one or more cube
   edges, so an arrow can start on one face and end on another. `dir` is the exit
   direction at the head on the head's face (`0 = up`, `1 = right`, `2 = down`,
   `3 = left`). A cell belongs to at most one arrow; some cells may stay empty.
3. **Removal**: an arrow can leave when every cell from its head to the face edge in `dir`
   is empty. The exit ray is straight ahead on the head's own face only and never turns a
   corner. Any arrow cell on that ray blocks it, including its own body.
4. **Monotonicity**: removing an arrow only frees cells, never blocks another arrow. So a
   board is solvable iff greedy removal clears it, and any legal move order works.
5. **Rotation**: drag rotates the cube (yaw free, pitch clamped); tap picks the visible face
   cell under the pointer and resolves the arrow occupying that cell. Tapping a blocked
   arrow flashes it red and shakes the cube.
6. **Release animation**: the whole arrow slides along its own drawn path like a snake
   (tail follows bends and cube edges), then continues straight out along the head's exit
   ray. Sections on visible faces are drawn above the cube; sections on hidden faces are
   drawn behind it and appear only once they clear the cube silhouette. Shafts, caps and
   heads are drawn in face-local coordinates through the face's affine transform so they
   foreshorten with the cells at grazing angles.
7. **Win**: every arrow on all 6 faces is freed. **Stuck**: no arrow has a clear exit while
   arrows remain (only possible on injected/malformed levels; generated levels are
   guaranteed solvable) -> `STUCK!` overlay.
8. No par: moves always equal the arrow count. Score is time; daily recorded only on win;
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
    {"dir": 1, "cells": [0, 1]},
    {"dir": 0, "cells": [4, 5, 2]},
    {"dir": 0, "cells": [1, 43]}
  ],
  "solution": [1, 2, 0]
}
```

- `arrows[i].cells`: global cell indices, tail -> head; consecutive cells are adjacent on
  the cube surface, including across cube edges.
- `solution`: arrow ids in a legal removal order.

## 3. Generation (seeded, deterministic, constructive)

`games/long_arrows/long_arrows_generator.gd` builds the whole cube without search:
1. Cell state is `0` free, `1` claimed by an already placed arrow, `2` reserved because an
   earlier arrow's exit ray crosses it.
2. Grow a random self-avoiding surface path of length `min_len..max_len` over free cells
   (4-way movement via `LongArrowsSurface.neighbor`, so paths naturally wrap across cube
   edges). Its last step gives `dir` on the head's face. Reject the path if its own body
   lies on the head's exit ray.
3. Place it: mark its cells `1`; every free cell on its exit ray on the head face becomes
   `2`. The ray may cross cells of already placed arrows (they leave earlier) and reserved
   cells, but never future arrows, so earlier arrows stay removable. Placement order is a
   valid solution by construction (confirmed with `LongArrowsRules.solve`).
4. Generate `CANDIDATES = 24` candidate cubes and keep the densest one that has at least
   one cross-face arrow (tie: most arrows).
5. `LongArrowsValidator` checks schema, arrow count, bounds, overlap, surface adjacency,
   head-direction consistency, and replays `solution` verifying each arrow is unblocked
   when it leaves.

| d | size | len | arrows | cross-face | coverage | daily / practice |
|---:|---:|---|---:|---:|---:|---|
| 1 | 3 | 2–3 | 17–22 | 2–11 | 81–93% | |
| 2 | 3 | 2–4 | 14–19 | 3–10 | 85–93% | |
| 3 | 4 | 2–4 | 25–30 | 4–14 | 79–84% | practice default |
| 4 | 4 | 2–5 | 22–28 | 6–12 | 80–88% | daily default |
| 5 | 5 | 2–5 | 32–39 | 2–17 | 77–83% | |
| 6 | 6 | 3–6 | 35–41 | 11–18 | 73–79% | |

Generation takes ~5–19 ms per level; the solver-free construction makes rejection sampling
unnecessary.

## 4. Files & verification

- `long_arrows_surface.gd` — cube surface geometry (face bases, global cells, cross-edge
  neighbours, surface direction between cells) — pure.
- `long_arrows_rules.gd` (ray_cells, build_occupancy, is_arrow_removable, clear_arrow,
  solve, has_any_move) — pure.
- `long_arrows_generator.gd`, `long_arrows_validator.gd` — pure.
- `long_arrows_view.gd` (orthographic white cube, per-face arrow path runs, face-affine
  drawing, snake track/window geometry, rotation, hit-testing) and `long_arrows_fly.gd`
  (snake-path release animation) — views.
- `long_arrows_game.gd` — controller (input, drag/tap, progress, save/win/stuck).
- `tests/test_long_arrows_generator.gd`: rules (rays, surface neighbour mapping and
  reciprocity, blocked/free bent arrows, cross-face blockers, self-block, cycle),
  determinism, invariants (length/cross-face/coverage), validator negatives, 180-seed
  sweep, 50-date daily sweep.
- `tests/smoke_long_arrows_game.tscn`: daily solution playthrough + save, drag rotation,
  blocked bent arrow tap + red flash, freed arrow tap + snake fly view + win on a tiny
  level, stuck cycle, practice run.
- Locked seed: `long_arrows` 2026-12-28 -> `323322781`.

## 5. Out of scope

No multiple cubes per level, no 3D meshes/Godot 3D nodes, no undo/hints, no
accounts/ads/leaderboards.
