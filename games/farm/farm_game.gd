extends Node2D
## Farm Tycoon controller: real-time tick-driven resource mini-game.
## Chickens lay eggs (burning feed), the player taps eggs into the tray, sells
## them, buys feed/chickens, hires the farmer (auto-collect + restock) and the
## seller (auto-sell), and upgrades the coop for more chickens and tray room.
## Logic lives in FarmRules; this script drives a 100 ms tick accumulator and
## paints the farm.

const Gen := preload("res://games/farm/farm_generator.gd")
const Rules := preload("res://games/farm/farm_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const SceneView := preload("res://games/farm/farm_scene_view.gd")
const ChickenView := preload("res://games/farm/farm_chicken_view.gd")
const EggView := preload("res://games/farm/farm_egg_view.gd")
const WorkerView := preload("res://games/farm/farm_worker_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "farm"
const BOARD := Vector2(1080.0, 1920.0)
const TRAY_CENTER := Vector2(590.0, 1278.0)

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0
var state: Dictionary = {}

var start_ms := 0
var elapsed_ms := 0
var tick_accum_ms := 0.0
var finished := false
var stuck := false
var pending_actions: Array = []

# Test hooks.
var level_override: Dictionary = {}
var test_skip_reload := false
var manual_ticks := false

# Layers & views.
var scene_view: Node2D
var yard_layer: Node2D
var tray_layer: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var hint_label: Label
var coins_label: Label
var feed_label: Label
var coop_label: Label
var tray_label: Label
var sell_btn: Button
var feed_btn: Button
var chicken_btn: Button
var coop_btn: Button
var farmer_btn: Button
var seller_btn: Button
var chicken_views: Array = []
var egg_views: Dictionary = {}
var tray_views: Array = []
var farmer_view: Node2D = null
var seller_view: Node2D = null


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_build_scene()
	_build_views()
	_sync_labels()
	_refresh_buttons()
	start_ms = Time.get_ticks_msec()
	var menu = Menu.new()
	menu.setup(GAME_ID, mode, _on_difficulty_changed)
	add_child(menu)
	if Rules.is_stuck(level, state):
		_set_stuck("The chickens are out of feed and coins!", "Buy feed before spending your last coins.")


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
	state = Rules.new_state(level)
	finished = false
	stuck = false
	pending_actions.clear()
	tick_accum_ms = 0.0
	elapsed_ms = 0


func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1580.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(240.0, 190.0, 600.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	scene_view = SceneView.new()
	scene_view.configure(int(state["coop_level"]), Rules.coop_slots(level, state), Rules.tray_capacity(level, state))
	add_child(scene_view)

	yard_layer = Node2D.new()
	yard_layer.z_index = 5
	add_child(yard_layer)

	tray_layer = Node2D.new()
	tray_layer.z_index = 6
	add_child(tray_layer)

	fx_layer = Node2D.new()
	fx_layer.z_index = 30
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_layer.add_child(Style.make_title("FARM TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Tap eggs to collect, then tap SELL")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0)
	ui_layer.add_child(coins_label)
	feed_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0)
	ui_layer.add_child(feed_label)
	coop_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0)
	ui_layer.add_child(coop_label)

	tray_label = Ui.label("", 27, Style.TEXT_SOFT)
	tray_label.position = Vector2(74.0, 1214.0)
	tray_label.size = Vector2(150.0, 128.0)
	tray_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui_layer.add_child(tray_label)

	sell_btn = _make_btn("SELL", Ui.ACCENT, Vector2(80.0, 1392.0), Color("#14204d"), _on_sell_pressed)
	feed_btn = _make_btn("BUY FEED", Color("#3a4788"), Vector2(560.0, 1392.0), Color("#ffffff"), _on_feed_pressed)
	chicken_btn = _make_btn("BUY CHICKEN", Color("#2f6fd0"), Vector2(80.0, 1532.0), Color("#ffffff"), _on_chicken_pressed)
	coop_btn = _make_btn("UPGRADE COOP", Color("#2f8f5b"), Vector2(560.0, 1532.0), Color("#ffffff"), _on_coop_pressed)
	farmer_btn = _make_btn("HIRE FARMER", Color("#3f7ad8"), Vector2(80.0, 1672.0), Color("#ffffff"), _on_farmer_pressed)
	seller_btn = _make_btn("HIRE SELLER", Color("#7a4fd0"), Vector2(560.0, 1672.0), Color("#ffffff"), _on_seller_pressed)


func _stat_label(pos: Vector2, width: float) -> Label:
	var l := Ui.label("", 40, Color("#ffffff"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = Vector2(width, 84.0)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	return l


func _make_btn(text: String, bg: Color, pos: Vector2, text_color: Color, cb: Callable) -> Button:
	var b := Ui.button(text, bg, text_color, 30)
	b.custom_minimum_size = Vector2(440.0, 112.0)
	b.position = pos
	b.size = Vector2(440.0, 112.0)
	b.pressed.connect(cb)
	ui_layer.add_child(b)
	return b


func _build_views() -> void:
	chicken_views.clear()
	egg_views.clear()
	tray_views.clear()
	farmer_view = null
	seller_view = null
	var total := int(state["chickens"])
	while chicken_views.size() < total:
		_spawn_chicken(chicken_views.size())
	_relayout_chickens()
	for cv in chicken_views:
		if cv != null and is_instance_valid(cv):
			cv.appear()
	# Initial tray/ground views if a custom level starts with them.
	_sync_static_views()


func _sync_static_views() -> void:
	for slot_v in (state["ground"] as Array):
		var slot := int(slot_v)
		if not egg_views.has(slot):
			_spawn_ground_egg(slot, false)
	while tray_views.size() < int(state["tray"]):
		_spawn_tray_egg(tray_views.size())
	if bool(state["farmer_hired"]) and farmer_view == null:
		_spawn_worker("farmer", false)
	if bool(state["seller_hired"]) and seller_view == null:
		_spawn_worker("seller", false)


# --- simulation clock ------------------------------------------------------

func _process(delta: float) -> void:
	if finished or stuck:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)
	if manual_ticks:
		return
	tick_accum_ms += delta * 1000.0
	var tick_ms := float(int(level["tick_ms"]))
	var guard := 0
	while tick_accum_ms >= tick_ms and not finished and not stuck and guard < 8:
		tick_accum_ms -= tick_ms
		_advance_tick()
		guard += 1


func _advance_tick() -> void:
	if finished or stuck:
		return
	var prev := {
		"chickens": int(state["chickens"]),
		"ground": (state["ground"] as Array).duplicate(),
		"tray": int(state["tray"]),
		"coop_level": int(state["coop_level"]),
		"farmer": bool(state["farmer_hired"]),
		"seller": bool(state["seller_hired"]),
		"eggs_sold": int(state["eggs_sold"]),
		"eggs_laid": int(state["eggs_laid"]),
		"bags": int(state["feed_bags_bought"]),
	}
	var acts := pending_actions.duplicate()
	pending_actions.clear()
	Rules.step(level, state, acts)
	_sync_views(prev)
	_sync_labels()
	_refresh_buttons()
	if Rules.is_won(level, state):
		_win()
	elif Rules.is_stuck(level, state):
		_set_stuck("The chickens are out of feed and coins!", "Buy feed before spending your last coins.")


# --- actions / input -------------------------------------------------------

func _queue_action(action: String, arg: int = 0) -> bool:
	if finished or stuck:
		return false
	var probe := Rules.clone_state(state)
	for p in pending_actions:
		Rules.apply_action(level, probe, str(p[0]), int(p[1]))
	if not Rules.apply_action(level, probe, action, arg):
		AudioManager.play("invalid", 1.0, -6.0)
		return false
	pending_actions.append([action, arg])
	AudioManager.play("click", 1.0, -10.0)
	_refresh_buttons()
	return true


func _on_sell_pressed() -> void:
	_queue_action("sell")


func _on_feed_pressed() -> void:
	_queue_action("buy_feed")


func _on_chicken_pressed() -> void:
	_queue_action("buy_chicken")


func _on_coop_pressed() -> void:
	_queue_action("upgrade_coop")


func _on_farmer_pressed() -> void:
	_queue_action("hire_farmer")


func _on_seller_pressed() -> void:
	_queue_action("hire_seller")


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
	if finished or stuck:
		return
	for slot_v in (state["ground"] as Array):
		var slot := int(slot_v)
		if screen_pos.distance_to(scene_view.nest_center(slot)) <= 70.0:
			_queue_action("collect", slot)
			return


# --- view sync -------------------------------------------------------------

func _sync_views(prev: Dictionary) -> void:
	var total_chickens := int(state["chickens"])
	if total_chickens != int(prev["chickens"]):
		while chicken_views.size() < total_chickens:
			_spawn_chicken(chicken_views.size())
		_relayout_chickens()
		for i in range(int(prev["chickens"]), total_chickens):
			if i < chicken_views.size():
				var cv = chicken_views[i]
				if cv != null and is_instance_valid(cv):
					cv.appear()
					Juice.dust(fx_layer, scene_view.chicken_anchor(i, total_chickens), Color("#fff1b8"))
	if bool(state["farmer_hired"]) and not bool(prev["farmer"]):
		_spawn_worker("farmer", true)
	if bool(state["seller_hired"]) and not bool(prev["seller"]):
		_spawn_worker("seller", true)
	if int(state["coop_level"]) > int(prev["coop_level"]):
		scene_view.configure(int(state["coop_level"]), Rules.coop_slots(level, state), Rules.tray_capacity(level, state))
		_relayout_chickens()
		_relayout_eggs(current_ground_slots())
		_relayout_tray()
		Juice.dust(fx_layer, scene_view.barn_center(), Color("#ffd76a"))
		AudioManager.play("unlock", 0.9, -4.0)

	# Newly laid eggs.
	var ground: Array = state["ground"]
	var laid_before := int(prev["eggs_laid"])
	var spawn_i := 0
	for slot_v in ground:
		var slot := int(slot_v)
		if egg_views.has(slot):
			continue
		_spawn_ground_egg(slot, true)
		var n := chicken_views.size()
		if n > 0:
			var ci: int = (laid_before + spawn_i) % n
			var cv = chicken_views[ci]
			if cv != null and is_instance_valid(cv):
				cv.hop()
		spawn_i += 1
	# Eggs collected off the ground.
	var removed: Array = []
	for slot_v in egg_views.keys():
		if not ground.has(slot_v):
			removed.append(slot_v)
	for slot_v in removed:
		var view = egg_views[slot_v]
		egg_views.erase(slot_v)
		if view != null and is_instance_valid(view):
			_fly_egg_to_tray(view)
	# Tray changes (sold or added).
	var tray_n := int(state["tray"])
	if tray_n < tray_views.size():
		var sold_eggs := int(state["eggs_sold"]) - int(prev["eggs_sold"])
		_clear_tray(sold_eggs)
	while tray_views.size() < tray_n:
		_spawn_tray_egg(tray_views.size())
	# Feed restock feedback.
	var bags_now := int(state["feed_bags_bought"])
	if bags_now > int(prev["bags"]):
		_punch_label(feed_label)
		AudioManager.play("place", 1.15, -8.0)


func _spawn_chicken(i: int) -> void:
	var cv = ChickenView.new()
	cv.setup(94.0)
	cv.place(scene_view.chicken_anchor(i, maxi(1, int(state["chickens"]))))
	yard_layer.add_child(cv)
	chicken_views.append(cv)


func _relayout_chickens() -> void:
	var total := maxi(1, int(state["chickens"]))
	for i in chicken_views.size():
		var cv = chicken_views[i]
		if cv != null and is_instance_valid(cv):
			cv.place(scene_view.chicken_anchor(i, total))


func _spawn_worker(kind: String, animate: bool) -> void:
	var wv = WorkerView.new()
	wv.setup(kind, 118.0 if kind == "farmer" else 112.0)
	wv.position = scene_view.worker_anchor(kind)
	yard_layer.add_child(wv)
	if kind == "farmer":
		farmer_view = wv
	else:
		seller_view = wv
	if animate:
		wv.appear()
		Juice.dust(fx_layer, wv.position + Vector2(0.0, 10.0), Color("#fff1b8"))
		AudioManager.play("unlock", 1.05, -4.0)
	else:
		wv.modulate.a = 1.0


func _spawn_ground_egg(slot: int, animate: bool) -> void:
	if egg_views.has(slot):
		return
	var ev = EggView.new()
	ev.setup(42.0)
	ev.position = scene_view.nest_center(slot)
	yard_layer.add_child(ev)
	egg_views[slot] = ev
	if animate:
		ev.scale = Vector2(0.2, 0.2)
		var tw = ev.create_tween()
		tw.tween_property(ev, "scale", Vector2(1.16, 1.16), 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(ev, "scale", Vector2.ONE, 0.08)
		AudioManager.play("pop", 1.18, -10.0)


func current_ground_slots() -> Array:
	var out: Array = []
	for slot_v in (state["ground"] as Array):
		out.append(int(slot_v))
	return out


func _relayout_eggs(slots: Array) -> void:
	for slot_v in slots:
		var slot := int(slot_v)
		if egg_views.has(slot):
			var ev = egg_views[slot]
			if ev != null and is_instance_valid(ev):
				ev.position = scene_view.nest_center(slot)


func _fly_egg_to_tray(view: Node2D) -> void:
	var from_pos: Vector2 = view.position
	var target: Vector2 = TRAY_CENTER
	var mid := (from_pos + target) * 0.5 + Vector2(0.0, -74.0)
	var tw: Tween = view.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(view):
			return
		view.position = from_pos.lerp(mid, t).lerp(mid.lerp(target, t), t)
		view.scale = Vector2.ONE * (1.0 - 0.2 * t)
	, 0.0, 1.0, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(view, "modulate:a", 0.0, 0.06)
	tw.tween_callback(view.queue_free)
	AudioManager.play("send", 1.05, -12.0)


func _spawn_tray_egg(i: int) -> void:
	var ev = EggView.new()
	ev.setup(40.0)
	ev.position = scene_view.tray_center(i)
	tray_layer.add_child(ev)
	ev.scale = Vector2(0.3, 0.3)
	var tw = ev.create_tween()
	tw.tween_property(ev, "scale", Vector2.ONE, 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tray_views.append(ev)


func _relayout_tray() -> void:
	for i in tray_views.size():
		var ev = tray_views[i]
		if ev != null and is_instance_valid(ev):
			ev.position = scene_view.tray_center(i)


func _clear_tray(sold_eggs: int) -> void:
	for v in tray_views:
		if v == null or not is_instance_valid(v):
			continue
		var tw: Tween = v.create_tween()
		tw.set_parallel(true)
		tw.tween_property(v, "position", (v as Node2D).position + Vector2(0.0, -46.0), 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(v, "scale", Vector2(0.3, 0.3), 0.16)
		tw.tween_property(v, "modulate:a", 0.0, 0.16)
		tw.chain().tween_callback(v.queue_free)
	tray_views.clear()
	if sold_eggs > 0:
		var coins := sold_eggs * int(level["egg_value"])
		_float_text("+%d" % coins, TRAY_CENTER + Vector2(0.0, -76.0), Color("#ffe15a"))
		_punch_label(coins_label)
		AudioManager.play("box_full", 1.1, -6.0)


func _float_text(text: String, pos: Vector2, color: Color) -> void:
	var l := Ui.label(text, 46, color)
	l.position = pos - Vector2(160.0, 24.0)
	l.size = Vector2(320.0, 52.0)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	ui_layer.add_child(l)
	var tw: Tween = l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position", l.position + Vector2(0.0, -78.0), 0.65).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.65).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(l.queue_free)


func _punch_label(label: Label) -> void:
	if label == null:
		return
	var base := Color.WHITE
	label.modulate = Color("#ffe15a")
	var tw: Tween = label.create_tween()
	tw.tween_property(label, "modulate", base, 0.28)


# --- labels / buttons ------------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % int(state["money"])
	feed_label.text = "%d" % int(state["feed"])
	coop_label.text = "LV %d/%d" % [int(state["coop_level"]), Rules.coop_upgrade_count(level)]
	progress_label.text = "Earned %d / %d" % [int(state["earned"]), int(level["goal_coins"])]
	tray_label.text = "TRAY\n%d / %d" % [int(state["tray"]), Rules.tray_capacity(level, state)]
	_update_hint()
	var hungry := int(state["feed"]) <= 0 and int(state["chickens"]) > 0
	for cv in chicken_views:
		if cv != null and is_instance_valid(cv):
			cv.set_hungry(hungry)


func _update_hint() -> void:
	var text := "Tap eggs to collect, then tap SELL"
	if int(state["eggs_sold"]) > 0:
		text = "Buy chickens, feed and the farmer to automate"
	if bool(state["farmer_hired"]):
		text = "The farmer collects eggs and restocks feed"
	if bool(state["seller_hired"]):
		text = "The seller empties the tray automatically"
	if int(state["coop_level"]) >= Rules.coop_upgrade_count(level) and Rules.coop_upgrade_count(level) > 0:
		text = "Fully upgraded! Reach the coin goal as fast as you can"
	hint_label.text = text


func _set_btn(btn: Button, text: String, enabled: bool) -> void:
	if btn == null:
		return
	btn.text = text
	btn.disabled = not enabled
	btn.modulate = Color(1, 1, 1, 1) if enabled else Color(0.60, 0.64, 0.78, 0.88)


func _refresh_buttons() -> void:
	var probe := Rules.clone_state(state)
	for p in pending_actions:
		Rules.apply_action(level, probe, str(p[0]), int(p[1]))
	var active := not finished and not stuck
	var money := int(probe["money"])
	var tray := int(probe["tray"])
	_set_btn(sell_btn, "SELL x%d" % tray if tray > 0 else "SELL", active and tray > 0)
	var feed_cost := int(level["feed_bag_cost"])
	_set_btn(feed_btn, "BUY FEED %d" % feed_cost, active and money >= feed_cost)
	var ccost := Rules.next_chicken_cost(level, probe)
	if ccost < 0:
		_set_btn(chicken_btn, "COOP FULL", false)
	else:
		_set_btn(chicken_btn, "BUY CHICKEN %d" % ccost, active and money >= ccost)
	var ucost := Rules.next_coop_upgrade_cost(level, probe)
	if ucost < 0:
		_set_btn(coop_btn, "COOP MAX", false)
	else:
		_set_btn(coop_btn, "UPGRADE COOP %d" % ucost, active and money >= ucost)
	if bool(probe["farmer_hired"]):
		_set_btn(farmer_btn, "FARMER HIRED", false)
	else:
		var fcost := int(level["farmer_cost"])
		_set_btn(farmer_btn, "HIRE FARMER %d" % fcost, active and money >= fcost)
	if bool(probe["seller_hired"]):
		_set_btn(seller_btn, "SELLER HIRED", false)
	else:
		var scost := int(level["seller_cost"])
		_set_btn(seller_btn, "HIRE SELLER %d" % scost, active and money >= scost)


# --- end states ------------------------------------------------------------

func _set_stuck(message: String = "The chickens are out of feed and coins!", hint: String = "Buy feed before spending your last coins.") -> void:
	if stuck or finished:
		return
	stuck = true
	pending_actions.clear()
	AudioManager.play("invalid", 0.7)
	_refresh_buttons()
	var overlay: Control = StuckOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"message": message,
		"hint": hint,
	})
	ui_layer.add_child(overlay)


func _win() -> void:
	if finished or stuck:
		return
	finished = true
	elapsed_ms = maxi(1, Time.get_ticks_msec() - start_ms)
	time_label.text = Ui.format_time(elapsed_ms)
	AudioManager.play("win")
	Juice.confetti(fx_layer)

	var lines: Array = ["%d coins earned  -  %d chickens  -  Coop LV %d" % [
		int(state["earned"]), int(state["chickens"]), int(state["coop_level"])]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"coop_level": int(state["coop_level"]),
			"chickens": int(state["chickens"]),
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
		"title": "FARM COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
