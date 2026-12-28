# Fourth Game — "Pixel Pop"

Status: implemented (daily + practice, deterministic, headless tests). Game id `pixel_pop`.
Inspired by *Pixel Flow!* (Loom Games): shooters on a conveyor rain shots on a pixel picture
of their own colour, layers peel from the outside in, waiting bench capacity creates tension.

## 1. Rules (turn-based adaptation)

1. Grid `size x size` of coloured pixel cubes. Some cubes are **hard** (`hp = 2`) and need two hits.
2. **Exposure (layers)**: a cube can be hit only if it is on the outside of the remaining mass:
   a border cube, or adjacent (4-neighbour) to an empty cell connected to the border through
   empty space. Inner cubes are shielded; removing outer cubes exposes the next layer.
   Shielded cubes are drawn dimmed, exposed cubes bright.
3. **Queue**: ordered list of shooters `{colour, ammo}`; only the first one is tappable.
   **Bench**: up to `bench_capacity = 5` waiting shooters; any of them is tappable.
4. **Lap**: send a shooter → it repeatedly shoots the first exposed cube of its colour
   (row-major scan) while it has ammo and a matching exposed cube exists. Newly exposed cubes
   of the same colour can be hit in the same lap (cascade); hard cubes take 2 hits.
   Visually the shooter runs a full lap around the board rail while resolving its hits.
   - ammo reaches 0 → shooter leaves the stage;
   - no matching exposed cube left and ammo remains → shooter parks on the bench (appended).
5. **Legal sends**: a send is allowed if it does at least one hit, and (for the queue front)
   either finishes its ammo or there is a free bench slot. Otherwise: shake + toast, no state change.
6. **Win**: all pixels destroyed. **Stuck**: no legal send while pixels remain → `STUCK!`
   overlay (retry same board / home). No score penalties.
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
  "bench_capacity": 5,
  "cells": [0, 2, 1, 3, ...],
  "hp": [1, 1, 2, 1, ...],
  "pigs": [{ "color": 1, "ammo": 4 }, { "color": 1, "ammo": 6 }],
  "par": 11,
  "solution": ["q", "q", "b0", "q"]
}
```

- `cells[i]`: palette index (0 pink, 1 blue, 2 green, 3 yellow, 4 purple) for cell `y*size+x`.
- `pigs`: queue order. `solution`: `"q"` = send queue front, `"bN"` = send bench index N.

## 3. Generation (seeded, deterministic, guaranteed solvable)

`games/pixel_pop/pixel_generator.gd`:
1. Random board colours + optional hard pixels (`hard_fraction` per difficulty, at least one).
2. Play the board forward with the real `PixelRules.simulate_lap`:
   - if a bench shooter can hit something exposed → send it (plan step `"bN"`);
   - else create a new queue shooter for a random exposed colour:
     - **extra** shooter: `ammo = h_now + extra` (with bench room and remaining colour hp slack)
       → does `h_now` hits and parks on the bench with `extra`;
     - **finisher**: `ammo ∈ 1..min(h_now, max_ammo)` → leaves in the same lap.
3. Record the plan as `solution`; `par = solution.size()`.
4. Invariant `outstanding_bench_ammo + remaining_hp_consumed <= total_hp` guarantees the plan
   clears the board with the bench never overflowing. `PixelValidator` replays `solution`
   step by step and rejects any level that overflows, leaves pixels, or leaves ammo unused.

## 4. Difficulty

| d | size | colours | hard pixels | pigs (measured) | par (measured) |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 3 | 0 | 4–11 | 4–11 |
| 2 | 5 | 4 | 0 | 6–15 | 7–15 |
| 3 | 5 | 4 | 10% | 7–16 | 8–17 |
| 4 | 6 | 4 | 20% (daily + practice default) | 10–21 | 11–21 |
| 5 | 6 | 5 | 30% | 12–23 | 12–24 |
| 6 | 7 | 5 | 25% | 15–28 | 16–30 |

Config: `data/pixel_pop/difficulty.json` (`bench_capacity`, `max_ammo`, `max_extra`, `bench_extra_chance`).

## 5. Files & verification

- `pixel_rules.gd` (exposure BFS, lap simulation, solution replay) — pure.
- `pixel_generator.gd`, `pixel_validator.gd` — pure.
- `pixel_draw.gd`, `pixel_backdrop.gd`, `pixel_block_view.gd`, `pixel_shooter_view.gd`,
  `pixel_bolt.gd`, `pixel_pop_game.gd` — glossy vector look and views/controller.
- `tests/test_pixel_generator.gd`: exposure, laps, hard pixels, determinism, invariants,
  validator negatives, 500-seed sweep, 100-date daily sweep.
- `tests/smoke_pixel_game.tscn`: full daily playthrough using the stored solution
  (taps == par), bench-full illegal send, stuck detection on an injected board, practice run.
- Locked seed: `pixel_pop` 2026-12-28 → `807847904`.
