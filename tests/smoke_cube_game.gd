extends Node
## Headless end-to-end smoke test of Cube Arrows.
## Run: godot --headless --path . tests/smoke_cube_game.tscn

const Rules := preload("res://games/cube_arrows/cube_rules.gd")
const Gen := preload("res://games/cube_arrows/cube_generator.gd")
const TEST_SAVE := "user://test_cube_progress.json"
const TEST_DATE := "2001-01-01"
const CUBE_SCENE := "res://games/cube_arrows/cube_arrows_game.tscn"

var _failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "cube_arrows"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(CUBE_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var cfg := Gen.load_config()
	var dp := Gen.difficulty_params(int(cfg["daily_difficulty"]))
	var exp_size: int = int(dp["size"])
	var exp_arrows := Rules.count_arrows(game.faces_logic)
	check(game.face_size == exp_size, "daily cube has size %d" % exp_size)
	check(game.total_arrows == exp_arrows and exp_arrows > 0, "daily has %d arrows" % exp_arrows)
	check(game.arrows_left == exp_arrows, "arrows_left starts full")
	check(game.cube_view != null, "cube view exists")
	check(game.cube_view.visible_faces().size() == 3, "three faces visible initially")
	check(game.moves == 0, "no moves initially")

	var solution: Array = game.level["solution"]
	check(solution.size() == exp_arrows, "solution frees all %d arrows" % exp_arrows)
	var n: int = game.face_size
	var per_face := n * n
	for gidx in solution:
		var face := int(gidx) / per_face
		var local := int(gidx) % per_face
		var row := local / n
		var col := local % n
		var accepted: bool = game._try_remove(face, row, col)
		check(accepted, "solution arrow %d accepted" % int(gidx))
		await _wait_idle(game)
	check(game.finished, "daily finished after solution")
	check(game.arrows_left == 0, "all arrows freed")
	check(game.moves == exp_arrows, "%d moves recorded" % exp_arrows)
	check(not game._try_remove(0, 0, 0), "remove after finish rejected")
	check(game.moves == exp_arrows, "moves unchanged after finish")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("cube_arrows", TEST_DATE)
	check(not saved.is_empty(), "cube daily result saved")
	check(int(saved.get("arrows", 0)) == exp_arrows, "arrows saved")
	check(SaveManager.current_streak("cube_arrows", TEST_DATE) == 1, "cube streak is 1")
	check(not SaveManager.is_daily_done("sand_sort", TEST_DATE), "sand_sort untouched")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")

	game.queue_free()
	await get_tree().process_frame

	# --- blocked arrow, drag rotation, tap hit-testing, win on tiny level ----
	var tiny_faces: Array = []
	for _f in 6:
		tiny_faces.append([-1, -1, -1, -1])
	tiny_faces[0] = [1, 0, -1, -1]
	var tiny_level := {
		"version": 1, "game": "cube_arrows", "seed": 1, "difficulty": 1,
		"size": 2, "faces": tiny_faces, "solution": [1, 0],
	}
	var game2: Node = scene.instantiate()
	game2.level_override = tiny_level
	add_child(game2)
	await get_tree().process_frame
	check(game2.face_size == 2 and game2.total_arrows == 2, "tiny level loaded")
	check(game2.cube_view.visible_faces().has(0), "front face visible initially")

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

	# blocked arrow: direct call and tap both rejected, flash triggered
	var front_center: Vector2 = game2.cube_view.cell_screen_center(0, 0, 0)
	game2._handle_tap(front_center)
	check(not game2.busy and game2.arrows_left == 2, "blocked tap changes nothing")
	check(not game2._try_remove(0, 0, 0), "blocked arrow rejected")
	check(game2.arrows_left == 2, "blocked arrow stays")
	check(game2.cube_view.blocking_flash_face == 0 and game2.cube_view.blocking_flash_row == 0 and game2.cube_view.blocking_flash_col == 0, "blocked cell flashes")

	# free the top-right arrow (up), then tap the newly unblocked top-left arrow
	check(game2._try_remove(0, 0, 1), "unblocked arrow accepted")
	await _wait_idle(game2)
	check(game2.arrows_left == 1 and not game2.finished, "one arrow left, still playing")
	game2._handle_tap(game2.cube_view.cell_screen_center(0, 0, 0))
	await _wait_idle(game2)
	check(game2.finished, "tiny level finished")
	check(game2.arrows_left == 0 and game2.moves == 2, "tiny level fully cleared")
	game2.queue_free()
	await get_tree().process_frame

	# --- stuck: remaining 2x2 cycle after a legal move (injected level) ------
	var stuck_faces: Array = []
	for _f in 6:
		stuck_faces.append([-1, -1, -1, -1])
	stuck_faces[0] = [0, -1, -1, -1]
	stuck_faces[1] = [1, 2, 0, 3]
	var stuck_level := {
		"version": 1, "game": "cube_arrows", "seed": 1, "difficulty": 1,
		"size": 2, "faces": stuck_faces, "solution": [],
	}
	var game3: Node = scene.instantiate()
	game3.level_override = stuck_level
	add_child(game3)
	await get_tree().process_frame
	check(game3._try_remove(0, 0, 0), "free arrow removed")
	await _wait_idle(game3)
	check(game3.stuck, "stuck detected when only a deadlock cycle remains")
	check(_has_overlay(game3, "stuck_overlay.gd"), "stuck overlay shown")
	check(not game3._try_remove(1, 0, 0), "blocked arrow rejected while stuck")
	game3.queue_free()
	await get_tree().process_frame

	# --- practice run --------------------------------------------------------
	GameSession.game_id = "cube_arrows"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game4: Node = scene.instantiate()
	add_child(game4)
	await get_tree().process_frame
	check(game4.face_size == 2, "practice d1 has 2x2 faces")
	for gidx in game4.level["solution"]:
		var n4: int = game4.face_size
		var per_f: int = n4 * n4
		var f: int = int(gidx) / per_f
		var loc: int = int(gidx) % per_f
		var accepted: bool = game4._try_remove(f, loc / n4, loc % n4)
		check(accepted, "practice solution accepted")
		await _wait_idle(game4)
	check(game4.finished, "practice finished")
	await get_tree().create_timer(0.7).timeout
	check(SaveManager.practice_best_time_ms("cube_arrows") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("sand_sort") == 0, "practice best isolated per game")
	game4.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_cube_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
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
