extends Node
## Headless end-to-end smoke test of Long Arrows.
## Run: godot --headless --path . tests/smoke_long_arrows_game.tscn

const Rules := preload("res://games/long_arrows/long_arrows_rules.gd")
const Gen := preload("res://games/long_arrows/long_arrows_generator.gd")
const Surface := preload("res://games/long_arrows/long_arrows_surface.gd")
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
	_check_snake_tracks(game2.cube_view)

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

	# --- hidden-face sections render behind the cube, visible ones in front ---
	var front_head_g := 3  # size 3, face 0, row 1 col 0
	var hidden_tail_g := Surface.neighbor(3, front_head_g, 3)
	var hidden_face := Surface.face_of(3, hidden_tail_g)
	var hidden_dir := Surface.surface_direction_between(3, hidden_tail_g, front_head_g)
	check(hidden_face == 3 and hidden_dir == 1, "hidden-face arrow fixture valid")
	var hidden_level := {
		"version": 1, "game": "long_arrows", "seed": 1, "difficulty": 1, "size": 3,
		"arrows": [{"dir": hidden_dir, "cells": [hidden_tail_g, front_head_g]}],
		"solution": [0],
	}
	var game_h: Node = scene.instantiate()
	game_h.level_override = hidden_level
	add_child(game_h)
	await get_tree().process_frame
	check(not game_h.cube_view.visible_faces().has(hidden_face), "left face hidden initially")
	check(game_h._try_remove(0), "hidden-tail arrow accepted")
	check(game_h.fx_layer.get_child_count() >= 1, "front fly spawned")
	check(game_h.back_fx_layer.get_child_count() >= 1, "back fly spawned")
	var front_fly = game_h.fx_layer.get_child(game_h.fx_layer.get_child_count() - 1)
	var back_fly = game_h.back_fx_layer.get_child(game_h.back_fx_layer.get_child_count() - 1)
	check(front_fly.should_draw_face(0), "front fly draws visible head face")
	check(not front_fly.should_draw_face(hidden_face), "front fly skips hidden face")
	check(back_fly.should_draw_face(hidden_face), "back fly draws hidden face")
	check(not back_fly.should_draw_face(0), "back fly skips visible face")
	await _wait_idle(game_h)
	check(game_h.finished, "hidden-tail tiny level finished")
	game_h.queue_free()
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


func _runs_length(runs: Array) -> float:
	var total := 0.0
	for run in runs:
		var pts: PackedVector2Array = run["points"]
		for i in range(pts.size() - 1):
			total += pts[i].distance_to(pts[i + 1])
	return total


func _runs_contain_point(runs: Array, point: Vector2, eps: float = 0.001) -> bool:
	for run in runs:
		var pts: PackedVector2Array = run["points"]
		for p in pts:
			if p.distance_to(point) <= eps:
				return true
	return false


func _check_snake_tracks(view: Node) -> void:
	# Bent arrow [4, 5, 2] on face 0: two segments of 2/3 each.
	var bent_track: Dictionary = view.build_arrow_track([4, 5, 2], 0)
	var bent_len := float(bent_track["path_len"])
	check(absf(bent_len - 4.0 / 3.0) < 0.001, "bent track length is 4/3")
	var bend_point := Surface.local_center(3, 5)
	var head_local: Vector2 = bent_track["head_local"]
	var dir_vec: Vector2 = bent_track["dir_vec"]
	for adv in [0.0, 0.2, 0.55, 0.9, 1.4]:
		var runs: Array = view.track_window_runs(bent_track, adv, adv + bent_len)
		check(not runs.is_empty(), "bent body runs at advance %.2f" % adv)
		check(absf(_runs_length(runs) - bent_len) < 0.001, "bent body keeps length at advance %.2f" % adv)
		var last_run: Dictionary = runs[runs.size() - 1]
		check(int(last_run["face"]) == 0, "bent head run on face 0 at advance %.2f" % adv)
		var last_pts: PackedVector2Array = last_run["points"]
		var expected_head := head_local + dir_vec * float(adv)
		check(last_pts[last_pts.size() - 1].distance_to(expected_head) < 0.001, "bent head meets body at advance %.2f" % adv)
		if is_equal_approx(float(adv), 0.2):
			check(_runs_contain_point(runs, bend_point), "bent body still follows the bend at advance 0.2")

	# Cross-face arrow [1, 43] (front top-middle -> top bottom-middle): 1/3 + 1/3.
	var cross_track: Dictionary = view.build_arrow_track([1, 43], 0)
	var cross_len := float(cross_track["path_len"])
	check(absf(cross_len - 2.0 / 3.0) < 0.001, "cross-face track length is 2/3")
	var cross_head_local: Vector2 = cross_track["head_local"]
	var cross_dir_vec: Vector2 = cross_track["dir_vec"]
	for adv in [0.0, 0.15, 0.4, 0.8, 1.3]:
		var runs2: Array = view.track_window_runs(cross_track, adv, adv + cross_len)
		check(not runs2.is_empty(), "cross body runs at advance %.2f" % adv)
		check(absf(_runs_length(runs2) - cross_len) < 0.001, "cross body keeps length at advance %.2f" % adv)
		var last2: Dictionary = runs2[runs2.size() - 1]
		var last_pts2: PackedVector2Array = last2["points"]
		var expected_head2 := cross_head_local + cross_dir_vec * float(adv)
		check(last_pts2[last_pts2.size() - 1].distance_to(expected_head2) < 0.001, "cross head meets body at advance %.2f" % adv)
		if is_equal_approx(float(adv), 0.15):
			check(runs2.size() >= 2, "cross body spans two faces at advance 0.15")
			var run_a: Dictionary = runs2[0]
			var run_b: Dictionary = runs2[1]
			var pts_a: PackedVector2Array = run_a["points"]
			var pts_b: PackedVector2Array = run_b["points"]
			var pa := pts_a[pts_a.size() - 1]
			var pb := pts_b[0]
			var wa := Surface.world_point(int(run_a["face"]), pa.x, pa.y, 0.0)
			var wb := Surface.world_point(int(run_b["face"]), pb.x, pb.y, 0.0)
			check(wa.distance_to(wb) < 0.001, "cross-face runs share the cube-edge endpoint")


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
