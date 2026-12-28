# Vertical Slice — "Bolt Sort" (Screw Sort puzzle, daily format)

Status: v2 implemented (locked colour boxes until a box is completed; daily flow, practice, save/streak, placeholder SFX, headless tests). Working title **Bolt Sort**.

## 1. Why this mechanic

- **Screw Sort / Nuts & Bolts** ad-genre: overlapping plates held by coloured screws. Tap a visible screw, it flies into the matching-colour box. A plate with no screws left falls away. Board clear = win.
- Chosen over Color Slide / Ball Sort because:
  - Levels are **structurally guaranteed solvable** (no solver needed, see §4).
  - Layering gives a visible "unlock" moment (plate falls → hidden screws appear) that reads as *juice* for free.
  - Very JSON-friendly and easy for an agent to generate variants of.
- No lose state, no timer. Calm, 1–2 min per puzzle — matches a daily format (Wordle model).

## 2. Rules (exact)

1. Board = stack of plates with z-order. Each plate has ≥ 1 screw on it.
2. A screw is **visible** iff no plate with higher z contains the screw's position.
3. Only `open_boxes` colour boxes are open at start; `boxes` order is the unlock queue.
   Completing a box (all `cap` screws boxed) removes it and unlocks the next colour in queue.
4. Tap a visible screw whose colour box is open → it moves to that box.
   Tapping a visible screw whose colour is still locked → no-op (screw shakes, locked chip pulses).
   Tapping a non-visible screw → no-op (covering plate wobbles). No penalty for either.
5. A box accepts only its own colour; capacity `cap = 3`.
6. Colour counts are always exact multiples of `cap`: every box ends exactly full.
7. When a plate has 0 screws left it **falls** (removed) after a short delay.
8. Win when all screws are boxed (equivalently: all plates have fallen).
9. **Deadlock / stuck**: if screws remain but no visible screw has an open colour box, the
   player is stuck → `STUCK!` overlay with `TRY AGAIN` (same board) and `BACK TO HOME`.
   Daily is only recorded (and streak incremented) on a win.
10. No undo, no moves limit; a retry restarts the same board and timer.

### Why there is tension now

v1 was impossible to lose: every screw was always placeable. With locked boxes, order
matters: removing the open-colour screws of the top plate can expose only locked-colour
screws while the open-colour screws you need to complete a box are buried underneath.
Choosing badly deadlocks the board.

## 3. Data model (`LevelData`, JSON)

```json
{
  "version": 2,
  "seed": 20261228,
  "difficulty": 3,
  "capacity": 3,
  "board": { "width": 1080, "height": 1920 },
  "playfield": { "rect": [40, 260, 1000, 1120] },
  "open_boxes": 2,
  "boxes": [
    { "color": "#e74c3c", "capacity": 3 },
    { "color": "#3498db", "capacity": 3 }
  ],
  "plates": [
    { "id": "p0", "z": 0, "rect": [120, 400, 420, 300] },
    { "id": "p1", "z": 1, "rect": [300, 620, 440, 320] }
  ],
  "screws": [
    { "id": "s0", "plate": "p0", "pos": [210, 470], "color": "#e74c3c" },
    { "id": "s1", "plate": "p1", "pos": [420, 760], "color": "#3498db" }
  ]
}
```

Notes:
- `z` = 0 is bottom; higher z draws on top.
- Coordinates in base 1080×1920 space; view scales uniformly to device.
- Holes are implicit: a screw is the hole. No separate hole entity in v1.
- Colours are hex strings; `boxes` order is the unlock order. First `open_boxes` start open.

## 4. Generation algorithm (seeded, deterministic)

Input: `seed: int`, `difficulty: int`. Output: `LevelData`.

1. **Params** from difficulty table (§5): `colors C`, `cap = 3`, `screws S = C * cap`, `plates P`.
2. **Plates**: for `i in 0..P-1`, sample an axis-aligned rect `w ∈ [300, 520]`, `h ∈ [260, 460]` anchored so at least 35% of its area overlaps an existing plate (except the first). Must stay inside `playfield`. `z = i` (later plates on top). Reject (resample) after 200 attempts.
   - First plate is large-ish (≥ 420×360) so it can host the required screws.
3. **Screws placement**: we need `S` screws total, ≥1 per plate, each at a hole position:
   - For each plate, sample candidate holes inside its inset rect (≥ 56 px from edge).
   - Global constraint: any two screw positions must be ≥ 96 px apart (readability when a lower screw becomes exposed).
   - Constraint `holes ≥ S`: sample up to 4 holes per plate, retry plate layout if not enough.
   - Assign ≥1 screw per plate first, then distribute the remaining screws randomly among all holes. Pick `S` distinct holes.
4. **Unlock order**: shuffle the `C` colours → `boxes` unlock queue; first `open_boxes` are open.
5. **Colours**: assign by simulating a valid solution:
   - Walk plates **top-to-bottom** (highest z first); within a plate, random screw order.
   - For each screw, pick uniformly among the colours whose box is currently open and still
     has remaining quota (`cap` per colour). When a colour's quota hits 0 it completes and
     unlocks the next colour in the queue.
   - Invariant `remaining_screws == open_quota + locked_quota` holds throughout, so all
     quotas hit 0 with all colours unlocked → the assignment encodes a winning sequence.
6. **Validate** with `LevelValidator` (schema + `LevelSolver` DFS on the remaining-screw
   bitmask) and reject+reseed on failure (should never happen).

### Solvable, but losable

Generation guarantees a winning order exists, so the daily is always fair. It no longer
guarantees *every* order wins: the player can deadlock (locked-colour screws visible, all
open-colour screws buried or already gone). Solver cost is tiny at ≤24 screws thanks to
memoisation on the bitmask.

### Daily determinism

`seed = hash("bolt_sort:" + YYYY-MM-DD)` run through Godot's `RandomNumberGenerator.seed` (explicit, never global RNG). Same date → identical board on every device. Daily difficulty fixed at `d = 3` for the slice.

## 5. Difficulty table

| d | colours | open boxes | screws | plates | target time |
|---:|---:|---:|---:|---:|---|
| 1 | 3 | 3 (tutorial, no locks) | 9  | 3    | ~30 s |
| 2 | 4 | 3 | 12 | 4–5  | ~45 s |
| 3 | 6 | 4 | 18 | 6–7  | ~1 min |
| 4 | 7 | 4 | 21 | 8–9  | ~1.5 min |
| 5 | 8 | 4 | 24 | 9–11 | ~2 min (practice default) |
| 6 | 10 | 5 | 30 | 10–12 | ~2.5–3 min (daily default) |

Table lives in `data/bolt_sort/difficulty.json` (10-colour palette). Defaults were
recalibrated so daily and practice sit in the 1–3 minute range.

## 6. Flow & UX (portrait, 1080×1920 base)

```
HOME                        BOARD                         WIN
┌──────────────────┐        ┌──────────────────┐          ┌──────────────────┐
│   BOLT SORT      │        │  [plates + screws]│          │   BOARD CLEAR    │
│                  │  tap   │                   │  clear   │   time 01:42     │
│  [ Play daily ]  │ ─────► │                   │ ───────► │   streak 4 🔥    │
│  Practice        │        │                   │          │   [ Back home ]  │
│  streak 3        │        │  ┌─ boxes tray ─┐ │          │   [ Practice ]   │
│                  │        │  │ (R)(B)(G)(Y) │ │          │                  │
└──────────────────┘        └──────────────────┘          └──────────────────┘
```

- **Home**: no settings, no shop, no tutorial wall.
- **Board**: playfield + tray with `open_boxes` active boxes at bottom, locked-colour chips (unlock queue) just above the tray. No HUD except elapsed time.
- **Teaching without text**: visible screws of open colours get a soft highlight/shine sweep every few seconds. Tapping a locked screw shakes it and pulses its locked chip.
- **Unlock**: full box pulses, shrinks away, next queued colour pops into the same slot.
- **Stuck**: `STUCK!` overlay with `TRY AGAIN` (same board) / `BACK TO HOME`.
- **Win**: confetti, stats, `Back home` / `Practice`. Daily win increments streak.

## 7. Architecture (Godot 4, GDScript) — when we start coding

```
core/
  daily_seed.gd        # date -> seed, deterministic
  save_manager.gd      # user://progress.json
  audio_manager.gd
games/bolt_sort/
  bolt_sort_game.tscn  # board scene
  bolt_sort_game.gd    # controller: input, state, win detection
  level_generator.gd   # pure GDScript, no nodes (unit-testable)
  level_validator.gd   # pure GDScript checks
  level_solver.gd      # DFS solvability under box-unlock rules (pure)
  plate_view.gd        # Node2D: shape + z + tween fall
  screw_view.gd        # Node2D: hit radius 48, flight tween, locked shake
  box_view.gd          # tray slot stack + fill animation
  locked_chips.gd      # unlock-queue preview chips

scripts/ui/            win_overlay.gd, stuck_overlay.gd (shared across games)
scripts/fx/            juice.gd (GameJuice: screenshake, particles, confetti)
core/                  daily_seed, daily_schedule, game_registry, game_session, save_manager, audio_manager
scenes/
  home.tscn
  game.tscn
  win_overlay.tscn
tests/
  test_level_generator.gd   # headless: determinism + validator over 1000 seeds
data/
  bolt_sort/difficulty.json
```

- `level_generator.gd` and `level_validator.gd` must not touch the scene tree.
- Input: tap/touch only (`_unhandled_input`). Screen → board space via inverse canvas transform.
- Hit test: visible screws, sorted by plate `z` desc, distance ≤ 48 px.
- **Prototype art = pure vector drawn in-engine** (rounded plate rects with subtle gradient/border, coloured screw discs with a slot line, box slots). No AI assets needed to validate fun. Sprites come only after the slice proves itself.

## 8. Juice spec (what makes it feel good)

| Event | Feedback |
|---|---|
| Idle accessible screw | faint shine sweep every ~6 s (teaches "tap me") |
| Screw press | scale 0.88, short click |
| Screw flies to box | 0.25 s bezier tween + 360° spin, faint trail |
| Box slot filled | slot pops (1.0 → 1.25 → 1.0), colour disc lands with bounce, tick sound rising in pitch per slot |
| Box full | box pulses + glow ring, chime |
| Plate emptied | 0.15 s delay → falls (y +450, rotate ±12°, fade 0.35 s), dust puff, low thud, board shake 4 px |
| Box full | pulse + clear sound, box shrinks away, next colour box pops in (unlock chime) |
| Locked-colour tap | screw shakes, locked chip pulses, invalid sound |
| Stuck | STUCK! overlay, no daily record |
| Win | confetti burst, fanfare, stats roll-in |
| Invalid tap (plate covers screw) | plate wobble ±3° 0.15 s, dull tap |

Audio: start with 6 placeholder SFX (click, place, box full, plate fall, win, invalid). Can be synthesised or free packs.

## 9. Persistence

`user://progress.json`:

```json
{
  "version": 1,
  "daily": {
    "last_played_date": "2026-12-28",
    "current_streak": 4,
    "best_streak": 7,
    "results": { "2026-12-28": { "time_ms": 102000, "taps": 27 } }
  },
  "practice_best_time_ms": 58000
}
```

Rule: streak increments if last played date == yesterday, resets to 1 if older, unchanged if same day (replay doesn't double count). Keep last 30 results.

## 10. Out of scope (explicitly)

No backend, accounts, ads, IAP, hints, timers, leaderboards, cloud saves, real art pipeline, multi-game selector, editor tool.
The `DailyGameManager` abstraction waits until a second mechanic exists — do not build it now.

## 11. Definition of done for the slice

1. `godot --headless -s tests/test_level_generator.gd` passes: same seed → identical JSON (hash compare); 1200 seeds × difficulties 1–6 all pass validator including the solver (a winning order exists); smoke test plays the daily legally, verifies locked taps are no-ops and stuck detection fires.
2. Daily flow playable end-to-end on desktop with mouse: Home → Board → Win → Home.
3. Same date produces the same board after app restart.
4. A first-time player clears the daily puzzle without any text instruction (watch someone, or judge honestly).
5. Median completion 60–150 s and it feels satisfying (plate fall + box fill are the "wow" beats).

## 12. Risks & mitigations

| Risk | Mitigation |
|---|---|
| Overlapping plates make screws hard to see/tap | min 96 px spacing, 48 px hit radius, tests check spacing |
| Board feels like tedious clicking | cap 24 screws, big plates fall early → constant visible progress |
| Generation produces ugly layouts (plates clustered in corner) | centered anchoring + coverage check; visually inspect 20 seeds |
| Pure-vector prototype looks flat → "not a real game" | acceptable for slice; decide art after fun is proven |
| Scope creep into "platform" | §10 is a hard list |
