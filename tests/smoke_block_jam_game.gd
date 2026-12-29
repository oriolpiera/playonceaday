extends Node
## Headless end-to-end smoke test of Block Jam.
## Run: godot --headless --path . tests/smoke_block_jam_game.tscn

const Gen := preload("res://games/block_jam/block_jam_generator.gd")
const Rules := preload("res://games/block_jam/block_jam_rules.gd")
const TEST_SAVE := "user://test_block_jam_progress.json"
const TEST_DATE := "2001-01-01"
const BLOCK_JAM_SCENE := "res://games/block_jam/block_jam_game.tscn"

var _failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "block_jam"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(BLOCK_JAM_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var cfg := Gen.load_config()
	var dp := Gen.difficulty_params(int(cfg["daily_difficulty"]))
	var exp_blocks: int = int(dp["blocks"])
	check(game.width == int(dp["width"]) and game.height == int(dp["height"]), "daily board size %dx%d" % [int(dp["width"]), int(dp["height"])])
	check(game.total_blocks == exp_blocks, "daily has %d blocks" % exp_blocks)
	check(game.blocks_left == exp_blocks, "all blocks present initially")
	check(game.block_views.size() == exp_blocks, "%d block views built" % exp_blocks)
	check(game.gate_views.size() == (game.level["gates"] as Array).size(), "gate views match gates")
	check(game.board_view != null and not game.busy, "board built and idle")
	check(game.moves == 0, "no moves initially")

	var solution: Array = game.level["solution"]
	check(solution.size() >= exp_blocks, "solution clears all %d blocks" % exp_blocks)
	for mv in solution:
		var accepted: bool = game._try_move(int(mv["block"]), int(mv["dir"]), int(mv.get("steps", 0)), bool(mv.get("exit", false)))
		check(accepted, "daily solution move accepted: %s" % str(mv))
		await _wait_idle(game)
	check(game.finished, "daily finished after solution")
	check(game.blocks_left == 0, "all blocks exited")
	check(game.moves == solution.size(), "%d moves recorded" % solution.size())
	var moves_before: int = game.moves
	check(not game._try_move(0, 0, 0, true), "move after finish rejected")
	check(game.moves == moves_before, "moves unchanged after finish")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("block_jam", TEST_DATE)
	check(not saved.is_empty(), "block jam daily result saved")
	check(int(saved.get("blocks", 0)) == exp_blocks, "blocks saved")
	check(SaveManager.current_streak("block_jam", TEST_DATE) == 1, "block jam streak is 1")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")
	check(not SaveManager.is_daily_done("sand_sort", TEST_DATE), "sand_sort untouched")

	game.queue_free()
	await get_tree().process_frame

	# --- blocked move no-op + matching/mismatched gate (injected tiny level) --
	var tiny_level := {
		"version": 1, "game": "block_jam", "seed": 1, "difficulty": 1,
		"width": 4, "height": 4, "colors": 2,
		"walls": [[1, 2]],
		"gates": [
			{"side": "top", "index": 0, "span": 2, "color": 0},
			{"side": "right", "index": 1, "span": 2, "color": 1},
		],
		"blocks": [
			{"x": 0, "y": 2, "w": 1, "h": 1, "color": 0},
			{"x": 2, "y": 1, "w": 2, "h": 1, "color": 1},
		],
		"solution": [
			{"block": 0, "dir": 0, "exit": true},
			{"block": 1, "dir": 1, "exit": true},
		],
	}
	var game2: Node = scene.instantiate()
	game2.level_override = tiny_level
	add_child(game2)
	await get_tree().process_frame
	check(game2.total_blocks == 2 and game2.blocks_left == 2, "tiny level loaded")
	var block0_center: Vector2 = game2.block_pos(0, 2) + Vector2(game2.cell_size, game2.cell_size) * 0.5
	var block1_center: Vector2 = game2.block_pos(2, 1) + Vector2(game2.cell_size * 2.0, game2.cell_size) * 0.5
	var touch0_down := InputEventScreenTouch.new()
	touch0_down.index = 0
	touch0_down.pressed = true
	touch0_down.position = block0_center
	game2._unhandled_input(touch0_down)
	var touch1_down := InputEventScreenTouch.new()
	touch1_down.index = 1
	touch1_down.pressed = true
	touch1_down.position = block1_center
	game2._unhandled_input(touch1_down)
	var touch0_up := InputEventScreenTouch.new()
	touch0_up.index = 0
	touch0_up.pressed = false
	touch0_up.position = block0_center
	game2._unhandled_input(touch0_up)
	check(game2.selected_block == 0, "second finger cannot overwrite active touch")
	check(not game2._pointer_active, "active touch cleared on its release")
	var touch1_up := InputEventScreenTouch.new()
	touch1_up.index = 1
	touch1_up.pressed = false
	touch1_up.position = block1_center
	game2._unhandled_input(touch1_up)
	game2._select_block(-1)
	var pos_before := Vector2i(int(game2.blocks_logic[0]["x"]), int(game2.blocks_logic[0]["y"]))
	var view_pos_before: Vector2 = game2.block_views[0].position
	check(not game2._try_move(0, 1, 1, false), "slide into wall rejected")
	check(not game2._finish_drag(0, Vector2(100, 100), Vector2(220, 100)), "blocked drag rejected")
	check(game2.moves == 0, "blocked moves do not count")
	check(game2.blocks_left == 2 and not game2.busy, "blocked moves are no-ops")
	check(int(game2.blocks_logic[0]["x"]) == pos_before.x and int(game2.blocks_logic[0]["y"]) == pos_before.y, "block state unchanged")
	check(game2.block_views[0].position == view_pos_before, "view unchanged by blocked move")
	check(not game2._try_move(0, 1, 0, true), "mismatched gate exit rejected")
	# A rejected move's wobble must be draw-only and must not fight a following slide.
	game2._reject_move(0)
	check(game2._try_move(0, 2, 1, false), "slide accepted during wobble")
	await _wait_idle(game2)
	await get_tree().create_timer(0.3).timeout
	check(game2.block_views[0].position == game2.block_pos(0, 3), "wobble cannot pull moved block back to old cell")
	check(int(game2.blocks_logic[0]["y"]) == 3, "block logic moved to y3")
	check(not game2._try_move(1, 0, 0, true), "blocked/mismatched top exit rejected")
	check(game2._try_move(0, 0, 0, true), "matching gate exit accepted")
	await _wait_idle(game2)
	check(game2.blocks_left == 1 and not game2.finished, "one block exited")
	check(game2._try_move(1, 1, 0, true), "second block exits")
	await _wait_idle(game2)
	check(game2.finished and game2.blocks_left == 0, "tiny level finished")
	game2.queue_free()
	await get_tree().process_frame

	# --- stuck flow: remaining block boxed after the exit move ----------------
	var stuck_level := {
		"version": 1, "game": "block_jam", "seed": 2, "difficulty": 1,
		"width": 4, "height": 4, "colors": 2,
		"walls": [[1, 2], [3, 2], [2, 1], [2, 3]],
		"gates": [
			{"side": "top", "index": 0, "span": 2, "color": 0},
			{"side": "right", "index": 0, "span": 2, "color": 1},
		],
		"blocks": [
			{"x": 0, "y": 0, "w": 1, "h": 1, "color": 0},
			{"x": 2, "y": 2, "w": 1, "h": 1, "color": 1},
		],
		"solution": [],
	}
	var game3: Node = scene.instantiate()
	game3.level_override = stuck_level
	add_child(game3)
	await get_tree().process_frame
	check(not game3.stuck, "not stuck initially")
	check(game3._try_move(0, 0, 0, true), "exit move accepted")
	await _wait_idle(game3)
	check(game3.blocks_left == 1, "boxed block remains")
	check(game3.stuck, "stuck detected when no legal moves remain")
	check(_has_overlay(game3, "stuck_overlay.gd"), "stuck overlay shown")
	check(not game3._try_move(1, 0, 0, true), "moves rejected while stuck")
	game3.queue_free()
	await get_tree().process_frame

	# --- practice run + difficulty menu restart plumbing ----------------------
	GameSession.game_id = "block_jam"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game4: Node = scene.instantiate()
	add_child(game4)
	await get_tree().process_frame
	check(game4.width == 6 and game4.height == 6, "practice d1 is 6x6")
	check(game4.total_blocks == 4, "practice d1 has 4 blocks")
	for mv in game4.level["solution"]:
		check(game4._try_move(int(mv["block"]), int(mv["dir"]), int(mv.get("steps", 0)), bool(mv.get("exit", false))), "practice solution move accepted")
		await _wait_idle(game4)
	check(game4.finished, "practice finished")
	await get_tree().create_timer(0.7).timeout
	check(SaveManager.practice_best_time_ms("block_jam") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")

	var menu := _find_menu(game4)
	check(menu != null, "game has hamburger menu")
	if menu != null:
		check(menu.game_id == "block_jam" and menu.mode == "practice", "menu context is block jam practice")
		menu.open_drawer()
		check(menu.is_open(), "difficulty drawer opens")
		game4.suppress_reload = true
		menu.select_level(2)
		await get_tree().process_frame
		check(SaveManager.get_difficulty_override() == 2, "difficulty override saved")
		check(GameSession.difficulty == 2, "difficulty change resolved to override 2")
		check(game4.last_requested_difficulty == 2, "controller received difficulty restart callback")
		check(not menu.is_open(), "drawer closes after selection")
		SaveManager.set_difficulty_override(0)
	game4.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_block_jam_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _wait_idle(game: Node) -> void:
	await get_tree().process_frame
	while game.busy:
		await get_tree().process_frame


func _find_menu(root: Node) -> Node:
	for c in root.get_children():
		var s = c.get_script()
		if s != null and str(s.resource_path).ends_with("hamburger_menu.gd"):
			return c
	return null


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
