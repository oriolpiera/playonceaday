extends Node
## Headless end-to-end smoke test of the Bolt Sort board.
## Run: godot --headless --path . tests/smoke_game.tscn
## Plays a full daily puzzle by always tapping a visible screw.

const TEST_SAVE := "user://test_progress.json"
const TEST_DATE := "2001-01-01"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load("res://games/bolt_sort/bolt_sort_game.tscn")
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	check(game.level["screws"].size() == 15, "daily level has 15 screws")
	check(game.boxes.size() == 5, "daily has 5 boxes")
	check(game.screws.size() == 15, "all screws spawned")

	var taps := 0
	var deadline := Time.get_ticks_msec() + 15000
	while not game.finished and Time.get_ticks_msec() < deadline:
		if game.screws_left <= 0:
			break
		var picked = null
		for s in game.screws:
			if not s.locked and game._is_visible(s):
				picked = s
				break
		if picked == null:
			check(false, "no visible screw with %d left" % game.screws_left)
			break
		game._tap_screw(picked)
		taps += 1
		await get_tree().create_timer(0.30).timeout

	if not game.finished:
		await get_tree().create_timer(2.0).timeout

	check(taps == 15, "tapped 15 screws (got %d)" % taps)
	check(game.finished, "game finished")
	check(game.screws_left == 0, "no screws left")
	for hex in game.box_filled:
		check(int(game.box_filled[hex]) == 3, "box %s full" % hex)

	var saved := SaveManager.get_daily_result(TEST_DATE)
	check(not saved.is_empty(), "daily result saved")
	check(int(saved.get("taps", 0)) == 15, "saved taps == 15")
	check(SaveManager.current_streak(TEST_DATE) == 1, "streak is 1 after first daily")
	check(SaveManager.is_daily_done(TEST_DATE), "daily marked done")

	# replaying the same date must not double the streak
	var rec := SaveManager.record_daily_win(TEST_DATE, 5000, 15)
	check(int(rec["streak"]) == 1, "streak not double-counted on replay")
	check(not bool(rec["new_streak"]), "replay is not a new streak")

	# next day continues the streak
	var next := SaveManager.record_daily_win("2001-01-02", 6000, 15)
	check(int(next["streak"]) == 2, "streak continues on next day")
	# skipping a day resets
	var skip := SaveManager.record_daily_win("2001-01-04", 6000, 15)
	check(int(skip["streak"]) == 1, "streak resets after skipped day")

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("smoke_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
