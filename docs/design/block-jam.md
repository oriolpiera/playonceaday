# Eighth Game — "Block Jam"

Status: implemented (daily + practice, deterministic, headless tests). Game id `block_jam`.
Inspired by *Color Block Jam* and *Block Out! - Color Sort Puzzle*: slide coloured blocks to
matching border gates through fixed walls and other blocks.

## 1. Rules (exact)

1. **Board**: `width x height` grid (`6x6` to `9x9`). Direction indices match the other games:
   `0 = up, 1 = right, 2 = down, 3 = left`.
2. **Walls**: fixed obstacle cells (`[x, y]`) that never move.
3. **Gates**: coloured openings on a border side (`top`/`right`/`bottom`/`left`), covering
   `span` consecutive border cells. Generated levels use span 2 gates, one per block, so
   multiple gates can share a colour. Gates never overlap on the same side.
4. **Blocks**: axis-aligned rectangles (`1x1`, `1x2`, `2x1`, `2x2`) with a colour index.
   Every block starts on the board. Blocks cannot overlap walls or other blocks.
5. **Slide**: a block may slide any positive number of cells along a row or column while
   every cell it enters is in bounds and free of walls/other blocks.
6. **Exit**: a block can leave the board in a direction only if its full leading edge sits
   under a matching-colour gate on that border and every cell between the block and the
   border is clear. A block leaves through a matching gate; walls, blocks and mismatched
   gates block movement. Exiting removes the block and frees its cells.
7. **Win**: all blocks have exited. **Stuck**: blocks remain and no legal move exists
   (no block can slide or exit) -> shared `STUCK!` overlay (`TRY AGAIN` same board /
   `BACK TO HOME`). No timer; elapsed time is shown and recorded on win.
8. **Input**: drag a block along its row/column (release snaps to the nearest reachable cell,
   or drag past the border on a matching gate to exit). Tap-tap is also supported: tap a
   block to select it, then tap a cell in its row/column to slide as far as possible that
   way, or tap a matching gate to exit. Tapping a selected block deselects it. Blocked
   moves are no-ops with a wobble and invalid SFX.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "block_jam",
  "seed": 978541906,
  "difficulty": 4,
  "width": 8,
  "height": 8,
  "colors": 5,
  "walls": [[2, 2], [5, 4]],
  "gates": [
    { "side": "top", "index": 1, "span": 2, "color": 0 },
    { "side": "right", "index": 4, "span": 2, "color": 2 }
  ],
  "blocks": [
    { "x": 1, "y": 3, "w": 2, "h": 1, "color": 0 },
    { "x": 5, "y": 2, "w": 1, "h": 2, "color": 2 }
  ],
  "solution": [
    { "block": 0, "dir": 1, "steps": 2 },
    { "block": 0, "dir": 0, "exit": true }
  ]
}
```

- `blocks[i]` is block id `i`; `solution` moves reference that index.
- A move has `block`, `dir`, and either `steps >= 1` (in-board slide) or `"exit": true`
  (straight exit through the matching gate).
- Gates cover border coordinates: `index` is an `x` column for top/bottom, or a `y` row for
  left/right; `span` consecutive border cells.
- Walls are only generated in the deep interior (`2..width-3`, `2..height-3`) so every
  gate keeps a clear approach lane.

## 3. Generation (seeded, deterministic, solver-verified)

`games/block_jam/block_jam_generator.gd`:

1. Build block specs for the difficulty (`blocks`, `one_by_one`, `two_by_two`, remaining
   shapes randomly `1x2`/`2x1`), with balanced colour counts (each colour gets
   `floor/ceil(blocks/colors)` blocks).
2. Roll walls in the deep interior, then place one span-2 gate per block on a random
   non-overlapping border slot (gates may share colours).
3. Construct backwards from an empty board: place blocks on a clear line to one of their
   matching gates, and interleave random reverse-slides of already placed blocks
   (`extra_moves`). Undoing the action log in reverse yields a legal winning solution.
4. Independently verify with `BlockJamSolver` (iterative DFS + visited-state memo, heuristic
   ordering: exits first, then moves that make a block exit-ready / reduce gate distance,
   node limit 40,000). Reject and re-roll candidates the solver cannot clear.
5. `solution` is the solver's clearing sequence.

`BlockJamSolver` also exposes `solve_state`, used conceptually for solvability checks; the
validator (`BlockJamValidator`) checks schema, bounds, gate overlap, wall/block/block overlap,
move shape, and replays the solution to completion.

| d | board | colours | blocks | 1x1 | 2x2 | walls | extra moves | role |
|---:|---|---:|---:|---:|---:|---:|---:|---|
| 1 | 6x6 | 3 | 4 | 1 | 0 | 1 | 1 | tutorial warm-up |
| 2 | 6x6 | 3 | 5 | 1 | 0 | 2 | 2 | quick warm-up |
| 3 | 7x7 | 4 | 7 | 1 | 1 | 3 | 4 | practice default |
| 4 | 8x8 | 5 | 8 | 2 | 1 | 4 | 5 | daily default (~1–3 min) |
| 5 | 8x8 | 5 | 10 | 2 | 2 | 5 | 7 | harder |
| 6 | 9x9 | 6 | 12 | 2 | 2 | 7 | 9 | hardest |

## 4. Files & verification

- `block_jam_rules.gd` — pure: direction vectors, occupancy, placement clear, matching gate,
  `can_exit_in_dir`, `max_in_board_steps`, `apply_move`, `has_any_legal_move`, `is_stuck`.
- `block_jam_solver.gd` — pure: iterative DFS with visited-state memo and gate-distance
  heuristic.
- `block_jam_generator.gd`, `block_jam_validator.gd` — pure.
- `block_jam_board_view.gd`, `block_jam_gate_view.gd`, `block_jam_block_view.gd` — vector art.
- `block_jam_game.gd` — controller: session/difficulty, tap-tap + drag input, animations,
  gate glow, wobble, confetti, win/stuck overlays, menu.
- `tests/test_block_jam_generator.gd`: rules (gate match/mismatch, wall/block blocking, 2x2
  wide gate, stuck), determinism, invariants, validator negatives, solver-vs-validator
  agreement, 360-seed sweep (60 per difficulty), 50-date daily sweep.
- `tests/smoke_block_jam_game.tscn`: daily solution replay + save/streak, blocked move no-op,
  matching/mismatched gates, stuck flow, practice run, difficulty menu restart plumbing.
- Locked seed: `block_jam` 2026-12-28 -> `978541906`.

## 5. Juice

| Event | Feedback |
|---|---|
| Block selected | white glow outline + click; matching-colour gates pulse |
| Slide | short eased tween, overlapping `send` tick |
| Gate match / exit | gate glow pulse, block pop + fly out, dust puff, `pop` + gate chime |
| Blocked move | invalid SFX + block wobble (state unchanged) |
| Win | shared confetti + fanfare, win overlay, daily/streak or practice best saved |
| Stuck | shared `STUCK!` overlay, no daily record |

## 6. Out of scope

3D presentation, ads/IAP, lives/energy, timers, LiveOps/events, accounts, leaderboards,
cloud saves.
