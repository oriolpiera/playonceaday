# Fourth Game — "Pixel Pop"

Status: implemented (daily + practice, deterministic, headless tests). Game id `pixel_pop`.
Inspired by *Pixel Flow!* (Loom Games): shooters wait in parallel queues, ride the conveyor
and rain shots on a simple pixel-art picture of their own colour; layers peel from the outside
in, waiting bench capacity creates tension.

## 1. Rules (turn-based adaptation)

1. Grid `size x size` of coloured pixel cubes drawn from a hand-made picture in
   `pixel_pictures.gd` (4, 5, 6, 8, 13 or 25 per side depending on difficulty). Each
   size/colour bucket has extra fun pictures (beach ball, ice cream, frog, beach umbrella,
   crab) beside the original hand-drawn set; some cubes are **hard** (`hp = 2`) and need
   two hits.
2. **Exposure (edge line of sight)**: a cube can be hit only if it is visible from the edge
   along a straight row/column ray: it must be the topmost/bottommost cube of its column or
   the leftmost/rightmost of its row. If another colour is in front of it on that ray, it is
   blocked and stays shielded (an empty corridor turning a corner does not expose it).
   Shielded cubes are drawn slightly dimmed; exposed cubes bright and glossy.
3. **Parallel queues**: a level has `queue_count = 3` independent queues of shooters
   `{colour, ammo}` (columns in the bottom tray). Each queue shows its front shooter plus the
   next few previews; the front shooter of **any** non-empty queue is tappable. Upcoming
   shooters stay hidden until they reach the front.
   **Bench**: up to `bench_capacity = 5` waiting shooters; any of them is tappable.
4. **Lap**: send a shooter → it repeatedly shoots the first visible cube of its colour
   (row-major scan) while it has ammo and a matching visible cube exists. Newly visible cubes
   of the same colour can be hit in the same lap (cascade); hard cubes take 2 hits.
   The visual lap around the board rail lasts about **4 seconds**. Up to **4 laps can run
   simultaneously** (taps are committed immediately so concurrent laps never double-hit).
   - ammo reaches 0 → shooter leaves the stage;
   - no matching visible cube left and ammo remains → shooter parks on the bench (appended);
   - a shooter that cannot hit anything at all is still allowed to launch: it does its lap
     and leaves the stage (it does not park on the bench), even with ammo left.
5. **Legal sends**: a send is allowed whenever fewer than 4 balls are rolling; only a partial
   shooter that would park on a full bench is rejected (shake + toast, no state change).
6. **Win**: all pixels destroyed. **Stuck**: no shooters remain in queues or bench while
   pixels are left → `STUCK!` overlay (retry same board / home). No score penalties.
7. `par` = number of laps in the generator's construction playthrough (always achievable);
   `PERFECT!` if `moves <= par`. Daily recorded only on win.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "pixel_pop",
  "seed": 807847904,
  "difficulty": 3,
  "size": 5,
  "colors": 4,
  "picture": "house",
  "bench_capacity": 5,
  "cells": [1, 1, 0, 1, 1, ...],
  "hp": [1, 1, 2, 1, ...],
  "queues": [
    [{ "color": 1, "ammo": 4 }, { "color": 1, "ammo": 6 }],
    [{ "color": 2, "ammo": 3 }],
    [{ "color": 0, "ammo": 5 }]
  ],
  "par": 11,
  "solution": ["q0", "q1", "q0", "b0"]
}
```

- `cells[i]`: palette index (0 pink, 1 blue, 2 green, 3 yellow, 4 violet, 5 orange, 6 cyan, 7 white, 8 dark, 9 brown, 10 tan, 11 red) for cell `y*size+x`,
  exactly matching the named `picture` rows.
- `queues`: ordered shooters per parallel queue. `solution`: `"qN"` = send front of queue N,
  `"bN"` = send bench index N.

## 3. Generation (seeded, deterministic, guaranteed solvable)

`games/pixel_pop/pixel_generator.gd`:
1. Pick a picture deterministically from `PixelPictures.pick(seed, size, colors)` (3 pictures
   per size/colour bucket) and add hard pixels (`hard_fraction` per difficulty, at least one).
2. Play the picture forward with the real `PixelRules.simulate_lap`:
   - if a bench shooter can hit something exposed → send it (plan step `"bN"`);
   - else create a new queue shooter for a random exposed colour:
     - **extra** shooter: `ammo = h_now + extra` (with bench room and remaining colour hp slack)
       → does `h_now` hits and parks on the bench with `extra`;
     - **finisher**: `ammo ∈ 1..min(h_now, max_ammo)` → leaves in the same lap.
   - new shooters are appended round-robin to the 3 parallel queues (`"q0"`, `"q1"`, `"q2"`).
3. Record the plan as `solution`; `par = solution.size()`.
4. Invariant `outstanding_bench_ammo + remaining_hp_consumed <= total_hp` guarantees the plan
   clears the board with the bench never overflowing. `PixelValidator` checks the picture
   cells, queue layout and ammo budget, then replays `solution` step by step.

## 4. Difficulty

| d | size | colours | hard pixels | max ammo | pigs (measured) | par (measured) |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 3 | 0 | 20 | 3–10 | 4–11 |
| 2 | 5 | 4 | 0 | 20 | 5–14 | 5–15 |
| 3 | 6 | 4 | 10% | 20 | 6–16 | 6–17 |
| 4 | 8 | 5 | 20% (daily default) | 20 | 10–23 | 11–24 |
| 5 | 13 | 8 | 15% | 20 | 25–34 | 30–41 |
| 6 | 25 | 12 | 10% | 20 | 87–101 | 114–127 |

Config: `data/pixel_pop/difficulty.json` (`bench_capacity`, `queue_count`, `max_ammo`, `max_extra`, `bench_extra_chance`).

Opening speed: `PixelRules.simulate_lap` maintains line-of-sight visibility incrementally
as pixels are destroyed (each hit only rescans the affected row/column extrema). At 25x25 the
level generator dropped from ~2.8 s to ~0.06–0.1 s per level; picture rows are tiny and parse
in under 1 ms, so the bottleneck was generation, not the picture format.

## 5. Files & verification

- `pixel_rules.gd` (edge line-of-sight exposure, incremental lap simulation, solution replay
  with parallel queues) — pure.
- `pixel_pictures.gd` (simple hand-drawn picture library per size/colour bucket) — pure.
- `pixel_generator.gd`, `pixel_validator.gd` — pure.
- `pixel_block_view.gd`, `pixel_shooter_view.gd`, `pixel_bolt.gd`, `pixel_pop_game.gd` —
  glossy vector look, 3-lane queue tray and controller.
- `tests/test_pixel_generator.gd`: exposure, lap, pictures, determinism, invariants,
  validator negatives (including picture mismatch and missing queue), parallel-queue replay,
  500-seed sweep, 100-date daily sweep.
- `tests/smoke_pixel_game.tscn`: full daily playthrough using the stored parallel-queue
  solution (taps == par), 3 queue lanes, bench-full partial send rejected, no-hit shooters
  allowed to leave, 4 simultaneous laps, stuck when no shooters remain, practice run.
- Locked seed: `pixel_pop` 2026-12-28 → `807847904`.
