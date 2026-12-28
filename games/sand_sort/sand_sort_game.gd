extends Node2D
## Sand Sort controller: sand artwork columns, conveyor of buckets, board buckets with locks.

const Gen := preload("res://games/sand_sort/sand_generator.gd")
const Rules := preload("res://games/sand_sort/sand_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const BucketView := preload("res://games/sand_sort/sand_bucket_view.gd")
const BlockView := preload("res://games/sand_sort/sand_block_view.gd")
const GrainView := preload("res://games/sand_sort/sand_grain.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")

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
var capacity := 4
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
var block_views: Array = []       # per column: Array[SandBlockView] bottom -> top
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
	capacity = int(level["bucket_capacity"])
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
	var bg := ColorRect.new()
	bg.color = Ui.BG
	bg.size = BOARD
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.z_index = -100
	add_child(bg)

	# artwork panel
	var art_panel := Panel.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("#18202c")
	psb.set_corner_radius_all(36)
	art_panel.add_theme_stylebox_override("panel", psb)
	art_panel.position = Vector2(28, 248)
	art_panel.size = Vector2(1024, 960)
	art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.z_index = -90
	add_child(art_panel)

	# conveyor panel
	var conv_panel := Panel.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color("#1b2432")
	csb.border_color = Color("#2c3a4f")
	csb.set_border_width_all(3)
	csb.set_corner_radius_all(32)
	conv_panel.add_theme_stylebox_override("panel", csb)
	conv_panel.position = Vector2(CONV_X, CONV_Y)
	conv_panel.size = Vector2(CONV_W, CONV_H)
	conv_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	conv_panel.z_index = -20
	add_child(conv_panel)

	# board bucket slots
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
	for i in total_buckets:
		var c := board_bucket_pos(i)
		var slot := Panel.new()
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color("#1a222e")
		ssb.border_color = Color("#2c3a4f")
		ssb.set_border_width_all(3)
		ssb.set_corner_radius_all(22)
		slot.add_theme_stylebox_override("panel", ssb)
		var ps := board_bucket_size + 12.0
		slot.position = c - Vector2(ps, ps) * 0.5
		slot.size = Vector2(ps, ps)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.z_index = -10
		add_child(slot)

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

	var title := Ui.label("SAND SORT", 42, Ui.MUTED)
	title.position = Vector2(0, 44)
	title.size = Vector2(BOARD.x, 52)
	ui_layer.add_child(title)

	var subtitle := Ui.label("DAILY" if mode == "daily" else "PRACTICE", 28, Ui.MUTED.darkened(0.15))
	subtitle.position = Vector2(0, 92)
	subtitle.size = Vector2(BOARD.x, 36)
	ui_layer.add_child(subtitle)

	time_label = Ui.label("00:00", 84, Ui.TEXT)
	time_label.position = Vector2(0, 112)
	time_label.size = Vector2(BOARD.x, 96)
	ui_layer.add_child(time_label)

	progress_label = Ui.label("", 30, Ui.MUTED)
	progress_label.position = Vector2(0, 204)
	progress_label.size = Vector2(BOARD.x, 38)
	ui_layer.add_child(progress_label)

	var hint := Ui.label("Tap a bright bucket to send it to the conveyor", 26, Ui.MUTED.darkened(0.1))
	hint.position = Vector2(0, 1874)
	hint.size = Vector2(BOARD.x, 34)
	ui_layer.add_child(hint)


func _build_board() -> void:
	var max_h := 1
	for col in columns_logic:
		max_h = maxi(max_h, (col as Array).size())
	cell_size = clampf(minf(840.0 / float(col_count), (ART_BASELINE - ART_TOP_MIN) / float(max_h)), 30.0, ART_MAX_CELL)
	cell_size = minf(cell_size, ART_MAX_CELL)
	art_x0 = BOARD.x * 0.5 - float(col_count) * cell_size * 0.5

	block_views.clear()
	for w in col_count:
		var stack: Array = columns_logic[w]
		var col_views: Array = []
		for j in stack.size():
			var color_idx := int(stack[j])
			var bview: SandBlockView = BlockView.new()
			bview.setup(Gen.PALETTE[color_idx], cell_size)
			bview.position = column_block_pos(w, j)
			blocks_layer.add_child(bview)
			col_views.append(bview)
		block_views.append(col_views)

	bucket_views.clear()
	for idx in total_buckets:
		var b: Dictionary = buckets_def[idx]
		var view: SandBucketView = BucketView.new()
		view.setup(Gen.PALETTE[int(b["color"])], capacity, board_bucket_size, bool(b.get("locked", false)))
		view.position = board_bucket_pos(idx)
		items_layer.add_child(view)
		bucket_views.append(view)


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _refresh_progress() -> void:
	progress_label.text = "Buckets left: %d / %d" % [board_remaining, total_buckets]


func column_block_pos(col: int, level_idx: int) -> Vector2:
	return Vector2(art_x0 + (float(col) + 0.5) * cell_size, ART_BASELINE - (float(level_idx) + 0.5) * cell_size)


func board_bucket_pos(idx: int) -> Vector2:
	var x := idx % grid_cols
	var y := idx / grid_cols
	var step := board_bucket_size + BOARD_GAP
	return board_origin + Vector2((float(x) + 0.5) * step - BOARD_GAP * 0.5, (float(y) + 0.5) * step - BOARD_GAP * 0.5)


func conveyor_slot_center(slot: int) -> Vector2:
	var slot_w := CONV_W / float(conveyor_cap)
	return Vector2(CONV_X + (float(slot) + 0.5) * slot_w, CONV_Y + CONV_H * 0.5)


func _neighbors(idx: int) -> Array[int]:
	var out: Array[int] = []
	var x := idx % grid_cols
	var y := idx / grid_cols
	if x > 0:
		out.append(idx - 1)
	if x < grid_cols - 1:
		out.append(idx + 1)
	if y > 0:
		out.append(idx - grid_cols)
	if y < grid_rows - 1:
		out.append(idx + grid_cols)
	return out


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
	if board_locked[idx]:
		AudioManager.play("invalid")
		if view != null:
			view.shake()
		return false
	if conveyor_logic.size() >= conveyor_cap:
		AudioManager.play("invalid")
		return false

	var slot_before := conveyor_logic.size()
	board_present[idx] = false
	board_remaining -= 1
	var newly: Array[int] = []
	for nb in _neighbors(idx):
		if board_present[nb] and board_locked[nb]:
			board_locked[nb] = false
			newly.append(nb)
	var color := int((buckets_def[idx] as Dictionary)["color"])
	conveyor_logic.append({"id": idx, "color": color, "remaining": capacity})
	sends += 1
	var events := Rules.full_resolve(columns_logic, conveyor_logic)
	busy = true
	_animate_send(idx, slot_before, newly, events)
	return true


func _animate_send(idx: int, slot_before: int, newly: Array[int], events: Array) -> void:
	AudioManager.play("send")
	var view: SandBucketView = bucket_views[idx]
	view.z_index = 10
	var target := conveyor_slot_center(mini(slot_before, conveyor_cap - 1))
	var tw := view.create_tween().set_parallel(true)
	tw.tween_property(view, "position", target, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(view, "scale", Vector2(0.88, 0.88), 0.18)
	await tw.finished
	view.scale = Vector2.ONE
	view.z_index = 0

	for nb in newly:
		var nv: SandBucketView = bucket_views[nb]
		if nv != null:
			nv.set_locked(false)
			AudioManager.play("unlock", 1.1, -6.0)
			var ptw := nv.create_tween()
			ptw.tween_property(nv, "scale", Vector2(1.15, 1.15), 0.07)
			ptw.tween_property(nv, "scale", Vector2.ONE, 0.10)

	for ev in events:
		var col := int(ev["column"])
		var id := int(ev["id"])
		var cidx := int(ev["color"])
		var col_list: Array = block_views[col]
		if col_list.is_empty():
			continue
		var block: SandBlockView = col_list[0]
		var from_pos: Vector2 = block.position
		var target_view: SandBucketView = bucket_views[id]
		if target_view == null:
			continue
		var grain: SandGrain = GrainView.new()
		grain.setup(Gen.PALETTE[cidx])
		grain.position = from_pos
		grain.z_index = 30
		fx_layer.add_child(grain)
		var gtw := grain.create_tween()
		gtw.tween_property(grain, "position", target_view.position, 0.085).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await gtw.finished
		grain.queue_free()

		col_list.remove_at(0)
		block.queue_free()
		for i in col_list.size():
			var b: SandBlockView = col_list[i]
			var btw := b.create_tween()
			btw.tween_property(b, "position", column_block_pos(col, i), 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

		target_view.set_collected(target_view.collected + 1)
		AudioManager.play("sand", 1.0 + 0.06 * float(target_view.collected % 3), -8.0)
		if target_view.collected >= capacity:
			AudioManager.play("box_full", 1.0, -5.0)
			var full_tw := target_view.create_tween()
			full_tw.tween_property(target_view, "scale", Vector2(1.16, 1.16), 0.07)
			full_tw.tween_property(target_view, "scale", Vector2.ZERO, 0.12)
			full_tw.parallel().tween_property(target_view, "modulate:a", 0.0, 0.12)
			await full_tw.finished
			target_view.queue_free()
			bucket_views[id] = null
		await get_tree().create_timer(0.015).timeout

	for i in conveyor_logic.size():
		var id := int((conveyor_logic[i] as Dictionary)["id"])
		var v: SandBucketView = bucket_views[id]
		if v != null:
			var st := v.create_tween()
			st.tween_property(v, "position", conveyor_slot_center(i), 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await get_tree().create_timer(0.13).timeout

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
