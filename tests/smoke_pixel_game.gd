extends Node
## Headless end-to-end smoke test of Pixel Pop.
## Run: godot --headless --path . tests/smoke_pixel_game.tscn
## Uses Engine.time_scale to make lap animations fast.

const Gen := preload("res://games/pixel_pop/pixel_generator.gd")
const TEST_SAVE := "user://test_pixel_progress.json"
const TEST_DATE := "2001-01-01"
const PIXEL_SCENE := "res://games/pixel_pop/pixel_pop_game.tscn"

var _failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "pixel_pop"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(PIXEL_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var dp := Gen.difficulty_params(int(Gen.load_config()["daily_difficulty"]))
	var exp_size: int = int(dp["size"])
	var exp_cells: int = exp_size * exp_size
	check(game.size == exp_size and game.cells_alive == exp_cells, "daily is %dx%d (%d pixels)" % [exp_size, exp_size, exp_cells])
	check(game.bench_cap == 5, "bench capacity 5")
	check(game.bench.is_empty(), "bench starts empty")
	check(game.queues.size() == 3, "three parallel queues")
	var total_pigs := 0
	for qarr in game.queues:
		total_pigs += (qarr as Array).size()
		check(not (qarr as Array).is_empty(), "each parallel queue starts non-empty")
	check(total_pigs == _total_pigs(game.level["queues"]), "queues hold all pigs")
	check(game.par > 0, "par positive")

	var actions: Array = game.level["solution"]
	var ok_all := await _play_solution(game, actions)
	check(ok_all, "every solution action accepted")
	check(game.finished, "game finished after solution")
	check(game.cells_alive == 0, "board cleared")
	check(game.taps == game.par, "taps == par (%d vs %d)" % [game.taps, game.par])
	for qarr in game.queues:
		check((qarr as Array).is_empty(), "parallel queue empty at end")
	check(game.bench.is_empty(), "bench empty at end")

	await get_tree().create_timer(0.6).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("pixel_pop", TEST_DATE)
	check(not saved.is_empty(), "pixel daily result saved")
	check(int(saved.get("par", 0)) == game.par, "par saved")
	check(int(saved.get("taps", 0)) == game.par, "taps saved")
	check(SaveManager.current_streak("pixel_pop", TEST_DATE) == 1, "pixel streak is 1")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")
	check(not SaveManager.is_daily_done("pipe_rotate", TEST_DATE), "pipe_rotate untouched")
	check(not SaveManager.is_daily_done("lights_out", TEST_DATE), "lights_out untouched")

	# input is ignored after finishing
	var before := [game.taps, _total_pigs(game.queues), game.cells_alive]
	game._try_send_queue(0)
	check(game.taps == before[0] and _total_pigs(game.queues) == before[1] and game.cells_alive == before[2], "taps ignored after finish")

	game.queue_free()
	await get_tree().process_frame

	# --- bench-full invalid move + stuck detection (injected level) ----------
	var stuck_level := {
		"version": 1, "game": "pixel_pop", "seed": 1, "difficulty": 1,
		"size": 3, "colors": 3, "bench_capacity": 1,
		"cells": [0, 0, 0, 0, 1, 0, 0, 0, 0],
		"hp": [1, 1, 1, 1, 1, 1, 1, 1, 1],
		"queues": [
			[{"color": 0, "ammo": 9}],
			[{"color": 2, "ammo": 2}],
			[{"color": 0, "ammo": 1}],
		],
		"par": 2,
		"solution": [],
	}
	var game2: Node = scene.instantiate()
	game2.level_override = stuck_level
	add_child(game2)
	await get_tree().process_frame
	check(game2.cells_alive == 9, "override board has 9 pixels")
	check(game2.bench_cap == 1, "override bench capacity 1")
	check(game2.queues.size() == 3, "override has three parallel queues")
	check(not game2.stuck, "not stuck before first move")
	# a shooter colour that is not on the board can still do its lap and leave
	check(game2._try_send_queue(1), "no-hit shooter can be launched")
	await _wait_idle(game2)
	check(game2.cells_alive == 9 and _total_pigs(game2.queues) == 2, "no-hit lap left state unchanged")
	check(game2.bench.is_empty() and not game2.stuck, "no-hit shooter did not park and game is still live")
	# pig 0: 8 border hits, 1 leftover -> parks on the only bench slot
	check(game2._try_send_queue(0), "first send from queue 0 accepted")
	await _wait_idle(game2)
	check(game2.cells_alive == 1, "only centre pixel remains")
	check(game2.bench.size() == 1 and int(game2.bench[0]["ammo"]) == 1, "leftover pig parked on bench")
	# another shooter that cannot hit anything is allowed to do its lap and leave the stage
	check(game2._try_send_queue(2), "second no-hit shooter can be launched")
	await _wait_idle(game2)
	check(game2.bench.size() == 1, "no-hit shooter left without parking on the bench")
	check(not game2.stuck, "still not stuck while shooters remain")
	check(game2._try_send_bench(0), "waiting no-hit shooter can leave too")
	await _wait_idle(game2)
	check(game2.bench.is_empty() and _total_pigs(game2.queues) == 0, "no shooters remain")
	check(game2.stuck, "stuck detected when no shooters remain")
	check(_has_overlay(game2, "stuck_overlay.gd"), "stuck overlay shown")
	check(game2.progress_label.text == "Pixels left: 1", "progress label correct (%s)" % game2.progress_label.text)
	game2.queue_free()
	await get_tree().process_frame

	# --- up to 4 simultaneous laps ------------------------------------------
	var concurrent_level := {
		"version": 1, "game": "pixel_pop", "seed": 1, "difficulty": 1,
		"size": 3, "colors": 2, "bench_capacity": 5,
		"cells": [0, 0, 0, 0, 0, 0, 0, 0, 0],
		"hp": [1, 1, 1, 1, 1, 1, 1, 1, 1],
		"queues": [
			[{"color": 0, "ammo": 1}, {"color": 0, "ammo": 1}],
			[{"color": 0, "ammo": 1}, {"color": 0, "ammo": 1}],
			[{"color": 0, "ammo": 1}],
		],
		"par": 5,
		"solution": [],
	}
	var game_conc: Node = scene.instantiate()
	game_conc.level_override = concurrent_level
	add_child(game_conc)
	await get_tree().process_frame
	check(game_conc._try_send_queue(0), "concurrent send 1 accepted")
	check(game_conc._try_send_queue(0), "concurrent send 2 accepted")
	check(game_conc._try_send_queue(1), "concurrent send 3 accepted")
	check(game_conc._try_send_queue(1), "concurrent send 4 accepted")
	check(game_conc.active_laps == 4, "four laps active at once (%d)" % game_conc.active_laps)
	check(not game_conc._try_send_queue(2), "fifth simultaneous lap rejected")
	await _wait_idle(game_conc)
	check(game_conc.active_laps == 0 and game_conc.cells_alive == 5, "four laps removed four pixels (%d alive)" % game_conc.cells_alive)
	game_conc.queue_free()
	await get_tree().process_frame

	# --- bench-full reject vs legal finisher in a non-stuck state ------------
	var bench_full_level := {
		"version": 1, "game": "pixel_pop", "seed": 1, "difficulty": 1,
		"size": 3, "colors": 2, "bench_capacity": 1,
		"cells": [0, 0, 0, 0, 1, 0, 0, 0, 0],
		"hp": [1, 1, 1, 1, 1, 1, 1, 1, 1],
		"queues": [
			[{"color": 0, "ammo": 9}],
			[{"color": 1, "ammo": 2}],
			[{"color": 1, "ammo": 1}],
		],
		"par": 2,
		"solution": [],
	}
	var game_bf: Node = scene.instantiate()
	game_bf.level_override = bench_full_level
	add_child(game_bf)
	await get_tree().process_frame
	check(game_bf._try_send_queue(0), "bench-full board: first send accepted")
	await _wait_idle(game_bf)
	check(game_bf.cells_alive == 1 and game_bf.bench.size() == 1, "bench-full board: one pixel left, bench full")
	check(not game_bf.stuck, "bench-full board still has a legal finisher")
	var q_before: int = _total_pigs(game_bf.queues)
	check(not game_bf._try_send_queue(1), "bench-full partial send rejected")
	check(_total_pigs(game_bf.queues) == q_before and game_bf.cells_alive == 1, "rejected bench-full send left state unchanged")
	check(not game_bf.stuck, "rejected bench-full send leaves game unstuck")
	check(game_bf._try_send_queue(2), "finisher accepted even with full bench")
	await _wait_idle(game_bf)
	check(game_bf.finished and game_bf.cells_alive == 0, "bench-full board cleared by finisher")
	await get_tree().create_timer(0.6).timeout
	game_bf.queue_free()
	await get_tree().process_frame

	# --- practice run --------------------------------------------------------
	GameSession.game_id = "pixel_pop"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game3: Node = scene.instantiate()
	add_child(game3)
	await get_tree().process_frame
	check(game3.size == 4 and game3.cells_alive == 16, "practice d1 is 4x4")
	ok_all = await _play_solution(game3, game3.level["solution"])
	check(ok_all and game3.finished, "practice game solved")
	await get_tree().create_timer(0.6).timeout
	check(SaveManager.practice_best_time_ms("pixel_pop") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")
	game3.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_pixel_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _play_solution(game: Node, actions: Array) -> bool:
	for action in actions:
		var a := str(action)
		var accepted := false
		if a.begins_with("q"):
			accepted = game._try_send_queue(int(a.substr(1)))
		elif a.begins_with("b"):
			accepted = game._try_send_bench(int(a.substr(1)))
		if not accepted:
			printerr("  action rejected during solution replay: %s" % a)
			return false
		await _wait_idle(game)
	return true


func _total_pigs(queues: Array) -> int:
	var total := 0
	for qarr in queues:
		total += (qarr as Array).size()
	return total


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
