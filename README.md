<p align="center">
  <img src="assets/logo/icon.png" alt="Play Once a Day icon" width="140">
</p>

<h1 align="center">Play Once a Day</h1>

<p align="center">
  <b>Fourteen tiny daily games. One fresh board every day. One to three minutes each.</b><br>
  A free, open-source puzzle collection built with <b>Godot 4.8</b> and <b>GDScript</b>.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-AGPL--3.0-2EA44F?style=for-the-badge" alt="License: AGPL-3.0"></a>
  <a href="https://godotengine.org"><img src="https://img.shields.io/badge/Godot-4.8-478CBF?style=for-the-badge&logo=godotengine&logoColor=white" alt="Godot 4.8"></a>
  <a href="https://github.com/oriolpiera/playonceaday/releases/latest"><img src="https://img.shields.io/badge/Download-Latest_Release-2EA44F?style=for-the-badge&logo=github&logoColor=white" alt="Download Latest Release"></a>
  <a href="https://github.com/oriolpiera/playonceaday/actions/workflows/tests.yml"><img src="https://github.com/oriolpiera/playonceaday/actions/workflows/tests.yml/badge.svg?branch=main" alt="Tests"></a>
</p>

<p align="center">
  <img src="assets/screenshots/home.png" alt="Play Once a Day hub with a two-column grid of full-bleed game cards" width="190">
  <img src="assets/screenshots/bolt_sort.png" alt="Bolt Sort" width="190">
  <img src="assets/screenshots/pipe_rotate.png" alt="Pipe Rotate" width="190">
  <img src="assets/screenshots/sushi_skewers.png" alt="Sushi Skewers" width="190">
  <img src="assets/screenshots/farm.png" alt="Farm Tycoon" width="190">
</p>

---

**Play Once a Day** is a collection of fourteen bite-sized games behind a shared shell: a home
hub, one daily puzzle per day, practice mode for every game, streaks and best times saved
locally, a shared scoring overlay, and a little juice on every tap.

- **One daily puzzle:** a schedule rotates all fourteen games by date, and each `(game, date)`
  pair derives the same seed on every device (and the same board at the same difficulty).
- **Practice anything:** jump into any game from the hub at your own pace.
- **Your pace:** a hamburger menu in the hub and every game switches between each game's
  default difficulty and a global Level 1–6 override, persisted in `progress.json`.
- **Quick sessions:** difficulty is tuned for 1–3 minute rounds; Levels 1–2 are warm-ups.
- **Offline first:** saves, streaks and settings live on your device. No account, no ads.

---

## Play

### Android

Grab the signed APK from the **[Latest Release](https://github.com/oriolpiera/playonceaday/releases/latest)**
and install it on an Android device (arm64). Releases are built by GitHub Actions on every `v*` tag.

### Obtainium (automatic updates)

[Obtainium](https://obtainium.imranr.dev/) is an open-source Android app that tracks GitHub Releases and installs updates for you, so you do not have to download every APK by hand.

<p align="center">
  <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium://app/%7B%22id%22%3A%22com.oriolpiera.playonceaday%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2Foriolpiera%2Fplayonceaday%22%2C%22author%22%3A%22oriolpiera%22%2C%22name%22%3A%22Play%20Once%20a%20Day%22%7D"><img src="assets/badges/get-it-on-obtainium.png" alt="Get it on Obtainium" width="161"></a>
</p>

- **One-time setup:** tap the badge above (it opens Obtainium's Add App dialog), or open Obtainium and add the repo URL `https://github.com/oriolpiera/playonceaday` under **Add App**.
- **Automatic updates:** Obtainium checks the GitHub Releases for new tags, notifies you, and installs the new APK over the existing app.
- **Saves stay intact:** every release is signed with the same key and ships a higher `version/code`, just like a store update.
- **Download size:** Obtainium still downloads the full APK asset from each release (it automates the check, download and install; it does not patch parts of the APK).
- If Obtainium is not installed yet, the badge redirect page offers a way to get it.

### From source (desktop)

Requires **[Godot 4.8](https://godotengine.org)** (GL Compatibility renderer).

```bash
godot --path .            # open the hub, play today's daily or pick any practice game
```

`~/.local/bin/godot` is the expected binary path on the development machine.

### How the daily works

- `data/schedule.json` rotates the fourteen games by date.
- The registry lives in `core/game_registry.gd`.
- `core/daily_seed.gd` hashes `game_id:YYYY-MM-DD` into a deterministic seed, so everyone
  gets the same puzzle for a given game, date and difficulty.
- Progress, streaks, best times and the difficulty setting are stored in `progress.json`.

---

## The games

Thirteen daily puzzles plus the **Farm Tycoon** tick-driven resource mini-game.

| Game | How it plays | Daily | Practice |
|---|---|---:|---:|
| [Bolt Sort](docs/design/bolt-sort-slice.md) | Unscrew plates and sort screws into colour boxes; a wrong box can lock and leave you stuck. | 6 | 5 |
| [Pipe Rotate](docs/design/pipe-rotate.md) | Rotate tiles to connect water from the source to every outlet; beat the par move count. | 4 | 3 |
| [Lights Out](docs/design/lights-out.md) | Tap a light to toggle its cross; turn everything off and aim for par. | 4 | 4 |
| [Pixel Pop](docs/design/pixel-pop.md) | Peel pixel-art layers with three shooter queues and a bench; up to four balls lap at once and only edge-visible pixels can be hit. | 4 | 4 |
| [Sand Sort](docs/design/sand-sort.md) | Send buckets from the top row onto a five-slot conveyor to drain a 30x30 pixel-art sand picture; columns rise and locked buckets can clog the belt. | 4 | 4 |
| [Cube Arrows](docs/design/cube-arrows.md) | Rotate a 3D cube and tap arrows that can slide out of their face without hitting another arrow. | 4 | 3 |
| [Long Arrows](docs/design/long-arrows.md) | White cube covered in long, bendable arrow paths; free arrows whose ray to the edge is clear. | 4 | 3 |
| [Nonogram](docs/design/nonogram.md) | Picture-logic grid with row and column clues; fill cells, mark X, and reveal a colour picture. | 4 | 3 |
| [Parking Jam](docs/design/parking-jam.md) | Tap a car or bus to drive it out if its lane to the border is clear. | 4 | 3 |
| [Water Sort](docs/design/water-sort.md) | Pour contiguous top colour runs between bottles until every colour is sorted; avoid deadlocks. | 4 | 3 |
| [Block Jam](docs/design/block-jam.md) | Slide coloured blocks through walls and blockers to matching border gates. | 4 | 3 |
| [Goods Sort](docs/design/goods-sort.md) | Move exposed goods between limited shelves; three identical goods pop and clear. | 4 | 3 |
| [Sushi Skewers](docs/design/sushi-skewers.md) | Place pieces from five skewer rows onto a limited belt while customers take matching recipe orders. | 4 | 3 |
| [Farm Tycoon](docs/design/farm.md) | A 100 ms tick-driven farm: collect and sell eggs, buy feed and chickens, hire workers, upgrade the coop. | 4 | 3 |

<details>
<summary><b>Daily board sizes and calibration</b></summary>

| Game | Daily board |
|---|---|
| Bolt Sort | 30 screws, 10 colours, 5 of 10 boxes open, 10–12 plates |
| Pipe Rotate | 7x7 (par ~86–122) / practice 6x6 (par ~58–85) |
| Lights Out | 6x6, par ~12–18 |
| Pixel Pop | 8x8, 5 colours, 20% hard pixels (difficulty 6: 25x25, 12 colours) |
| Sand Sort | 30x30 sand picture (180x180 grains), 12 buckets (4x3), per-colour fills |
| Cube Arrows | 6 faces 4x4, 72% filled (~54–75 arrows) |
| Long Arrows | 6 faces 4x4, long bent + cross-face arrow paths (~22–28 arrows) |
| Nonogram | 8x8 picture logic / practice 7x7 |
| Parking Jam | 8x8 lot, 12 vehicles (3 buses), 5 cone obstacles |
| Water Sort | 5 colours, capacity 4, 7 bottles (2 empty), 20 liquid units |
| Block Jam | 8x8, 8 blocks, 5 colours, 4 walls |
| Goods Sort | 6 shelves x 5 slots, 27 goods (9 triples), 5 kinds, 3 shuffle moves |
| Sushi Skewers | 5 skewer rows, 10 single-kind orders (~50 pieces), 5 ingredients, 3 active customers, belt capacity 10 |
| Farm Tycoon | goal 1700 coins, 7→11 chickens, 2 coop upgrades, ref ~104 s |

</details>

Each game's daily and practice tuning lives in `data/<game>/difficulty.json`.

---

## Development

### Tests

```bash
# pure / headless generator suites
godot --headless --path . -s tests/test_level_generator.gd   # bolt: generator+validator+solver, 1200 seeds
godot --headless --path . -s tests/test_pipe_generator.gd    # pipe: generator+validator, 750 seeds
godot --headless --path . -s tests/test_lights_generator.gd  # lights: GF(2) solver vs BFS, generator+validator, 600 seeds
godot --headless --path . -s tests/test_pixel_generator.gd   # pixel: exposure/laps, generator+validator+solution replay, 500 seeds
godot --headless --path . -s tests/test_sand_generator.gd    # sand: rules, DFS solver, generator+validator, 150 seeds
godot --headless --path . -s tests/test_cube_generator.gd    # cube: rules, generator+validator, 180 seeds
godot --headless --path . -s tests/test_long_arrows_generator.gd  # long arrows: rules, constructive generator+validator, 180 seeds
godot --headless --path . -s tests/test_nonogram_generator.gd     # nonogram: pictures, solver, generator+validator, 360 seeds
godot --headless --path . -s tests/test_parking_jam_generator.gd  # parking jam: rules, constructive generator+validator, 360 seeds
godot --headless --path . -s tests/test_water_sort_generator.gd   # water sort: rules, reverse-pour generator+validator+solver, 360 seeds
godot --headless --path . -s tests/test_block_jam_generator.gd    # block jam: rules, solver, generator+validator, 360 seeds
godot --headless --path . -s tests/test_goods_sort_generator.gd   # goods sort: rules, solver, generator+validator, 360 seeds
godot --headless --path . -s tests/test_sushi_skewers_generator.gd  # sushi skewers: rules, closure, generator+validator, 360 seeds
godot --headless --path . -s tests/test_farm_generator.gd         # farm: rules, policy, generator+validator, 360 seeds
godot --headless --path . -s tests/test_schedule.gd               # registry, schedule, locked seeds

# scene smoke tests (autoloads + real scenes)
godot --headless --path . tests/smoke_game.tscn                    # bolt: full playthrough, locks, stuck, save
godot --headless --path . tests/smoke_pipe_game.tscn               # pipe: daily + practice playthrough, save
godot --headless --path . tests/smoke_lights_game.tscn             # lights: daily solved at par + practice, save
godot --headless --path . tests/smoke_pixel_game.tscn              # pixel: daily solution replay, illegal send, stuck, practice
godot --headless --path . tests/smoke_sand_game.tscn               # sand: daily solution, locked tap, unlock, stuck, practice
godot --headless --path . tests/smoke_cube_game.tscn               # cube: daily solution, rotation, blocked tap, stuck cycle, practice
godot --headless --path . tests/smoke_long_arrows_game.tscn        # long arrows: daily solution, bent arrow tap, rotation, stuck, practice
godot --headless --path . tests/smoke_nonogram_game.tscn           # nonogram: daily solution, X cycle, wrong line, menu restart, practice
godot --headless --path . tests/smoke_parking_jam_game.tscn        # parking jam: daily solution, blocked tap, stuck, practice, menu
godot --headless --path . tests/smoke_water_sort_game.tscn         # water sort: daily solution, illegal pour, stuck, practice, menu restart
godot --headless --path . tests/smoke_block_jam_game.tscn          # block jam: daily solution, blocked moves, stuck, practice, menu
godot --headless --path . tests/smoke_goods_sort_game.tscn         # goods sort: daily solution, triple clear, illegal/stuck, practice, menu restart
godot --headless --path . tests/smoke_sushi_skewers_game.tscn      # sushi skewers: daily solution, tap serve, belt buffer, stuck, practice, menu
godot --headless --path . tests/smoke_farm_game.tscn               # farm: daily solution replay, taps/buttons, automation, stuck, practice, menu
godot --headless --path . tests/smoke_menu.tscn                    # hamburger difficulty menu: drawer, save, resolve, restart plumbing
```

CI runs every `tests/test_*.gd` and `tests/smoke_*.tscn` suite on push and pull request,
and comments a summary table on PRs.

### Dev tools

```bash
# dump a Bolt Sort level as JSON for the supplied date or seed
godot --headless --path . -s tools/dump_level.gd -- --date 2026-12-28
godot --headless --path . -s tools/dump_level.gd -- --seed 42 --difficulty 3

# render preview PNGs (needs a display; used for the screenshots above)
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --home --out /tmp/hub.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game bolt_sort --date 2026-12-28 --out /tmp/bolt.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game pipe_rotate --date 2026-12-28 --out /tmp/pipe.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game pipe_rotate --win --out /tmp/pipe_win.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game lights_out --date 2026-12-28 --out /tmp/lights.png
```

### Building an Android release

Full runbook: [`docs/release-android.md`](docs/release-android.md). Short version:

The recommended one-click flow is **Actions → Release → Run workflow** (`.github/workflows/release.yml`): enter the `X.Y.Z` version and it validates it, runs the full test gate, bumps `export_presets.cfg` through a release PR (required by the protected `main` ruleset), merges and tags `vX.Y.Z`, then calls `Android Release` to build the signed APK and publish the GitHub Release. Optional `dry_run` runs only validation and tests.

```bash
# local: needs Godot 4.8 export templates + Android SDK (platforms;android-36, build-tools;36.1.0) + JDK 17
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/.android-keys/playonceaday-release.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="playonceaday"
tools/build_android_release.sh --bump --version-name 1.0.1   # prompts password, verifies signature

# local publish alternative (blocked on protected main; use the Release workflow instead)
tools/publish_release.sh 1.0.1

# manual alternative: bump+commit export_presets.cfg (version/name + version/code above
# the last shipped APK code) in a PR first, then push a tag; CI attaches the signed APK
git tag v1.0.0 && git push origin v1.0.0
```

CI secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`.

Releases are Obtainium-compatible automatically: each `v*` tag publishes one APK asset on GitHub Releases with the same package, same signing key and an increasing `version/code`, so Obtainium can offer in-place updates. No extra workflow step is needed.

### Repository layout

```
core/                 daily_seed, daily_schedule, game_registry, game_session,
                      save_manager, audio_manager
games/bolt_sort/      generator, solver, validator, views, controller
games/pipe_rotate/    generator, validator, tile view, controller
games/lights_out/     generator, GF(2) solver, validator, tile view, controller
games/pixel_pop/      rules (exposure/lap), picture library, generator, validator, views, controller
games/sand_sort/      rules (conveyor resolve), DFS solver, generator, validator, views, controller
games/cube_arrows/    rules (removal), generator, validator, orthographic cube view, fly view, controller
games/long_arrows/    surface geometry, rules (long path rays), constructive generator, validator, views, controller
games/nonogram/       picture library, clues, solver, generator, validator, cell/clue/board views, controller
games/parking_jam/    rules (ray-clear exits), constructive generator, validator, top-down lot/view, controller
games/water_sort/     rules (pour/top run), reverse-pour generator, solver, validator, bottle view, stream view, controller
games/block_jam/      rules (slide/exit), iterative solver, generator, validator, board/gate/block views, controller
games/goods_sort/     rules (triples), DFS solver, reverse-deal generator, validator, shelf/item views, controller
games/sushi_skewers/  rules (belt closure), pick-sequence generator, validator, ingredient/skewer/order/belt views, controller
games/farm/           rules (tick sim), greedy reference policy, generator, validator, scene/chicken/egg/worker views, controller
scenes/               home.* (hub)
scripts/ui/           arcade_style, arcade_backdrop, arcade_surface (shared glossy look), drag_scroll_container,
                      ui_style, win_overlay, stuck_overlay, hamburger_menu, menu_button
scripts/fx/           juice.gd (shared)
data/                 schedule.json + <game>/difficulty.json for each game
docs/design/          one design note per game
tests/                headless + scene smoke suites
tools/                dump_level, capture_preview, build_android_release.sh, publish_release.sh
assets/screenshots/   README preview screenshots
assets/logo/          app icon + Android adaptive launcher assets
assets/badges/        Obtainium badge
export_presets.cfg    Android export preset (no secrets)
.github/workflows/    tests.yml, android-release.yml (signed APK + GitHub Release)
```

---

## Contributing

Issues and pull requests are welcome.

- Found a bug or have an idea? Open an
  [issue](https://github.com/oriolpiera/playonceaday/issues).
- Adding or changing a game? Start from its note in [`docs/design/`](docs/design) and keep
  the generator, validator and smoke suites green.
- Run the affected generator and smoke tests before opening a PR. CI will run the full
  suite and post the results.

---

## License

[AGPL-3.0](LICENSE) © Oriol Piera
