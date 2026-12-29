extends Node2D
## Long Arrows controller: a rotatable white cube covered in long, bendable
## arrow paths. Tap an arrow to slide it out along its exit direction if every
## cell ahead of its head is empty.

const Gen := preload("res://games/long_arrows/long_arrows_generator.gd")
const Rules := preload("res://games/long_arrows/long_arrows_rules.gd")
const Surface := preload("res://games/long_arrows/long_arrows_surface.gd")
const Daily := preload("res://core/daily_seed.gd")
const ViewScript := preload("res://games/long_arrows/long_arrows_view.gd")
const FlyView := preload("res://games/long_arrows/long_arrows_fly.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "long_arrows"
const CUBE_CENTER := Vector2(540.0, 1015.0)
const CUBE_SCALE := 250.0

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0
var face_size := 4
var total_arrows := 0
var arrows_left := 0
var moves := 0

# logic state
var arrows_def: Array = []
var alive: Array[bool] = []
var occupancy: Array = []
var start_ms := 0
var elapsed_ms := 0
var busy := false
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook

# views
var cube_view: Node2D
var back_fx_layer: Node2D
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
	arrows_def = level["arrows"]
	total_arrows = arrows_def.size()
	alive.clear()
	for _i in total_arrows:
		alive.append(true)
	occupancy = Rules.build_occupancy(arrows_def, face_size)
	arrows_left = total_arrows
	moves = 0


func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1540.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(330.0, 190.0, 420.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	back_fx_layer = Node2D.new()
	back_fx_layer.z_index = -1
	add_child(back_fx_layer)

	cube_view = ViewScript.new()
	cube_view.setup(arrows_def, alive, face_size, CUBE_CENTER, CUBE_SCALE)
	add_child(cube_view)

	fx_layer = Node2D.new()
	fx_layer.z_index = 8
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_layer.add_child(Style.make_title("LONG ARROWS"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	ui_layer.add_child(Style.make_hint("Drag to rotate  -  tap an arrow with a clear exit"))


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


func _end_pointer(_pos: Vector2, id: int) -> void:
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
	var face := int(pick["face"])
	var cell := int(pick["cell"])
	var gidx := Surface.global_index(face_size, face, cell)
	var arrow_id := int(occupancy[gidx])
	if arrow_id < 0:
		return
	_try_remove(arrow_id)


# --- rules / gameplay --------------------------------------------------------

func _try_remove(arrow_id: int) -> bool:
	if busy or finished or stuck:
		return false
	if arrow_id < 0 or arrow_id >= arrows_def.size():
		return false
	if not bool(alive[arrow_id]):
		return false
	var arrow: Dictionary = arrows_def[arrow_id]
	var cells: Array = arrow["cells"]
	if not Rules.is_arrow_removable(arrow, occupancy, face_size):
		AudioManager.play("invalid")
		cube_view.shake()
		cube_view.flash_blocked(arrow_id)
		return false

	alive[arrow_id] = false
	Rules.clear_arrow(arrow, occupancy)
	arrows_left -= 1
	moves += 1
	cube_view.begin_frame()
	busy = true

	var front_fly = FlyView.new()
	front_fly.setup(cube_view, int(arrow["dir"]), cells.duplicate(), false)
	fx_layer.add_child(front_fly)
	var back_fly = FlyView.new()
	back_fly.setup(cube_view, int(arrow["dir"]), cells.duplicate(), true)
	back_fx_layer.add_child(back_fly)
	AudioManager.play("send", 1.0 + 0.07 * float(int(arrow["dir"])), -4.0)
	_animate_fly(front_fly, back_fly)
	return true


func _animate_fly(front_fly: Node2D, back_fly: Node2D) -> void:
	var duration := clampf(0.40 + float(front_fly.path_len) * 0.06, 0.45, 0.75)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(front_fly, "progress", 1.0, duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(back_fly, "progress", 1.0, duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if is_instance_valid(front_fly):
		front_fly.queue_free()
	if is_instance_valid(back_fly):
		back_fly.queue_free()
	await get_tree().create_timer(0.025).timeout
	busy = false
	_refresh_progress()
	if arrows_left <= 0:
		_win()
	elif not Rules.has_any_move(arrows_def, alive, occupancy, face_size):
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

	var lines: Array = ["%d long arrows freed" % total_arrows]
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
		"title": "ARROWS FREED!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
