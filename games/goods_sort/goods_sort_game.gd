extends Node2D
## Goods Sort controller: shelves with limited capacity; tap the exposed item of
## a shelf, then tap a destination shelf with room. Three identical goods on a
## shelf pop with a bounce and rising chime.

const Gen := preload("res://games/goods_sort/goods_generator.gd")
const Rules := preload("res://games/goods_sort/goods_rules.gd")
const Solver := preload("res://games/goods_sort/goods_solver.gd")
const Daily := preload("res://core/daily_seed.gd")
const ItemView := preload("res://games/goods_sort/goods_item_view.gd")
const ShelfView := preload("res://games/goods_sort/goods_shelf_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://games/goods_sort/goods_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "goods_sort"
const BOARD := Vector2(1080.0, 1920.0)

# Shelf layout (root coordinates).
const SHELF_X := 66.0
const SHELF_W := 948.0
const SHELF_AREA_TOP := 300.0
const SHELF_AREA_H := 1510.0
const SHELF_GAP := 16.0
const SHELF_MAX_H := 230.0
const SHELF_PAD_X := 18.0
const ITEM_TOP_MARGIN := 12.0
const LIP_H := 30.0
const LIP_BOTTOM_MARGIN := 8.0

const DEAD_END_NODE_LIMIT := 12000
const DEAD_END_DEPTH_LIMIT := 64

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0
var shelf_count := 6
var capacity := 5
var item_kinds := 5
var shuffle_depth := 3
var triple_count := 9
var total_goods := 0
var goods_left := 0
var moves := 0
var clears_done := 0
var selected_shelf := -1

# logic state
var shelves_logic: Array = []
var start_ms := 0
var elapsed_ms := 0
var busy := false
var finished := false
var stuck := false
var level_override: Dictionary = {}  # test hook
var test_skip_reload := false  # test hook (avoid reloading the smoke scene)

# views
var shelf_layer: Node2D
var items_layer: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var shelf_views: Array = []
var item_views: Array = []
var shelf_rects: Array[Rect2] = []
var shelf_ys: Array[float] = []
var shelf_h := 200.0
var slot_w := 180.0
var item_size := 120.0
var item_center_y_local := 0.0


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
	if not Rules.all_empty(shelves_logic) and not Rules.has_any_move(shelves_logic, capacity):
		_set_stuck("No shelf has room for another item.", "Try a different order.")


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
	shelves_logic = Rules.clone_shelves(level["shelves"])
	shelf_count = shelves_logic.size()
	capacity = int(level.get("shelf_capacity", 4))
	item_kinds = int(level.get("item_kinds", 1))
	shuffle_depth = int(level.get("shuffle_depth", 0))
	total_goods = Rules.goods_count(shelves_logic)
	goods_left = total_goods
	triple_count = int(level.get("triple_count", total_goods / 3))
	moves = 0
	clears_done = 0
	selected_shelf = -1


func _build_scene() -> void:
	_layout_shelves()

	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1580.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(330.0, 190.0, 420.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	shelf_layer = Node2D.new()
	add_child(shelf_layer)
	items_layer = Node2D.new()
	items_layer.z_index = 5
	add_child(items_layer)
	fx_layer = Node2D.new()
	fx_layer.z_index = 30
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var title_label: Label = Style.make_title("GOODS SORT")
	title_label.add_theme_color_override("font_outline_color", Color("#084237"))
	title_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.16, 0.13, 0.42))
	title_label.add_theme_constant_override("shadow_offset_y", 4)
	ui_layer.add_child(title_label)
	var mode_label: Label = Style.make_mode("DAILY" if mode == "daily" else "PRACTICE")
	mode_label.add_theme_color_override("font_color", Color("#0d5d4e"))
	ui_layer.add_child(mode_label)
	time_label = Style.make_time("00:00")
	time_label.add_theme_color_override("font_outline_color", Color("#0b4035"))
	time_label.add_theme_color_override("font_shadow_color", Color(0.03, 0.18, 0.14, 0.45))
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	progress_label.add_theme_color_override("font_color", Color("#145c4b"))
	progress_label.add_theme_color_override("font_outline_color", Color("#fffdf5"))
	ui_layer.add_child(progress_label)
	var hint_label: Label = Style.make_hint("Tap a shelf to pick its front item, then tap a shelf with room")
	hint_label.add_theme_color_override("font_color", Color("#fffaf0"))
	hint_label.add_theme_color_override("font_outline_color", Color("#0b4035"))
	hint_label.add_theme_constant_override("outline_size", 6)
	ui_layer.add_child(hint_label)


func _layout_shelves() -> void:
	var count := maxi(1, shelf_count)
	shelf_h = minf(SHELF_MAX_H, (SHELF_AREA_H - SHELF_GAP * float(count - 1)) / float(count))
	shelf_h = maxf(shelf_h, 120.0)
	var total_h := shelf_h * float(count) + SHELF_GAP * float(count - 1)
	var start_y := SHELF_AREA_TOP + (SHELF_AREA_H - total_h) * 0.5
	slot_w = (SHELF_W - SHELF_PAD_X * 2.0) / float(maxi(1, capacity))
	var item_area_h := shelf_h - ITEM_TOP_MARGIN - LIP_H - LIP_BOTTOM_MARGIN - 6.0
	item_size = minf(slot_w * 0.86, item_area_h * 0.86)
	item_center_y_local = ITEM_TOP_MARGIN + item_area_h * 0.5
	shelf_ys.clear()
	shelf_rects.clear()
	for i in count:
		var y := start_y + float(i) * (shelf_h + SHELF_GAP)
		shelf_ys.append(y)
		shelf_rects.append(Rect2(SHELF_X, y, SHELF_W, shelf_h))


func _build_board() -> void:
	shelf_views.clear()
	for i in shelf_count:
		var view = ShelfView.new()
		var local_centers: Array[Vector2] = []
		for c in capacity:
			local_centers.append(Vector2(SHELF_PAD_X + (float(c) + 0.5) * slot_w, item_center_y_local))
		view.setup(SHELF_W, shelf_h, capacity, item_size, local_centers, i)
		view.position = Vector2(SHELF_X, shelf_ys[i])
		shelf_layer.add_child(view)
		shelf_views.append(view)

	item_views.clear()
	for i in shelf_count:
		var shelf_views_list: Array = []
		var stack: Array = shelves_logic[i]
		for j in stack.size():
			var kind := int(stack[j])
			var item = ItemView.new()
			item.setup(kind, Gen.PALETTE[posmod(kind, Gen.PALETTE.size())], item_size)
			item.position = item_center(i, j)
			items_layer.add_child(item)
			shelf_views_list.append(item)
		item_views.append(shelf_views_list)


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _refresh_progress() -> void:
	goods_left = Rules.goods_count(shelves_logic)
	progress_label.text = "Goods left: %d / %d" % [goods_left, total_goods]


func item_center(shelf_idx: int, slot_idx: int) -> Vector2:
	return Vector2(
		SHELF_X + SHELF_PAD_X + (float(slot_idx) + 0.5) * slot_w,
		shelf_ys[shelf_idx] + item_center_y_local
	)


func shelf_center(idx: int) -> Vector2:
	var rect: Rect2 = shelf_rects[idx]
	return rect.position + rect.size * 0.5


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


func _shelf_at(screen_pos: Vector2) -> int:
	for i in shelf_rects.size():
		if (shelf_rects[i] as Rect2).has_point(screen_pos):
			return i
	return -1


func _handle_tap(screen_pos: Vector2) -> void:
	if busy or finished or stuck:
		return
	var idx := _shelf_at(screen_pos)
	if idx < 0:
		return
	if selected_shelf < 0:
		if (shelves_logic[idx] as Array).is_empty():
			AudioManager.play("invalid")
			_shake_shelf(idx)
			return
		selected_shelf = idx
		AudioManager.play("click", 1.15, -6.0)
		_refresh_selection_views()
	elif selected_shelf == idx:
		selected_shelf = -1
		AudioManager.play("click", 0.9, -8.0)
		_refresh_selection_views()
	else:
		_try_move(selected_shelf, idx)


func _refresh_selection_views() -> void:
	for i in shelf_views.size():
		var sv = shelf_views[i]
		if sv != null:
			sv.set_selected(i == selected_shelf)
	for i in item_views.size():
		var views: Array = item_views[i]
		for j in views.size():
			var iv = views[j]
			if iv == null:
				continue
			var is_top := j == views.size() - 1
			var is_sel := selected_shelf == i and is_top
			iv.set_selected(is_sel)
			iv.scale = Vector2(1.08, 1.08) if is_sel else Vector2.ONE


func _shake_shelf(idx: int) -> void:
	if idx >= 0 and idx < shelf_views.size():
		var sv = shelf_views[idx]
		if sv != null:
			sv.shake()


# --- gameplay ----------------------------------------------------------------

func _try_move(from_idx: int, to_idx: int) -> bool:
	if busy or finished or stuck:
		return false
	if not Rules.can_move(shelves_logic, from_idx, to_idx, capacity):
		AudioManager.play("invalid")
		if to_idx >= 0 and to_idx < shelf_count:
			_shake_shelf(to_idx)
		return false
	var dest_pre_size: int = (shelves_logic[to_idx] as Array).size()
	var result := Rules.apply_move(shelves_logic, from_idx, to_idx, capacity)
	if not bool(result["ok"]):
		return false
	moves += 1
	goods_left = Rules.goods_count(shelves_logic)
	clears_done += (result["clears"] as Array).size()
	selected_shelf = -1
	_refresh_selection_views()
	busy = true
	_animate_move(from_idx, to_idx, dest_pre_size, result)
	return true


func _animate_move(from_idx: int, to_idx: int, dest_pre_size: int, result: Dictionary) -> void:
	AudioManager.play("send", 1.0 + 0.04 * float(mini(int(result["item"]), 5)), -4.0)
	var from_views: Array = item_views[from_idx]
	var moved_view = from_views.pop_back()
	var from_pos: Vector2 = moved_view.position
	var land_slot := mini(dest_pre_size, capacity - 1)
	var target_pos: Vector2 = item_center(to_idx, land_slot)

	moved_view.z_index = 20
	moved_view.set_selected(false)
	moved_view.scale = Vector2(1.10, 1.10)
	var mid: Vector2 = (from_pos + target_pos) * 0.5 + Vector2(0.0, -86.0)
	var tw: Tween = moved_view.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(t: float) -> void:
		var p: Vector2 = from_pos.lerp(mid, t).lerp(mid.lerp(target_pos, t), t)
		moved_view.position = p
	, 0.0, 1.0, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(moved_view, "scale", Vector2.ONE, 0.18)
	await tw.finished
	moved_view.position = target_pos
	moved_view.z_index = 10

	var dest_views: Array = []
	for v in item_views[to_idx]:
		dest_views.append(v)
	dest_views.append(moved_view)
	item_views[to_idx] = dest_views

	var clears: Array = result["clears"]
	var cascade_idx := 0
	for ev in clears:
		var removed_idxs: Array = (ev["removed"] as Array).duplicate()
		removed_idxs.sort()
		removed_idxs.reverse()
		var popped: Array = []
		for ridx_v in removed_idxs:
			var ridx := int(ridx_v)
			if ridx >= 0 and ridx < dest_views.size():
				popped.append(dest_views[ridx])
				dest_views.remove_at(ridx)
		# Slide the remaining goods back into their compacted slots.
		for j in dest_views.size():
			var rv = dest_views[j]
			if rv != null and is_instance_valid(rv):
				var rtw: Tween = rv.create_tween()
				rtw.tween_property(rv, "position", item_center(to_idx, j), 0.14) \
					.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_animate_pop(popped, to_idx, cascade_idx)
		cascade_idx += 1
		await get_tree().create_timer(0.10).timeout
	item_views[to_idx] = dest_views

	await get_tree().create_timer(0.04).timeout
	busy = false
	_refresh_progress()
	_refresh_selection_views()
	_check_end()


func _animate_pop(popped: Array, shelf_idx: int, cascade_idx: int) -> void:
	AudioManager.play("pop", 1.0 + 0.08 * float(cascade_idx), -5.0)
	AudioManager.play("box_full", 1.0 + 0.12 * float(cascade_idx), -6.0)
	if shelf_idx >= 0 and shelf_idx < shelf_views.size():
		var sv = shelf_views[shelf_idx]
		if sv != null:
			sv.bounce()
	for v in popped:
		if v == null or not is_instance_valid(v):
			continue
		var iv = v
		iv.z_index = 40
		Juice.dust(fx_layer, iv.position, iv.color)
		var tw: Tween = iv.create_tween()
		tw.tween_property(iv, "scale", Vector2(1.30, 1.30), 0.08) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(iv, "scale", Vector2.ZERO, 0.11) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		tw.parallel().tween_property(iv, "modulate:a", 0.0, 0.11)
		tw.tween_callback(iv.queue_free)


func _check_end() -> void:
	if finished or stuck:
		return
	if Rules.all_empty(shelves_logic):
		_win()
		return
	if not Rules.has_any_move(shelves_logic, capacity):
		_set_stuck("No shelf has room for another item.", "Try a different order.")
		return
	var solver := Solver.new()
	var sol: Array = solver.solve(shelves_logic, capacity, DEAD_END_NODE_LIMIT, DEAD_END_DEPTH_LIMIT)
	if sol.is_empty() and not solver.limit_hit:
		_set_stuck("No sequence of moves can clear the shelves.", "Try a different order.")


func _set_stuck(message: String = "No shelf has room for another item.", hint: String = "Try a different order.") -> void:
	if stuck or finished:
		return
	stuck = true
	selected_shelf = -1
	_refresh_selection_views()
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

	var lines: Array = ["%d triples cleared" % triple_count]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"triples": triple_count,
			"goods": total_goods,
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
		"title": "GOODS SORTED!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
