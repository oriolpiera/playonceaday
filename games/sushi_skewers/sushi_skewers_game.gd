extends Node2D
## Sushi Skewers controller.
## Five skewers of stacked sushi pieces at the bottom; tap a skewer's top
## piece to place it on the belt. The belt holds at most `belt_capacity`
## pieces: active customers greedily take matching pieces, and a full belt
## with orders left jams the kitchen (stuck).

const Gen := preload("res://games/sushi_skewers/sushi_generator.gd")
const Rules := preload("res://games/sushi_skewers/sushi_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const IngredientView := preload("res://games/sushi_skewers/sushi_ingredient_view.gd")
const SkewerView := preload("res://games/sushi_skewers/sushi_skewer_view.gd")
const OrderView := preload("res://games/sushi_skewers/sushi_order_view.gd")
const BeltView := preload("res://games/sushi_skewers/sushi_belt_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://games/sushi_skewers/sushi_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "sushi_skewers"
const BOARD := Vector2(1080.0, 1920.0)

const ORDER_Y := 272.0
const ORDER_H := 252.0
const ORDER_AREA_X := 72.0
const ORDER_AREA_W := 936.0
const ORDER_GAP := 28.0
const ORDER_MAX_W := 340.0
const TABLE_CENTER := Vector2(540.0, 758.0)
const TABLE_OUTER_R := 226.0
const TABLE_INNER_R := 128.0
const TABLE_RING_R := 178.0
const BELT_PIECE_SIZE := 88.0
const SKEWER_AREA_TOP := 1000.0
const SKEWER_AREA_H := 790.0
const SKEWER_AREA_X := 50.0
const SKEWER_AREA_W := 980.0
const SKEWER_GAP := 14.0
const SKEWER_BASE_Y := 1650.0
const STACK_SPAN := 680.0
const SKEWER_CAPACITY := 5

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0
var skewer_count := 5
var ingredient_kinds := 5
var active_customers := 3
var belt_capacity := 5
var order_count := 10
var total_pieces := 0
var picks := 0

# logic state
var skewers_logic: Array = []
var orders_logic: Array = []
var progress: Array = []
var belt_logic: Array = []
var served_count := 0
var orders_served := 0
var start_ms := 0
var elapsed_ms := 0
var busy := false
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook
var test_skip_reload := false  # test hook

# layout
var col_w := 180.0
var piece_size := 80.0
var step_y := 80.0
var skewer_rects: Array[Rect2] = []
var order_slot_rects: Array[Rect2] = []
var order_card_rects: Array[Rect2] = []
var card_size := Vector2(300.0, ORDER_H)

# views
var belt_layer: Node2D
var skewers_layer: Node2D
var items_layer: Node2D
var orders_layer: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var belt_view: Node2D
var time_label: Label
var progress_label: Label
var skewer_views: Array = []
var piece_views: Array = []
var order_views: Array = []
var belt_piece_views: Array = []


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_layout()
	_build_scene()
	_build_board()
	_refresh_highlights()
	_refresh_progress()
	start_ms = Time.get_ticks_msec()
	var menu = Menu.new()
	menu.setup(GAME_ID, mode, _on_difficulty_changed)
	add_child(menu)
	_check_end()


func _on_difficulty_changed(level_idx: int) -> void:
	GameSession.difficulty = Registry.resolve_difficulty(GAME_ID, mode, level_idx)
	if test_skip_reload:
		return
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
	skewer_count = (level["skewers"] as Array).size()
	ingredient_kinds = int(level.get("ingredient_kinds", 5))
	active_customers = int(level.get("active_customers", 3))
	belt_capacity = int(level.get("belt_capacity", 10))
	order_count = (level["orders"] as Array).size()
	skewers_logic = Rules.clone_skewers(level["skewers"])
	orders_logic = Rules.clone_orders(level["orders"])
	progress = []
	for _i in order_count:
		progress.append(0)
	belt_logic = []
	picks = 0
	total_pieces = Rules.total_pieces(orders_logic)
	served_count = 0
	orders_served = 0


func _layout() -> void:
	# Order card slots.
	skewer_rects.clear()
	order_slot_rects.clear()
	order_card_rects.clear()
	var slots := maxi(1, active_customers)
	var slot_w := (ORDER_AREA_W - ORDER_GAP * float(slots - 1)) / float(slots)
	var card_w := minf(slot_w, ORDER_MAX_W)
	card_size = Vector2(card_w, ORDER_H)
	for i in slots:
		var sx := ORDER_AREA_X + float(i) * (slot_w + ORDER_GAP)
		var slot_rect := Rect2(sx, ORDER_Y, slot_w, ORDER_H)
		order_slot_rects.append(slot_rect)
		order_card_rects.append(Rect2(sx + (slot_w - card_w) * 0.5, ORDER_Y, card_w, ORDER_H))

	# Skewer columns and piece stacking geometry. Each physical skewer holds at
	# most SKEWER_CAPACITY big pieces; deeper columns restock with a fresh skewer.
	var count := maxi(1, skewer_count)
	col_w = (SKEWER_AREA_W - SKEWER_GAP * float(count - 1)) / float(count)
	var max_visible := 1
	for stack in skewers_logic:
		max_visible = maxi(max_visible, mini((stack as Array).size(), SKEWER_CAPACITY))
	piece_size = minf(col_w * 0.74, 136.0)
	step_y = piece_size * 0.90
	if max_visible > 1:
		var fit_step := (STACK_SPAN - piece_size * 0.5) / float(max_visible - 1)
		step_y = minf(step_y, fit_step)
		step_y = maxf(step_y, piece_size * 0.72)
	for i in count:
		var cx := SKEWER_AREA_X + float(i) * (col_w + SKEWER_GAP)
		skewer_rects.append(Rect2(cx, SKEWER_AREA_TOP, col_w, SKEWER_AREA_H))


func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1568.0)
	backdrop.frame_radius = 58.0
	backdrop.frame_grid = false
	backdrop.progress_pill_rect = Rect2(150.0, 186.0, 780.0, 54.0)
	var sockets: Array[Rect2] = []
	for rect in skewer_rects:
		sockets.append(rect.grow(-2.0))
	backdrop.bench_rects = sockets
	backdrop.bench_radius = 34.0
	backdrop.z_index = -100
	add_child(backdrop)

	belt_layer = Node2D.new()
	add_child(belt_layer)
	belt_view = BeltView.new()
	belt_view.setup(TABLE_OUTER_R, TABLE_INNER_R, TABLE_RING_R, belt_capacity, BELT_PIECE_SIZE)
	belt_view.position = TABLE_CENTER
	belt_layer.add_child(belt_view)

	skewers_layer = Node2D.new()
	add_child(skewers_layer)
	items_layer = Node2D.new()
	items_layer.z_index = 5
	add_child(items_layer)
	orders_layer = Node2D.new()
	orders_layer.z_index = 10
	add_child(orders_layer)
	fx_layer = Node2D.new()
	fx_layer.z_index = 30
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	var title_label: Label = Style.make_title("SUSHI SKEWERS")
	title_label.add_theme_color_override("font_outline_color", Color("#4a130c"))
	title_label.add_theme_color_override("font_shadow_color", Color(0.16, 0.05, 0.02, 0.45))
	title_label.add_theme_constant_override("shadow_offset_y", 4)
	ui_layer.add_child(title_label)
	var mode_label: Label = Style.make_mode("DAILY" if mode == "daily" else "PRACTICE")
	mode_label.add_theme_color_override("font_color", Color("#ffedc8"))
	ui_layer.add_child(mode_label)
	time_label = Style.make_time("00:00")
	time_label.add_theme_color_override("font_outline_color", Color("#3c1c0f"))
	time_label.add_theme_color_override("font_shadow_color", Color(0.10, 0.04, 0.02, 0.50))
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	progress_label.add_theme_color_override("font_color", Color("#fff2d8"))
	progress_label.add_theme_color_override("font_outline_color", Color("#3c1c0f"))
	ui_layer.add_child(progress_label)
	var hint_label: Label = Style.make_hint("Tap a skewer's top piece - a full belt jams the kitchen!")
	hint_label.add_theme_color_override("font_color", Color("#fff1d4"))
	hint_label.add_theme_color_override("font_outline_color", Color("#4a2412"))
	hint_label.add_theme_constant_override("outline_size", 6)
	ui_layer.add_child(hint_label)


func _build_board() -> void:
	# Skewer sticks.
	skewer_views.clear()
	for i in skewer_count:
		var rect: Rect2 = skewer_rects[i]
		var stack_size: int = (skewers_logic[i] as Array).size()
		var visible_count := mini(SKEWER_CAPACITY, stack_size)
		var stick_top := _skewer_stick_top(i, visible_count)
		var stick_bottom := SKEWER_BASE_Y - SKEWER_AREA_TOP + piece_size * 0.5 + 16.0
		var view = SkewerView.new()
		view.setup(rect.size.x, rect.size.y, stick_top, stick_bottom, i)
		view.position = rect.position
		skewers_layer.add_child(view)
		skewer_views.append(view)

	# Active sushi chunk per skewer (bottom -> top); deeper pieces wait for a refill.
	piece_views.clear()
	for i in skewer_count:
		piece_views.append([])
		_spawn_skewer_chunk(i, false)

	# Order cards for active customers.
	order_views.clear()
	for i in active_customers:
		var view = OrderView.new()
		view.setup(-1, [], 0, card_size)
		view.set_empty()
		view.position = order_card_rects[i].position
		orders_layer.add_child(view)
		order_views.append(view)
	belt_piece_views = []
	_refresh_refill_indicators()
	_sync_order_slots(progress, false)


func _process(_delta: float) -> void:
	_update_belt_piece_positions()
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _update_belt_piece_positions() -> void:
	var total := belt_piece_views.size()
	for i in total:
		var v = belt_piece_views[i]
		if v == null or not is_instance_valid(v):
			continue
		if bool(v.get("riding_belt")):
			(v as Node2D).position = belt_slot_center(total - 1 - i)


func _skewer_stick_top(skewer_idx: int, visible_count: int) -> float:
	var top_center_local := (SKEWER_BASE_Y - float(maxi(0, visible_count - 1)) * step_y) - SKEWER_AREA_TOP
	var top := top_center_local - piece_size * 0.5 - 30.0
	if visible_count <= 0:
		top = (SKEWER_BASE_Y - SKEWER_AREA_TOP) - piece_size * 0.5 - 12.0
	return clampf(top, 8.0, SKEWER_AREA_H - 80.0)


func _refresh_skewer_stick(skewer_idx: int, visible_count: int) -> void:
	if skewer_idx < 0 or skewer_idx >= skewer_views.size():
		return
	var rect: Rect2 = skewer_rects[skewer_idx]
	var stick_bottom := SKEWER_BASE_Y - SKEWER_AREA_TOP + piece_size * 0.5 + 16.0
	var view = skewer_views[skewer_idx]
	view.call("setup", rect.size.x, rect.size.y, _skewer_stick_top(skewer_idx, visible_count), stick_bottom, skewer_idx)


func _spawn_skewer_chunk(skewer_idx: int, animate_in: bool) -> void:
	var stack: Array = skewers_logic[skewer_idx]
	var remaining := stack.size()
	var count := mini(SKEWER_CAPACITY, remaining)
	var first_index := remaining - count
	var views: Array = []
	var targets: Array[Vector2] = []
	for layer in count:
		var piece = IngredientView.new()
		piece.setup(int(stack[first_index + layer]), piece_size)
		var target := skewer_piece_center(skewer_idx, layer)
		targets.append(target)
		piece.position = target + (Vector2(0.0, 130.0) if animate_in else Vector2.ZERO)
		items_layer.add_child(piece)
		views.append(piece)
	piece_views[skewer_idx] = views
	_refresh_skewer_stick(skewer_idx, count)
	if not animate_in or count <= 0:
		return
	var max_delay := 0.0
	for layer in count:
		var v: Node2D = views[layer]
		var delay := 0.012 * float(layer)
		max_delay = maxf(max_delay, delay)
		var tw := v.create_tween()
		if delay > 0.0:
			tw.tween_interval(delay)
		tw.tween_property(v, "position", targets[layer], 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(max_delay + 0.16).timeout


func _ensure_column_supply(skewer_idx: int) -> void:
	if skewer_idx < 0 or skewer_idx >= piece_views.size():
		return
	var views: Array = piece_views[skewer_idx]
	if not views.is_empty():
		return
	if not (skewers_logic[skewer_idx] as Array).is_empty():
		await _spawn_skewer_chunk(skewer_idx, true)
	else:
		_refresh_skewer_stick(skewer_idx, 0)


func skewer_piece_center(skewer_idx: int, layer_idx: int) -> Vector2:
	var rect: Rect2 = skewer_rects[skewer_idx]
	return Vector2(rect.position.x + rect.size.x * 0.5, SKEWER_BASE_Y - float(layer_idx) * step_y)


func skewer_top_center(skewer_idx: int) -> Vector2:
	if skewer_idx < 0 or skewer_idx >= piece_views.size():
		return Vector2.ZERO
	var views: Array = piece_views[skewer_idx]
	if views.is_empty():
		return skewer_rects[skewer_idx].get_center()
	return (views[views.size() - 1] as Node2D).position


func belt_slot_center(slot: int) -> Vector2:
	if belt_view != null and is_instance_valid(belt_view):
		var local: Vector2 = belt_view.call("slot_local_center", slot)
		return TABLE_CENTER + local
	var slots := maxi(1, belt_capacity)
	var angle := PI * 0.5 + TAU * float(posmod(slot, slots)) / float(slots)
	return TABLE_CENTER + Vector2(cos(angle), sin(angle)) * TABLE_RING_R


func order_exit_point(slot: int) -> Vector2:
	if order_card_rects.is_empty():
		return TABLE_CENTER + Vector2(0.0, -TABLE_RING_R)
	var rect: Rect2 = order_card_rects[clampi(slot, 0, order_card_rects.size() - 1)]
	return Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y + 6.0)


# --- input -------------------------------------------------------------------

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


func _skewer_at(screen_pos: Vector2) -> int:
	for i in skewer_rects.size():
		if (skewer_rects[i] as Rect2).has_point(screen_pos):
			return i
	return -1


func _handle_tap(screen_pos: Vector2) -> void:
	var idx := _skewer_at(screen_pos)
	if idx < 0:
		return
	_try_pick(idx)


# --- views sync --------------------------------------------------------------

func _sync_order_slots(display_progress: Array, animate_new: bool) -> void:
	var active_ids := Rules.active_order_ids(orders_logic, display_progress, active_customers)
	for slot in active_customers:
		var view = order_views[slot]
		if slot < active_ids.size():
			var oid := int(active_ids[slot])
			if not view.has_order() or view.order_id != oid:
				view.setup(oid, orders_logic[oid], int(display_progress[oid]), card_size)
				view.position = order_card_rects[slot].position
				if animate_new:
					view.scale = Vector2(0.86, 0.86)
					var tw: Tween = view.create_tween()
					tw.tween_property(view, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
				else:
					view.scale = Vector2.ONE
			else:
				view.update_progress(int(display_progress[oid]))
		else:
			view.set_empty()


func _refresh_highlights() -> void:
	var needed := {}
	for oid in Rules.active_order_ids(orders_logic, progress, active_customers):
		var need := Rules.next_need(orders_logic, progress, int(oid))
		if need >= 0:
			needed[need] = true
	for i in piece_views.size():
		var views: Array = piece_views[i]
		for j in views.size():
			var v = views[j]
			if v != null and is_instance_valid(v):
				v.set_glow(j == views.size() - 1 and needed.has(Rules.top_kind(skewers_logic, i)))


func _refresh_refill_indicators() -> void:
	for i in skewer_views.size():
		var views_count := (piece_views[i] as Array).size() if i < piece_views.size() else 0
		var total_left := (skewers_logic[i] as Array).size() if i < skewers_logic.size() else 0
		var deeper := maxi(0, total_left - views_count)
		var refills := int(ceil(float(deeper) / float(maxi(1, SKEWER_CAPACITY))))
		(skewer_views[i] as Node).call("set_refills", refills)


func _refresh_progress() -> void:
	served_count = Rules.served_pieces(orders_logic, progress)
	orders_served = Rules.orders_served(orders_logic, progress)
	progress_label.text = "Served %d/%d  -  Orders %d/%d  -  Belt %d/%d" % [
		served_count, total_pieces, orders_served, order_count,
		belt_logic.size(), belt_capacity,
	]


# --- gameplay ----------------------------------------------------------------

func _try_pick(skewer_idx: int) -> bool:
	if busy or finished or stuck:
		return false
	if not Rules.can_pick(skewers_logic, belt_logic, belt_capacity, skewer_idx):
		var stack: Array = skewers_logic[skewer_idx] if skewer_idx >= 0 and skewer_idx < skewers_logic.size() else []
		if not stack.is_empty():
			# Belt is full: do not place anything, only show a very subtle pulse.
			if belt_view != null and is_instance_valid(belt_view):
				belt_view.call("denied_feedback")
			AudioManager.play("invalid", 1.14, -14.0)
		else:
			AudioManager.play("invalid")
			if skewer_idx >= 0 and skewer_idx < skewer_views.size():
				(skewer_views[skewer_idx] as Node2D).call("shake")
		return false
	var pre_progress: Array = progress.duplicate()
	var result := Rules.apply_pick(
		skewers_logic, belt_logic, orders_logic, progress,
		active_customers, belt_capacity, skewer_idx
	)
	if not bool(result["ok"]):
		return false
	picks += 1
	var views: Array = piece_views[skewer_idx]
	var moved_view = views.pop_back()
	if skewer_idx >= 0 and skewer_idx < skewer_views.size():
		(skewer_views[skewer_idx] as Node2D).call("bounce")
	busy = true
	_animate_pick(skewer_idx, moved_view, result, pre_progress)
	return true


func _animate_pick(
	skewer_idx: int,
	moved_view: Node2D,
	result: Dictionary,
	pre_progress: Array
) -> void:
	var kind := int(result["kind"])
	AudioManager.play("click", 1.06 + 0.03 * float(kind), -6.0)
	var anim_belt: Array = belt_piece_views.duplicate()
	var old_total := anim_belt.size()
	anim_belt.append(moved_view)
	moved_view.set("riding_belt", false)

	# 1. Always enter the belt at the fixed bottom point (slot 0); older pieces
	# slide one slot further around the ring to make room.
	for i in old_total:
		var older = anim_belt[i]
		if older == null or not is_instance_valid(older):
			continue
		older.set("riding_belt", false)
		older.z_index = 0
		var shifted_target := belt_slot_center(old_total - i)
		var shift_tw: Tween = (older as Node2D).create_tween()
		shift_tw.tween_property(older, "position", shifted_target, 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		shift_tw.tween_callback(func() -> void:
			if is_instance_valid(older):
				older.set("riding_belt", true)
		)
	var start_pos: Vector2 = moved_view.position
	var belt_pos := belt_slot_center(0)
	moved_view.z_index = 20
	moved_view.scale = Vector2(1.08, 1.08)
	await _arc_tween(moved_view, start_pos, belt_pos, 88.0, 0.12)
	moved_view.position = belt_pos
	moved_view.scale = Vector2.ONE
	moved_view.z_index = 0
	moved_view.set("riding_belt", true)

	# 2. Deliver events in order; each piece leaves through the fixed point
	# directly under the requester's card before hopping into the tray cell.
	var display_progress: Array = pre_progress.duplicate()
	var events: Array = result["events"]
	for ev in events:
		var oid := int(ev["order_id"])
		var piece_index := int(ev["piece_index"])
		var ev_kind := int(ev["kind"])
		var belt_idx := int(ev["belt_index"])
		_sync_order_slots(display_progress, false)
		var flying: Node2D = null
		if belt_idx >= 0 and belt_idx < anim_belt.size():
			flying = anim_belt[belt_idx]
			anim_belt.remove_at(belt_idx)
		var target_view = _order_view_for(oid)
		if flying == null:
			display_progress[oid] = piece_index + 1
			continue
		flying.set("riding_belt", false)
		var target := flying.position
		if target_view != null:
			(target_view as Node2D).call("set_highlighted", false)
			target = (target_view as Node2D).position + (target_view as Node2D).call("cell_center_local", piece_index)
		var from_pos: Vector2 = flying.position
		var exit_pos := order_exit_point(_order_slot_for(oid))
		flying.z_index = 30
		AudioManager.play("send", 1.05 + 0.04 * float(ev_kind), -6.0)
		if from_pos.distance_to(exit_pos) > 1.0:
			var to_exit: Tween = flying.create_tween()
			to_exit.tween_property(flying, "position", exit_pos, 0.055).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			await to_exit.finished
			from_pos = exit_pos
		await _arc_tween(flying, from_pos, target, -54.0, 0.085)
		display_progress[oid] = piece_index + 1
		Juice.dust(fx_layer, target, Color(Gen.PALETTE[posmod(ev_kind, Gen.PALETTE.size())]))
		AudioManager.play("pop", 1.0 + 0.05 * float(piece_index), -5.0)
		var completed: bool = display_progress[oid] >= (orders_logic[oid] as Array).size()
		if target_view != null:
			(target_view as Node2D).call("update_progress", display_progress[oid])
			if completed:
				(target_view as Node2D).call("bounce")
		var out_tw: Tween = flying.create_tween()
		out_tw.set_parallel(true)
		out_tw.tween_property(flying, "scale", Vector2(1.28, 1.28), 0.05)
		out_tw.tween_property(flying, "modulate:a", 0.0, 0.05)
		out_tw.chain().tween_callback(flying.queue_free)
		if completed:
			AudioManager.play("box_full", 1.02, -7.0)
			await get_tree().create_timer(0.05).timeout
			_sync_order_slots(display_progress, true)
		else:
			await get_tree().process_frame

	# 3. Compact remaining belt piece views toward the bottom entry point.
	belt_piece_views = anim_belt
	var final_total := belt_piece_views.size()
	for i in final_total:
		var v = belt_piece_views[i]
		if v != null and is_instance_valid(v):
			v.set("riding_belt", false)
			v.z_index = 0
			var target_pos := belt_slot_center(final_total - 1 - i)
			if (v as Node2D).position.distance_to(target_pos) > 1.0:
				var tw: Tween = (v as Node2D).create_tween()
				tw.tween_property(v, "position", target_pos, 0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
				tw.tween_callback(func() -> void:
					if is_instance_valid(v):
						v.set("riding_belt", true)
				)
			else:
				v.set("riding_belt", true)
	# 4. Restock a fresh skewer when the current one is emptied.
	await _ensure_column_supply(skewer_idx)
	_refresh_refill_indicators()
	_sync_order_slots(progress, true)
	await get_tree().create_timer(0.08).timeout
	for v in belt_piece_views:
		if v != null and is_instance_valid(v):
			v.set("riding_belt", true)
	busy = false
	_refresh_highlights()
	_refresh_progress()
	_check_end()


func _arc_tween(node: Node2D, from_pos: Vector2, to_pos: Vector2, lift: float, duration: float) -> void:
	var mid := (from_pos + to_pos) * 0.5 + Vector2(0.0, -absf(lift))
	var tw: Tween = node.create_tween()
	tw.tween_method(func(t: float) -> void:
		var p: Vector2 = from_pos.lerp(mid, t).lerp(mid.lerp(to_pos, t), t)
		node.position = p
	, 0.0, 1.0, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await tw.finished


func _order_view_for(order_id: int) -> Node:
	for view in order_views:
		if view != null and view.has_order() and view.order_id == order_id:
			return view
	return null


func _order_slot_for(order_id: int) -> int:
	for i in order_views.size():
		var view = order_views[i]
		if view != null and view.has_order() and view.order_id == order_id:
			return i
	return 0


func _check_end() -> void:
	if finished or stuck:
		return
	if Rules.all_served(orders_logic, progress):
		_win()
		return
	if Rules.is_stuck(skewers_logic, orders_logic, progress, belt_logic, belt_capacity):
		var msg := "The belt jammed full before the orders were done."
		if Rules.remaining_pieces(skewers_logic) == 0:
			msg = "The orders need pieces that are no longer on any skewer."
		_set_stuck(msg, "Try a different order of skewers.")


func _set_stuck(message: String = "The belt jammed full.", hint: String = "Try a different order.") -> void:
	if stuck or finished:
		return
	stuck = true
	AudioManager.play("invalid", 0.7)
	var overlay: Control = StuckOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"message": message,
		"hint": hint,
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

	var lines: Array = ["%d orders served  -  %d pieces" % [order_count, total_pieces]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"orders": order_count,
			"pieces": total_pieces,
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

	await get_tree().create_timer(0.35).timeout
	var info := {
		"game_id": GAME_ID,
		"mode": mode,
		"title": "SUSHI SERVED!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
