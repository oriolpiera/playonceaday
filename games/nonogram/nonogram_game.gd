extends Node2D
## Nonogram controller: grid of tappable cells, row/column clue chips,
## tap cycle empty -> filled -> X, drag painting, line feedback and picture reveal.

const Gen := preload("res://games/nonogram/nonogram_generator.gd")
const Rules := preload("res://games/nonogram/nonogram_rules.gd")
const Solver := preload("res://games/nonogram/nonogram_solver.gd")
const Daily := preload("res://core/daily_seed.gd")
const CellView := preload("res://games/nonogram/nonogram_cell_view.gd")
const ClueView := preload("res://games/nonogram/nonogram_clue_view.gd")
const BoardView := preload("res://games/nonogram/nonogram_board_view.gd")
const GridLinesView := preload("res://games/nonogram/nonogram_grid_lines.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "nonogram"
const BOARD := Vector2(1080.0, 1920.0)
const BOARD_CENTER_Y := 1010.0
const GRID_MAX := 760.0
const MAX_CELL := 140.0
const REVEAL_PALETTE := ["#ff4fa3", "#3b9cff", "#22d39a", "#ffc531", "#a56bff", "#ff7a45"]

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 3
var seed_value := 0
var size := 5
var picture_name := ""
var row_clues: Array = []
var col_clues: Array = []
var solution := PackedByteArray()
var total_filled := 0

# logic state
var cell_states := PackedInt32Array()
var row_satisfied: Array[bool] = []
var col_satisfied: Array[bool] = []
var row_wrong: Array[bool] = []
var col_wrong: Array[bool] = []
var filled_cells := 0
var moves := 0
var start_ms := 0
var elapsed_ms := 0
var finished := false
var reveal_started := false
var level_override: Dictionary = {}  # test hook
var reload_hook: Callable = Callable()  # test hook for difficulty restart

# views
var board_bg: Node2D
var cells_layer: Node2D
var clues_layer: Node2D
var grid_lines: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var toast_label: Label
var _toast_tween: Tween
var cell_views: Array = []
var row_clue_views: Array = []
var col_clue_views: Array = []
var grid_origin := Vector2.ZERO
var cell_size := 100.0

# drag state
var _dragging := false
var _drag_paint_state := 0
var _last_drag_idx := -1
var _active_touch_index := -1


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_build_scene()
	_build_board()
	_refresh_all_lines(false)
	_refresh_progress()
	start_ms = Time.get_ticks_msec()
	var menu = Menu.new()
	menu.setup(GAME_ID, mode, _on_difficulty_changed)
	add_child(menu)


func _on_difficulty_changed(level_idx: int) -> void:
	GameSession.difficulty = Registry.resolve_difficulty(GAME_ID, mode, level_idx)
	if reload_hook.is_valid():
		reload_hook.call()
	else:
		get_tree().reload_current_scene()


func _consume_session() -> void:
	mode = GameSession.mode
	if mode == "daily":
		date_string = GameSession.date_string if GameSession.date_string != "" else Daily.today_string()
		seed_value = Daily.for_date(GAME_ID, date_string)
		difficulty = GameSession.difficulty if GameSession.difficulty > 0 else int(Gen.load_config()["daily_difficulty"])
	else:
		date_string = ""
		difficulty = maxi(1, GameSession.difficulty)
		seed_value = GameSession.seed_value if GameSession.seed_value != 0 else int(randi() & 0x7fffffff)


func _prepare_level() -> void:
	if not level_override.is_empty():
		level = level_override
	else:
		level = Gen.generate(seed_value, difficulty)
	size = int(level["size"])
	picture_name = str(level["picture"])
	row_clues = []
	for c in level["row_clues"]:
		var row_copy: Array = []
		for v in c:
			row_copy.append(int(v))
		row_clues.append(row_copy)
	col_clues = []
	for c in level["col_clues"]:
		var col_copy: Array = []
		for v in c:
			col_copy.append(int(v))
		col_clues.append(col_copy)
	solution = PackedByteArray()
	solution.resize(size * size)
	total_filled = 0
	for i in size * size:
		var v := int((level["solution"] as Array)[i])
		solution[i] = v
		total_filled += v
	cell_states = PackedInt32Array()
	cell_states.resize(size * size)
	cell_states.fill(0)
	row_satisfied.clear()
	col_satisfied.clear()
	row_wrong.clear()
	col_wrong.clear()
	for i in size:
		row_satisfied.append(false)
		col_satisfied.append(false)
		row_wrong.append(false)
		col_wrong.append(false)
	filled_cells = 0
	moves = 0
	finished = false
	reveal_started = false


func _build_scene() -> void:
	cell_size = clampf(GRID_MAX / float(size), 44.0, MAX_CELL)
	var grid_px := cell_size * float(size)

	var chip_h := clampf(cell_size * 0.42, 28.0, 54.0)
	var font_size := int(clampf(chip_h * 0.58, 16.0, 30.0))
	var digits := str(size).length()
	var font := ThemeDB.fallback_font
	var digits_w := font.get_string_size("8".repeat(digits), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var chip_w := maxf(chip_h, digits_w + 16.0)
	var chip_gap := 4.0
	var clue_pad := 12.0

	var max_row_clues := 1
	for clue in row_clues:
		max_row_clues = maxi(max_row_clues, maxi((clue as Array).size(), 1))
	var max_col_clues := 1
	for clue in col_clues:
		max_col_clues = maxi(max_col_clues, maxi((clue as Array).size(), 1))
	var row_clue_w := float(max_row_clues) * chip_w + float(max_row_clues - 1) * chip_gap + clue_pad
	var col_clue_h := float(max_col_clues) * chip_h + float(max_col_clues - 1) * chip_gap + clue_pad
	var total_w := row_clue_w + grid_px
	var total_h := col_clue_h + grid_px
	grid_origin = Vector2(
		(BOARD.x - total_w) * 0.5 + row_clue_w,
		BOARD_CENTER_Y - total_h * 0.5 + col_clue_h
	)
	var tray_rect := Rect2(
		grid_origin.x - row_clue_w - 10.0,
		grid_origin.y - col_clue_h - 10.0,
		total_w + 20.0,
		total_h + 20.0
	)
	var grid_rect := Rect2(grid_origin, Vector2(grid_px, grid_px))

	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 270.0, 1024.0, 1310.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(310.0, 190.0, 460.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	board_bg = BoardView.new()
	board_bg.setup(tray_rect, grid_rect)
	board_bg.z_index = -20
	add_child(board_bg)

	cells_layer = Node2D.new()
	cells_layer.z_index = 1
	add_child(cells_layer)
	clues_layer = Node2D.new()
	clues_layer.z_index = 3
	add_child(clues_layer)
	grid_lines = GridLinesView.new()
	grid_lines.setup(grid_origin, cell_size, size)
	grid_lines.z_index = 2
	add_child(grid_lines)
	fx_layer = Node2D.new()
	fx_layer.z_index = 8
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	ui_layer.add_child(Style.make_title("NONOGRAM"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	toast_label = Style.make_toast("")
	ui_layer.add_child(toast_label)
	ui_layer.add_child(Style.make_hint("Tap: fill then X  -  drag to paint a line"))

	# Clue views.
	row_clue_views.clear()
	for y in size:
		var cv = ClueView.new()
		cv.setup(row_clues[y], false, Vector2(row_clue_w, cell_size), font_size, Vector2(chip_w, chip_h), chip_gap)
		cv.position = grid_origin + Vector2(-row_clue_w, float(y) * cell_size)
		clues_layer.add_child(cv)
		row_clue_views.append(cv)
	col_clue_views.clear()
	for x in size:
		var cv2 = ClueView.new()
		cv2.setup(col_clues[x], true, Vector2(cell_size, col_clue_h), font_size, Vector2(chip_w, chip_h), chip_gap)
		cv2.position = grid_origin + Vector2(float(x) * cell_size, -col_clue_h)
		clues_layer.add_child(cv2)
		col_clue_views.append(cv2)


func _build_board() -> void:
	cell_views.clear()
	for y in size:
		for x in size:
			var idx := y * size + x
			var view = CellView.new()
			view.setup(cell_size)
			view.position = cell_center(idx)
			cells_layer.add_child(view)
			cell_views.append(view)


func pixel_center() -> Vector2:
	return grid_origin + Vector2(cell_size * float(size), cell_size * float(size)) * 0.5


func cell_center(idx: int) -> Vector2:
	var x := idx % size
	var y := idx / size
	return grid_origin + Vector2((float(x) + 0.5) * cell_size, (float(y) + 0.5) * cell_size)


func _cell_at(screen_pos: Vector2) -> int:
	var local := cells_layer.to_local(screen_pos)
	var gx := int(floor((local.x - grid_origin.x) / cell_size))
	var gy := int(floor((local.y - grid_origin.y) / cell_size))
	if gx < 0 or gy < 0 or gx >= size or gy >= size:
		return -1
	return gy * size + gx


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _refresh_progress() -> void:
	progress_label.text = "%dx%d  -  Filled: %d / %d" % [size, size, filled_cells, total_filled]


func _toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(0.9)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.3)


func _row_states(y: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size)
	for x in size:
		out[x] = cell_states[y * size + x]
	return out


func _col_states(x: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size)
	for y in size:
		out[y] = cell_states[y * size + x]
	return out


func _refresh_all_lines(animate: bool) -> void:
	for y in size:
		_refresh_row(y, animate)
	for x in size:
		_refresh_col(x, animate)


func _refresh_row(y: int, animate: bool) -> void:
	if y < 0 or y >= size:
		return
	var states := _row_states(y)
	var sat: bool = Rules.states_line_matches_clue(states, row_clues[y])
	var wrong := not Solver.line_possible(row_clues[y], states)
	var was_sat := row_satisfied[y]
	var was_wrong := row_wrong[y]
	row_satisfied[y] = sat
	row_wrong[y] = wrong
	row_clue_views[y].set_satisfied(sat, animate and sat and not was_sat)
	row_clue_views[y].set_wrong(wrong)
	if animate and sat and not was_sat:
		AudioManager.play("link", 1.0, -6.0)
		_flash_row(y)
	if animate and wrong and not was_wrong:
		AudioManager.play("invalid", 0.85, -8.0)
		_toast("A row can no longer match its clue")
		Juice.shake(clues_layer, 2.5, 0.10)


func _refresh_col(x: int, animate: bool) -> void:
	if x < 0 or x >= size:
		return
	var states := _col_states(x)
	var sat: bool = Rules.states_line_matches_clue(states, col_clues[x])
	var wrong := not Solver.line_possible(col_clues[x], states)
	var was_sat := col_satisfied[x]
	var was_wrong := col_wrong[x]
	col_satisfied[x] = sat
	col_wrong[x] = wrong
	col_clue_views[x].set_satisfied(sat, animate and sat and not was_sat)
	col_clue_views[x].set_wrong(wrong)
	if animate and sat and not was_sat:
		AudioManager.play("link", 1.06, -6.0)
		_flash_col(x)
	if animate and wrong and not was_wrong:
		AudioManager.play("invalid", 0.85, -8.0)
		_toast("A column can no longer match its clue")
		Juice.shake(clues_layer, 2.5, 0.10)


func _flash_row(y: int) -> void:
	for x in size:
		cell_views[y * size + x].pulse_glow()


func _flash_col(x: int) -> void:
	for y in size:
		cell_views[y * size + x].pulse_glow()


func _is_solved() -> bool:
	for i in solution.size():
		var filled := 1 if int(cell_states[i]) == Rules.STATE_FILLED else 0
		if filled != int(solution[i]):
			return false
	return true


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var idx := _cell_at(mb.position)
				if idx >= 0:
					_begin_paint(idx)
			else:
				_end_paint()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				var idx2 := _cell_at(mm.position)
				if idx2 >= 0 and idx2 != _last_drag_idx:
					_drag_to(idx2)
			else:
				_end_paint()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _active_touch_index != -1:
				return
			var idx3 := _cell_at(st.position)
			if idx3 >= 0:
				_active_touch_index = st.index
				_begin_paint(idx3)
		elif st.index == _active_touch_index:
			_active_touch_index = -1
			_end_paint()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _dragging and sd.index == _active_touch_index:
			var idx4 := _cell_at(sd.position)
			if idx4 >= 0 and idx4 != _last_drag_idx:
				_drag_to(idx4)


func _handle_tap(screen_pos: Vector2) -> bool:
	var idx := _cell_at(screen_pos)
	if idx < 0:
		return false
	return _cycle_cell(idx)


func _begin_paint(idx: int) -> void:
	if finished or idx < 0 or idx >= cell_states.size():
		return
	_dragging = true
	_last_drag_idx = idx
	var next_state := (int(cell_states[idx]) + 1) % 3
	_drag_paint_state = next_state
	_set_cell_state(idx, next_state, true)


func _drag_to(idx: int) -> void:
	if finished or idx < 0 or idx >= cell_states.size():
		return
	if _last_drag_idx >= 0 and _last_drag_idx != idx:
		_paint_line(_last_drag_idx, idx, _drag_paint_state)
	elif int(cell_states[idx]) != _drag_paint_state:
		_set_cell_state(idx, _drag_paint_state, true)
	_last_drag_idx = idx


## Paints every cell crossed by a fast drag between two grid cells.
func _paint_line(from_idx: int, to_idx: int, paint_state: int) -> void:
	var x0 := from_idx % size
	var y0 := from_idx / size
	var x1 := to_idx % size
	var y1 := to_idx / size
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy
	var x := x0
	var y := y0
	while true:
		var idx := y * size + x
		if int(cell_states[idx]) != paint_state:
			_set_cell_state(idx, paint_state, true)
		if finished or (x == x1 and y == y1):
			break
		var e2 := err * 2
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy


func _end_paint() -> void:
	_dragging = false
	_last_drag_idx = -1


func _cycle_cell(idx: int) -> bool:
	if finished or idx < 0 or idx >= cell_states.size():
		return false
	var next_state := (int(cell_states[idx]) + 1) % 3
	_set_cell_state(idx, next_state, true)
	return true


func _set_cell_state(idx: int, new_state: int, animate: bool = true) -> void:
	if finished or idx < 0 or idx >= cell_states.size():
		return
	var old_state := int(cell_states[idx])
	if old_state == new_state:
		return
	cell_states[idx] = new_state
	if old_state == Rules.STATE_FILLED:
		filled_cells -= 1
	if new_state == Rules.STATE_FILLED:
		filled_cells += 1
	moves += 1
	cell_views[idx].apply_state(new_state, animate)
	if new_state == Rules.STATE_FILLED:
		AudioManager.play("place", 1.0 + 0.04 * float(idx % 3), -4.0)
	elif new_state == Rules.STATE_MARKED:
		AudioManager.play("click", 0.80, -7.0)
	else:
		AudioManager.play("toggle_off", 0.9, -8.0)
	var x := idx % size
	var y := idx / size
	_refresh_row(y, animate)
	_refresh_col(x, animate)
	_refresh_progress()
	if _is_solved():
		_win()


# --- win -------------------------------------------------------------------

func _reveal_picture() -> void:
	var palette: Array[Color] = []
	for hex in REVEAL_PALETTE:
		palette.append(Color(hex))
	var max_diag := float(maxi(size * 2 - 2, 1))
	for i in solution.size():
		if int(cell_states[i]) != Rules.STATE_FILLED:
			continue
		var x := i % size
		var y := i / size
		var diag := float(x + y) / max_diag
		var idx := clampi(int(diag * float(palette.size())), 0, palette.size() - 1)
		cell_views[i].reveal_to(palette[idx], 0.20, diag * 0.36)


func _win() -> void:
	if finished:
		return
	finished = true
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)
	reveal_started = true
	AudioManager.play("win")
	_reveal_picture()
	Juice.confetti(fx_layer)

	var lines: Array = ["%dx%d picture revealed" % [size, size]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"size": size,
			"picture": picture_name,
		})
		var streak_text := "Streak: %d" % int(rec["streak"])
		if bool(rec["new_best"]):
			streak_text += "  -  NEW BEST!"
		lines.append(streak_text)
	else:
		var new_best := SaveManager.record_practice(GAME_ID, elapsed_ms)
		var best_text := "Best: %s" % Ui.format_time(SaveManager.practice_best_time_ms(GAME_ID))
		if new_best:
			best_text += "  -  NEW BEST!"
		lines.append(best_text)

	await get_tree().create_timer(0.75).timeout
	var info := {
		"game_id": GAME_ID,
		"mode": mode,
		"title": "PICTURE REVEALED!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
