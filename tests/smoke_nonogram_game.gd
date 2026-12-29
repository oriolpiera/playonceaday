extends Node
## Headless end-to-end smoke test of Nonogram.
## Run: godot --headless --path . tests/smoke_nonogram_game.tscn

const Gen := preload("res://games/nonogram/nonogram_generator.gd")
const TEST_SAVE := "user://test_nonogram_progress.json"
const TEST_DATE := "2001-01-01"
const NONOGRAM_SCENE := "res://games/nonogram/nonogram_game.tscn"

var _failures := 0
var _reload_count := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "nonogram"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(NONOGRAM_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var cfg := Gen.load_config()
	var dp := Gen.difficulty_params(int(cfg["daily_difficulty"]))
	var exp_size: int = int(dp["size"])
	check(game.mode == "daily", "daily mode")
	check(game.size == exp_size, "daily is %dx%d (got %d)" % [exp_size, exp_size, game.size])
	check(game.row_clues.size() == exp_size and game.col_clues.size() == exp_size, "clue arrays built")
	check(game.cell_views.size() == exp_size * exp_size, "cell views built")
	check(game.row_clue_views.size() == exp_size and game.col_clue_views.size() == exp_size, "clue views built")
	check(game.total_filled > 0 and game.filled_cells == 0, "board starts empty")
	check(not game.finished, "not finished initially")

	# --- mark-X tap cycle on an empty-solution cell --------------------------
	var empty_idx := _first_solution_index(game, 0)
	check(empty_idx >= 0, "daily has an empty solution cell")
	var center: Vector2 = game.cell_center(empty_idx)
	check(game._handle_tap(center), "tap hits the cell")
	check(game.cell_states[empty_idx] == 1, "first tap fills cell")
	check(game.filled_cells == 1 and game.cell_views[empty_idx].state == 1, "filled view and count")
	check(game._handle_tap(center), "second tap accepted")
	check(game.cell_states[empty_idx] == 2, "second tap marks X")
	check(game.filled_cells == 0 and game.cell_views[empty_idx].state == 2, "X view and count")
	check(game._handle_tap(center), "third tap accepted")
	check(game.cell_states[empty_idx] == 0, "third tap clears cell")
	check(game.cell_views[empty_idx].state == 0, "empty view restored")

	# --- wrong-cell behavior: wrong fill is allowed and flagged ---------------
	var wrong_row := -1
	for y in exp_size:
		if game.row_clues[y] != [exp_size]:
			wrong_row = y
			break
	check(wrong_row >= 0, "found a non-full row for wrong fill test")
	for x in exp_size:
		var idx := wrong_row * exp_size + x
		if int(game.cell_states[idx]) == 0:
			game._cycle_cell(idx)
	check(game.row_wrong[wrong_row], "contradictory row flagged wrong")
	check(game.row_clue_views[wrong_row].wrong, "wrong row clue view highlighted")
	check(not game.finished, "wrong fills do not lose or finish")
	# Restore solution-consistent state for the rest of the row.
	for x in exp_size:
		var idx2 := wrong_row * exp_size + x
		if int(game.solution[idx2]) == 0:
			var guard := 0
			while int(game.cell_states[idx2]) != 0 and guard < 4:
				game._cycle_cell(idx2)
				guard += 1
	check(not game.row_wrong[wrong_row], "restoring the row clears wrong flag")
	check(not game.row_clue_views[wrong_row].wrong, "wrong clue highlight cleared")

	# --- fill the daily solution to win ---------------------------------------
	_fill_solution(game)
	check(game.finished, "daily finished after filling solution")
	check(game.filled_cells == game.total_filled, "all solution cells filled")
	var rows_done := true
	var cols_done := true
	for i in exp_size:
		if not game.row_satisfied[i]:
			rows_done = false
		if not game.col_satisfied[i]:
			cols_done = false
	check(rows_done and cols_done, "all row and column clues struck through")
	check(game.reveal_started, "picture reveal started")
	var filled_idx := _first_solution_index(game, 1)
	check(filled_idx >= 0, "daily has a filled solution cell")
	var state_before: int = game.cell_states[filled_idx]
	check(not game._cycle_cell(filled_idx), "input ignored after finish")
	check(game.cell_states[filled_idx] == state_before, "cell state unchanged after finish")

	await get_tree().create_timer(1.2).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	check(game.cell_views[filled_idx]._reveal > 0.5, "picture reveal color sweep progressed")
	var saved := SaveManager.get_daily_result("nonogram", TEST_DATE)
	check(not saved.is_empty(), "nonogram daily result saved")
	check(int(saved.get("size", 0)) == exp_size, "size saved")
	check(str(saved.get("picture", "")) == game.picture_name, "picture saved")
	check(SaveManager.current_streak("nonogram", TEST_DATE) == 1, "nonogram streak is 1")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")
	check(not SaveManager.is_daily_done("pixel_pop", TEST_DATE), "pixel_pop untouched")

	game.queue_free()
	await get_tree().process_frame

	# --- difficulty menu restart ---------------------------------------------
	GameSession.game_id = "nonogram"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.difficulty = 0
	var game2: Node = scene.instantiate()
	game2.reload_hook = _on_reload_hook
	add_child(game2)
	await get_tree().process_frame
	var menu = _find_menu(game2)
	check(menu != null, "nonogram has hamburger menu")
	check(menu != null and menu.game_id == "nonogram", "menu bound to nonogram")
	var reloads_before := _reload_count
	if menu != null:
		menu.select_level(5)
	check(_reload_count == reloads_before + 1, "difficulty change requests scene restart")
	check(GameSession.difficulty == 5, "GameSession difficulty updated to 5")
	check(SaveManager.get_difficulty_override() == 5, "difficulty override saved")
	game2.queue_free()
	await get_tree().process_frame
	# Simulate the scene reload with the updated session.
	var game3: Node = scene.instantiate()
	add_child(game3)
	await get_tree().process_frame
	check(game3.difficulty == 5, "restarted game uses new difficulty 5")
	check(game3.size == 10, "level 5 board is 10x10 (got %d)" % game3.size)
	check(game3.cell_views.size() == 100, "100 cells rendered for level 5")

	# --- fast mouse drag paints crossed cells --------------------------------
	var mouse_row: int = 0
	var mouse_from: int = mouse_row * int(game3.size) + 0
	var mouse_to: int = mouse_row * int(game3.size) + 4
	_simulate_mouse_press(game3, mouse_from)
	_simulate_mouse_drag(game3, mouse_to)
	_simulate_mouse_release(game3, mouse_to)
	var mouse_drag_ok := true
	for x in range(0, 5):
		if int(game3.cell_states[mouse_row * int(game3.size) + x]) != 1:
			mouse_drag_ok = false
	check(mouse_drag_ok, "mouse drag paints all crossed cells")
	_clear_cells(game3, mouse_row, 0, 4)

	# --- fast touch drag paints crossed cells --------------------------------
	var touch_row: int = 2
	var touch_from: int = touch_row * int(game3.size) + 1
	var touch_to: int = touch_row * int(game3.size) + 5
	_simulate_touch_press(game3, touch_from, 0)
	_simulate_touch_drag(game3, touch_to, 0)
	_simulate_touch_release(game3, touch_to, 0)
	var touch_drag_ok := true
	for x in range(1, 6):
		if int(game3.cell_states[touch_row * int(game3.size) + x]) != 1:
			touch_drag_ok = false
	check(touch_drag_ok, "touch drag paints all crossed cells")
	_clear_cells(game3, touch_row, 1, 5)

	# --- second finger ignored while touch drag is active ---------------------
	var multi_row: int = 3
	var multi_from: int = multi_row * int(game3.size) + 1
	var multi_other: int = multi_row * int(game3.size) + 7
	var multi_to: int = multi_row * int(game3.size) + 4
	_simulate_touch_press(game3, multi_from, 0)
	check(game3._active_touch_index == 0 and game3._dragging, "first finger owns touch drag")
	check(int(game3.cell_states[multi_from]) == 1, "first finger painted start cell")
	_simulate_touch_press(game3, multi_other, 1)
	check(int(game3.cell_states[multi_other]) == 0, "second finger press ignored")
	check(game3._active_touch_index == 0 and game3._dragging, "second finger does not steal drag")
	_simulate_touch_drag(game3, multi_other + 1, 1)
	check(int(game3.cell_states[multi_other + 1]) == 0, "second finger drag ignored")
	_simulate_touch_release(game3, multi_other, 1)
	check(game3._dragging and game3._active_touch_index == 0, "second finger release keeps drag alive")
	_simulate_touch_drag(game3, multi_to, 0)
	var multi_ok := true
	for x in range(1, 5):
		if int(game3.cell_states[multi_row * int(game3.size) + x]) != 1:
			multi_ok = false
	check(multi_ok, "owning finger still paints crossed cells")
	check(int(game3.cell_states[multi_other]) == 0 and int(game3.cell_states[multi_other + 1]) == 0, "ignored finger cells untouched")
	_simulate_touch_release(game3, multi_to, 0)
	check(not game3._dragging and game3._active_touch_index == -1, "owning finger release ends drag")
	_clear_cells(game3, multi_row, 1, 4)

	game3.queue_free()
	await get_tree().process_frame
	SaveManager.set_difficulty_override(0)

	# --- practice run --------------------------------------------------------
	GameSession.game_id = "nonogram"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game4: Node = scene.instantiate()
	add_child(game4)
	await get_tree().process_frame
	check(game4.mode == "practice", "practice mode")
	check(game4.size == 5, "practice d1 is 5x5 (got %d)" % game4.size)
	_fill_solution(game4)
	check(game4.finished, "practice solved")
	await get_tree().create_timer(1.2).timeout
	check(_has_overlay(game4, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("nonogram") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")
	game4.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_nonogram_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _on_reload_hook() -> void:
	_reload_count += 1


func _simulate_mouse_press(game: Node, idx: int) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = game.cell_center(idx)
	game._unhandled_input(ev)


func _simulate_mouse_drag(game: Node, idx: int) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = game.cell_center(idx)
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._unhandled_input(ev)


func _simulate_mouse_release(game: Node, idx: int) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	ev.position = game.cell_center(idx)
	game._unhandled_input(ev)


func _simulate_touch_press(game: Node, idx: int, finger: int) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = finger
	ev.pressed = true
	ev.position = game.cell_center(idx)
	game._unhandled_input(ev)


func _simulate_touch_drag(game: Node, idx: int, finger: int) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = finger
	ev.position = game.cell_center(idx)
	game._unhandled_input(ev)


func _simulate_touch_release(game: Node, idx: int, finger: int) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = finger
	ev.pressed = false
	ev.position = game.cell_center(idx)
	game._unhandled_input(ev)


func _clear_cells(game: Node, y: int, x_start: int, x_end: int) -> void:
	for x in range(x_start, x_end + 1):
		var idx: int = y * int(game.size) + x
		var guard := 0
		while int(game.cell_states[idx]) != 0 and guard < 4:
			game._cycle_cell(idx)
			guard += 1


func _first_solution_index(game: Node, value: int) -> int:
	for i in game.solution.size():
		if int(game.solution[i]) == value:
			return i
	return -1


func _fill_solution(game: Node) -> void:
	for i in game.solution.size():
		if int(game.solution[i]) != 1:
			continue
		var guard := 0
		while int(game.cell_states[i]) != 1 and guard < 4:
			game._cycle_cell(i)
			guard += 1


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
