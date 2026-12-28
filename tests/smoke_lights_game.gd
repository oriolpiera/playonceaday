extends Node
## Headless end-to-end smoke test of Lights Out.
## Run: godot --headless --path . tests/smoke_lights_game.tscn

const Solver := preload("res://games/lights_out/light_solver.gd")
const Gen := preload("res://games/lights_out/lights_generator.gd")
const TEST_SAVE := "user://test_lights_progress.json"
const TEST_DATE := "2001-01-01"
const LIGHTS_SCENE := "res://games/lights_out/lights_out_game.tscn"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "lights_out"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(LIGHTS_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var dp := Gen.difficulty_params(int(Gen.load_config()["daily_difficulty"]))
	var exp_size: int = int(dp["size"])
	var exp_cells: int = exp_size * exp_size
	check(game.size == exp_size and game.tiles.size() == exp_cells, "daily is %dx%d (%d tiles)" % [exp_size, exp_size, exp_cells])
	check(game.par > 0, "par is positive")
	check(not game.finished, "not finished at start")
	var initial_lit: int = Solver.lit_count(int(game.state))
	check(initial_lit > 0 and initial_lit < exp_cells, "starts with some lights on (%d)" % initial_lit)

	var solution := Solver.solve_cells(int(game.state), int(game.size))
	check(solution.size() == game.par, "optimal solution size equals par")
	for idx in solution:
		game._tap_cell(idx)
	check(int(game.state) == 0, "state is zero after optimal presses")
	check(game.taps == game.par, "taps equals par (%d)" % game.taps)
	check(game.finished, "game finished")
	check(game.progress_label.text == "Lit: 0 / %d" % exp_cells, "progress label shows 0 lit (%s)" % game.progress_label.text)

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")

	var saved := SaveManager.get_daily_result("lights_out", TEST_DATE)
	check(not saved.is_empty(), "lights daily result saved")
	check(int(saved.get("par", 0)) == game.par, "par saved")
	check(int(saved.get("taps", 0)) == game.par, "taps saved")
	check(SaveManager.current_streak("lights_out", TEST_DATE) == 1, "lights streak is 1")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")
	check(not SaveManager.is_daily_done("pipe_rotate", TEST_DATE), "pipe_rotate untouched")

	var taps_before: int = game.taps
	game._tap_cell(0)
	check(game.taps == taps_before, "taps ignored after finish")

	# --- practice run --------------------------------------------------------
	game.queue_free()
	await get_tree().process_frame
	GameSession.game_id = "lights_out"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game2: Node = scene.instantiate()
	add_child(game2)
	await get_tree().process_frame
	check(game2.size == 4 and game2.tiles.size() == 16, "practice d1 is 4x4")
	for idx in Solver.solve_cells(int(game2.state), int(game2.size)):
		game2._tap_cell(idx)
	await get_tree().create_timer(0.6).timeout
	check(game2.finished, "practice game finished")
	check(SaveManager.practice_best_time_ms("lights_out") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")

	game2.queue_free()
	await get_tree().process_frame
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("smoke_lights_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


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
