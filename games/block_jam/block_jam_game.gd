extends Node2D
## Block Jam controller: grid board, slide/exit moves, selection, juice and win/stuck flow.

const Gen := preload("res://games/block_jam/block_jam_generator.gd")
const Rules := preload("res://games/block_jam/block_jam_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const BoardView := preload("res://games/block_jam/block_jam_board_view.gd")
const GateView := preload("res://games/block_jam/block_jam_gate_view.gd")
const BlockView := preload("res://games/block_jam/block_jam_block_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "block_jam"
const BOARD := Vector2(1080.0, 1920.0)
const BOARD_MAX_W := 840.0
const BOARD_MAX_H := 900.0
const BOARD_CENTER_Y := 900.0

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0
var width := 8
var height := 8
var colors := 5

# logic state
var blocks_logic: Array = []
var total_blocks := 0
var blocks_left := 0
var moves := 0
var start_ms := 0
var elapsed_ms := 0
var busy := false
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook

# input state
var selected_block := -1
var _drag_block := -1
var _drag_start := Vector2.ZERO
var _drag_active := false
var _pointer_active := false
var _active_touch := -1

# test hooks
var suppress_reload := false
var last_requested_difficulty := 0

# views
var board_view: Node2D
var gates_layer: Node2D
var blocks_layer: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var gate_views: Array = []
var block_views: Array = []
var cell_size := 100.0
var board_origin := Vector2.ZERO


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_build_scene()
	_refresh_progress()
	start_ms = Time.get_ticks_msec()
	var menu = Menu.new()
	menu.setup(GAME_ID, mode, _on_difficulty_changed)
	add_child(menu)


func _on_difficulty_changed(level: int) -> void:
	last_requested_difficulty = Registry.resolve_difficulty(GAME_ID, mode, level)
	GameSession.difficulty = last_requested_difficulty
	if not suppress_reload:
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
		level = level_override.duplicate(true)
	else:
		level = Gen.generate(seed_value, difficulty)
	width = int(level["width"])
	height = int(level["height"])
	colors = int(level["colors"])
	blocks_logic = Rules.make_state(level)
	total_blocks = blocks_logic.size()
	blocks_left = total_blocks
	moves = 0
	finished = false
	stuck = false
	busy = false
	selected_block = -1
	_drag_block = -1
	_drag_active = false
	_pointer_active = false
	_active_touch = -1


func _build_scene() -> void:
	cell_size = clampf(minf(BOARD_MAX_W / float(width), BOARD_MAX_H / float(height)), 60.0, 150.0)
	board_origin = Vector2((BOARD.x - float(width) * cell_size) * 0.5, BOARD_CENTER_Y - float(height) * cell_size * 0.5)

	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(40.0, 276.0, 1000.0, 1240.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(310.0, 186.0, 460.0, 52.0)
	backdrop.z_index = -100
	add_child(backdrop)

	board_view = BoardView.new()
	board_view.setup(level, cell_size, board_origin)
	add_child(board_view)

	gates_layer = Node2D.new()
	gates_layer.z_index = 2
	add_child(gates_layer)

	blocks_layer = Node2D.new()
	blocks_layer.z_index = 4
	add_child(blocks_layer)

	fx_layer = Node2D.new()
	fx_layer.z_index = 8
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_layer.add_child(Style.make_title("BLOCK JAM"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	ui_layer.add_child(Style.make_hint("Drag a block to slide it - or tap a block, then tap a cell or gate"))

	_build_gates()
	_build_blocks()


func _build_gates() -> void:
	gate_views.clear()
	var gates: Array = level["gates"]
	for gi in gates.size():
		var gate: Dictionary = gates[gi]
		var hex: String = Gen.PALETTE[int(gate["color"]) % Gen.PALETTE.size()]
		var view = GateView.new()
		view.setup(gate, hex, cell_size, board_origin, width, height)
		gates_layer.add_child(view)
		gate_views.append(view)


func _build_blocks() -> void:
	block_views.clear()
	for i in blocks_logic.size():
		var b: Dictionary = blocks_logic[i]
		var hex: String = Gen.PALETTE[int(b["color"]) % Gen.PALETTE.size()]
		var view = BlockView.new()
		view.setup(hex, int(b["w"]), int(b["h"]), cell_size)
		view.position = block_pos(int(b["x"]), int(b["y"]))
		blocks_layer.add_child(view)
		block_views.append(view)


func block_pos(x: int, y: int) -> Vector2:
	return board_origin + Vector2(float(x), float(y)) * cell_size


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _refresh_progress() -> void:
	progress_label.text = "Blocks left: %d / %d" % [blocks_left, total_blocks]


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if _pointer_active or busy or finished or stuck:
				return
			_pointer_active = true
			_active_touch = -1
			_on_pointer_down(mb.position)
		else:
			if not _pointer_active or _active_touch != -1:
				return
			_pointer_active = false
			_on_pointer_up(mb.position)
	elif event is InputEventMouseMotion:
		if not _pointer_active or _active_touch != -1 or busy or finished or stuck:
			return
		_on_pointer_move((event as InputEventMouseMotion).position)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _pointer_active or busy or finished or stuck:
				return
			_pointer_active = true
			_active_touch = st.index
			_on_pointer_down(st.position)
		else:
			if not _pointer_active or _active_touch != st.index:
				return
			_pointer_active = false
			_active_touch = -1
			_on_pointer_up(st.position)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if not _pointer_active or _active_touch != sd.index or busy or finished or stuck:
			return
		_on_pointer_move(sd.position)


func _on_pointer_down(pos: Vector2) -> void:
	if busy or finished or stuck:
		return
	_drag_start = pos
	_drag_active = false
	_drag_block = _block_at(pos)


func _on_pointer_move(pos: Vector2) -> void:
	if busy or finished or stuck:
		return
	if _drag_start.distance_to(pos) > 14.0:
		_drag_active = true


func _on_pointer_up(pos: Vector2) -> void:
	if busy or finished or stuck:
		return
	var id := _drag_block
	var start := _drag_start
	var active := _drag_active
	_drag_block = -1
	_drag_active = false
	if id >= 0:
		if not active:
			_select_block(id)
		else:
			_finish_drag(id, start, pos)
	elif not active or start.distance_to(pos) <= 24.0:
		_handle_tap_empty(pos)


func _finish_drag(block_id: int, start: Vector2, end: Vector2) -> bool:
	var delta := end - start
	var dir := -1
	var dist := 0.0
	if absf(delta.x) >= absf(delta.y):
		dir = 1 if delta.x > 0.0 else 3
		dist = absf(delta.x)
	else:
		dir = 2 if delta.y > 0.0 else 0
		dist = absf(delta.y)
	if dir < 0:
		return false
	var max_steps := Rules.max_in_board_steps(level, blocks_logic, block_id, dir)
	var can_exit := Rules.can_exit_in_dir(level, blocks_logic, block_id, dir)
	if can_exit and dist >= float(max_steps) * cell_size + cell_size * 0.45:
		return _try_move(block_id, dir, 0, true)
	var steps := 0
	if max_steps > 0:
		steps = clampi(int(round(dist / cell_size)), 1, max_steps)
	if steps <= 0:
		return _try_move(block_id, dir, 1, false)
	return _try_move(block_id, dir, steps, false)


func _handle_tap(screen_pos: Vector2) -> void:
	if busy or finished or stuck:
		return
	var id := _block_at(screen_pos)
	if id >= 0:
		_select_block(id)
	else:
		_handle_tap_empty(screen_pos)


func _handle_tap_empty(screen_pos: Vector2) -> void:
	if selected_block < 0 or selected_block >= blocks_logic.size():
		return
	if not bool(blocks_logic[selected_block]["present"]):
		return
	var b: Dictionary = blocks_logic[selected_block]

	# Tap a matching gate to exit through it.
	for gi in gate_views.size():
		var gv = gate_views[gi]
		if not gv.hit_test(screen_pos):
			continue
		var gate: Dictionary = level["gates"][gi]
		var dir: int = Rules.SIDES.find(str(gate["side"]))
		if int(gate["color"]) == int(b["color"]):
			_try_move(selected_block, dir, 0, true)
		else:
			_reject_move(selected_block)
		return

	# Tap a cell in the same row/column to slide as far as possible that way.
	var board_pos := screen_pos - board_origin
	if board_pos.x >= 0.0 and board_pos.y >= 0.0 and board_pos.x < float(width) * cell_size and board_pos.y < float(height) * cell_size:
		var cx := int(floor(board_pos.x / cell_size))
		var cy := int(floor(board_pos.y / cell_size))
		var bx := int(b["x"])
		var by := int(b["y"])
		var bw := int(b["w"])
		var bh := int(b["h"])
		var dir := -1
		if cy >= by and cy < by + bh:
			if cx >= bx + bw:
				dir = 1
			elif cx < bx:
				dir = 3
		elif cx >= bx and cx < bx + bw:
			if cy >= by + bh:
				dir = 2
			elif cy < by:
				dir = 0
		if dir >= 0:
			var max_steps := Rules.max_in_board_steps(level, blocks_logic, selected_block, dir)
			if max_steps > 0:
				_try_move(selected_block, dir, max_steps, false)
			else:
				_try_move(selected_block, dir, 1, false)
			return

	_select_block(-1)


func _block_at(screen_pos: Vector2) -> int:
	if blocks_logic.is_empty():
		return -1
	var board_pos := screen_pos - board_origin
	if board_pos.x < 0.0 or board_pos.y < 0.0:
		return -1
	var cx := int(floor(board_pos.x / cell_size))
	var cy := int(floor(board_pos.y / cell_size))
	if cx < 0 or cy < 0 or cx >= width or cy >= height:
		return -1
	for i in blocks_logic.size():
		var b: Dictionary = blocks_logic[i]
		if not bool(b["present"]):
			continue
		var bx := int(b["x"])
		var by := int(b["y"])
		if cx >= bx and cx < bx + int(b["w"]) and cy >= by and cy < by + int(b["h"]):
			return i
	return -1


func _select_block(block_id: int) -> void:
	if block_id == selected_block:
		selected_block = -1
	elif block_id >= 0 and block_id < blocks_logic.size() and bool(blocks_logic[block_id]["present"]):
		selected_block = block_id
	else:
		selected_block = -1
	_update_selection_views()
	if selected_block >= 0:
		AudioManager.play("click", 1.0, -8.0)
		var color := int(blocks_logic[selected_block]["color"])
		for gi in gate_views.size():
			if int((level["gates"][gi] as Dictionary)["color"]) == color:
				gate_views[gi].pulse()


func _update_selection_views() -> void:
	for i in block_views.size():
		var view = block_views[i]
		if view != null:
			view.set_selected(i == selected_block)


# --- gameplay --------------------------------------------------------------

func _reject_move(block_id: int) -> void:
	AudioManager.play("invalid", 1.0, -4.0)
	if block_id >= 0 and block_id < block_views.size():
		var view = block_views[block_id]
		if view != null:
			view.wobble()


func _try_move(block_id: int, dir: int, steps: int = 0, exit: bool = false) -> bool:
	if busy or finished or stuck:
		return false
	if block_id < 0 or block_id >= blocks_logic.size():
		return false
	if not bool(blocks_logic[block_id]["present"]):
		return false
	if dir < 0 or dir > 3:
		return false
	var res := Rules.apply_move(level, blocks_logic, block_id, dir, steps, exit)
	if not bool(res["ok"]):
		_reject_move(block_id)
		return false
	moves += 1
	blocks_left = Rules.blocks_left(blocks_logic)
	if selected_block >= 0:
		selected_block = -1
	_update_selection_views()
	busy = true
	_animate_move(block_id, res)
	return true


func _animate_move(block_id: int, res: Dictionary) -> void:
	var view = block_views[block_id]
	var exited := bool(res["exited"])
	var dir := int(res["dir"])
	if view != null:
		view.stop_wobble()
	if exited:
		AudioManager.play("send", 1.0, -3.0)
		var gate: Dictionary = res.get("gate", {})
		_pulse_gate_for(gate)
		var dust_color: Color = view.color if view != null else Color.WHITE
		var target := _exit_target(block_id, dir)
		if view != null:
			var tw: Tween = view.create_tween()
			tw.tween_property(view, "scale", Vector2(1.10, 1.10), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(view, "position", target, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.parallel().tween_property(view, "scale", Vector2(0.70, 0.70), 0.22)
			tw.parallel().tween_property(view, "modulate:a", 0.0, 0.22)
			await tw.finished
			var gate_pos := _gate_world_center(gate)
			Juice.dust(fx_layer, gate_pos, dust_color)
			AudioManager.play("pop", 1.0, -2.0)
			AudioManager.play("unlock", 1.15, -9.0)
			view.queue_free()
			block_views[block_id] = null
	else:
		var step_count := int(res["steps"])
		AudioManager.play("send", 1.0 + 0.05 * float(mini(step_count - 1, 4)), -4.0)
		var to_cell: Vector2i = res["to"]
		var target := block_pos(to_cell.x, to_cell.y)
		if view != null:
			var dur := clampf(0.07 * float(step_count), 0.08, 0.24)
			var tw: Tween = view.create_tween()
			tw.tween_property(view, "position", target, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			await tw.finished
		_pulse_matching_gate_if_ready(block_id)

	busy = false
	_refresh_progress()
	if blocks_left <= 0:
		_win()
	elif Rules.is_stuck(level, blocks_logic):
		_set_stuck()


func _exit_target(block_id: int, dir: int) -> Vector2:
	var b: Dictionary = blocks_logic[block_id]
	var bx := float(int(b["x"]))
	var by := float(int(b["y"]))
	var bw := float(int(b["w"]))
	var bh := float(int(b["h"]))
	var extra := cell_size * 1.1
	match dir:
		0:
			return board_origin + Vector2(bx * cell_size, -bh * cell_size - extra)
		1:
			return board_origin + Vector2(float(width) * cell_size + extra, by * cell_size)
		2:
			return board_origin + Vector2(bx * cell_size, float(height) * cell_size + extra)
		_:
			return board_origin + Vector2(-bw * cell_size - extra, by * cell_size)


func _gate_world_center(gate: Dictionary) -> Vector2:
	if gate.is_empty():
		return BOARD * 0.5
	var side := str(gate["side"])
	var idx := int(gate["index"])
	var span := int(gate.get("span", 1))
	var mid := float(idx) + float(span) * 0.5
	match side:
		"top":
			return board_origin + Vector2(mid * cell_size, -cell_size * 0.18)
		"right":
			return board_origin + Vector2(float(width) * cell_size + cell_size * 0.18, mid * cell_size)
		"bottom":
			return board_origin + Vector2(mid * cell_size, float(height) * cell_size + cell_size * 0.18)
		_:
			return board_origin + Vector2(-cell_size * 0.18, mid * cell_size)


func _pulse_gate_for(gate: Dictionary) -> void:
	if gate.is_empty():
		return
	for gi in gate_views.size():
		var g: Dictionary = level["gates"][gi]
		if str(g["side"]) != str(gate["side"]):
			continue
		if int(g["index"]) != int(gate["index"]) or int(g.get("span", 1)) != int(gate.get("span", 1)):
			continue
		if int(g["color"]) != int(gate["color"]):
			continue
		gate_views[gi].pulse()


func _pulse_matching_gate_if_ready(block_id: int) -> void:
	if block_id < 0 or block_id >= blocks_logic.size():
		return
	var b: Dictionary = blocks_logic[block_id]
	if not bool(b["present"]):
		return
	for dir in 4:
		if not Rules.can_exit_in_dir(level, blocks_logic, block_id, dir):
			continue
		var side: String = Rules.SIDES[dir]
		var start := int(b["x"]) if (side == "top" or side == "bottom") else int(b["y"])
		var length := int(b["w"]) if (side == "top" or side == "bottom") else int(b["h"])
		var gate := Rules.find_matching_gate(level, side, start, length, int(b["color"]))
		_pulse_gate_for(gate)
		return


func _set_stuck() -> void:
	if stuck or finished:
		return
	stuck = true
	selected_block = -1
	_update_selection_views()
	AudioManager.play("invalid", 0.7)
	var overlay: Control = StuckOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"message": "No block can reach a matching gate.",
		"hint": "Try a different move.",
	})
	ui_layer.add_child(overlay)


func _win() -> void:
	if finished:
		return
	finished = true
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)
	selected_block = -1
	_update_selection_views()
	AudioManager.play("win")
	Juice.confetti(fx_layer)

	var lines: Array = ["%d blocks cleared in %d moves" % [total_blocks, moves]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {"time_ms": elapsed_ms, "blocks": total_blocks, "moves": moves})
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

	await get_tree().create_timer(0.35).timeout
	var overlay: Control = WinOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"mode": mode,
		"title": "BOARD CLEAR!",
		"time_ms": elapsed_ms,
		"lines": lines,
	})
	ui_layer.add_child(overlay)
