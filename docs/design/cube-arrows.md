# Sixth Game — "Cube Arrows"

Status: implemented (daily + practice, deterministic, headless tests). Game id `cube_arrows`.
Inspired by *Tap Away*-style 3D arrow cubes: a cube is covered in arrow tiles; tap an arrow
to slide it out along its direction if no other arrow blocks its path. Pure 2D orthographic
projection (no Godot 3D nodes), drag to rotate the cube.

## 1. Rules (exact)

1. **Cube**: 6 faces, each a `size x size` grid of cells. Each cell is empty (`-1`) or an
   arrow direction `0 = up`, `1 = right`, `2 = down`, `3 = left` in the face's local grid
   (as seen from outside the cube).
2. **Removal**: an arrow can slide out when every cell from it to the face edge in its
   pointing direction is empty. Arrows only block within their own face.
3. **Monotonicity**: removing an arrow only frees cells, never blocks another arrow. So a
   face is solvable iff greedy removal clears it, and any legal move order is safe.
4. **Rotation**: drag rotates the cube (yaw free, pitch clamped); faces facing away are
   hidden. Tap picks the visible face cell under the pointer.
5. **Win**: every arrow on all 6 faces is freed. **Stuck**: no arrow has a clear path while
   arrows remain (only reachable on malformed/injected levels; generated levels are always
   solvable) -> `STUCK!` overlay. Generated levels are verified solvable.
6. No par: moves always equal the arrow count. Score is time; daily recorded only on win;
   practice keeps best time per game.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "cube_arrows",
  "seed": 2113522156,
  "difficulty": 4,
  "size": 4,
  "density": 0.72,
  "faces": [
    [1, -1, 0, 2, 3, ...],
    [...]
  ],
  "solution": [5, 2, 1, ...]
}
```

- `faces[f]`: row-major `size * size` array; `-1` = empty, `0..3` = arrow direction.
- `solution`: global cell indices `f * size * size + local_idx` in a legal removal order.

## 3. Generation (seeded, deterministic, validator-verified)

`games/cube_arrows/cube_generator.gd`:
1. For each of the 6 faces, fill cells randomly (occupied with probability `density`,
   occupied cells get a random direction `0..3`; at least one arrow per face).
2. Accept the face only if `CubeRules.solve_face` (greedy) clears it; otherwise re-roll
   (deterministic RNG stream). Fallback after 300 attempts: all arrows point up (always
   solvable, cleared top row to bottom row).
3. `solution` = per-face greedy orders, offset by `face * size * size`.
4. `CubeValidator` checks schema, 6 faces, cell directions, arrow/solution length, unique
   indices and replays `solution` verifying each arrow is unblocked when removed.

| d | size | density | arrows (approx) |
|---:|---:|---:|---:|
| 1 | 2 | 1.00 | 24 |
| 2 | 3 | 0.60 | 24–39 |
| 3 | 3 | 1.00 | 54 (practice default) |
| 4 | 4 | 0.72 | 54–75 (daily default) |
| 5 | 4 | 1.00 | 96 |
| 6 | 5 | 0.78 | 93–122 |

Generation takes ~0–11 ms per level (worst at level 6).

## 4. Files & verification

- `cube_rules.gd` (is_removable, solve_face, solve_level, has_any_move) — pure.
- `cube_generator.gd`, `cube_validator.gd` — pure.
- `cube_view.gd` (orthographic cube projection, rotation, hit-testing, drawing) and
  `cube_arrow_fly.gd` (slide-out animation) — views.
- `cube_arrows_game.gd` — controller (input, drag/tap, progress, save/win/stuck).
- `tests/test_cube_generator.gd`: rules (blocked/free/cycle), determinism, invariants,
  validator negatives, 180-seed sweep, 50-date daily sweep.
- `tests/smoke_cube_game.tscn`: daily solution playthrough + save, drag rotation, blocked
  tap/flash, tap hit-testing and win on a tiny level, stuck cycle, practice run.
- Locked seed: `cube_arrows` 2026-12-28 -> `2113522156`.

## 5. Out of scope

No 3D meshes/Godot 3D nodes, no inertia/trackball physics, no hints/undo, no
accounts/ads/leaderboards.
