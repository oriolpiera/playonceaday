extends Node
## Headless end-to-end smoke test of Water Sort.
## Run: godot --headless --path . tests/smoke_water_sort_game.tscn

const Rules := preload("res://games/water_sort/water_rules.gd")
const Gen := preload("res://games/water_sort/water_generator.gd")
const TEST_SAVE := "user://test_water_sort_progress.json"
const TEST_DATE := "2001-01-01"
const WATER_SCENE := "res://games/water_sort/water_sort_game.tscn"

var _failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "water_sort"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(WATER_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var cfg := Gen.load_config()
	var dp := Gen.difficulty_params(int(cfg["daily_difficulty"]))
	var exp_colors: int = int(dp["colors"])
	var exp_cap: int = int(dp["capacity"])
	var exp_empty: int = int(dp["empty_bottles"])
	var exp_bottles: int = int(dp["bottles"])
	check(game.color_count == exp_colors, "daily has %d colours" % exp_colors)
	check(game.capacity == exp_cap, "daily capacity %d" % exp_cap)
	check(game.empty_bottles == exp_empty, "daily %d empty bottles" % exp_empty)
	check(game.bottle_count == exp_bottles and game.bottles.size() == exp_bottles, "daily has %d bottles" % exp_bottles)
	check(game.bottle_views.size() == exp_bottles, "daily has %d bottle views" % exp_bottles)
	check(game.moves == 0 and game.selected == -1, "fresh board state")
	check(not game.finished and not game.stuck and not game.busy, "fresh flags")
	var empty_count := 0
	for bottle in game.bottles:
		if (bottle as Array).is_empty():
			empty_count += 1
		else:
			check((bottle as Array).size() == exp_cap, "filled bottle full at start")
	check(empty_count == exp_empty, "daily starts with %d empty bottles" % exp_empty)
	check(not Rules.is_solved(game.bottles, game.capacity), "daily starts unsolved")

	var solution: Array = game.level["solution"]
	check(solution.size() > 0, "daily solution non-empty")
	for step in solution:
		var accepted: bool = game._try_pour(int(step["from"]), int(step["to"]))
		check(accepted, "solution pour %d -> %d accepted" % [int(step["from"]), int(step["to"])])
		await _wait_idle(game)
	check(game.finished, "daily finished after solution")
	check(Rules.is_solved(game.bottles, game.capacity), "daily bottles solved")
	check(game.moves == solution.size(), "%d moves recorded" % solution.size())
	var moves_before: int = game.moves
	check(not game._try_pour(0, 1), "pour after finish rejected")
	check(game.moves == moves_before, "moves unchanged after finish")
	# tapping after finish is ignored too
	game._handle_tap(game.bottle_center(0))
	check(game.selected == -1, "tap after finish ignored")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("water_sort", TEST_DATE)
	check(not saved.is_empty(), "water daily result saved")
	check(int(saved.get("moves", 0)) == solution.size(), "moves saved")
	check(SaveManager.current_streak("water_sort", TEST_DATE) == 1, "water streak is 1")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")
	check(not SaveManager.is_daily_done("sand_sort", TEST_DATE), "sand_sort untouched")

	game.queue_free()
	await get_tree().process_frame

	# --- tap-tap selection, illegal pour no-op, and a legal pour ------------
	var tiny_level := {
		"version": 1, "game": "water_sort", "seed": 1, "difficulty": 1,
		"colors": 2, "capacity": 2, "empty_bottles": 1,
		"bottles": [[0, 1], [1, 0], []],
		"solution": [],
	}
	var game2: Node = scene.instantiate()
	game2.level_override = tiny_level
	add_child(game2)
	await get_tree().process_frame
	check(game2.bottle_count == 3 and game2.capacity == 2, "tiny level loaded")
	check(game2.bottle_views[0].layers == [0, 1], "bottle view mirrors logic layers")

	# tapping an empty bottle with nothing selected is a no-op
	game2._handle_tap(game2.bottle_center(2))
	check(game2.selected == -1 and game2.moves == 0, "empty source tap ignored")

	# select source, second tap on source cancels
	game2._handle_tap(game2.bottle_center(0))
	check(game2.selected == 0, "tap selects bottle")
	check(game2.bottle_views[0].selected, "selected view flagged")
	game2._handle_tap(game2.bottle_center(0))
	check(game2.selected == -1, "second tap on source cancels")
	check(not game2.bottle_views[0].selected, "cancelled view unflagged")

	# illegal target (full bottle) shakes / no-ops and keeps selection
	game2._handle_tap(game2.bottle_center(0))
	game2._handle_tap(game2.bottle_center(1))
	check(game2.moves == 0, "illegal target is a no-op")
	check(game2.bottles[0] == [0, 1] and game2.bottles[1] == [1, 0], "illegal pour mutates nothing")
	check(game2.selected == 0, "invalid target keeps selection")
	check(not game2._try_pour(0, 1), "direct illegal pour rejected")
	check(game2.moves == 0, "direct illegal pour no-op")

	# legal pour selected -> empty bottle
	game2._handle_tap(game2.bottle_center(2))
	check(game2.busy or game2.moves == 1, "legal tap-tap starts pour")
	await _wait_idle(game2)
	check(game2.moves == 1, "legal pour counted")
	check(game2.selected == -1, "selection cleared after pour")
	check(game2.bottles[0] == [0] and game2.bottles[2] == [1], "top run moved to empty bottle")
	check(game2.bottle_views[0].layers == [0] and game2.bottle_views[2].layers == [1], "views match after pour")
	check(not game2.finished and not game2.stuck, "tiny level still in progress")
	game2.queue_free()
	await get_tree().process_frame

	# --- stuck flow (injected dead-ending move) -----------------------------
	var stuck_level := {
		"version": 1, "game": "water_sort", "seed": 1, "difficulty": 1,
		"colors": 2, "capacity": 2, "empty_bottles": 0,
		"bottles": [[0, 1], [1], [0, 1]],
		"solution": [],
	}
	var game3: Node = scene.instantiate()
	game3.level_override = stuck_level
	add_child(game3)
	await get_tree().process_frame
	check(game3._try_pour(0, 1), "stuck-setup pour accepted")
	await _wait_idle(game3)
	check(game3.stuck and not game3.finished, "stuck detected")
	check(_has_overlay(game3, "stuck_overlay.gd"), "stuck overlay shown")
	check(_has_button_text(game3.ui_layer, "TRY AGAIN") and _has_button_text(game3.ui_layer, "BACK TO HOME"), "stuck overlay actions")
	var stuck_moves: int = game3.moves
	check(not game3._try_pour(0, 2), "pour after stuck rejected")
	check(game3.moves == stuck_moves, "moves unchanged after stuck")
	game3.queue_free()
	await get_tree().process_frame

	# --- practice run --------------------------------------------------------
	GameSession.game_id = "water_sort"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 2
	var game4: Node = scene.instantiate()
	add_child(game4)
	await get_tree().process_frame
	var dp2 := Gen.difficulty_params(2)
	check(game4.mode == "practice" and game4.difficulty == 2, "practice mode level 2")
	check(game4.bottle_count == int(dp2["bottles"]), "practice d2 bottle count")
	for step in game4.level["solution"]:
		check(game4._try_pour(int(step["from"]), int(step["to"])), "practice solution pour accepted")
		await _wait_idle(game4)
	check(game4.finished, "practice finished")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game4, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("water_sort") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")
	game4.queue_free()
	await get_tree().process_frame

	# --- difficulty menu restart --------------------------------------------
	GameSession.game_id = "water_sort"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var game5: Node = scene.instantiate()
	add_child(game5)
	await get_tree().process_frame
	var menu = _find_menu(game5)
	check(menu != null, "game has hamburger menu")
	check(menu.game_id == "water_sort" and menu.mode == "daily", "menu context")
	check(menu._max_level() == 6, "menu max level is 6")
	game5.suppress_reload = true  # test hook: avoid reloading the smoke scene
	menu.open_drawer()
	check(menu.is_open(), "menu drawer opens")
	menu.select_level(2)
	check(SaveManager.get_difficulty_override() == 2, "menu selection saved")
	check(GameSession.difficulty == 2, "menu selection resolved into GameSession")
	check(not menu.is_open(), "menu closes after selection")
	game5.queue_free()
	await get_tree().process_frame
	# Mimic reload_current_scene: a fresh scene consumes GameSession.difficulty=2.
	var game6: Node = scene.instantiate()
	add_child(game6)
	await get_tree().process_frame
	check(game6.difficulty == 2, "restarted game uses chosen difficulty")
	check(game6.color_count == int(dp2["colors"]), "restarted game has d2 colours")
	check(game6.capacity == int(dp2["capacity"]), "restarted game has d2 capacity")
	check(game6.bottle_count == int(dp2["bottles"]), "restarted game has d2 bottles")
	game6.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_water_sort_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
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


func _has_button_text(root: Node, text: String) -> bool:
	if root is Button and (root as Button).text == text:
		return true
	for child in root.get_children():
		if _has_button_text(child, text):
			return true
	return false


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
