# Eighth Game — "Parking Jam"

Status: implemented (daily + practice, deterministic, headless tests). Game id `parking_jam`.
Inspired by the parking/bus escape wave (*Bus Traffic Fever!*, *Car Sort: Color Puzzle*,
classic *Parking Jam*): a crowded top-down parking lot is filled with cars and buses facing
fixed cardinal directions; tap a vehicle to drive it straight out if its lane to the border
is clear. Top-down orthographic vehicle sprites (ComfyUI Flux.2 Klein + BiRefNet,
with a vector-drawn fallback) and in-engine direction arrows.

## 1. Rules (exact)

1. **Lot**: a `rows x cols` top-down grid with fixed obstacles (traffic cones) and vehicles.
   Cells are addressed as `(row, col)`; directions are `0 = north (up)`, `1 = east (right)`,
   `2 = south (down)`, `3 = west (left)`.
2. **Vehicles**: each vehicle is `{id, row, col, dir, length, color}`. `(row, col)` is its rear
   anchor cell and it occupies `length` consecutive cells stepping along `dir`; `length = 2`
   is a car, `length = 3` is a bus. Vehicles never overlap each other or obstacles.
3. **Exit**: tapping a vehicle checks every cell strictly ahead of its head up to the lot
   border (inclusive). If all of those cells are empty, the vehicle drives off the board and
   its cells clear (with a tween, engine SFX, tire marks and tap press). Otherwise it bumps
   forward slightly, flashes the blocking cell and plays the invalid SFX (no penalty).
4. **Monotonicity / no deadlocks**: exiting a vehicle only frees cells, never blocks another
   lane. Therefore from any solvable board every legal move keeps it solvable and a generated
   level can never deadlock through ordering mistakes. `STUCK!` (retry same board / home) is
   kept as a defensive branch only reachable on malformed/injected levels where no vehicle
   has a clear path while vehicles remain.
5. **Win**: every vehicle has left the lot. No timer limit and no move limit/par: every
   vehicle exits exactly once, so moves always equal the vehicle count. Score is time; daily
   recorded on win; practice keeps best time per game.
6. **v1 scope**: pure parking-lot lane clearing. No staging buffers, colored drop-off bays,
   passengers, or pedestrian crowds (kept out of v1; possible v1.1 twist).

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "parking_jam",
  "seed": 1618949491,
  "difficulty": 4,
  "rows": 8,
  "cols": 8,
  "obstacles": [[0, 3], [5, 6]],
  "vehicles": [
    {"id": 0, "row": 1, "col": 0, "dir": 1, "length": 2, "color": 3},
    {"id": 1, "row": 2, "col": 4, "dir": 0, "length": 3, "color": 0}
  ],
  "solution": [11, 10, ..., 0]
}
```

- `obstacles`: `[row, col]` pairs, unique and in bounds.
- `vehicles[i]`: `id` matches its array index (`0..n-1`); `color` indexes the 6-colour
  vector palette used by the vehicle view.
- `solution`: vehicle ids in a legal exit order, length `n`, each id exactly once.

## 3. Generation (seeded, deterministic, constructive)

`games/parking_jam/parking_jam_generator.gd` requires no search:
1. Place `obstacles` random unique cells.
2. Build the vehicle length multiset (`buses` buses of length 3, the rest cars of length 2)
   and shuffle it with the seeded RNG.
3. Place vehicles in **reverse exit order** (last-to-exit first). Each placement picks a
   random direction/length/body such that its body is in bounds and unoccupied and its
   forward ray to the border contains no obstacle or already-placed vehicle. Newly placed
   vehicles may occupy the ray of earlier-placed vehicles (which exit later), creating
   dependencies; candidates that block an existing ray are preferred. If random sampling
   fails, an exhaustive scan finds a valid placement.
4. `solution` is the reverse of placement order, so the last placed vehicle exits first and
   every step is legal by construction (`ParkingJamRules.replay` asserts it; the validator
   replays it independently).
5. `ParkingJamValidator` checks schema, game id, grid bounds, obstacle pairs/duplicates,
   vehicle fields, ids matching indices, bounds, overlaps between vehicles/obstacles, and
   replays `solution` verifying each vehicle's ray is clear when it leaves and all vehicles
   eventually exit.
6. Deterministic fallback if all construction attempts fail: no obstacles, two
   border-facing vehicles per row (head at the border, empty ray), still schema-valid.

| d | grid | vehicles | buses | obstacles | occupancy | daily / practice |
|---:|---|---:|---:|---:|---:|---|
| 1 | 6x6 | 4 | 0 | 2 | 28% | |
| 2 | 6x6 | 6 | 1 | 3 | 44% | |
| 3 | 7x7 | 9 | 2 | 4 | 49% | practice default |
| 4 | 8x8 | 12 | 3 | 5 | 50% | daily default |
| 5 | 8x8 | 14 | 4 | 6 | 59% | |
| 6 | 9x9 | 17 | 5 | 8 | 58% | |

Occupancy is `(sum(lengths) + obstacles) / (rows * cols)` and is fixed per difficulty.
Generation takes ~0.2 ms per level.

## 4. Files & verification

- `parking_jam_rules.gd` (`vehicle_cells`, `head_cell`, `vehicle_ray`, `build_grid`,
  `ray_clear`, `vehicle_blocker`, `is_vehicle_removable`, `clear_vehicle`, `has_any_move`,
  `solve`, `replay`) — pure, no scene tree.
- `parking_jam_generator.gd`, `parking_jam_validator.gd` — pure.
- `parking_lot_view.gd` (asphalt board, bay lines, curb/gate chevrons, cone obstacles,
  persistent tire marks, blocker flash, hit-testing) and `parking_vehicle_view.gd`
  (top-down sprites for car/family/bus/truck in 6 colours under `assets/parking_jam/`,
  rotated in-engine to the vehicle's cardinal direction with a long white roof arrow,
  plus the vector-drawn fallback with windshields, headlights, taillights, wheels and
  bump animation) — views.
- `parking_backdrop.gd`: dim night-time street backdrop (sidewalks, road lanes,
  crosswalks, rooftops, trees and street lamps) behind the glossy frame, kept
  low-contrast so the lot and vehicles stay dominant.
- `parking_jam_game.gd` — controller (tap input, exit tween/rev SFX, progress, save,
  win/stuck overlays, hamburger menu difficulty restart).
- `tests/test_parking_jam_generator.gd`: rules (cells/rays/blocker/obstacle/unsolvable),
  determinism, invariants, validator negatives, 360-seed (60 x 6 difficulties) sweep with
  count/density/initial-move bounds, 50-date daily sweep.
- `tests/smoke_parking_jam_game.tscn`: daily solution replay + save/streak + menu difficulty
  plumbing, difficulty override board, tiny-level blocked tap/bump/flash + hit-testing + win,
  defensive stuck flow on an injected malformed board, practice run and practice default.
- Locked seed: `parking_jam` 2026-12-28 -> `1618949491`.

## 5. Out of scope

No staging/exit buffers, drop-off bays, passenger matching or pedestrian crowds, no timers,
lives/energy, ads/IAP, 3D, hints/undo or accounts/leaderboards.
