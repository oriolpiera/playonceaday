extends Node
## Headless end-to-end smoke test of the Bolt Sort board.
## Run: godot --headless --path . tests/smoke_game.tscn
## Plays a full daily puzzle by always tapping a visible screw.

const Gen := preload("res://games/bolt_sort/level_generator.gd")
const TEST_SAVE := "user://test_progress.json"
const TEST_DATE := "2001-01-01"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	GameSession.game_id = "bolt_sort"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load("res://games/bolt_sort/bolt_sort_game.tscn")
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var cfg: Dictionary = Gen.load_config()
	var dparams: Dictionary = Gen.difficulty_params(int(cfg["daily_difficulty"]))
	var expected_colors: int = int(dparams["colors"])
	var expected_open: int = int(dparams["open_boxes"])
	var expected_screws: int = expected_colors * int(cfg["capacity"])
	check(game.level["screws"].size() == expected_screws, "daily level has %d screws" % expected_screws)
	check(game.boxes.size() == expected_open, "daily opens %d boxes" % expected_open)
	check(game.box_queue.size() == expected_colors - expected_open, "daily starts with %d locked colours" % (expected_colors - expected_open))
	check(game.screws.size() == expected_screws, "all screws spawned")

	# tapping a visible screw whose colour is locked must do nothing
	var locked_tested := false
	for s in game.screws:
		if not game.boxes.has(s.color_hex) and game._is_visible(s):
			var before_left: int = game.screws_left
			var before_taps: int = game.taps
			game._handle_tap(game.plates_layer.to_global(s.position))
			check(game.screws_left == before_left, "locked screw not consumed")
			check(game.taps == before_taps, "locked tap not counted")
			check(not s.locked, "locked screw stays on board")
			locked_tested = true
			break
	if not locked_tested:
		print("  (no visible locked screw at start for this seed; skipped tap test)")

	var seen_colors := {}
	for hex in game.boxes:
		seen_colors[hex] = true
	var taps := 0
	var deadline := Time.get_ticks_msec() + 45000
	while not game.finished and Time.get_ticks_msec() < deadline:
		if game.screws_left <= 0:
			break
		for hex in game.boxes:
			seen_colors[hex] = true
		var picked = null
		for s in game.screws:
			if not s.locked and game.boxes.has(s.color_hex) and game._is_visible(s):
				picked = s
				break
		if picked == null:
			check(false, "no legal screw with %d left (stuck=%s)" % [game.screws_left, str(game.stuck)])
			break
		game._tap_screw(picked)
		taps += 1
		await get_tree().create_timer(0.30).timeout

	if not game.finished:
		await get_tree().create_timer(2.0).timeout

	check(taps == expected_screws, "tapped %d screws (got %d)" % [expected_screws, taps])
	check(game.finished, "game finished")
	check(seen_colors.size() == expected_colors, "all %d colours were unlocked over the run (saw %d)" % [expected_colors, seen_colors.size()])
	check(game.screws_left == 0, "no screws left")
	for hex in game.box_filled:
		check(int(game.box_filled[hex]) == 3, "box %s full" % hex)

	var saved := SaveManager.get_daily_result("bolt_sort", TEST_DATE)
	check(not saved.is_empty(), "daily result saved")
	check(int(saved.get("taps", 0)) == expected_screws, "saved taps == %d" % expected_screws)
	check(SaveManager.current_streak("bolt_sort", TEST_DATE) == 1, "streak is 1 after first daily")
	check(SaveManager.is_daily_done("bolt_sort", TEST_DATE), "daily marked done")
	# per-game isolation: another game is unaffected by bolt_sort's daily
	check(not SaveManager.is_daily_done("pipe_rotate", TEST_DATE), "other game daily not marked done")
	check(SaveManager.current_streak("pipe_rotate", TEST_DATE) == 0, "other game streak independent")

	# replaying the same date must not double the streak
	var rec := SaveManager.record_daily_win("bolt_sort", TEST_DATE, {"time_ms": 5000, "taps": 15})
	check(int(rec["streak"]) == 1, "streak not double-counted on replay")
	check(not bool(rec["new_streak"]), "replay is not a new streak")
	check(int(SaveManager.get_daily_result("bolt_sort", TEST_DATE).get("time_ms", 0)) == 5000, "replay keeps better time")

	# next day continues the streak
	var next := SaveManager.record_daily_win("bolt_sort", "2001-01-02", {"time_ms": 6000, "taps": 15})
	check(int(next["streak"]) == 2, "streak continues on next day")
	# skipping a day resets
	var skip := SaveManager.record_daily_win("bolt_sort", "2001-01-04", {"time_ms": 6000, "taps": 15})
	check(int(skip["streak"]) == 1, "streak resets after skipped day")

	# practice best per game
	check(SaveManager.record_practice("bolt_sort", 30000), "first practice best recorded")
	check(not SaveManager.record_practice("bolt_sort", 40000), "slower practice not a best")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 30000, "practice best kept")
	check(SaveManager.practice_best_time_ms("pipe_rotate") == 0, "practice best isolated per game")

	# --- deadlock detection with an injected level ---------------------------
	game.queue_free()
	await get_tree().process_frame
	var stuck_level := {
		"version": 2, "seed": 1, "difficulty": 1, "capacity": 1,
		"board": {"width": 1080, "height": 1920},
		"playfield": [40, 260, 1000, 1120],
		"open_boxes": 1,
		"boxes": [
			{"color": "#e74c3c", "capacity": 1},
			{"color": "#3498db", "capacity": 1},
		],
		"plates": [
			{"id": "p0", "z": 0, "rect": [200, 400, 400, 300]},
			{"id": "p1", "z": 1, "rect": [200, 400, 400, 300]},
		],
		"screws": [
			{"id": "s0", "plate": "p0", "pos": [300, 500], "color": "#e74c3c"},
			{"id": "s1", "plate": "p1", "pos": [450, 600], "color": "#3498db"},
		],
	}
	var game2: Node = load("res://games/bolt_sort/bolt_sort_game.tscn").instantiate()
	game2.level_override = stuck_level
	add_child(game2)
	await get_tree().process_frame
	check(game2.boxes.size() == 1 and game2.box_queue.size() == 1, "stuck level opens 1 box")
	check(not game2.stuck, "not stuck before check")
	# red screw is hidden under the top plate; blue screw is visible but locked
	game2._handle_tap(game2.plates_layer.to_global(Vector2(450, 600)))
	check(game2.screws_left == 2, "locked blue tap does nothing")
	game2.call("_check_stuck")
	check(game2.stuck, "stuck detected when only visible screw is locked")
	var found_overlay := false
	for child in game2.ui_layer.get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with("stuck_overlay.gd"):
			found_overlay = true
			break
	check(found_overlay, "stuck overlay added")
	game2.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("smoke_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
