extends Node
## Headless end-to-end smoke test of Long Arrows.
## Run: godot --headless --path . tests/smoke_long_arrows_game.tscn

const Rules := preload("res://games/long_arrows/long_arrows_rules.gd")
const Gen := preload("res://games/long_arrows/long_arrows_generator.gd")
const TEST_SAVE := "user://test_long_arrows_progress.json"
const TEST_DATE := "2001-01-01"
const GAME_SCENE := "res://games/long_arrows/long_arrows_game.tscn"

var _failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "long_arrows"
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
	var exp_size: int = int(dp["size"])
	var exp_arrows: int = game.arrows_def.size()
	check(game.face_size == exp_size, "daily cube has size %d" % exp_size)
	check(game.total_arrows == exp_arrows and exp_arrows > 0, "daily has %d arrows" % exp_arrows)
	var cross_count := 0
	for arrow in game.arrows_def:
		var acells: Array = arrow["cells"]
		for i in range(1, acells.size()):
			if int(acells[i]) / (exp_size * exp_size) != int(acells[i - 1]) / (exp_size * exp_size):
				cross_count += 1
				break
	check(cross_count >= 1, "daily has at least one cross-face arrow")
	check(game.arrows_left == exp_arrows, "arrows_left starts full")
	check(game.cube_view != null, "cube view exists")
	check(game.cube_view.visible_faces().size() == 3, "three faces visible initially")
	check(game.moves == 0, "no moves initially")

	var solution: Array = game.level["solution"]
	check(solution.size() == exp_arrows, "solution frees all %d arrows" % exp_arrows)
	for arrow_id in solution:
		var accepted: bool = game._try_remove(int(arrow_id))
		check(accepted, "solution arrow %d accepted" % int(arrow_id))
		await _wait_idle(game)
	check(game.finished, "daily finished after solution")
	check(game.arrows_left == 0, "all arrows freed")
	check(game.moves == exp_arrows, "%d moves recorded" % exp_arrows)
	check(not game._try_remove(0), "remove after finish rejected")
	check(game.moves == exp_arrows, "moves unchanged after finish")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("long_arrows", TEST_DATE)
	check(not saved.is_empty(), "long arrows daily result saved")
	check(int(saved.get("arrows", 0)) == exp_arrows, "arrows saved")
	check(SaveManager.current_streak("long_arrows", TEST_DATE) == 1, "long arrows streak is 1")
	check(not SaveManager.is_daily_done("sand_sort", TEST_DATE), "sand_sort untouched")
	check(not SaveManager.is_daily_done("cube_arrows", TEST_DATE), "cube_arrows untouched")

	game.queue_free()
	await get_tree().process_frame

	# --- blocked bent arrow, drag rotation, tap hit-testing, win --------------
	var tiny_level := {
		"version": 1, "game": "long_arrows", "seed": 1, "difficulty": 1, "size": 3,
		"arrows": [
			{"dir": 1, "cells": [0, 1]},
			{"dir": 0, "cells": [4, 5, 2]},
		],
		"solution": [1, 0],
	}
	var game2: Node = scene.instantiate()
	game2.level_override = tiny_level
	add_child(game2)
	await get_tree().process_frame
	check(game2.face_size == 3 and game2.total_arrows == 2, "tiny level loaded")
	check(game2.cube_view.visible_faces().has(0), "front face visible initially")
	check((game2.arrows_def[1]["cells"] as Array).size() == 3, "bent arrow keeps 3 cells")
	# Arrow geometry is drawn through the face transform, matching cell projection.
	var local_probe := Vector2(0.13, -0.21)
	var xf_probe: Transform2D = game2.cube_view.face_transform(0, 0.035)
	var via_xf: Vector2 = xf_probe * local_probe
	var via_proj: Vector2 = game2.cube_view.face_point(0, local_probe.x, local_probe.y, 0.035)
	check(via_xf.distance_to(via_proj) < 0.01, "face transform matches face projection")

	# drag rotates the cube and does not count as a tap
	var yaw0: float = game2.cube_view.yaw
	game2._begin_pointer(Vector2(100, 100), -1)
	game2._move_pointer(Vector2(190, 130), -1)
	game2._end_pointer(Vector2(190, 130), -1)
	check(game2.cube_view.yaw != yaw0, "drag rotates yaw")
	check(not game2.busy and game2.arrows_left == 2, "drag does not remove arrows")
	game2.cube_view.yaw = -0.58
	game2.cube_view.pitch = 0.42
	game2.cube_view.queue_redraw()

	# tap the blocked arrow's tail cell (cell 0): rejected + red flash
	game2._handle_tap(game2.cube_view.cell_screen_center(0, 0))
	check(not game2.busy and game2.arrows_left == 2, "blocked tap changes nothing")
	check(not game2._try_remove(0), "blocked arrow rejected")
	check(game2.arrows_left == 2, "blocked arrow stays")
	check(game2.cube_view.blocking_arrow_id == 0, "blocked arrow flashes red")

	# tap the bent blocker's head cell (cell 2): it leaves
	check(game2._try_remove(1), "unblocked bent arrow accepted")
	await _wait_idle(game2)
	check(game2.arrows_left == 1 and not game2.finished, "one arrow left, still playing")

	# tap the newly freed long arrow; the release spawns a snake-path fly view
	game2._handle_tap(game2.cube_view.cell_screen_center(0, 0))
	check(game2.busy, "removal starts release animation")
	check(game2.fx_layer.get_child_count() >= 1, "snake fly view spawned")
	var fly_child = game2.fx_layer.get_child(game2.fx_layer.get_child_count() - 1)
	check(fly_child.path_len > 0.0, "fly track has a positive path length")
	await _wait_idle(game2)
	check(game2.finished, "tiny level finished")
	check(game2.arrows_left == 0 and game2.moves == 2, "tiny level fully cleared")
	game2.queue_free()
	await get_tree().process_frame

	# --- stuck: remaining 2x2 cycle after a legal move (injected level) ------
	var stuck_level := {
		"version": 1, "game": "long_arrows", "seed": 1, "difficulty": 1, "size": 2,
		"arrows": [
			{"dir": 0, "cells": [0]},
			{"dir": 1, "cells": [4]},
			{"dir": 2, "cells": [5]},
			{"dir": 0, "cells": [6]},
			{"dir": 3, "cells": [7]},
		],
		"solution": [],
	}
	var game3: Node = scene.instantiate()
	game3.level_override = stuck_level
	add_child(game3)
	await get_tree().process_frame
	check(game3._try_remove(0), "free arrow removed")
	await _wait_idle(game3)
	check(game3.stuck, "stuck detected when only a deadlock cycle remains")
	check(_has_overlay(game3, "stuck_overlay.gd"), "stuck overlay shown")
	check(not game3._try_remove(1), "blocked arrow rejected while stuck")
	game3.queue_free()
	await get_tree().process_frame

	# --- practice run --------------------------------------------------------
	GameSession.game_id = "long_arrows"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game4: Node = scene.instantiate()
	add_child(game4)
	await get_tree().process_frame
	check(game4.face_size == 3, "practice d1 has size 3")
	for arrow_id in game4.level["solution"]:
		var accepted: bool = game4._try_remove(int(arrow_id))
		check(accepted, "practice solution accepted")
		await _wait_idle(game4)
	check(game4.finished, "practice finished")
	await get_tree().create_timer(0.7).timeout
	check(SaveManager.practice_best_time_ms("long_arrows") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("cube_arrows") == 0, "practice best isolated per game")
	game4.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_long_arrows_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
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
