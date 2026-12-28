extends Node
## Headless end-to-end smoke test of Sand Sort.
## Run: godot --headless --path . tests/smoke_sand_game.tscn

const Rules := preload("res://games/sand_sort/sand_rules.gd")
const TEST_SAVE := "user://test_sand_progress.json"
const TEST_DATE := "2001-01-01"
const SAND_SCENE := "res://games/sand_sort/sand_sort_game.tscn"

var _failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "sand_sort"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(SAND_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	check(game.total_buckets == 9, "daily has 9 buckets")
	check(game.board_remaining == 9, "9 buckets on the board")
	check(game.bucket_holder_count() == 9 if game.has_method("bucket_holder_count") else game.bucket_views.size() == 9, "9 bucket views")
	check(game.capacity == 4 and game.conveyor_cap == 5, "capacity 4, conveyor 5")
	check(game.columns_logic.size() == 6, "6 sand columns")
	check(game.conveyor_logic.is_empty(), "conveyor starts empty")

	var solution: Array = game.level["solution"]
	check(solution.size() == 9, "solution sends all 9 buckets")
	for idx in solution:
		var accepted: bool = game._try_send_bucket(int(idx))
		check(accepted, "solution bucket %d accepted" % int(idx))
		await _wait_idle(game)
	check(game.finished, "daily finished after solution")
	check(game.board_remaining == 0, "board empty")
	check(game.conveyor_logic.is_empty(), "conveyor empty")
	check(Rules.columns_empty(game.columns_logic), "all sand collected")
	check(game.sends == 9, "9 sends")
	# input after finish ignored
	var sends_before: int = game.sends
	check(not game._try_send_bucket(0), "send after finish rejected")
	check(game.sends == sends_before, "sends unchanged after finish")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("sand_sort", TEST_DATE)
	check(not saved.is_empty(), "sand daily result saved")
	check(int(saved.get("buckets", 0)) == 9, "buckets saved")
	check(SaveManager.current_streak("sand_sort", TEST_DATE) == 1, "sand streak is 1")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")
	check(not SaveManager.is_daily_done("pixel_pop", TEST_DATE), "pixel_pop untouched")

	game.queue_free()
	await get_tree().process_frame

	# --- locked bucket + unlock by adjacency + win (injected tiny level) -----
	var tiny_level := {
		"version": 1, "game": "sand_sort", "seed": 1, "difficulty": 1,
		"colors": 2, "bucket_capacity": 2, "conveyor_capacity": 1,
		"columns": [[0, 0], [1, 1]],
		"grid_cols": 2, "grid_rows": 1,
		"buckets": [
			{"color": 0, "locked": false},
			{"color": 1, "locked": true},
		],
		"solution": [0, 1],
	}
	var game2: Node = scene.instantiate()
	game2.level_override = tiny_level
	add_child(game2)
	await get_tree().process_frame
	check(not game2._try_send_bucket(1), "locked bucket cannot be sent")
	check(game2.board_present[1] and game2.board_remaining == 2, "locked tap changes nothing")
	check(game2._try_send_bucket(0), "unlocked bucket accepted")
	await _wait_idle(game2)
	check(game2.board_locked[1] == false, "adjacent bucket unlocked after sending")
	check(game2.conveyor_logic.is_empty(), "first bucket filled and left the conveyor")
	check(Rules.columns_empty([game2.columns_logic[0]]), "first column drained")
	check(not game2.stuck and not game2.finished, "still playing")
	check(game2._try_send_bucket(1), "newly unlocked bucket accepted")
	await _wait_idle(game2)
	check(game2.finished, "tiny level finished")
	check(game2.board_remaining == 0 and game2.conveyor_logic.is_empty(), "tiny level fully cleared")
	game2.queue_free()
	await get_tree().process_frame

	# --- stuck: conveyor full while buckets remain (injected level) ----------
	var stuck_level := {
		"version": 1, "game": "sand_sort", "seed": 1, "difficulty": 1,
		"colors": 2, "bucket_capacity": 3, "conveyor_capacity": 1,
		"columns": [[0], [1, 1, 1, 1]],
		"grid_cols": 2, "grid_rows": 1,
		"buckets": [
			{"color": 0, "locked": false},
			{"color": 1, "locked": false},
		],
		"solution": [],
	}
	var game3: Node = scene.instantiate()
	game3.level_override = stuck_level
	add_child(game3)
	await get_tree().process_frame
	# bucket 0 needs 3 blocks, only one colour-0 block is exposed -> parks with 2 remaining,
	# filling the single conveyor slot while bucket 1 still waits on the board
	check(game3._try_send_bucket(0), "partial bucket accepted")
	await _wait_idle(game3)
	check(game3.conveyor_logic.size() == 1, "bucket parked on the conveyor")
	check(game3.board_remaining == 1, "one bucket still on the board")
	check(game3.stuck, "stuck detected")
	check(_has_overlay(game3, "stuck_overlay.gd"), "stuck overlay shown")
	game3.queue_free()
	await get_tree().process_frame

	# --- practice run --------------------------------------------------------
	GameSession.game_id = "sand_sort"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game4: Node = scene.instantiate()
	add_child(game4)
	await get_tree().process_frame
	check(game4.total_buckets == 4, "practice d1 has 4 buckets")
	for idx in game4.level["solution"]:
		check(game4._try_send_bucket(int(idx)), "practice solution accepted")
		await _wait_idle(game4)
	check(game4.finished, "practice finished")
	await get_tree().create_timer(0.7).timeout
	check(SaveManager.practice_best_time_ms("sand_sort") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")
	game4.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_sand_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _wait_idle(game: Node) -> void:
	await get_tree().process_frame
	while game.busy:
		await get_tree().process_frame


func _has_overlay(game: Node, script_file: String) -> bool:
	for child in game.ui_layer.get_children():
		var s = child.get_script()
		if s != null and str(s.resource_path).ends_with(script_file):
			return true
	return false


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
