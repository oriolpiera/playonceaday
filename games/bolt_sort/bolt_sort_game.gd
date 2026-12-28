extends Node2D
## Bolt Sort board controller: builds the level, handles taps, juice and win state.

const Gen := preload("res://games/bolt_sort/level_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const PlateView := preload("res://games/bolt_sort/plate_view.gd")
const ScrewView := preload("res://games/bolt_sort/screw_view.gd")
const BoxView := preload("res://games/bolt_sort/box_view.gd")
const LockedChips := preload("res://games/bolt_sort/locked_chips.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")

const GAME_ID := "bolt_sort"
const BOARD := Vector2(1080.0, 1920.0)
const HIT_RADIUS := 48.0
const TRAY_TOP := 1450.0
const TRAY_BOTTOM := 1885.0
const BOX_GAP := 14.0
const TRAY_SIDE := 40.0
const SHINE_INTERVAL := 5.0
const DUST_COLOR := Color("#c9d3e0")

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 3
var seed_value := 0

var board_root: Node2D
var plates_layer: Node2D
var boxes_layer: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label

var plates: Dictionary = {}       # plate id -> BoltPlateView
var plate_rects: Dictionary = {}  # plate id -> Rect2 (board coords)
var plate_z: Dictionary = {}      # plate id -> int
var remaining: Dictionary = {}    # plate id -> screws still on it
var screws: Array[BoltScrewView] = []
var boxes: Dictionary = {}        # active colour hex -> BoltBoxView
var box_filled: Dictionary = {}   # active colour hex -> int
var box_queue: Array[String] = [] # locked colour hex, in unlock order
var slot_hex: Array[String] = []
var slot_positions: Array[Vector2] = []
var slot_size := Vector2.ZERO
var lock_chips: Node2D

var screws_left := 0
var taps := 0
var start_ms := 0
var elapsed_ms := 0
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook: inject a fixed level instead of generating
var _shine_timer: Timer


func _ready() -> void:
	_consume_session()
	_build_scene()
	_build_level()
	start_ms = Time.get_ticks_msec()
	_shine_timer = Timer.new()
	_shine_timer.wait_time = SHINE_INTERVAL
	_shine_timer.timeout.connect(_on_shine_tick)
	add_child(_shine_timer)
	_shine_timer.start()
	call_deferred("_on_shine_tick")
	var menu = Menu.new()
	menu.setup(GAME_ID, mode, _on_difficulty_changed)
	add_child(menu)


func _on_difficulty_changed(level: int) -> void:
	GameSession.difficulty = Registry.resolve_difficulty(GAME_ID, mode, level)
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


func _build_scene() -> void:
	var bg := ColorRect.new()
	bg.color = Ui.BG
	bg.size = BOARD
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.z_index = -100
	add_child(bg)

	# subtle playfield panel
	var panel := Panel.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("#18202c")
	psb.set_corner_radius_all(36)
	panel.add_theme_stylebox_override("panel", psb)
	panel.position = Vector2(28, 240)
	panel.size = Vector2(1024, 1160)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = -90
	add_child(panel)

	board_root = Node2D.new()
	add_child(board_root)

	plates_layer = Node2D.new()
	board_root.add_child(plates_layer)

	boxes_layer = Node2D.new()
	board_root.add_child(boxes_layer)

	fx_layer = Node2D.new()
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var title := Ui.label("BOLT SORT", 44, Ui.MUTED)
	title.position = Vector2(0, 64)
	title.size = Vector2(BOARD.x, 60)
	ui_layer.add_child(title)

	var subtitle := Ui.label("DAILY" if mode == "daily" else "PRACTICE", 30, Ui.MUTED.darkened(0.15))
	subtitle.position = Vector2(0, 122)
	subtitle.size = Vector2(BOARD.x, 40)
	ui_layer.add_child(subtitle)

	time_label = Ui.label("00:00", 96, Ui.TEXT)
	time_label.position = Vector2(0, 150)
	time_label.size = Vector2(BOARD.x, 110)
	ui_layer.add_child(time_label)


func _build_level() -> void:
	if not level_override.is_empty():
		level = level_override
	else:
		level = Gen.generate(seed_value, difficulty)

	for i in level["plates"].size():
		var p: Dictionary = level["plates"][i]
		var arr: Array = p["rect"]
		var rect := Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
		var pid := str(p["id"])
		var view: BoltPlateView = PlateView.new()
		view.setup(pid, rect, int(p["z"]), i)
		plates_layer.add_child(view)
		plates[pid] = view
		plate_rects[pid] = rect
		plate_z[pid] = int(p["z"])
		remaining[pid] = 0

	for s in level["screws"]:
		var pid := str(s["plate"])
		var view: BoltScrewView = ScrewView.new()
		view.setup(s, int(plate_z[pid]))
		plates_layer.add_child(view)
		screws.append(view)
		remaining[pid] = int(remaining[pid]) + 1
		screws_left += 1

	_build_boxes()


func _build_boxes() -> void:
	var box_defs: Array = level["boxes"]
	var open_count: int = mini(int(level.get("open_boxes", box_defs.size())), box_defs.size())
	if open_count <= 0:
		return
	var available := 1000.0 - BOX_GAP * float(open_count - 1)
	var box_w := clampf(available / float(open_count), 140.0, 260.0)
	var total_w := box_w * float(open_count) + BOX_GAP * float(open_count - 1)
	var start_x := (BOARD.x - total_w) * 0.5
	var tray_h := TRAY_BOTTOM - TRAY_TOP
	var box_h := clampf(tray_h - 40.0, 250.0, 340.0)
	var top_y := TRAY_TOP + (tray_h - box_h) * 0.5
	slot_size = Vector2(box_w, box_h)
	slot_positions.clear()
	slot_hex.clear()
	for i in open_count:
		slot_positions.append(Vector2(start_x + float(i) * (box_w + BOX_GAP), top_y))
		slot_hex.append("")

	var capacity := int(level["capacity"])
	box_queue.clear()
	for i in box_defs.size():
		var hex := str(box_defs[i]["color"])
		if i < open_count:
			_spawn_box_in_slot(i, hex, capacity, false)
		else:
			box_queue.append(hex)

	lock_chips = LockedChips.new()
	lock_chips.position = Vector2(BOARD.x * 0.5, TRAY_TOP - 44.0)
	boxes_layer.add_child(lock_chips)
	lock_chips.set_colors(box_queue)


func _spawn_box_in_slot(slot: int, hex: String, capacity: int, animate_in: bool) -> void:
	var view: BoltBoxView = BoxView.new()
	view.setup(hex, capacity, slot_size)
	view.position = slot_positions[slot]
	boxes_layer.add_child(view)
	boxes[hex] = view
	box_filled[hex] = 0
	slot_hex[slot] = hex
	if animate_in:
		view.scale = Vector2(0.55, 0.55)
		view.modulate.a = 0.0
		var tw := view.create_tween().set_parallel(true)
		tw.tween_property(view, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(view, "modulate:a", 1.0, 0.18)


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	var pos := Vector2(-1, -1)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		# Ignore mouse events emulated from touch: the ScreenTouch event handles them.
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			pos = mb.position
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			pos = st.position
	if pos.x < 0.0:
		return
	_handle_tap(pos)


func _handle_tap(screen_pos: Vector2) -> void:
	var board_pos := plates_layer.to_local(screen_pos)
	var screw := _screw_at(board_pos)
	if screw != null:
		if not boxes.has(screw.color_hex):
			_invalid_locked_tap(screw)
			return
		_tap_screw(screw)
		return
	var plate := _plate_at(board_pos)
	if plate != null:
		plate.wobble()


func _invalid_locked_tap(s: BoltScrewView) -> void:
	AudioManager.play("invalid")
	s.shake()
	if is_instance_valid(lock_chips):
		lock_chips.pulse(s.color_hex)


func _is_visible(s: BoltScrewView) -> bool:
	for pid in plate_rects:
		if int(remaining[pid]) <= 0:
			continue
		if pid == s.plate_id:
			continue
		if int(plate_z[pid]) > s.plate_z and (plate_rects[pid] as Rect2).has_point(s.position):
			return false
	return true


func _screw_at(pos: Vector2) -> BoltScrewView:
	var best: BoltScrewView = null
	var best_z := -9999
	var best_d := 99999.0
	for s in screws:
		if s.locked:
			continue
		var d := pos.distance_to(s.position)
		if d > HIT_RADIUS:
			continue
		if not _is_visible(s):
			continue
		if s.plate_z > best_z or (s.plate_z == best_z and d < best_d):
			best = s
			best_z = s.plate_z
			best_d = d
	return best


func _plate_at(pos: Vector2) -> BoltPlateView:
	var best: BoltPlateView = null
	var best_z := -9999
	for pid in plates:
		if int(remaining[pid]) <= 0:
			continue
		if (plate_rects[pid] as Rect2).has_point(pos) and int(plate_z[pid]) > best_z:
			best_z = int(plate_z[pid])
			best = plates[pid]
	return best


# --- gameplay --------------------------------------------------------------

func _tap_screw(s: BoltScrewView) -> void:
	s.locked = true
	screws.erase(s)
	taps += 1
	AudioManager.play("click")

	var box: BoltBoxView = boxes[s.color_hex]
	var slot_idx: int = int(box_filled[s.color_hex])
	var target: Vector2 = plates_layer.to_local(box.get_slot_global(slot_idx))

	var start: Vector2 = s.position
	var ctrl := Vector2((start.x + target.x) * 0.5, minf(start.y, target.y) - 180.0)
	var tw := s.create_tween()
	tw.tween_method(_flight_step.bind(s, start, ctrl, target), 0.0, 1.0, 0.26) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(s, "rotation", TAU, 0.26)
	tw.parallel().tween_property(s, "scale", Vector2(0.82, 0.82), 0.26)
	tw.tween_callback(_on_screw_arrived.bind(s))


func _flight_step(t: float, s: BoltScrewView, start: Vector2, ctrl: Vector2, target: Vector2) -> void:
	if not is_instance_valid(s):
		return
	var u := 1.0 - t
	s.position = start * (u * u) + ctrl * (2.0 * u * t) + target * (t * t)


func _on_screw_arrived(s: BoltScrewView) -> void:
	var hex := s.color_hex
	var pid := s.plate_id
	s.queue_free()

	var box: BoltBoxView = boxes[hex]
	var idx: int = int(box_filled[hex])
	box_filled[hex] = idx + 1
	box.set_filled(idx + 1)
	AudioManager.play("place", 1.0 + 0.10 * float(idx))

	screws_left -= 1
	remaining[pid] = int(remaining[pid]) - 1
	if int(remaining[pid]) == 0 and plates.has(pid) and not plates[pid].dropped:
		_drop_plate(pid)

	var box_full: bool = int(box_filled[hex]) >= box.capacity
	if box_full:
		AudioManager.play("box_full", 1.0, -3.0)
		box.play_full()
		_retire_box(hex, box)

	if screws_left <= 0:
		get_tree().create_timer(0.55).timeout.connect(_finish)
	elif not box_full:
		_check_stuck()


func _retire_box(hex: String, box: BoltBoxView) -> void:
	var slot_idx := slot_hex.find(hex)
	var tw := box.create_tween()
	tw.tween_interval(0.24)
	tw.tween_property(box, "scale", Vector2(0.0, 0.0), 0.20) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(box, "modulate:a", 0.0, 0.20)
	tw.tween_callback(_on_box_retired.bind(hex, box, slot_idx))


func _on_box_retired(hex: String, box: BoltBoxView, slot_idx: int) -> void:
	boxes.erase(hex)
	box_filled.erase(hex)
	if slot_idx >= 0 and slot_idx < slot_hex.size() and slot_hex[slot_idx] == hex:
		slot_hex[slot_idx] = ""
	if is_instance_valid(box):
		box.queue_free()
	if not finished and not box_queue.is_empty() and slot_idx >= 0:
		var next_hex: String = box_queue.pop_front()
		_spawn_box_in_slot(slot_idx, next_hex, int(level["capacity"]), true)
		AudioManager.play("unlock", 1.0, -4.0)
	if is_instance_valid(lock_chips):
		lock_chips.set_colors(box_queue)
	if not finished:
		_check_stuck()


func _check_stuck() -> void:
	if finished or stuck or screws_left <= 0:
		return
	for s in screws:
		if not s.locked and boxes.has(s.color_hex) and _is_visible(s):
			return
	_set_stuck()


func _set_stuck() -> void:
	if stuck or finished:
		return
	stuck = true
	if _shine_timer != null:
		_shine_timer.stop()
	AudioManager.play("invalid", 0.7)
	var overlay: Control = StuckOverlay.new()
	overlay.setup({"game_id": GAME_ID})
	ui_layer.add_child(overlay)


func _drop_plate(pid: String) -> void:
	var plate: BoltPlateView = plates[pid]
	AudioManager.play("plate_fall")
	var center_global := plate.to_global(Vector2(0.0, plate.plate_size.y * 0.25))
	Juice.dust(fx_layer, center_global, DUST_COLOR)
	Juice.shake(board_root, 5.0, 0.18)
	plate.fall_away()


func _on_shine_tick() -> void:
	if finished:
		return
	for s in screws:
		if not s.locked and boxes.has(s.color_hex) and _is_visible(s):
			s.play_shine()


func _finish() -> void:
	if finished:
		return
	finished = true
	if _shine_timer != null:
		_shine_timer.stop()
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)
	AudioManager.play("win")
	Juice.confetti(fx_layer)

	var lines: Array = ["%d taps" % taps]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {"time_ms": elapsed_ms, "taps": taps})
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

	var info := {
		"game_id": GAME_ID,
		"mode": mode,
		"title": "BOARD CLEAR!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
