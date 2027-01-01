extends Node2D
## Parking Jam controller: a crowded top-down parking lot. Tap a vehicle to
## drive it straight out if its lane ahead to the border is clear; blocked taps
## bump and play an invalid cue. Clear every vehicle to win.

const Gen := preload("res://games/parking_jam/parking_jam_generator.gd")
const Rules := preload("res://games/parking_jam/parking_jam_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const LotViewScript := preload("res://games/parking_jam/parking_lot_view.gd")
const VehicleViewScript := preload("res://games/parking_jam/parking_vehicle_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://games/parking_jam/parking_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "parking_jam"
const LOT_CENTER := Vector2(540.0, 1018.0)
const LOT_MAX_SIDE := 860.0

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0
var rows := 8
var cols := 8
var total_vehicles := 0
var vehicles_left := 0
var moves := 0

# logic state
var vehicles_def: Array = []
var obstacles_def: Array = []
var alive: Array = []
var grid: Array = []
var start_ms := 0
var elapsed_ms := 0
var busy := false
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook

# views
var lot_view: Node2D
var vehicle_views: Array = []
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label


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
		difficulty = GameSession.difficulty if GameSession.difficulty > 0 else Registry.practice_difficulty(GAME_ID)
		seed_value = GameSession.seed_value if GameSession.seed_value != 0 else int(randi() & 0x7fffffff)


func _prepare_level() -> void:
	if not level_override.is_empty():
		level = level_override
	else:
		level = Gen.generate(seed_value, difficulty)
	rows = int(level["rows"])
	cols = int(level["cols"])
	obstacles_def = level["obstacles"]
	vehicles_def = []
	for raw in level["vehicles"]:
		vehicles_def.append((raw as Dictionary).duplicate())
	total_vehicles = vehicles_def.size()
	alive = []
	for _i in total_vehicles:
		alive.append(true)
	grid = Rules.build_grid(rows, cols, obstacles_def, vehicles_def, alive)
	vehicles_left = total_vehicles
	moves = 0


func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1540.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(330.0, 190.0, 420.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	lot_view = LotViewScript.new()
	lot_view.setup(rows, cols, obstacles_def, LOT_CENTER, LOT_MAX_SIDE)
	add_child(lot_view)

	vehicle_views.clear()
	for v in vehicles_def:
		var vv = VehicleViewScript.new()
		vv.setup(v, lot_view.cell_size, lot_view.vehicle_center(v))
		lot_view.add_child(vv)
		vehicle_views.append(vv)

	fx_layer = Node2D.new()
	fx_layer.z_index = 8
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_layer.add_child(Style.make_title("PARKING JAM"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	ui_layer.add_child(Style.make_hint("Tap a vehicle with a clear path to drive out"))


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _refresh_progress() -> void:
	progress_label.text = "Vehicles left: %d / %d" % [vehicles_left, total_vehicles]


# --- input -------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if busy or finished or stuck:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_handle_tap(mb.position)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_handle_tap(st.position)


func _handle_tap(screen_pos: Vector2) -> void:
	if busy or finished or stuck:
		return
	var cell: Vector2i = lot_view.cell_at(screen_pos)
	if cell.x < 0:
		return
	var id := int(grid[cell.y * cols + cell.x])
	if id < 0:
		return
	_try_exit(id)


# --- rules / gameplay --------------------------------------------------------

func _try_exit(id: int) -> bool:
	if busy or finished or stuck:
		return false
	if id < 0 or id >= vehicles_def.size() or not bool(alive[id]):
		return false
	var vehicle: Dictionary = vehicles_def[id]
	if not Rules.is_vehicle_removable(id, vehicles_def, alive, rows, cols, grid):
		var blocker := Rules.vehicle_blocker(vehicle, rows, cols, grid)
		if blocker.x >= 0:
			lot_view.flash_blocker(blocker)
		AudioManager.play("invalid")
		if id < vehicle_views.size() and vehicle_views[id] != null:
			vehicle_views[id].bump()
		return false

	alive[id] = false
	Rules.clear_vehicle(vehicle, rows, cols, grid)
	vehicles_left -= 1
	moves += 1
	busy = true
	var is_bus := int(vehicle["length"]) >= 3
	var pitch := 0.80 if is_bus else (1.0 + 0.05 * float(int(vehicle.get("color", 0)) % 6))
	AudioManager.play("send", pitch, -4.0)
	lot_view.add_tire_marks(vehicle)
	if id < vehicle_views.size() and vehicle_views[id] != null:
		vehicle_views[id].begin_exit()
	_animate_exit(id)
	return true


func _animate_exit(id: int) -> void:
	var vv = vehicle_views[id] if id < vehicle_views.size() else null
	if vv == null:
		_finish_exit_step()
		return
	var vehicle: Dictionary = vehicles_def[id]
	var dir_i := int(vehicle["dir"])
	var dirv := Vector2(Rules.DC[dir_i], Rules.DR[dir_i])
	var start: Vector2 = vv.home_pos
	var exit_dist: float = lot_view.distance_to_exit(start, dirv)
	var extra: float = lot_view.cell_size * (float(int(vehicle["length"])) + 0.9)
	var target: Vector2 = start + dirv * (exit_dist + extra)
	vv.z_index = 5

	var tw: Tween = vv.create_tween()
	# Tap press: quick squash + tiny rev forward, then accelerate off the lot.
	tw.tween_property(vv, "scale", Vector2(0.94, 0.94), 0.045).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(vv, "position", start + dirv * 7.0, 0.045).set_ease(Tween.EASE_OUT)
	tw.tween_property(vv, "position", target, 0.36).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(vv, "scale", Vector2.ONE, 0.10)
	await tw.finished
	if is_instance_valid(vv):
		vv.queue_free()
	vehicle_views[id] = null
	await get_tree().create_timer(0.025).timeout
	_finish_exit_step()


func _finish_exit_step() -> void:
	busy = false
	_refresh_progress()
	if vehicles_left <= 0:
		_win()
	elif not Rules.has_any_move(vehicles_def, alive, rows, cols, grid):
		_set_stuck()


func _set_stuck() -> void:
	if stuck or finished:
		return
	stuck = true
	AudioManager.play("invalid", 0.7)
	var overlay: Control = StuckOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"message": "No vehicle has a clear path out.",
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

	var lines: Array = ["%d vehicles cleared" % total_vehicles]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {"time_ms": elapsed_ms, "vehicles": total_vehicles})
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
		"title": "LOT CLEARED!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
