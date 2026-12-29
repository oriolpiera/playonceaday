extends Node
## Headless end-to-end smoke test of Parking Jam.
## Run: godot --headless --path . tests/smoke_parking_jam_game.tscn

const Rules := preload("res://games/parking_jam/parking_jam_rules.gd")
const Gen := preload("res://games/parking_jam/parking_jam_generator.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_parking_jam_progress.json"
const TEST_DATE := "2001-01-01"
const GAME_SCENE := "res://games/parking_jam/parking_jam_game.tscn"

var _failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	check(Registry.resolve_difficulty("parking_jam", "daily", 0) == 4, "parking_jam daily default 4")
	check(Registry.resolve_difficulty("parking_jam", "practice", 0) == 3, "parking_jam practice default 3")
	check(Registry.resolve_difficulty("parking_jam", "daily", 99) == 6, "parking_jam override clamps to 6")

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "parking_jam"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(GAME_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var cfg := Gen.load_config()
	var dp := Gen.difficulty_params(int(cfg["daily_difficulty"]))
	var exp_rows := int(dp["rows"])
	var exp_cols := int(dp["cols"])
	var exp_vehicles := int(dp["vehicles"])
	check(game.rows == exp_rows and game.cols == exp_cols, "daily grid is %dx%d" % [exp_cols, exp_rows])
	check(game.total_vehicles == exp_vehicles, "daily has %d vehicles" % exp_vehicles)
	check(game.vehicles_left == exp_vehicles, "vehicles_left starts full")
	check(game.lot_view != null, "lot view exists")
	check(game.lot_view.obstacles.size() == int(dp["obstacles"]), "daily obstacle count")
	check(game.vehicle_views.size() == exp_vehicles, "one vehicle view per vehicle")
	check(game.moves == 0, "no moves initially")
	check(game.lot_view.tire_marks.is_empty(), "no tire marks initially")

	var solution: Array = game.level["solution"]
	check(solution.size() == exp_vehicles, "solution clears all %d vehicles" % exp_vehicles)
	for vid in solution:
		var accepted: bool = game._try_exit(int(vid))
		check(accepted, "solution vehicle %d accepted" % int(vid))
		await _wait_idle(game)
	check(game.finished, "daily finished after solution")
	check(game.vehicles_left == 0, "all vehicles cleared")
	check(game.moves == exp_vehicles, "%d moves recorded" % exp_vehicles)
	check(game.lot_view.tire_marks.size() == exp_vehicles * 2, "tire marks recorded per exit")
	check(not game._try_exit(0), "exit after finish rejected")
	check(game.moves == exp_vehicles, "moves unchanged after finish")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("parking_jam", TEST_DATE)
	check(not saved.is_empty(), "parking jam daily result saved")
	check(int(saved.get("vehicles", 0)) == exp_vehicles, "vehicle count saved")
	check(SaveManager.current_streak("parking_jam", TEST_DATE) == 1, "parking jam streak is 1")
	check(not SaveManager.is_daily_done("cube_arrows", TEST_DATE), "cube_arrows untouched")
	check(not SaveManager.is_daily_done("sand_sort", TEST_DATE), "sand_sort untouched")

	# Hamburger difficulty menu plumbing (avoid reload_current_scene in smoke).
	var menu = _find_menu(game)
	check(menu != null, "game has hamburger menu")
	if menu != null:
		check(menu.game_id == "parking_jam" and menu.mode == "daily", "menu context is parking_jam daily")
		check(menu._max_level() == 6, "menu max level is 6")
		var chosen := [-1]
		menu._on_changed = func(level_idx: int) -> void:
			chosen[0] = level_idx
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu stores difficulty override")
		check(chosen[0] == 2, "menu invokes difficulty callback")
		SaveManager.set_difficulty_override(0)
		menu._on_changed = Callable()

	game.queue_free()
	await get_tree().process_frame

	# --- daily honours GameSession difficulty override ------------------------
	GameSession.game_id = "parking_jam"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 1
	var game_d1: Node = scene.instantiate()
	add_child(game_d1)
	await get_tree().process_frame
	var dp1 := Gen.difficulty_params(1)
	check(game_d1.difficulty == 1, "daily override difficulty 1")
	check(game_d1.rows == int(dp1["rows"]) and game_d1.cols == int(dp1["cols"]), "daily override uses d1 grid")
	check(game_d1.total_vehicles == int(dp1["vehicles"]), "daily override uses d1 vehicles")
	game_d1.queue_free()
	await get_tree().process_frame

	# --- tiny level: blocked tap/bump, hit-testing, win -----------------------
	# Vehicle 0 (east) is blocked by vehicle 1 (north); vehicle 1 is free.
	var tiny_level := {
		"version": 1, "game": "parking_jam", "seed": 1, "difficulty": 1,
		"rows": 3, "cols": 3, "obstacles": [],
		"vehicles": [
			{"id": 0, "row": 1, "col": 0, "dir": 1, "length": 2, "color": 0},
			{"id": 1, "row": 1, "col": 2, "dir": 0, "length": 2, "color": 1},
		],
		"solution": [1, 0],
	}
	var game2: Node = scene.instantiate()
	game2.level_override = tiny_level
	add_child(game2)
	await get_tree().process_frame
	check(game2.rows == 3 and game2.cols == 3 and game2.total_vehicles == 2, "tiny level loaded")
	var blocked_cell: Vector2i = Rules.vehicle_cells(game2.vehicles_def[0])[0]
	game2._handle_tap(game2.lot_view.cell_center(blocked_cell.y, blocked_cell.x))
	check(not game2.busy and game2.vehicles_left == 2, "blocked tap changes nothing")
	check(not game2._try_exit(0), "blocked vehicle rejected")
	check(game2.moves == 0, "blocked tap does not count as move")
	check(game2.lot_view.flash_cell == Vector2i(2, 1), "blocker cell flashes")
	check(game2.vehicles_left == 2, "blocked vehicle stays on the lot")

	var free_cell: Vector2i = Rules.head_cell(game2.vehicles_def[1])
	game2._handle_tap(game2.lot_view.cell_center(free_cell.y, free_cell.x))
	check(game2.busy, "valid tap starts exit animation")
	await _wait_idle(game2)
	check(game2.vehicles_left == 1 and not game2.finished, "one vehicle left, still playing")
	check(game2.lot_view.tire_marks.size() == 2, "exit leaves tire marks")

	game2._handle_tap(game2.lot_view.cell_center(blocked_cell.y, blocked_cell.x))
	await _wait_idle(game2)
	check(game2.finished, "tiny level finished")
	check(game2.vehicles_left == 0 and game2.moves == 2, "tiny level fully cleared")
	await get_tree().create_timer(0.5).timeout
	game2.queue_free()
	await get_tree().process_frame

	# --- stuck: malformed board with one free car then a permanently blocked one
	var stuck_level := {
		"version": 1, "game": "parking_jam", "seed": 1, "difficulty": 1,
		"rows": 3, "cols": 4, "obstacles": [[0, 3]],
		"vehicles": [
			{"id": 0, "row": 2, "col": 0, "dir": 1, "length": 2, "color": 0},
			{"id": 1, "row": 0, "col": 0, "dir": 1, "length": 2, "color": 1},
		],
		"solution": [],
	}
	var game3: Node = scene.instantiate()
	game3.level_override = stuck_level
	add_child(game3)
	await get_tree().process_frame
	check(not game3.stuck, "not stuck before first move")
	check(not game3._try_exit(1), "obstacle-blocked vehicle rejected")
	check(game3._try_exit(0), "free vehicle accepted")
	await _wait_idle(game3)
	check(game3.stuck, "stuck detected when only a permanently blocked vehicle remains")
	check(_has_overlay(game3, "stuck_overlay.gd"), "stuck overlay shown")
	check(not game3._try_exit(0), "exits rejected while stuck")
	game3.queue_free()
	await get_tree().process_frame

	# --- practice run ---------------------------------------------------------
	GameSession.game_id = "parking_jam"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game4: Node = scene.instantiate()
	add_child(game4)
	await get_tree().process_frame
	check(game4.rows == int(dp1["rows"]) and game4.cols == int(dp1["cols"]), "practice d1 grid")
	check(game4.total_vehicles == int(dp1["vehicles"]), "practice d1 vehicle count")
	for vid in game4.level["solution"]:
		check(game4._try_exit(int(vid)), "practice solution accepted")
		await _wait_idle(game4)
	check(game4.finished, "practice finished")
	await get_tree().create_timer(0.7).timeout
	check(SaveManager.practice_best_time_ms("parking_jam") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("cube_arrows") == 0, "practice best isolated per game")
	game4.queue_free()
	await get_tree().process_frame

	# --- practice default difficulty when session difficulty is unresolved ----
	GameSession.mode = "practice"
	GameSession.seed_value = 777
	GameSession.difficulty = 0
	var game5: Node = scene.instantiate()
	add_child(game5)
	await get_tree().process_frame
	var dp3 := Gen.difficulty_params(3)
	check(game5.difficulty == 3, "practice default difficulty is 3")
	check(game5.rows == int(dp3["rows"]) and game5.cols == int(dp3["cols"]), "practice default uses d3 grid")
	game5.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_parking_jam_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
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


func _find_menu(root: Node) -> Node:
	for c in root.get_children():
		var s = c.get_script()
		if s != null and str(s.resource_path).ends_with("hamburger_menu.gd"):
			return c
	return null


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
