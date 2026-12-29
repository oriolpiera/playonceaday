extends Node2D
## Water Sort controller: full mixed bottles + empty bottles, tap source then
## target to pour the top contiguous colour run (capped by free space).

const Gen := preload("res://games/water_sort/water_generator.gd")
const Rules := preload("res://games/water_sort/water_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const BottleView := preload("res://games/water_sort/water_bottle_view.gd")
const StreamView := preload("res://games/water_sort/water_stream_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "water_sort"
const BOARD := Vector2(1080.0, 1920.0)
const BOTTLE_W := 170.0
const BOTTLE_H := 440.0
const SINGLE_ROW_Y := 1010.0
const ROW_TOP_Y := 690.0
const ROW_BOTTOM_Y := 1350.0
const POUR_DURATION := 0.22
const FRAME_RECT := Rect2(28.0, 248.0, 1024.0, 1540.0)

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0
var color_count := 5
var capacity := 4
var empty_bottles := 2
var bottle_count := 7
var moves := 0

# logic state
var bottles: Array = []
var selected := -1
var start_ms := 0
var elapsed_ms := 0
var busy := false
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook
var suppress_reload := false  # test hook

# views
var bottle_views: Array = []
var bottle_centers: Array[Vector2] = []
var bottles_layer: Node2D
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
		level = level_override
	else:
		level = Gen.generate(seed_value, difficulty)
	color_count = int(level["colors"])
	capacity = int(level["capacity"])
	empty_bottles = int(level.get("empty_bottles", 0))
	bottles = Rules.clone_bottles(level["bottles"])
	bottle_count = bottles.size()
	selected = -1
	moves = 0
	busy = false
	finished = false
	stuck = false


func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = FRAME_RECT
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(330.0, 190.0, 420.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	bottles_layer = Node2D.new()
	add_child(bottles_layer)
	fx_layer = Node2D.new()
	fx_layer.z_index = 8
	add_child(fx_layer)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_layer.add_child(Style.make_title("WATER SORT"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	ui_layer.add_child(Style.make_hint("Tap a bottle, then another to pour"))

	_build_bottles()


func _compute_layout() -> void:
	bottle_centers.clear()
	var rows := 1 if bottle_count <= 4 else 2
	var max_cols := bottle_count if rows == 1 else int(ceil(float(bottle_count) * 0.5))
	var spacing := minf(250.0, 900.0 / float(max_cols))
	var top_count := bottle_count if rows == 1 else int(ceil(float(bottle_count) * 0.5))
	for i in bottle_count:
		var row_count := bottle_count
		var idx_in_row := i
		var y := SINGLE_ROW_Y
		if rows == 2:
			if i < top_count:
				row_count = top_count
				idx_in_row = i
				y = ROW_TOP_Y
			else:
				row_count = bottle_count - top_count
				idx_in_row = i - top_count
				y = ROW_BOTTOM_Y
		var x := BOARD.x * 0.5 + (float(idx_in_row) - float(row_count - 1) * 0.5) * spacing
		bottle_centers.append(Vector2(x, y))


func _build_bottles() -> void:
	_compute_layout()
	bottle_views.clear()
	for i in bottle_count:
		var view = BottleView.new()
		view.setup(Rules.PALETTE, capacity, BOTTLE_W, BOTTLE_H)
		view.position = bottle_centers[i]
		view.set_layers(bottles[i])
		view.set_completed(Rules.is_complete(bottles[i], capacity))
		bottles_layer.add_child(view)
		bottle_views.append(view)


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _refresh_progress() -> void:
	progress_label.text = "Colours sorted: %d / %d" % [Rules.completed_count(bottles, capacity), color_count]


func bottle_center(idx: int) -> Vector2:
	if idx >= 0 and idx < bottle_centers.size():
		return bottle_centers[idx]
	return Vector2.ZERO


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if busy or finished or stuck:
		return
	var pos := Vector2(-1, -1)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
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


func _bottle_at(screen_pos: Vector2) -> int:
	var half_w := BOTTLE_W * 0.5 + 14.0
	var half_h := BOTTLE_H * 0.5 + 14.0
	for i in bottle_count:
		var c := bottle_center(i)
		if absf(screen_pos.x - c.x) <= half_w and absf(screen_pos.y - c.y) <= half_h:
			return i
	return -1


func _handle_tap(screen_pos: Vector2) -> void:
	if busy or finished or stuck:
		return
	var idx := _bottle_at(screen_pos)
	if idx < 0:
		return
	if selected < 0:
		if (bottles[idx] as Array).is_empty():
			AudioManager.play("invalid", 1.0, -10.0)
			return
		selected = idx
		bottle_views[idx].set_selected(true)
		AudioManager.play("click", 1.06, -6.0)
		return
	if idx == selected:
		_cancel_selection()
		AudioManager.play("toggle_off", 1.0, -10.0)
		return
	_try_pour(selected, idx)


func _cancel_selection() -> void:
	if selected >= 0 and selected < bottle_views.size():
		var view = bottle_views[selected]
		if view != null:
			view.set_selected(false)
	selected = -1


# --- gameplay ----------------------------------------------------------------

func _try_pour(from_idx: int, to_idx: int) -> bool:
	if busy or finished or stuck:
		return false
	if from_idx < 0 or to_idx < 0 or from_idx >= bottle_count or to_idx >= bottle_count:
		return false
	if not Rules.can_pour(bottles, from_idx, to_idx, capacity):
		if to_idx >= 0 and to_idx < bottle_views.size() and to_idx != from_idx:
			bottle_views[to_idx].shake()
		AudioManager.play("invalid")
		return false
	var amount := Rules.pour_amount(bottles, from_idx, to_idx, capacity)
	var color_idx := Rules.top_color(bottles[from_idx])
	var src_before := Rules.is_complete(bottles[from_idx], capacity)
	var dst_before := Rules.is_complete(bottles[to_idx], capacity)
	var moved := Rules.pour(bottles, from_idx, to_idx, capacity)
	if moved <= 0 or amount <= 0:
		return false
	moves += 1
	_cancel_selection()
	busy = true
	_animate_pour(from_idx, to_idx, color_idx, amount, src_before, dst_before)
	return true


func _animate_pour(from_idx: int, to_idx: int, color_idx: int, amount: int, src_before: bool, dst_before: bool) -> void:
	var from_view = bottle_views[from_idx]
	var to_view = bottle_views[to_idx]
	var from_mouth := bottle_center(from_idx) + Vector2(0.0, -BOTTLE_H * 0.5 + 14.0)
	var to_mouth := bottle_center(to_idx) + Vector2(0.0, -BOTTLE_H * 0.5 + 14.0)
	var color_hex := str(Rules.PALETTE[clampi(color_idx, 0, Rules.PALETTE.size() - 1)])
	var stream = StreamView.new()
	stream.setup(color_hex, from_mouth, to_mouth, 22.0)
	stream.progress = 0.0
	fx_layer.add_child(stream)
	var stream_tw: Tween = stream.create_tween().set_parallel(true)
	stream_tw.tween_property(stream, "progress", 1.0, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	stream_tw.tween_property(stream, "modulate:a", 0.0, 0.12).set_delay(0.12)
	stream_tw.chain().tween_callback(stream.queue_free)

	from_view.removed_units = 0.0
	to_view.extra_color = color_idx
	to_view.extra_units = 0.0
	AudioManager.play("send", 1.0 + 0.04 * float(color_idx), -4.0)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(from_view, "removed_units", float(amount), POUR_DURATION).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(to_view, "extra_units", float(amount), POUR_DURATION).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	await tw.finished

	from_view.removed_units = 0.0
	from_view.set_layers(bottles[from_idx])
	to_view.extra_units = 0.0
	to_view.extra_color = -1
	to_view.set_layers(bottles[to_idx])
	var src_done := Rules.is_complete(bottles[from_idx], capacity)
	var dst_done := Rules.is_complete(bottles[to_idx], capacity)
	from_view.set_completed(src_done)
	to_view.set_completed(dst_done)
	if dst_done and not dst_before:
		to_view.pop()
		AudioManager.play("box_full", 1.0, -4.0)
		Juice.dust(fx_layer, to_view.position + Vector2(0.0, BOTTLE_H * 0.1), Color(color_hex).lightened(0.25))
	elif src_done and not src_before:
		from_view.pop()
		AudioManager.play("box_full", 1.0, -4.0)
		Juice.dust(fx_layer, from_view.position + Vector2(0.0, BOTTLE_H * 0.1), Color(color_hex).lightened(0.25))

	await get_tree().create_timer(0.02).timeout
	busy = false
	_refresh_progress()
	if Rules.is_solved(bottles, capacity):
		_win()
	elif Rules.is_stuck(bottles, capacity):
		_set_stuck()


func _set_stuck() -> void:
	if stuck or finished:
		return
	stuck = true
	_cancel_selection()
	AudioManager.play("invalid", 0.7)
	var overlay: Control = StuckOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"message": "No legal pour left - the bottles are jammed.",
		"hint": "Try a different order.",
	})
	ui_layer.add_child(overlay)


func _win() -> void:
	if finished:
		return
	finished = true
	_cancel_selection()
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)
	AudioManager.play("win")
	Juice.confetti(fx_layer)

	var lines: Array = ["%d pours" % moves]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {"time_ms": elapsed_ms, "moves": moves})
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
		"title": "WATER SORTED!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
