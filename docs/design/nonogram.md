# Eighth Game — "Nonogram"

Status: implemented (daily + practice, deterministic, headless tests). Game id `nonogram`.
Classic picture-logic puzzle: row and column clue chips describe runs of filled cells;
filling the grid reveals a hand-drawn pixel picture. It expands the Pixel Pop picture
themes into a monochrome 5x5–12x12 nonogram picture library and adds a slower, purely
deductive option to the daily rotation.

## 1. Rules (exact)

1. **Grid**: square `size x size` board (`5x5` up to `12x12` by difficulty). The solution
   is a binary pixel picture from `nonogram_pictures.gd`.
2. **Clues**: each row and column lists the lengths of its consecutive filled runs in
   order. A line with no filled cells has an empty clue list (drawn as a `0` chip).
3. **Cell input**: tap a cell to cycle `empty -> filled -> X -> empty` (state `0/1/2`).
   Dragging across cells paints them with the state the first pressed cell cycled to
   (drag-paint along rows/columns). Empty cells remain undecided; an `X` is a player
   reminder that marks a cell as empty. No move limit and no timer.
4. **Wrong fills / contradiction feedback**: wrong fills are allowed (no lose state).
   A row or column is flagged **wrong** when its current filled/X marks can no longer
   satisfy its clue (for example filling an extra cell so no run placement fits). The
   clue chips turn red, the clue layer shakes, and a toast explains the contradiction.
   Fixing the line clears the warning. Nothing is ever locked or rejected.
5. **Line feedback**: a line is **satisfied** when its filled runs already match its clue.
   The clue chips get a strike-through and flash, and the affected cells glow briefly.
   Filling more cells in the line can un-satisfy it again.
6. **Win**: the set of filled cells equals the unique solution picture (marked X and
   untouched empty cells are both empty). The picture reveals in a diagonal colour sweep
   with confetti/fanfare and the shared win overlay. Stuck does not apply to nonograms.
7. Score is time. Daily result is recorded on win; practice keeps the best time per game.
   The shared hamburger difficulty menu restarts the board with the chosen level.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "nonogram",
  "seed": 2000377009,
  "difficulty": 4,
  "size": 8,
  "picture": "sailboat",
  "row_clues": [[3], [2], [2, 1], ...],
  "col_clues": [[1], [1, 1], ...],
  "solution": [0, 0, 0, 1, 0, 0, 0, 0, ...]
}
```

- `row_clues[y]`, `col_clues[x]`: arrays of positive run lengths (empty when the line
  has no filled cells).
- `solution`: row-major `size * size` binary array; matches the named picture mask.
- `picture`: name in `NonogramPictures.PICTURES` (or the generator's `seed_bar_*`
  guaranteed-unique fallback).

## 3. Generation (seeded, deterministic, uniqueness-verified)

`games/nonogram/nonogram_generator.gd`:
1. Read size for the difficulty from `data/nonogram/difficulty.json`.
2. Seed `RandomNumberGenerator` with the level seed and pick a starting picture from the
   pool for that size. Compute row/column clues with `NonogramRules.compute_clues`.
3. Prove uniqueness with `NonogramSolver.count_solutions(clues, n, n, 2) == 1`.
   The solver first runs **line propagation**: for every row and column it enumerates all
   binary patterns matching the clue, filters them against known cells, and repeatedly
   forces cells common to every remaining pattern until stable or contradictory.
   When propagation stalls it falls back to **backtracking**: branch on an unknown cell
   of the row/column with the fewest candidate patterns, propagating each branch and
   stopping after two solutions.
4. Reject non-unique candidates and deterministically reseed to the next candidate; a
   single-full-row fallback guarantees generation cannot fail.
5. `NonogramValidator` checks schema, clue/solution consistency, picture match and the
   unique-solution proof.

## 4. Difficulty & pictures

Config: `data/nonogram/difficulty.json` (`max_difficulty = 6`, `daily_difficulty = 4`;
registry practice default `3`, one notch lower).

| d | size | filled cells (measured) | notes |
|---:|---:|---:|---|
| 1 | 5x5 | 11–18 | quick warm-up |
| 2 | 6x6 | 17–26 | |
| 3 | 7x7 | 13–33 | practice default |
| 4 | 8x8 | 22–35 | daily default, ~1–3 min |
| 5 | 10x10 | 28–54 | |
| 6 | 12x12 | 56–84 | |

Picture library: 24 unique monochrome pictures (4 per size) in `nonogram_pictures.gd`,
including Pixel Pop themes (heart, house, cat, flower, smiley, mushroom, crown, rocket,
butterfly) plus larger pictures (sailboat, fish, duck, penguin, tree, castle, whale,
gingerbread) expanded to 10x10 and 12x12.

## 5. Files & verification

- `nonogram_pictures.gd` (picture rows -> binary masks, lookup/for_size) — pure.
- `nonogram_rules.gd` (clue computation, matching, player state helpers) — pure.
- `nonogram_solver.gd` (line propagation + backtracking, solution count, line feasibility) — pure.
- `nonogram_generator.gd`, `nonogram_validator.gd` — pure, no scene-tree access.
- `nonogram_cell_view.gd` (glossy cell, fill pop, X, glow, colour sweep),
  `nonogram_clue_view.gd` (clue chips, strike-through, wrong warning),
  `nonogram_board_view.gd`, `nonogram_grid_lines.gd`, `nonogram_game.gd` (controller).
- Juice: cell fill pop, line-complete flash/glow, clue strike-through, picture reveal
  colour sweep, confetti + win fanfare; shared overlays, menu, audio and arcade style.
- `tests/test_nonogram_generator.gd`: clues, solver line patterns/ambiguity/feasibility,
  24-picture uniqueness, determinism, invariants, validator negatives (including
  non-unique rejection), 360-seed sweep, 60-date daily sweep, registry defaults.
- `tests/smoke_nonogram_game.tscn`: fill daily solution to win + save/streak/reveal,
  mark-X tap cycle via hit-testing, wrong-line contradiction warning (allowed, no lose),
  difficulty menu selection + restart, practice run.
- Locked seed: `nonogram` 2026-12-28 -> `2000377009`.

## 6. Out of scope

No colour nonograms, multi-solution free mode, timers, ads/IAP, hints/undo or external art.
