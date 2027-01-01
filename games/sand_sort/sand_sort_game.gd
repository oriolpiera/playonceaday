extends Node2D
## Sand Sort controller: sand artwork columns, conveyor of buckets, board buckets with locks.

const Gen := preload("res://games/sand_sort/sand_generator.gd")
const Rules := preload("res://games/sand_sort/sand_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const BucketView := preload("res://games/sand_sort/sand_bucket_view.gd")
const ArtView := preload("res://games/sand_sort/sand_art_view.gd")
const GrainView := preload("res://games/sand_sort/sand_grain.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "sand_sort"
const BOARD := Vector2(1080.0, 1920.0)
const ART_TOP_MIN := 330.0
const ART_BASELINE := 1170.0
const ART_MAX_CELL := 120.0
const CONV_X := 112.0
const CONV_Y := 1240.0
const CONV_W := 856.0
const CONV_H := 136.0
const CONV_BUCKET_SIZE := 104.0
const BOARD_GRID_CENTER_Y := 1640.0
const BOARD_AREA_W := 900.0
const BOARD_AREA_H := 380.0
const BOARD_GAP := 18.0

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 3
var seed_value := 0
var color_count := 3
var color_capacities: Array[int] = []
var conveyor_cap := 5
var grid_cols := 3
var grid_rows := 3
var col_count := 6
var total_buckets := 9
var sends := 0

# logic state
var columns_logic: Array = []
var conveyor_logic: Array = []
var buckets_def: Array = []
var board_present: Array[bool] = []
var board_locked: Array[bool] = []
var board_remaining := 0
var start_ms := 0
var elapsed_ms := 0
var busy := false
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook

# views
var blocks_layer: Node2D
var items_layer: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var art_view: Node2D
var bucket_views: Array = []      # per bucket index: SandBucketView (or null when gone)
var cell_size := 80.0
var art_x0 := 0.0
var board_bucket_size := 120.0
var board_origin := Vector2.ZERO


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_build_scene()
	_build_board()
	_refresh_progress()
	start_ms = Time.get_ticks_msec()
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


func _prepare_level() -> void:
	if not level_override.is_empty():
		level = level_override
	else:
		level = Gen.generate(seed_value, difficulty)
	color_count = int(level["colors"])
	color_capacities.clear()
	if level.has("color_capacities"):
		for cap in level["color_capacities"]:
			color_capacities.append(int(cap))
	else:
		var uniform := int(level.get("bucket_capacity", 1))
		for c in color_count:
			color_capacities.append(uniform)
	conveyor_cap = int(level["conveyor_capacity"])
	grid_cols = int(level["grid_cols"])
	grid_rows = int(level["grid_rows"])
	buckets_def = level["buckets"]
	total_buckets = buckets_def.size()
	columns_logic = []
	for col in level["columns"]:
		columns_logic.append((col as Array).duplicate())
	col_count = columns_logic.size()
	conveyor_logic = []
	board_present.clear()
	board_locked.clear()
	for i in total_buckets:
		board_present.append(true)
		board_locked.append(bool((buckets_def[i] as Dictionary).get("locked", false)))
	board_remaining = total_buckets


func _build_scene() -> void:
	# board bucket geometry (slots are painted by the shared backdrop)
	board_bucket_size = clampf(
		minf(
			(BOARD_AREA_W - BOARD_GAP * float(grid_cols - 1)) / float(grid_cols),
			(BOARD_AREA_H - BOARD_GAP * float(grid_rows - 1)) / float(grid_rows)
		),
		80.0, 140.0
	)
	var grid_w := board_bucket_size * float(grid_cols) + BOARD_GAP * float(grid_cols - 1)
	var grid_h := board_bucket_size * float(grid_rows) + BOARD_GAP * float(grid_rows - 1)
	board_origin = Vector2((BOARD.x - grid_w) * 0.5, BOARD_GRID_CENTER_Y - grid_h * 0.5)
	var slot_rects: Array[Rect2] = []
	for i in total_buckets:
		var c := board_bucket_pos(i)
		var ps := board_bucket_size + 12.0
		slot_rects.append(Rect2(c - Vector2(ps, ps) * 0.5, Vector2(ps, ps)))

	var backdrop = Backdrop.new()
	backdrop.use_beach_field = true
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 960.0)
	backdrop.frame_radius = 56.0
	backdrop.tray_rect = Rect2(CONV_X, CONV_Y, CONV_W, CONV_H)
	backdrop.tray_radius = 36.0
	backdrop.bench_rects = slot_rects
	backdrop.bench_radius = 24.0
	backdrop.progress_pill_rect = Rect2(330.0, 190.0, 420.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	blocks_layer = Node2D.new()
	add_child(blocks_layer)
	items_layer = Node2D.new()
	items_layer.z_index = 5
	add_child(items_layer)
	fx_layer = Node2D.new()
	fx_layer.z_index = 8
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_layer.add_child(Style.make_title("SAND SORT"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	var hint := Style.make_hint("Tap a bright bucket in the top row to send it to the conveyor")
	hint.add_theme_color_override("font_color", Color("#5a3d1c"))
	hint.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_outline_color", Color("#fbe8bd"))
	ui_layer.add_child(hint)


func _build_board() -> void:
	var max_h := 1
	for col in columns_logic:
		max_h = maxi(max_h, (col as Array).size())
	cell_size = clampf(minf(840.0 / float(col_count), (ART_BASELINE - ART_TOP_MIN) / float(max_h)), 30.0, ART_MAX_CELL)
	cell_size = minf(cell_size, ART_MAX_CELL)
	art_x0 = BOARD.x * 0.5 - float(col_count) * cell_size * 0.5

	art_view = ArtView.new()
	art_view.setup(columns_logic, col_count, cell_size, art_x0, ART_BASELINE, int(level.get("seed", 0)))
	blocks_layer.add_child(art_view)

	bucket_views.clear()
	for idx in total_buckets:
		var b: Dictionary = buckets_def[idx]
		var bcolor := int(b["color"])
		var view: SandBucketView = BucketView.new()
		view.setup(Gen.PALETTE[bcolor], _capacity_for(bcolor), board_bucket_size, bool(b.get("locked", false)))
		view.position = board_bucket_pos(idx)
		items_layer.add_child(view)
		bucket_views.append(view)


func _capacity_for(color: int) -> int:
	if color >= 0 and color < color_capacities.size():
		return color_capacities[color]
	return 1


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _refresh_progress() -> void:
	progress_label.text = "Buckets left: %d / %d" % [board_remaining, total_buckets]


func column_block_pos(col: int, level_idx: int) -> Vector2:
	return Vector2(art_x0 + (float(col) + 0.5) * cell_size, ART_BASELINE - (float(level_idx) + 0.5) * cell_size)


func _bucket_current_row(idx: int) -> int:
	var x := idx % grid_cols
	var row := idx / grid_cols
	var r := 0
	for y in row:
		if board_present[y * grid_cols + x]:
			r += 1
	return r


func _is_top_row(idx: int) -> bool:
	return _bucket_current_row(idx) == 0


func _present_bits() -> int:
	var bits := 0
	for i in total_buckets:
		if board_present[i]:
			bits |= 1 << i
	return bits


func board_bucket_pos(idx: int) -> Vector2:
	var x := idx % grid_cols
	var y := _bucket_current_row(idx)
	var step := board_bucket_size + BOARD_GAP
	return board_origin + Vector2((float(x) + 0.5) * step - BOARD_GAP * 0.5, (float(y) + 0.5) * step - BOARD_GAP * 0.5)


func conveyor_slot_center(slot: int) -> Vector2:
	var slot_w := CONV_W / float(conveyor_cap)
	return Vector2(CONV_X + (float(slot) + 0.5) * slot_w, CONV_Y + CONV_H * 0.5)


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


func _handle_tap(screen_pos: Vector2) -> void:
	var half := board_bucket_size * 0.5 + 8.0
	for idx in total_buckets:
		if not board_present[idx]:
			continue
		var c := board_bucket_pos(idx)
		if absf(screen_pos.x - c.x) <= half and absf(screen_pos.y - c.y) <= half:
			_try_send_bucket(idx)
			return


func _try_send_bucket(idx: int) -> bool:
	if busy or finished or stuck:
		return false
	if idx < 0 or idx >= total_buckets or not board_present[idx]:
		return false
	var view: SandBucketView = bucket_views[idx]
	if not _is_top_row(idx):
		AudioManager.play("invalid")
		if view != null:
			view.shake()
		return false
	if board_locked[idx]:
		AudioManager.play("invalid")
		if view != null:
			view.shake()
		return false
	if conveyor_logic.size() >= conveyor_cap:
		AudioManager.play("invalid")
		return false

	var slot_before := conveyor_logic.size()
	var neighbor_ids := Rules.unlock_targets(_present_bits(), idx, grid_cols, grid_rows)
	board_present[idx] = false
	board_remaining -= 1
	var newly: Array[int] = []
	for nb in neighbor_ids:
		if board_present[nb] and board_locked[nb]:
			board_locked[nb] = false
			newly.append(nb)
	var color := int((buckets_def[idx] as Dictionary)["color"])
	conveyor_logic.append({"id": idx, "color": color, "remaining": _capacity_for(color)})
	sends += 1
	var events := Rules.full_resolve(columns_logic, conveyor_logic)
	busy = true
	_animate_send(idx, slot_before, newly, events)
	return true


func _animate_send(idx: int, slot_before: int, newly: Array[int], events: Array) -> void:
	AudioManager.play("send")
	art_view.update()
	var view: SandBucketView = bucket_views[idx]
	view.z_index = 10
	var target := conveyor_slot_center(mini(slot_before, conveyor_cap - 1))
	var tw := view.create_tween().set_parallel(true)
	tw.tween_property(view, "position", target, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(view, "scale", Vector2(0.88, 0.88), 0.18)
	await tw.finished
	view.scale = Vector2.ONE
	view.z_index = 0

	# Buckets below in the same column slide up into the freed slot.
	var col_x := idx % grid_cols
	for j in total_buckets:
		if board_present[j] and (j % grid_cols) == col_x:
			var sv: SandBucketView = bucket_views[j]
			if sv != null:
				var stw := sv.create_tween()
				stw.tween_property(sv, "position", board_bucket_pos(j), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

	for nb in newly:
		var nv: SandBucketView = bucket_views[nb]
		if nv != null:
			nv.set_locked(false)
			AudioManager.play("unlock", 1.1, -6.0)
			var ptw := nv.create_tween()
			ptw.tween_property(nv, "scale", Vector2(1.15, 1.15), 0.07)
			ptw.tween_property(nv, "scale", Vector2.ONE, 0.10)

	# Aggregate collection events per bucket: a big picture can drop dozens of pixels.
	var by_bucket := {}
	for ev in events:
		var id := int(ev["id"])
		var col := int(ev["column"])
		var cidx := int(ev["color"])
		if not by_bucket.has(id):
			by_bucket[id] = {"count": 0, "cols": [], "color": cidx}
		var info: Dictionary = by_bucket[id]
		info["count"] = int(info["count"]) + 1
		var cols_list: Array = info["cols"]
		if not cols_list.has(col):
			cols_list.append(col)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(level.get("seed", 0)) + sends * 7919 + idx * 131
	for id in by_bucket.keys():
		var info: Dictionary = by_bucket[id]
		var tview: SandBucketView = bucket_views[id]
		if tview == null:
			continue
		var cols_list: Array = info["cols"]
		if cols_list.is_empty():
			continue
		var cidx := int(info["color"])
		var base_col := Color(Gen.PALETTE[cidx])
		var to_pos := tview.position + Vector2(0.0, -board_bucket_size * 0.10)
		var sample_count := clampi(int(info["count"]), 6, 16)
		for s in sample_count:
			var grain: SandGrain = GrainView.new()
			var gcol := base_col.lightened(rng.randf_range(0.05, 0.34)) if rng.randf() < 0.5 else base_col.darkened(rng.randf_range(0.05, 0.30))
			grain.setup(gcol, clampf(cell_size * rng.randf_range(0.16, 0.28), 4.0, 9.0))
			var col := int(cols_list[s % cols_list.size()])
			var start := column_block_pos(col, 0) + Vector2(
				rng.randf_range(-cell_size * 0.42, cell_size * 0.42),
				rng.randf_range(-cell_size * 0.42, cell_size * 0.42)
			)
			grain.position = start
			grain.z_index = 30
			grain.rotation = rng.randf_range(-0.25, 0.25)
			fx_layer.add_child(grain)
			var landing := to_pos + Vector2(
				rng.randf_range(-0.16, 0.16) * board_bucket_size,
				rng.randf_range(-0.15, 0.05) * board_bucket_size
			)
			var delay := rng.randf_range(0.0, 0.22)
			var flight := rng.randf_range(0.16, 0.26)
			var gtw := grain.create_tween()
			gtw.tween_interval(delay)
			gtw.tween_property(grain, "position", landing, flight).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			gtw.parallel().tween_property(grain, "scale", Vector2(0.55, 0.55), flight)
			gtw.tween_callback(grain.queue_free)

	# Progressively fill each bucket gauge in a few chunky steps.
	var states: Array = []
	var max_steps := 0
	for id in by_bucket.keys():
		var v: SandBucketView = bucket_views[id]
		if v == null:
			continue
		var add := int((by_bucket[id] as Dictionary)["count"])
		var steps := clampi(add, 1, 6)
		states.append({"id": id, "start": v.collected, "add": add, "steps": steps})
		max_steps = maxi(max_steps, steps)
	for st in range(1, max_steps + 1):
		for sdata in states:
			var v: SandBucketView = bucket_views[int(sdata["id"])]
			if v == null:
				continue
			var frac := minf(1.0, float(st) / float(int(sdata["steps"])))
			var new_val := mini(v.capacity, int(sdata["start"]) + int(ceil(float(int(sdata["add"])) * frac)))
			if new_val != v.collected:
				v.set_collected(new_val)
		AudioManager.play("sand", 1.0 + 0.06 * float(st % 3), -8.0)
		await get_tree().create_timer(0.045).timeout

	var full_views: Array = []
	for id in by_bucket.keys():
		var v: SandBucketView = bucket_views[id]
		if v != null and v.collected >= v.capacity:
			bucket_views[id] = null
			full_views.append(v)
			AudioManager.play("box_full", 1.0, -5.0)
			var ftw := v.create_tween()
			ftw.tween_property(v, "scale", Vector2(1.16, 1.16), 0.07)
			ftw.tween_property(v, "scale", Vector2.ZERO, 0.12)
			ftw.parallel().tween_property(v, "modulate:a", 0.0, 0.12)

	for i in conveyor_logic.size():
		var id := int((conveyor_logic[i] as Dictionary)["id"])
		var v: SandBucketView = bucket_views[id]
		if v != null:
			var st := v.create_tween()
			st.tween_property(v, "position", conveyor_slot_center(i), 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await get_tree().create_timer(0.16).timeout
	for fv in full_views:
		fv.queue_free()

	busy = false
	_refresh_progress()
	if board_remaining == 0 and conveyor_logic.is_empty() and Rules.columns_empty(columns_logic):
		_win()
	elif board_remaining > 0 and conveyor_logic.size() >= conveyor_cap:
		_set_stuck()


func _set_stuck() -> void:
	if stuck or finished:
		return
	stuck = true
	AudioManager.play("invalid", 0.7)
	var overlay: Control = StuckOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"message": "The conveyor is full and nothing can be filled.",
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

	var lines: Array = ["%d buckets emptied" % total_buckets]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {"time_ms": elapsed_ms, "buckets": total_buckets})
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
		"title": "SAND COLLECTED!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
