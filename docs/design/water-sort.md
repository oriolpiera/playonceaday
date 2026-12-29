# Eighth Game — "Water Sort"

Status: implemented (daily + practice, deterministic, headless tests). Game id `water_sort`.
Inspired by *Water Sort Puzzle* / *Magic Sort!*: bottles hold stacked layers of coloured
liquid; tap a source bottle and a target bottle to pour the top contiguous colour run when it
fits. This adaptation is tap-tap, turn-based and deterministic (no timer, move limit or undo).

## 1. Rules (exact)

1. **Bottles**: `colors + empty_bottles` bottles with capacity `C`. Each bottle is a
   bottom -> top stack of colour layers (`0..colors-1`). A standard board starts with
   `colors` full mixed bottles and exactly `empty_bottles` empty bottles. Every colour has
   exactly `C` liquid units in total.
2. **Select**: tap a non-empty source bottle; tap it again to cancel. A selected bottle is
   lifted and highlighted.
3. **Pour**: tap a target bottle. A pour is legal when the target is empty or its top colour
   equals the source's top colour, and the target has free capacity. The whole contiguous top
   run of that colour moves, capped by the target's free capacity (`min(run, free)`).
   - Source is tapped -> another tap on the same bottle cancels selection.
   - Invalid target -> target shakes + invalid SFX; selection stays on the source.
4. **Complete bottle**: full (`C` units) and single-coloured. It gets a subtle glow/check
   marker; this is purely visual (the bottle remains playable by the base rules).
5. **Win**: every bottle is empty or a completed single-colour bottle.
6. **Stuck**: no legal pour exists from the current state while the board is not solved ->
   `STUCK!` overlay with `TRY AGAIN` (same board) / `BACK TO HOME`.
7. No undo, timer or move limit. Score is time; moves are recorded as a stat. Daily is
   recorded only on win; practice keeps best time per game.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "water_sort",
  "seed": 485296186,
  "difficulty": 4,
  "colors": 5,
  "capacity": 4,
  "empty_bottles": 2,
  "bottles": [[0, 3, 1, 4], [2, 2, ...], ..., []],
  "solution": [{"from": 2, "to": 7}, {"from": 5, "to": 2}, ...]
}
```

- `bottles[i]`: colour indices bottom -> top; either empty or exactly `capacity` long.
- `solution`: `{"from", "to"}` pour steps in a legal winning order.

## 3. Generation (seeded, deterministic, reverse-pour construction)

`games/water_sort/water_generator.gd`:
1. Start from the solved state (`colors` full single-colour bottles + `empty_bottles` empty).
2. Follow **reverse-pour moves** that are exact inverses of legal forward pours: move `k`
   top units of colour `x` from a donor (forward target) back to a receiver (forward source),
   respecting `k <= run(x)`, `k <= free(receiver)`, target validity after removing `k`, and
   the exact-amount condition. Every reverse step preserves solvability, allowing mixed
   colours to be created.
3. For levels with 2+ empty bottles, take a self-avoiding randomised reverse path of
   `colors * 2 + capacity + empty_bottles` steps, then a biased restore walk back to the
   standard shape (all non-empty bottles full, exactly `empty_bottles` empty). For levels
   with 1 empty bottle (quick warm-ups) a direct biased reverse walk is used. Candidates
   must be mixed enough (`mixed bottles >= max(1, colors - 1)`).
4. `WaterSolver` (canonical-state DFS with heuristic move ordering and node limit) finds a
   clean solution; `WaterValidator` checks schema, colour-count invariants and replays the
   solution. Candidates failing any check are rejected and re-rolled deterministically from
   the same RNG stream. Generation is ~0-5 ms per level typical (worst under ~200 ms).

| d | colours | capacity | empty | bottles | daily / practice |
|---:|---:|---:|---:|---:|---|
| 1 | 2 | 4 | 1 | 3 | quick warm-up |
| 2 | 3 | 4 | 1 | 4 | |
| 3 | 4 | 4 | 2 | 6 | practice default |
| 4 | 5 | 4 | 2 | 7 | daily default |
| 5 | 5 | 5 | 2 | 7 | |
| 6 | 6 | 5 | 2 | 8 | |

## 4. Files & verification

- `water_rules.gd` (top_color, top_run, can_pour, pour_amount, pour, complete/solved/stuck)
  — pure.
- `water_solver.gd` (normalised DFS solver) — pure.
- `water_generator.gd`, `water_validator.gd` — pure.
- `water_bottle_view.gd` (vector glass bottle, liquid gradients, bubbles, selection lift/glow,
  completion glow/check), `water_stream_view.gd` (pour arc) — views.
- `water_sort_game.gd` — controller (input, tap-tap pour animation, progress, save/win/stuck).
- `tests/test_water_sort_generator.gd`: rules, determinism, invariants, validator negatives,
  360-seed sweep (60 x 6 difficulties) with solver replay, 50-date daily sweep.
- `tests/smoke_water_sort_game.tscn`: daily solution playthrough + save/streak, tap-tap
  selection/cancel, illegal pour no-op, stuck flow, practice run, difficulty menu restart.
- Locked seed: `water_sort` 2026-12-28 -> `485296186`.

## 5. Out of scope

No undo, boosters, extra-bottle powerups, ads/IAP, timers or meta progression. No external
art assets: bottles, liquid layers, bubbles, glow and pour stream are drawn in-engine.
