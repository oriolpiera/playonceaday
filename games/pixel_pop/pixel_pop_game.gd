extends Node2D
## Pixel Pop controller: pixel picture, queue + bench of shooters, lap animation, win/stuck.

const Gen := preload("res://games/pixel_pop/pixel_generator.gd")
const Rules := preload("res://games/pixel_pop/pixel_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const ShooterView := preload("res://games/pixel_pop/pixel_shooter_view.gd")
const BlockView := preload("res://games/pixel_pop/pixel_block_view.gd")
const BoltView := preload("res://games/pixel_pop/pixel_bolt.gd")
const TrayView := preload("res://games/pixel_pop/pixel_board_tray.gd")
const ShadowView := preload("res://games/pixel_pop/pixel_lap_shadow.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")

const GAME_ID := "pixel_pop"
const BOARD := Vector2(1080.0, 1920.0)
const PLAY_CENTER := Vector2(540.0, 815.0)
const GRID_MAX := 800.0
const MAX_CELL := 160.0
const TRACK_RECT := Rect2(100.0, 338.0, 880.0, 950.0)
const TRACK_RADIUS := 90.0
const BENCH_CENTER_Y := 1478.0
const BENCH_SLOT_SIZE := Vector2(132.0, 140.0)
const BENCH_GAP := 14.0
const TRAY_RECT := Rect2(56.0, 1656.0, 968.0, 148.0)
const QUEUE_ROW_Y := 1730.0
const QUEUE_FRONT_RADIUS := 50.0
const QUEUE_FRONT_OFFSET_X := 58.0
const QUEUE_UPCOMING_OFFSET_X := 132.0
const QUEUE_UPCOMING_STEP := 42.0
const QUEUE_UPCOMING_RADIUS := 21.0
const QUEUE_PREVIEW_MAX := 4
const MAX_CONCURRENT_LAPS := 4
const LAP_TIME := 4.0

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 3
var seed_value := 0
var size := 5
var color_count := 4
var bench_cap := 5
var par := 0

# logic state
var cells_colors: PackedInt32Array = PackedInt32Array()
var cells_hp: PackedInt32Array = PackedInt32Array()
var queues: Array = []      # parallel queues: [[{color, ammo}], ...]
var bench: Array = []     # [{color, ammo}]
var cells_alive := 0
var taps := 0
var start_ms := 0
var elapsed_ms := 0
var busy := false
var active_laps := 0
var lap_uid := 0
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook

# views
var board_root: Node2D
var blocks_layer: Node2D
var shooters_layer: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var toast_label: Label
var _toast_tween: Tween
var block_views: Array[PixelBlockView] = []
var block_centers: Array[Vector2] = []
var grid_origin := Vector2.ZERO
var cell_size := 140.0
var bench_start_x := 0.0
var queue_count := 0
var queue_lane_width := 0.0


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_build_scene()
	_build_board()
	_refresh_exposure()
	_refresh_progress()
	_sync_shooters()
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
	size = int(level["size"])
	color_count = int(level["colors"])
	bench_cap = int(level["bench_capacity"])
	par = int(level["par"])
	queue_count = (level["queues"] as Array).size()


func _build_scene() -> void:
	# bench slots geometry (also painted by the backdrop)
	var slot_w := BENCH_SLOT_SIZE.x
	var slot_h := BENCH_SLOT_SIZE.y
	var total_w := slot_w * float(bench_cap) + BENCH_GAP * float(bench_cap - 1)
	bench_start_x = (BOARD.x - total_w) * 0.5
	queue_lane_width = TRAY_RECT.size.x / float(maxi(queue_count, 1))
	var bench_rects: Array[Rect2] = []
	for i in bench_cap:
		bench_rects.append(Rect2(bench_start_x + float(i) * (slot_w + BENCH_GAP), BENCH_CENTER_Y - slot_h * 0.5, slot_w, slot_h))

	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1132.0)
	backdrop.bench_rects = bench_rects
	backdrop.tray_rect = TRAY_RECT
	backdrop.track_rect = TRACK_RECT
	backdrop.track_radius = TRACK_RADIUS
	backdrop.progress_pill_rect = Rect2(340.0, 190.0, 400.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	board_root = Node2D.new()
	add_child(board_root)
	blocks_layer = Node2D.new()
	board_root.add_child(blocks_layer)
	shooters_layer = Node2D.new()
	shooters_layer.z_index = 5
	add_child(shooters_layer)
	fx_layer = Node2D.new()
	fx_layer.z_index = 6
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_layer.add_child(Style.make_title("PIXEL POP"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	toast_label = Style.make_toast("")
	ui_layer.add_child(toast_label)
	ui_layer.add_child(Style.make_hint("Tap any front shooter or a waiting one"))


func _build_board() -> void:
	cell_size = clampf(GRID_MAX / float(size), 24.0, MAX_CELL)
	var grid_px := cell_size * float(size)
	grid_origin = PLAY_CENTER - Vector2(grid_px, grid_px) * 0.5
	var tray := TrayView.new()
	var tray_pad := 28.0
	tray.setup(Rect2(grid_origin - Vector2(tray_pad, tray_pad), Vector2(grid_px + tray_pad * 2.0, grid_px + tray_pad * 2.0)), 42.0)
	board_root.add_child(tray)
	board_root.move_child(tray, 0)
	var m := size * size
	cells_colors = PackedInt32Array()
	cells_hp = PackedInt32Array()
	var init_cells: Array = level["cells"]
	var init_hp: Array = level["hp"]
	block_views.clear()
	block_centers.clear()
	for i in m:
		var c := int(init_cells[i])
		var h := int(init_hp[i])
		cells_colors.append(c)
		cells_hp.append(h)
		var x := i % size
		var y := i / size
		var center := grid_origin + Vector2((float(x) + 0.5) * cell_size, (float(y) + 0.5) * cell_size)
		var view: PixelBlockView = BlockView.new()
		view.setup(Gen.PALETTE[c], h, cell_size)
		view.position = center
		blocks_layer.add_child(view)
		block_views.append(view)
		block_centers.append(center)
	cells_alive = m
	queues.clear()
	for qarr in level["queues"]:
		var q: Array = []
		for p in qarr:
			q.append({"color": int(p["color"]), "ammo": int(p["ammo"])})
		queues.append(q)
	bench.clear()


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _refresh_progress() -> void:
	progress_label.text = "Pixels left: %d" % cells_alive


func _refresh_exposure() -> void:
	var exposed := Rules.compute_exposed(cells_colors, size)
	for i in block_views.size():
		if cells_colors[i] != -1 and block_views[i].visible:
			block_views[i].set_exposed(exposed[i] == 1)


func bench_slot_center(i: int) -> Vector2:
	return Vector2(bench_start_x + float(i) * (BENCH_SLOT_SIZE.x + BENCH_GAP) + BENCH_SLOT_SIZE.x * 0.5, BENCH_CENTER_Y)


func queue_front_pos(q_idx: int) -> Vector2:
	var lane_left := TRAY_RECT.position.x + queue_lane_width * float(q_idx)
	return Vector2(lane_left + QUEUE_FRONT_OFFSET_X, QUEUE_ROW_Y)


func queue_upcoming_pos(q_idx: int, slot: int) -> Vector2:
	var lane_left := TRAY_RECT.position.x + queue_lane_width * float(q_idx)
	return Vector2(lane_left + QUEUE_UPCOMING_OFFSET_X + float(slot) * QUEUE_UPCOMING_STEP, QUEUE_ROW_Y)


func _sync_shooters() -> void:
	for child in shooters_layer.get_children():
		shooters_layer.remove_child(child)
		child.queue_free()
	for q_idx in queues.size():
		var qarr: Array = queues[q_idx]
		if qarr.is_empty():
			continue
		var front: PixelShooterView = ShooterView.new()
		front.setup(Gen.PALETTE[int(qarr[0]["color"])], int(qarr[0]["ammo"]), QUEUE_FRONT_RADIUS)
		front.position = queue_front_pos(q_idx)
		shooters_layer.add_child(front)
		var upcoming := mini(qarr.size() - 1, QUEUE_PREVIEW_MAX)
		for i in upcoming:
			var pig: Dictionary = qarr[i + 1]
			var small: PixelShooterView = ShooterView.new()
			small.setup(Gen.PALETTE[int(pig["color"])], int(pig["ammo"]), QUEUE_UPCOMING_RADIUS)
			small.position = queue_upcoming_pos(q_idx, i)
			shooters_layer.add_child(small)
	for i in bench.size():
		var pig: Dictionary = bench[i]
		if bool(pig.get("in_flight", false)):
			continue
		var view: PixelShooterView = ShooterView.new()
		view.setup(Gen.PALETTE[int(pig["color"])], int(pig["ammo"]), 42.0)
		view.position = bench_slot_center(i)
		shooters_layer.add_child(view)


func _toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(0.9)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.3)


func _invalid_feedback() -> void:
	AudioManager.play("invalid")
	Juice.shake(shooters_layer, 4.0, 0.15)


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if finished or stuck:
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
	# bench slots first
	var half := BENCH_SLOT_SIZE * 0.5
	for i in bench.size():
		var c := bench_slot_center(i)
		if absf(screen_pos.x - c.x) <= half.x and absf(screen_pos.y - c.y) <= half.y:
			_try_send_bench(i)
			return
	for q_idx in queues.size():
		if (queues[q_idx] as Array).is_empty():
			continue
		if screen_pos.distance_to(queue_front_pos(q_idx)) <= QUEUE_FRONT_RADIUS + 12.0:
			_try_send_queue(q_idx)
			return


func _dry_lap(color: int, ammo: int) -> Dictionary:
	var dry_c := cells_colors.duplicate()
	var dry_h := cells_hp.duplicate()
	var res := Rules.simulate_lap(dry_c, dry_h, size, color, ammo)
	return {"res": res, "colors": dry_c, "hp": dry_h}


func _try_send_queue(q_idx: int = 0) -> bool:
	if finished or stuck or q_idx < 0 or q_idx >= queues.size():
		return false
	if active_laps >= MAX_CONCURRENT_LAPS:
		_toast("Max 4 balls rolling!")
		_invalid_feedback()
		return false
	var qarr: Array = queues[q_idx]
	if qarr.is_empty():
		return false
	var pig: Dictionary = qarr[0]
	var dry := _dry_lap(int(pig["color"]), int(pig["ammo"]))
	var res: Dictionary = dry["res"]
	var has_hits := not (res["hits"] as Array).is_empty()
	if has_hits and int(res["ammo_left"]) > 0 and bench.size() >= bench_cap:
		_toast("Bench full! Use a waiting shooter first.")
		_invalid_feedback()
		return false
	qarr.pop_front()
	taps += 1
	_commit_lap(pig, dry, "queue", -1, queue_front_pos(q_idx))
	return true


func _try_send_bench(k: int) -> bool:
	if finished or stuck or k < 0 or k >= bench.size():
		return false
	if active_laps >= MAX_CONCURRENT_LAPS:
		_toast("Max 4 balls rolling!")
		_invalid_feedback()
		return false
	var pig: Dictionary = bench[k]
	if bool(pig.get("in_flight", false)):
		return false
	var dry := _dry_lap(int(pig["color"]), int(pig["ammo"]))
	var from_pos := bench_slot_center(k)
	bench.remove_at(k)
	taps += 1
	_commit_lap(pig, dry, "bench", k, from_pos)
	return true


func _commit_lap(pig: Dictionary, dry: Dictionary, _source: String, _bench_idx: int, from_pos: Vector2) -> void:
	var res: Dictionary = dry["res"]
	var hits: Array = res["hits"]
	cells_colors = dry["colors"]
	cells_hp = dry["hp"]
	# Commit all destroyed pixels immediately so concurrent laps see the new board.
	for h in hits:
		if bool(h["destroyed"]):
			cells_alive -= 1
	_refresh_progress()
	# A ball that hits nothing leaves the stage even if it had ammo left.
	var left := int(res["ammo_left"]) if not hits.is_empty() else 0
	var bench_pig: Dictionary = {}
	if left > 0:
		bench_pig = {"color": int(pig["color"]), "ammo": left, "in_flight": true, "uid": lap_uid}
		lap_uid += 1
		bench.append(bench_pig)
	active_laps += 1
	busy = true
	_sync_shooters()
	_animate_lap(pig, res, left, from_pos, bench_pig)


func _track_point(t: float) -> Vector2:
	# Point on the rounded board rail; t in [0, 1) goes clockwise from bottom center.
	var rect: Rect2 = TRACK_RECT
	var r: float = TRACK_RADIUS
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var cx := x + w * 0.5
	var arc := PI * r * 0.5
	var seg_bottom_left := cx - (x + r)
	var seg_side := h - 2.0 * r
	var seg_top := w - 2.0 * r
	var seg_bottom_right := (x + w - r) - cx
	var total := seg_bottom_left + arc + seg_side + arc + seg_top + arc + seg_side + arc + seg_bottom_right
	var d := fposmod(t, 1.0) * total
	if d <= seg_bottom_left:
		return Vector2(cx - d, y + h)
	d -= seg_bottom_left
	if d <= arc:
		var a := PI * 0.5 + (d / arc) * (PI * 0.5)
		return Vector2(x + r, y + h - r) + Vector2(cos(a), sin(a)) * r
	d -= arc
	if d <= seg_side:
		return Vector2(x, y + h - r - d)
	d -= seg_side
	if d <= arc:
		var a := PI + (d / arc) * (PI * 0.5)
		return Vector2(x + r, y + r) + Vector2(cos(a), sin(a)) * r
	d -= arc
	if d <= seg_top:
		return Vector2(x + r + d, y)
	d -= seg_top
	if d <= arc:
		var a := PI * 1.5 + (d / arc) * (PI * 0.5)
		return Vector2(x + w - r, y + r) + Vector2(cos(a), sin(a)) * r
	d -= arc
	if d <= seg_side:
		return Vector2(x + w, y + r + d)
	d -= seg_side
	if d <= arc:
		var a := (d / arc) * (PI * 0.5)
		return Vector2(x + w - r, y + h - r) + Vector2(cos(a), sin(a)) * r
	d -= arc
	return Vector2(x + w - r - d, y + h)


func _track_apply(t: float, node: Node2D, trail: Line2D, shadow: Node2D = null) -> void:
	var p := _track_point(t)
	# Gentle hop + perspective scale sell the 3D roll around the board rail.
	var height_t := clampf((p.y - TRACK_RECT.position.y) / TRACK_RECT.size.y, 0.0, 1.0)
	var scale_f := lerpf(0.94, 1.08, height_t)
	var hop := sin(t * PI) * 10.0
	node.position = p + Vector2(0.0, -hop)
	node.scale = Vector2.ONE * scale_f
	if trail != null:
		trail.add_point(p)
		while trail.get_point_count() > 18:
			trail.remove_point(0)
	if shadow != null:
		shadow.position = p + Vector2(6.0, 42.0)
		shadow.scale = Vector2.ONE * scale_f * (1.0 - 0.10 * hop / 10.0)
		shadow.modulate.a = 1.0 - 0.28 * hop / 10.0


func _animate_lap(pig: Dictionary, res: Dictionary, left: int, from_pos: Vector2, bench_pig: Dictionary) -> void:
	var hex: String = Gen.PALETTE[int(pig["color"])]
	AudioManager.play("send")

	var shadow: Node2D = ShadowView.new()
	shadow.setup(46.0)
	shadow.position = from_pos + Vector2(6.0, 42.0)
	shadow.z_index = 18
	fx_layer.add_child(shadow)

	var temp: PixelShooterView = ShooterView.new()
	temp.setup(hex, int(pig["ammo"]), 46.0)
	temp.position = from_pos
	temp.z_index = 20
	fx_layer.add_child(temp)
	var tw := temp.create_tween()
	tw.tween_property(temp, "position", _track_point(0.0), 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(shadow, "position", _track_point(0.0) + Vector2(6.0, 42.0), 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await tw.finished

	# Fading motion trail behind the ball while it loops the board.
	var trail := Line2D.new()
	trail.width = 34.0
	trail.joint_mode = Line2D.LINE_JOINT_ROUND
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	var trail_col := Color(hex).lightened(0.22)
	trail_col.a = 0.30
	trail.default_color = trail_col
	trail.z_index = 19
	trail.add_point(temp.position)
	fx_layer.add_child(trail)

	var hits: Array = res["hits"]
	var n := hits.size()
	var lap_time := LAP_TIME
	var hit_delay := lap_time * 0.80 / float(maxi(n, 1))
	var bolt_time := clampf(0.09 - 0.003 * float(n), 0.03, 0.09)
	var move_tw := temp.create_tween()
	move_tw.tween_method(_track_apply.bind(temp, trail, shadow), 0.0, 1.0, lap_time).set_trans(Tween.TRANS_LINEAR)

	var remaining := int(pig["ammo"])
	for h in hits:
		await get_tree().create_timer(hit_delay).timeout
		var cell_idx := int(h["cell"])
		var center: Vector2 = block_centers[cell_idx]
		remaining -= 1
		temp.set_ammo(remaining)
		AudioManager.play("shoot", 1.0 + 0.05 * float(remaining % 3), -4.0)
		var bolt: PixelBolt = BoltView.new()
		bolt.setup(hex)
		bolt.position = temp.position
		bolt.z_index = 25
		fx_layer.add_child(bolt)
		var btw := bolt.create_tween()
		btw.tween_property(bolt, "position", center, bolt_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await btw.finished
		bolt.queue_free()
		var view: PixelBlockView = block_views[cell_idx]
		var destroyed := bool(h["destroyed"])
		view.apply_hit(int(h["hp_after"]), destroyed)
		if destroyed:
			AudioManager.play("pop")
			Juice.dust(fx_layer, center, Color(hex).lightened(0.25))
		_refresh_progress()

	# Let the ball finish its lap around the board.
	if move_tw.is_running():
		await move_tw.finished

	var trail_tw := trail.create_tween()
	trail_tw.tween_property(trail, "modulate:a", 0.0, 0.16)
	trail_tw.tween_callback(trail.queue_free)
	var shadow_tw := shadow.create_tween()
	shadow_tw.tween_property(shadow, "modulate:a", 0.0, 0.16)
	shadow_tw.tween_callback(shadow.queue_free)

	if left <= 0:
		AudioManager.play("pop", 0.75, -6.0)
		var out_tw := temp.create_tween().set_parallel(true)
		out_tw.tween_property(temp, "scale", Vector2.ZERO, 0.14)
		out_tw.tween_property(temp, "modulate:a", 0.0, 0.14)
		await out_tw.finished
		temp.queue_free()
	else:
		var target_idx := -1
		for bi in bench.size():
			if is_same(bench[bi], bench_pig):
				target_idx = bi
				break
		if target_idx >= 0:
			var target := bench_slot_center(target_idx)
			var ret_tw := temp.create_tween()
			ret_tw.tween_property(temp, "position", target, 0.20).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
			await ret_tw.finished
			bench_pig["in_flight"] = false
		temp.queue_free()
		AudioManager.play("place", 1.0, -3.0)

	active_laps = maxi(0, active_laps - 1)
	busy = active_laps > 0
	_sync_shooters()
	_refresh_exposure()
	if active_laps == 0:
		if cells_alive <= 0:
			_win()
		else:
			_check_stuck()


# --- stuck / win ------------------------------------------------------------

## A shooter that cannot hit anything may still be launched and leaves the stage;
## the level is only stuck when no shooters remain while pixels are left.
func _check_stuck() -> void:
	if finished or stuck or active_laps > 0 or cells_alive <= 0:
		return
	for qarr in queues:
		if not (qarr as Array).is_empty():
			return
	if not bench.is_empty():
		return
	_set_stuck()


func _set_stuck() -> void:
	if stuck or finished:
		return
	stuck = true
	AudioManager.play("invalid", 0.7)
	var overlay: Control = StuckOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"message": "No shooters left to clear the picture.",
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

	var moves_line := "Moves: %d  -  Par %d" % [taps, par]
	if taps <= par:
		moves_line += "  -  PERFECT!"
	var lines: Array = [moves_line]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {"time_ms": elapsed_ms, "taps": taps, "par": par})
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
		"title": "PICTURE CLEARED!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
