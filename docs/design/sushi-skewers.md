# Sushi Skewers

Status: implemented (daily + practice, deterministic, headless tests). Game id `sushi_skewers`.
Inspired by the conveyor-sushi mini-game ads: 5 rows of skewered sushi pieces at the
bottom, a capacity-limited belt, and customers with orders appearing one after another.
The adaptation is a deterministic greedy-serving puzzle built around a reverse-planned
pick sequence that is verified by replaying its solution.

## 1. Rules (exact)

1. **Skewers**: 5 skewer rows hold stacks of sushi pieces (`skewers[i]`, bottom index 0,
   top = last element). Only the top piece of a skewer can be picked. Each piece has an
   ingredient kind `0 .. ingredient_kinds-1` (rice, salmon, tuna, egg, avocado, shrimp).
   A physical skewer shows at most `SKEWER_CAPACITY = 5` big pieces at a time; when its
   chunk is emptied while the column still has pieces, a fresh skewer is restocked
   automatically (the controller hides the deeper pieces until that refill). Each column
   shows a small `xN` refill badge with the number of skewers still waiting to be loaded.
2. **Belt**: the belt is an ordered list of pieces with a hard capacity `belt_capacity`
   (10 on every difficulty). Tapping a non-empty skewer moves its top piece onto the
   bottom fixed entry point of the belt (slot 0); older pieces slide one slot further
   around the ring. Pieces sit in fixed slots (no rotating plates). A pick is rejected if
   the belt is already full or the skewer is empty; a full-belt rejection leaves state
   unchanged and only pulses the entry point subtly.
3. **Customers / orders**: `orders` is a queue of recipes. Each customer asks for a
   single ingredient kind, e.g. "4 salmon", and the card shows one big icon with the
   remaining quantity plus the customer's circular face avatar larger and straddling the
   card's top-left corner. The first `active_customers` unserved orders are visible.
   When a piece is served it always leaves through a fixed point directly under the
   requesting customer's card before hopping into the tray cell.
4. **Serving closure** (`SushiRules.resolve_closure`): after every pick, repeat: scan the
   active orders in queue order; for the first order whose next required ingredient is on
   the belt, take the earliest matching piece from the belt and advance that order. Stop
   when no active order can take anything. Newly exposed orders after a completion can
   immediately consume belt pieces in the same closure.
5. **Win**: every order is fully served (`all_served`). Since total skewer pieces equal
   total recipe pieces, winning leaves skewers and belt empty.
6. **Stuck**: if orders remain and the belt is full (`belt.size() >= belt_capacity`) or no
   skewer pieces remain, the kitchen is jammed and the shared `STUCK!` overlay offers
   `TRY AGAIN` (same board) / `BACK TO HOME`.

No timer, no move limit; elapsed time is tracked for win overlay/streak/practice best.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "sushi_skewers",
  "seed": 87333951,
  "difficulty": 4,
  "skewer_count": 5,
  "ingredient_kinds": 5,
  "active_customers": 3,
  "belt_capacity": 10,
  "order_count": 10,
  "min_recipe": 4,
  "max_recipe": 6,
  "total_pieces": 50,
  "skewers": [[2, 2, ...], ...],
  "orders": [[5, 5, 5], ...],
  "solution": [3, 0, 4, ...]
}
```

- `skewers[i]`: ingredient kinds from bottom to top; top (last) is pickable. Deeper than
  five pieces, the column refills with another skewer chunk during play.
- `orders[i]`: single-kind recipe (all entries identical, e.g. `[5, 5, 5]` = 3 shrimp),
  so each customer shows one ingredient icon and its count badge.
- `total_pieces`: `sum(order lengths) == sum(skewer lengths)`.
- `solution`: ordered skewer indices (one per piece). Replaying picks serves all orders
  without ever jamming the belt.
- Invariants: every skewer non-empty, every ingredient kind appears, per-kind multiset on
  skewers matches the order recipes, recipe lengths within `min_recipe..max_recipe`.

## 3. Generation (seeded, deterministic, replay-verified)

`games/sushi_skewers/sushi_generator.gd`:

1. Generate random customer recipes covering every ingredient kind; each recipe picks
   exactly one kind and repeats it for its full length. A shuffled kind bag guarantees
   every kind appears in at least one order before extra orders pick random kinds.
2. Build a complete pick sequence by simulation: at each step pick a remaining piece kind
   at random, place it on the belt, run the serving closure, and reject candidates that
   would leave the belt full while orders remain. The next-needed piece of the front active
   order is always legal (it is consumed immediately), so a full sequence always exists.
3. Assign pieces to the 5 skewers by pushing the pick sequence in reverse, always choosing
   among the least-loaded skewers. This guarantees each planned pick is on top of its
   skewer when forward play reaches it; record the skewer index per pick as `solution`.
4. `SushiValidator` checks schema/invariants and replays the solution to a win. On failure
   the RNG is deterministically reseeded and retried.

Difficulty table `data/sushi_skewers/difficulty.json` (daily default 4, practice default 3;
5 skewer rows at every level):

| d | kinds | active | belt cap | orders | recipe len | approx pieces |
|---:|---:|---:|---:|---:|---|---:|
| 1 | 3 | 2 | 10 | 4 | 2–3 | ~10 |
| 2 | 4 | 2 | 10 | 6 | 2–4 | ~18 |
| 3 | 4 | 3 | 10 | 8 | 3–5 | ~32 |
| 4 | 5 | 3 | 10 | 10 | 4–6 | ~50 |
| 5 | 5 | 3 | 10 | 11 | 4–6 | ~55 |
| 6 | 6 | 4 | 10 | 12 | 5–7 | ~72 |

## 4. Presentation & juice

- `sushi_ingredient_view.gd`: six isometric 3D-rendered sushi piece sprites under
  `assets/sushi_skewers/` (rice, salmon, tuna, egg, avocado, shrimp) generated with
  local ComfyUI Flux.2 Klein + BiRefNet alpha, plus a vector-drawn fallback, with
  glow/next/selected states.
- `sushi_skewer_view.gd`: bamboo skewer stick, pointed tip, wooden base, selection glow,
  shake on invalid tap, bounce on pick, and a bottom refill badge (`xN` + mini skewer
  icon) showing how many skewers remain to refill for that column.
- `sushi_order_view.gd`: cream paper customer card with a larger circular face avatar
  (generated ComfyUI customer sprites under `assets/sushi_skewers/customers/`, vector
  fallback) straddling the card's top-left corner, dark lacquer recipe tray with one large
  single-kind icon plus remaining quantity badge, served pieces dimmed, next piece
  highlighted and enlarged.
- `sushi_belt_view.gd`: warm lacquered-wood conveyor table with glossy rim, static slats,
  no plates (pieces sit directly on the belt rings), fixed slots with slot 0 at the bottom
  entry point, subtle entry pulse on a denied full-belt placement, and a cartoon chef
  sprite centerpiece (`assets/sushi_skewers/chef.png`, vector fallback).
- `sushi_backdrop.gd`: sushi-bar theme with hinoki wood planks, lacquer-red/gold frame,
  wooden skewer wells, seigaiha waves, sakura petals and matching HUD pills.
- `sushi_skewers_game.gd`: 1080x1920 layout, active customer cards above the round table,
  title/mode/time/progress/hint HUD and shared hamburger menu. Big pieces (~136 px) restock
  in fresh skewers of at most 5; progress reads `Served x/y - Orders a/b - Belt c/d`.
- Juice: pick arc from skewer to the fixed bottom belt point (older pieces slide around
  the ring), served pieces travel to their customer's fixed exit point just below the card
  then arc into the tray cell with dust and rising pops, order-complete bounce/chime,
  full-belt stuck overlay, win confetti/fanfare.
  Audio reuses existing placeholder SFX (`click`, `send`, `pop`, `box_full`, `invalid`, `win`).

## 5. Files & verification

- `sushi_rules.gd`: pure rules (`resolve_closure`, `apply_pick`, `can_pick`,
  `active_order_ids`, `next_need`, `group_recipe`, `all_served`, `has_any_action`,
  `is_stuck`, clones).
- `sushi_generator.gd`, `sushi_validator.gd`: pure, no scene-tree access.
- `sushi_ingredient_view.gd`, `sushi_skewer_view.gd`, `sushi_order_view.gd`,
  `sushi_belt_view.gd`, `sushi_backdrop.gd`, `sushi_skewers_game.gd`,
  `sushi_skewers_game.tscn`: views, controller and scene; isometric sushi sprites, chef and
  customer portraits live in `assets/sushi_skewers/`.
- `tests/test_sushi_skewers_generator.gd`: config/registry defaults, rules, greedy closure
  (earliest belt match, active window shift, repeated kinds), picks/stuck/illegal no-ops,
  determinism, single-kind order/schema/multiset invariants, validator negatives (mixed
  orders, including jammed solution), 360-seed sweep (60 per difficulty), 50-date daily
  sweep.
- `tests/smoke_sushi_skewers_game.tscn`: daily solution playthrough to win + save/streak,
  single-kind orders, refill indicators, fixed bottom-entry belt slots, fixed customer
  exit points, tap serving, invalid picks, full-belt subtle denial pulse, belt buffering
  and auto-serve cascade, stuck overlay, practice run/best, hamburger difficulty menu
  restart plumbing.
- Locked seed: `sushi_skewers` 2026-12-28 -> `87333951`.

## 6. Out of scope

No timed levels, move limits, boosters/powerups, ads/IAP, or ingredient variety beyond the
six kinds.
