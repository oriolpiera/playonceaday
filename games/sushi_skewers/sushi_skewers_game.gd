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
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "sushi_skewers"
const BOARD := Vector2(1080.0, 1920.0)

const ORDER_Y := 286.0
const ORDER_H := 348.0
const ORDER_AREA_X := 72.0
const ORDER_AREA_W := 936.0
const ORDER_GAP := 16.0
const ORDER_MAX_W := 340.0
const BELT_RECT := Rect2(64.0, 696.0, 952.0, 132.0)
const BELT_PIECE_SIZE := 86.0
const BELT_SLOT_STEP := 148.0
const SKEWER_AREA_TOP := 852.0
const SKEWER_AREA_H := 936.0
const SKEWER_AREA_X := 50.0
const SKEWER_AREA_W := 980.0
const SKEWER_GAP := 14.0
const SKEWER_BASE_Y := 1736.0
const STACK_SPAN := 812.0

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
	belt_capacity = int(level.get("belt_capacity", 5))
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

	# Skewer columns and piece stacking geometry.
	var count := maxi(1, skewer_count)
	col_w = (SKEWER_AREA_W - SKEWER_GAP * float(count - 1)) / float(count)
	var max_stack := 1
	for stack in skewers_logic:
		max_stack = maxi(max_stack, (stack as Array).size())
	step_y = clampf(STACK_SPAN / float(maxi(1, max_stack - 1)), 40.0, 82.0)
	if max_stack <= 1:
		step_y = 82.0
	piece_size = minf(col_w * 0.68, minf(82.0, step_y * 1.16))
	var max_block := (float(max_stack - 1) * step_y + piece_size)
	# Keep the whole stack inside the skewer area even for very tall stacks.
	if max_block > STACK_SPAN + piece_size:
		step_y = (STACK_SPAN - piece_size * 0.5) / float(maxi(1, max_stack - 1))
		step_y = maxf(step_y, 30.0)
		piece_size = minf(col_w * 0.68, minf(82.0, step_y * 1.16))
	for i in count:
		var cx := SKEWER_AREA_X + float(i) * (col_w + SKEWER_GAP)
		skewer_rects.append(Rect2(cx, SKEWER_AREA_TOP, col_w, SKEWER_AREA_H))


func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1568.0)
	backdrop.frame_radius = 58.0
	backdrop.frame_grid = false
	backdrop.tray_rect = BELT_RECT
	backdrop.tray_radius = 42.0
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
	belt_view.setup(BELT_RECT.size)
	belt_view.position = BELT_RECT.position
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
	ui_layer.add_child(Style.make_title("SUSHI SKEWERS"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	ui_layer.add_child(Style.make_hint("Tap a skewer's top piece - a full belt jams the kitchen!"))


func _build_board() -> void:
	# Skewer sticks.
	skewer_views.clear()
	for i in skewer_count:
		var rect: Rect2 = skewer_rects[i]
		var stack_size: int = (skewers_logic[i] as Array).size()
		var top_center_local := (SKEWER_BASE_Y - float(maxi(0, stack_size - 1)) * step_y) - SKEWER_AREA_TOP
		var stick_top := clampf(top_center_local - piece_size * 0.5 - 30.0, 8.0, SKEWER_AREA_H - 80.0)
		var stick_bottom := SKEWER_BASE_Y - SKEWER_AREA_TOP + piece_size * 0.5 + 16.0
		var view = SkewerView.new()
		view.setup(rect.size.x, rect.size.y, stick_top, stick_bottom, i)
		view.position = rect.position
		skewers_layer.add_child(view)
		skewer_views.append(view)

	# Sushi piece views on skewers (bottom -> top).
	piece_views.clear()
	for i in skewer_count:
		var stack: Array = skewers_logic[i]
		var list: Array = []
		for layer in stack.size():
			var piece = IngredientView.new()
			piece.setup(int(stack[layer]), piece_size)
			piece.position = skewer_piece_center(i, layer)
			items_layer.add_child(piece)
			list.append(piece)
		piece_views.append(list)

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
	_sync_order_slots(progress, false)


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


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
	var mid_y := BELT_RECT.position.y + BELT_RECT.size.y * 0.5
	var span := BELT_SLOT_STEP * float(maxi(0, belt_capacity - 1))
	var start_x := BOARD.x * 0.5 - span * 0.5
	return Vector2(start_x + float(slot) * BELT_SLOT_STEP, mid_y)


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
		AudioManager.play("invalid")
		if skewer_idx >= 0 and skewer_idx < skewer_views.size():
			(skewer_views[skewer_idx] as Node2D).call("shake")
		return false
	var old_belt_size := belt_logic.size()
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
	_animate_pick(skewer_idx, moved_view, old_belt_size, result, pre_progress)
	return true


func _animate_pick(
	skewer_idx: int,
	moved_view: Node2D,
	old_belt_size: int,
	result: Dictionary,
	pre_progress: Array
) -> void:
	var kind := int(result["kind"])
	AudioManager.play("click", 1.06 + 0.03 * float(kind), -6.0)
	var anim_belt: Array = belt_piece_views.duplicate()
	anim_belt.append(moved_view)

	# 1. Move the picked piece to its belt slot.
	var start_pos: Vector2 = moved_view.position
	var slot_index := clampi(old_belt_size, 0, maxi(0, belt_capacity - 1))
	var belt_pos := belt_slot_center(slot_index)
	moved_view.z_index = 20
	moved_view.scale = Vector2(1.08, 1.08)
	await _arc_tween(moved_view, start_pos, belt_pos, 88.0, 0.12)
	moved_view.position = belt_pos
	moved_view.scale = Vector2.ONE
	moved_view.z_index = 0

	# 2. Deliver events in order, sliding belt pieces into customer cards.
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
		var target := flying.position
		if target_view != null:
			(target_view as Node2D).call("set_highlighted", false)
			target = (target_view as Node2D).position + (target_view as Node2D).call("cell_center_local", piece_index)
		var from_pos: Vector2 = flying.position
		flying.z_index = 30
		AudioManager.play("send", 1.05 + 0.04 * float(ev_kind), -6.0)
		await _arc_tween(flying, from_pos, target, -70.0, 0.09)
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

	# 3. Compact remaining belt piece views into slots.
	belt_piece_views = anim_belt
	for i in belt_piece_views.size():
		var v = belt_piece_views[i]
		if v != null and is_instance_valid(v):
			v.z_index = 0
			var target_pos := belt_slot_center(i)
			if (v as Node2D).position.distance_to(target_pos) > 1.0:
				var tw: Tween = (v as Node2D).create_tween()
				tw.tween_property(v, "position", target_pos, 0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_sync_order_slots(progress, true)
	await get_tree().create_timer(0.05).timeout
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
