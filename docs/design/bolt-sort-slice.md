# Vertical Slice — "Bolt Sort" (Screw Sort puzzle, daily format)

Status: v1 implemented (daily flow, practice, save/streak, placeholder SFX, headless tests). Working title **Bolt Sort**.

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
3. Tap a visible screw → it moves to the box matching its colour.
4. A box accepts only its own colour; capacity `cap = 3`.
5. Colour counts are always exact multiples of `cap`: every box ends exactly full.
6. When a plate has 0 screws left it **falls** (removed) after a short delay.
7. Win when all screws are boxed (equivalently: all plates have fallen).
8. Non-visible screw cannot be tapped (tap hits the covering plate instead → small wobble hint).
9. No undo, no moves limit: every tap is irreversible progress.

## 3. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "seed": 20261228,
  "difficulty": 3,
  "capacity": 3,
  "board": { "width": 1080, "height": 1920 },
  "playfield": { "rect": [40, 260, 1000, 1120] },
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
- Colours are hex strings; `boxes` order is the shuffled tray order.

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
4. **Colours**: build the multiset `{color_c × cap for c in C}` and shuffle assign to screws.
   - Optional shaping (v1: none): no colour is forced by layer.
5. **Boxes**: one box per colour, shuffled order.
6. **Validate** with `LevelValidator` (§7) and reject+reseed on failure (should never happen).

### Why it is always solvable

Invariant: every remaining plate has ≥1 remaining screw.
Take the plate with the **highest z among remaining plates** → no remaining plate above it → all its remaining screws are visible → at least one legal tap.
A box can only be "full" when all screws of its colour are already boxed, so a tap is never rejected for a full box.
Therefore any greedy order terminates with the board clear. No solver required.

### Daily determinism

`seed = hash("bolt_sort:" + YYYY-MM-DD)` run through Godot's `RandomNumberGenerator.seed` (explicit, never global RNG). Same date → identical board on every device. Daily difficulty fixed at `d = 3` for the slice.

## 5. Difficulty table

| d | colours | screws | plates | target time |
|---:|---:|---:|---:|---|
| 1 | 3 | 9  | 3    | 45–75 s |
| 2 | 4 | 12 | 4–5  | 60–90 s |
| 3 | 5 | 15 | 5–6  | 90–150 s (daily) |
| 4 | 6 | 18 | 6–7  | 2–3 min |
| 5 | 7 | 21 | 7–8  | 2.5–3.5 min |
| 6+| 8 | 24 | 8–10 | 3–4 min (cap) |

Plates formula: `P = min(3 + floor(d * 1.1), 10)`, jittered ±1 from RNG, always `P ≤ S`.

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
- **Board**: playfield + boxes tray at bottom. No HUD except optional elapsed time (small, top).
- **Teaching without text**: accessiblescrew on the top plate gets a soft highlight/shine sweep every few seconds. No modal, no arrows.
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
  plate_view.gd        # Node2D: shape + z + tween fall
  screw_view.gd        # Area2D: hit radius 48, press/flight tween
  box_view.gd          # tray slot stack + fill animation
  juice.gd             # screenshake, particles, confetti (tween-based)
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

1. `godot --headless -s tests/test_level_generator.gd` passes: same seed → identical JSON (hash compare); 1000 seeds × difficulties 1–6 all pass validator; greedy solve clears every board.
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
