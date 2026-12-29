extends Node2D
## Cube Arrows controller: a rotatable cube covered in arrows. Tap an arrow to
## slide it out along its direction if no other arrow blocks the path.

const Gen := preload("res://games/cube_arrows/cube_generator.gd")
const Rules := preload("res://games/cube_arrows/cube_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const CubeViewScript := preload("res://games/cube_arrows/cube_view.gd")
const FlyView := preload("res://games/cube_arrows/cube_arrow_fly.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "cube_arrows"
const BOARD := Vector2(1080.0, 1920.0)
const CUBE_CENTER := Vector2(540.0, 1015.0)
const CUBE_SCALE := 250.0

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0
var face_size := 3
var total_arrows := 0
var arrows_left := 0
var moves := 0

# logic state
var faces_logic: Array = []
var start_ms := 0
var elapsed_ms := 0
var busy := false
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook

# views
var cube_view: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label

# pointer drag / tap state
var _pointer_down := false
var _pointer_moved := false
var _pointer_id := 0
var _press_pos := Vector2.ZERO
var _last_pointer_pos := Vector2.ZERO
var _drag_dist := 0.0
var _last_rotate_tick := 0


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_build_scene()
	_refresh_progress()
	start_ms = Time.get_ticks_msec()
	var menu = Menu.new()
	menu.setup(GAME_ID, mode, _on_difficulty_changed)
	add_child(menu)


func _on_difficulty_changed(level_idx: int) -> void:
	GameSession.difficulty = Registry.resolve_difficulty(GAME_ID, mode, level_idx)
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
	face_size = int(level["size"])
	faces_logic = []
	for face in level["faces"]:
		var copy: Array = []
		for v in face:
			copy.append(int(v))
		faces_logic.append(copy)
	total_arrows = Rules.count_arrows(faces_logic)
	arrows_left = total_arrows
	moves = 0


func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1540.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(330.0, 190.0, 420.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	cube_view = CubeViewScript.new()
	cube_view.setup(faces_logic, face_size, CUBE_CENTER, CUBE_SCALE)
	add_child(cube_view)

	fx_layer = Node2D.new()
	fx_layer.z_index = 8
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_layer.add_child(Style.make_title("CUBE ARROWS"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	ui_layer.add_child(Style.make_hint("Drag to rotate  -  tap an arrow to slide it out"))


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _refresh_progress() -> void:
	progress_label.text = "Arrows left: %d / %d" % [arrows_left, total_arrows]


# --- input -------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if finished or stuck:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_begin_pointer(st.position, st.index)
		else:
			_end_pointer(st.position, st.index)
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_move_pointer(sd.position, sd.index)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_pointer(mb.position, -1)
			else:
				_end_pointer(mb.position, -1)
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _pointer_down and _pointer_id == -1:
			_move_pointer(mm.position, -1)


func _begin_pointer(pos: Vector2, id: int) -> void:
	if _pointer_down or busy or finished or stuck:
		return
	_pointer_down = true
	_pointer_id = id
	_pointer_moved = false
	_press_pos = pos
	_last_pointer_pos = pos
	_drag_dist = 0.0


func _move_pointer(pos: Vector2, id: int) -> void:
	if not _pointer_down or id != _pointer_id or busy or finished or stuck:
		return
	var delta := pos - _last_pointer_pos
	_last_pointer_pos = pos
	if delta.length() < 0.01:
		return
	_drag_dist += delta.length()
	if _drag_dist > 12.0:
		_pointer_moved = true
	if _pointer_moved:
		cube_view.rotate_by(delta)
		var now := Time.get_ticks_msec()
		if now - _last_rotate_tick > 90:
			_last_rotate_tick = now
			AudioManager.play("rotate", 1.0, -14.0)


func _end_pointer(pos: Vector2, id: int) -> void:
	if not _pointer_down or id != _pointer_id:
		return
	_pointer_down = false
	if not _pointer_moved and not busy and not finished and not stuck:
		_handle_tap(_press_pos)


func _handle_tap(screen_pos: Vector2) -> void:
	if busy or finished or stuck:
		return
	var pick: Dictionary = cube_view.pick_cell(screen_pos)
	if pick.is_empty():
		return
	_try_remove(int(pick["face"]), int(pick["row"]), int(pick["col"]))


# --- rules / gameplay --------------------------------------------------------

func _has_any_move() -> bool:
	return Rules.has_any_move(faces_logic, face_size)


func _try_remove(face: int, row: int, col: int) -> bool:
	if busy or finished or stuck:
		return false
	if face < 0 or face >= Rules.FACE_COUNT or row < 0 or row >= face_size or col < 0 or col >= face_size:
		return false
	var idx := Rules.cell_index(face_size, row, col)
	var cells: Array = faces_logic[face]
	var dir := int(cells[idx])
	if dir < 0:
		return false
	if not Rules.is_removable(cells, face_size, idx):
		AudioManager.play("invalid")
		cube_view.shake()
		cube_view.flash_blocked(face, row, col)
		return false

	cells[idx] = -1
	arrows_left -= 1
	moves += 1
	cube_view.begin_frame()
	busy = true

	var fly = FlyView.new()
	fly.setup(cube_view, face, row, col, dir)
	fx_layer.add_child(fly)
	AudioManager.play("send", 1.0 + 0.07 * float(dir), -4.0)
	_animate_fly(fly)
	return true


func _animate_fly(fly: Node2D) -> void:
	var tw := fly.create_tween()
	tw.tween_property(fly, "progress", 1.0, 0.30).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	if is_instance_valid(fly):
		fly.queue_free()
	await get_tree().create_timer(0.025).timeout
	busy = false
	_refresh_progress()
	if arrows_left <= 0:
		_win()
	elif not _has_any_move():
		_set_stuck()


func _set_stuck() -> void:
	if stuck or finished:
		return
	stuck = true
	AudioManager.play("invalid", 0.7)
	var overlay: Control = StuckOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"message": "No arrow has a clear path out.",
		"hint": "Try a different order.",
	})
	ui_layer.add_child(overlay)


func _win() -> void:
	if finished:
		return
	finished = true
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)
	AudioManager.play("win")
	Juice.confetti(fx_layer)

	var lines: Array = ["%d arrows freed" % total_arrows]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {"time_ms": elapsed_ms, "arrows": total_arrows})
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
	var info := {
		"game_id": GAME_ID,
		"mode": mode,
		"title": "CUBE CLEARED!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
