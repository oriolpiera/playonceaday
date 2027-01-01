# Eighth Game — "Goods Sort"

Status: implemented (daily + practice, deterministic, headless tests). Game id `goods_sort`.
Inspired by *Goods Sort* / shelf triple-match sorting games: goods sit on a fixed
number of shelves with limited slots; the player moves exposed goods between shelves to
line up three identical items, which clear and free space. This adaptation is deterministic
and built around reverse-dealt triples with a DFS solvability check.

## 1. Rules (exact)

1. **Shelves**: `S` shelves (`shelf_count`), each holding up to `C` items
   (`shelf_capacity`). A shelf is an ordered stack `index 0 = back`, last element =
   exposed/front item. Goods are coloured/iconned item kinds (`0 .. item_kinds-1`).
2. **Pick**: tap a non-empty shelf to pick its exposed (front) item; the shelf and item
   highlight. Tap the same shelf again to cancel the selection.
3. **Move**: tap another shelf with a free slot (`size < C`) to move the picked item
   there. A full or same-shelf destination is rejected with an invalid sound/shake and
   leaves the board untouched. Moving an item never changes item counts unless a triple
   clears.
4. **Triples** (`GoodsRules.resolve_triples`): after a move, the destination shelf
   resolves triples of identical goods one group at a time. Each group of 3 copies is
   removed (the three exposed-most copies are popped, freeing their slots); the shelf
   compacts and any further group would cascade.
5. **Win**: all goods cleared (`GoodsRules.all_empty`). No countdown timer and no move
   limit in v1; elapsed time is tracked for the win overlay/streak/practice best like the
   other games.
6. **Stuck**: if goods remain and no legal move exists (every shelf is full), or the
   memoised DFS solver proves the position unsolvable (without hitting its search limit),
   the shared `STUCK!` overlay offers `TRY AGAIN` (same board) / `BACK TO HOME`.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "goods_sort",
  "seed": 1723968019,
  "difficulty": 4,
  "shelf_count": 6,
  "shelf_capacity": 5,
  "item_kinds": 5,
  "shuffle_depth": 3,
  "triple_count": 9,
  "shelves": [[2, 3, 4, 3], [2, 2, 4, 3, 3], ...],
  "solution": [[4, 1], [0, 3], ...]
}
```

- `shelves[i]`: item kinds from back (index 0) to exposed/front (last index).
- `solution`: ordered `[from_shelf, to_shelf]` moves that clear the board (replayed by the
  validator and smoke tests).
- Invariants: total goods = `3 * triple_count`, every kind count is a positive multiple of
  3, every shelf is non-empty and within capacity, no shelf starts with 3 identical items,
  and at least one slot is free.

## 3. Generation (seeded, deterministic, solver-verified)

`games/goods_sort/goods_generator.gd` builds each candidate backwards from empty shelves:

1. Distribute `triple_count` triples across `item_kinds` (each kind at least once, capped
   at `floor(shelf_count / 2)` per kind), shuffle the kind queue.
2. **Reverse-deal triples**: for each kind `k`, choose shelf `B` with room for 2 and zero
   `k` items, and a distinct shelf `A` with room for 1 and at most one `k`; append `k` to
   `A` and two `k`s to `B`. Reversing this move (moving `A`'s top `k` onto `B`) clears the
   three `k`s and restores the previous state, so the whole construction is guaranteed
   solvable and triple-free at every step.
3. **Reverse-shuffle** `shuffle_depth` times: pop the top item of a shelf and push it onto
   another shelf with room (keeping at most two of a kind per shelf), adding non-clearing
   moves to the known forward solution.
4. Reject candidates with an empty shelf (shelf loads are spread during dealing).
5. `GoodsSolver` (DFS with canonical shelf-order memoisation, node/depth limits and
   move ordering that prefers triple clears) independently confirms solvability and
   returns `solution`. `GoodsValidator` re-checks schema, invariants and solution replay.
   On failure the RNG is deterministically reseeded and the candidate retried.

Difficulty table `data/goods_sort/difficulty.json` (daily default 4, practice default 3):

| d | shelves | capacity | kinds | triples | goods | shuffle | free slots |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 5 | 4 | 3 | 4 | 12 | 0 | 8 |
| 2 | 5 | 4 | 4 | 5 | 15 | 1 | 5 |
| 3 | 6 | 4 | 4 | 6 | 18 | 2 | 6 |
| 4 | 6 | 5 | 5 | 9 | 27 | 3 | 3 |
| 5 | 7 | 5 | 5 | 10 | 30 | 4 | 5 |
| 6 | 7 | 5 | 6 | 11 | 33 | 5 | 2 |

## 4. Presentation & juice

- `goods_backdrop.gd`: supermarket theme with a ComfyUI-generated aisle/shelves
  background (`assets/goods_sort/supermarket_bg.png`), cream/teal frame, pale mint tiled
  wall and matching store-sign HUD pills.
- `goods_shelf_view.gd`: warm cream wooden shelf unit with recessed capacity sockets,
  green shelf stripe, tiny price tags and a bright front lip; selection glow, shake on
  invalid actions, bounce on triple clears.
- `goods_item_view.gd`: six isometric 3D-rendered product sprites under
  `assets/goods_sort/` (apple, lemon, pear, bottle, grapes, candy) generated with local
  ComfyUI Flux.2 Klein + BiRefNet alpha, with the vector tile drawing kept as fallback
  and a golden selection ring.
- `goods_sort_game.gd`: 1080x1920 layout, shelf boards stacked in the supermarket
  backdrop, title/mode/time/progress/hint HUD and shared hamburger menu.
- Juice: pick highlight + click, curved transfer arc, triple pop bounce + particles +
  rising chime (`box_full` pitch climbs per cascade group), stuck overlay, win confetti +
  fanfare (`win`).
- Audio reuses the existing placeholder SFX (`click`, `send`, `pop`, `box_full`,
  `invalid`, `win`); no new audio infrastructure.

## 5. Files & verification

- `goods_rules.gd`: pure rules (`can_move`, `apply_move`, `resolve_triples`, `has_any_move`,
  `clone_shelves`, `goods_count`, `all_empty`).
- `goods_solver.gd`: pure DFS solver with canonical state keys and limits.
- `goods_generator.gd`, `goods_validator.gd`: pure, no scene-tree access.
- `goods_shelf_view.gd`, `goods_item_view.gd`, `goods_backdrop.gd`, `goods_sort_game.gd`,
  `goods_sort_game.tscn`: views/controller/scene; generated product sprites and
  `supermarket_bg.png` live in `assets/goods_sort/`.
- `tests/test_goods_sort_generator.gd`: config/registry defaults, rules (triple clear,
  cascade, illegal moves), solver basics + replay, determinism per seed, schema and
  triple-count invariants, validator negatives, solver solution replay, 360-seed sweep
  (60 per difficulty), 50-date daily sweep.
- `tests/smoke_goods_sort_game.tscn`: daily solution playthrough to win + save/streak,
  illegal move no-op, tap select/cancel + triple clear, full-destination no-op, stuck
  overlay, practice run/best, hamburger difficulty menu restart plumbing.
- Locked seed: `goods_sort` 2026-12-28 -> `1723968019`.

## 6. Out of scope

No timed levels, move limits, boosters/powerups, ads/IAP, or goods variety beyond the six
readable product kinds.
