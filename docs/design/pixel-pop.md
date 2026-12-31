# Fourth Game — "Pixel Pop"

Status: implemented (daily + practice, deterministic, headless tests). Game id `pixel_pop`.
Inspired by *Pixel Flow!* (Loom Games): shooters wait in parallel queues, ride the conveyor
and rain shots on a simple pixel-art picture of their own colour; layers peel from the outside
in, waiting bench capacity creates tension.

## 1. Rules (turn-based adaptation)

1. Grid `size x size` of coloured pixel cubes drawn from a hand-made picture in
   `pixel_pictures.gd` (low levels use simple patterns: puzzle_4, mandala_4, diamond_4,
   mandala_5, puzzle_5, star_5, mandala_6, puzzle_6, flower_6, mandala_8, puzzle_8, star_8;
   higher levels: big_house, sailboat, fox_face, meadow_fox, sprinkle_donut). Some cubes are
   **hard** (`hp = 2`) and need two hits.
2. **Exposure (layers)**: a cube can be hit only if it is on the outside of the remaining mass:
   a border cube, or adjacent (4-neighbour) to an empty cell connected to the border through
   empty space. Inner cubes are shielded; removing outer cubes exposes the next layer.
   Shielded cubes are drawn slightly dimmed; exposed cubes bright and glossy.
3. **Parallel queues**: a level has `queue_count = 3` independent queues of shooters
   `{colour, ammo}` (columns in the bottom tray). Each queue shows its front shooter plus the
   next few previews; the front shooter of **any** non-empty queue is tappable. Upcoming
   shooters stay hidden until they reach the front.
   **Bench**: up to `bench_capacity = 5` waiting shooters; any of them is tappable.
4. **Lap**: send a shooter → it repeatedly shoots the first exposed cube of its colour
   (row-major scan) while it has ammo and a matching exposed cube exists. Newly exposed cubes
   of the same colour can be hit in the same lap (cascade); hard cubes take 2 hits.
   Visually the shooter runs a full lap around the board rail while resolving its hits.
   - ammo reaches 0 → shooter leaves the stage;
   - no matching exposed cube left and ammo remains → shooter parks on the bench (appended).
5. **Legal sends**: a send is allowed if it does at least one hit, and (for a queue front)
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
| 1 | 4 | 3 | 0 | 20 | 4–11 | 4–11 |
| 2 | 5 | 4 | 0 | 20 | 4–13 | 4–13 |
| 3 | 6 | 4 | 10% | 20 | 7–17 | 7–17 |
| 4 | 8 | 5 | 20% (daily default) | 20 | 9–23 | 9–25 |
| 5 | 13 | 8 | 15% | 20 | 27–37 | 29–41 |
| 6 | 25 | 12 | 10% | 20 | 82–89 | 86–99 |

Config: `data/pixel_pop/difficulty.json` (`bench_capacity`, `queue_count`, `max_ammo`, `max_extra`, `bench_extra_chance`).

## 5. Files & verification

- `pixel_rules.gd` (exposure BFS, lap simulation, solution replay with parallel queues) — pure.
- `pixel_pictures.gd` (simple hand-drawn picture library per size/colour bucket) — pure.
- `pixel_generator.gd`, `pixel_validator.gd` — pure.
- `pixel_block_view.gd`, `pixel_shooter_view.gd`, `pixel_bolt.gd`, `pixel_pop_game.gd` —
  glossy vector look, 3-lane queue tray and controller.
- `tests/test_pixel_generator.gd`: exposure, lap, pictures, determinism, invariants,
  validator negatives (including picture mismatch and missing queue), parallel-queue replay,
  500-seed sweep, 100-date daily sweep.
- `tests/smoke_pixel_game.tscn`: full daily playthrough using the stored parallel-queue
  solution (taps == par), 3 queue lanes, bench-full illegal send, non-matching parallel queue,
  stuck detection on an injected board, practice run.
- Locked seed: `pixel_pop` 2026-12-28 → `807847904`.
