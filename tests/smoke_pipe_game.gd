extends Node
## Headless end-to-end smoke test of Pipe Rotate.
## Run: godot --headless --path . tests/smoke_pipe_game.tscn

const Gen := preload("res://games/pipe_rotate/pipe_generator.gd")
const TEST_SAVE := "user://test_pipe_progress.json"
const TEST_DATE := "2001-01-01"
const PIPE_SCENE := "res://games/pipe_rotate/pipe_rotate_game.tscn"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "pipe_rotate"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(PIPE_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var dp := Gen.difficulty_params(int(Gen.load_config()["daily_difficulty"]))
	var exp_size: int = int(dp["size"])
	var exp_tiles: int = exp_size * exp_size
	check(game.size == exp_size and game.tiles.size() == exp_tiles, "daily is %dx%d (%d tiles)" % [exp_size, exp_size, exp_tiles])
	check(game.par > 0, "par is positive")
	check(not game.finished, "not finished at start")
	check(game.wet_count < exp_tiles, "not already solved at start")

	var expected_taps := _solve_by_taps(game)
	check(expected_taps == game.par, "optimal taps equal par (%d vs %d)" % [expected_taps, game.par])
	await get_tree().create_timer(1.4).timeout

	check(game.finished, "game finished after solving")
	check(game.wet_count == exp_tiles, "all tiles wet at win")
	check(game.taps == expected_taps, "tap counter matches (%d)" % game.taps)

	var saved := SaveManager.get_daily_result("pipe_rotate", TEST_DATE)
	check(not saved.is_empty(), "pipe daily result saved")
	check(int(saved.get("par", 0)) == game.par, "par saved")
	check(int(saved.get("taps", 0)) == game.par, "taps saved")
	check(SaveManager.current_streak("pipe_rotate", TEST_DATE) == 1, "pipe streak is 1")
	check(SaveManager.is_daily_done("pipe_rotate", TEST_DATE), "pipe daily marked done")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort save untouched")

	# taps after finish are ignored
	var taps_before: int = game.taps
	game._tap_cell(0)
	check(game.taps == taps_before, "taps ignored after finish")

	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")

	# --- practice run --------------------------------------------------------
	game.queue_free()
	await get_tree().process_frame
	GameSession.game_id = "pipe_rotate"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game2: Node = scene.instantiate()
	add_child(game2)
	await get_tree().process_frame
	check(game2.size == 4 and game2.tiles.size() == 16, "practice d1 is 4x4")
	_solve_by_taps(game2)
	await get_tree().create_timer(1.2).timeout
	check(game2.finished, "practice game finished")
	check(SaveManager.practice_best_time_ms("pipe_rotate") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")
	await get_tree().process_frame

	game2.queue_free()
	await get_tree().process_frame
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("smoke_pipe_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _solve_by_taps(game: Node) -> int:
	var total := 0
	for i in game.tiles.size():
		var need: int = posmod(4 - int(game.tiles[i].steps), 4)
		for _k in need:
			game._tap_cell(i)
			total += 1
	return total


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
