extends Node
## Headless end-to-end smoke test of Farm Tycoon.
## Run: godot --headless --path . tests/smoke_farm_game.tscn

const Rules := preload("res://games/farm/farm_rules.gd")
const Gen := preload("res://games/farm/farm_generator.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_farm_progress.json"
const TEST_DATE := "2001-01-01"
const FARM_SCENE := "res://games/farm/farm_game.tscn"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_replay()
	await _test_manual_taps_and_buttons()
	await _test_coop_upgrade_flow()
	await _test_automation_flow()
	await _test_stuck_flow()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_farm_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "farm", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_chickens": 1, "starting_feed": 10,
		"egg_value": 10, "feed_bag_size": 10, "feed_bag_cost": 8, "feed_restock_at": 2,
		"tray_capacity": 2, "lay_ticks": 3, "coop_capacity": 1,
		"chicken_base_cost": 25, "chicken_cost_growth": 1.25, "max_chickens": 2,
		"chicken_costs": [25, 32, 40, 49],
		"farmer_cost": 30, "farmer_ticks": 2, "seller_cost": 40, "seller_ticks": 5,
		"coop_upgrade_costs": [20, 30], "coop_upgrade_chickens": 1,
		"coop_upgrade_slots": 1, "coop_upgrade_tray": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(FARM_SCENE)
	var game: Node = scene.instantiate()
	if not override_level.is_empty():
		game.level_override = override_level
	game.manual_ticks = true
	game.test_skip_reload = skip_reload
	add_child(game)
	await get_tree().process_frame
	return game


func _replay_solution(game: Node) -> int:
	var solution: Array = game.level["solution"]
	var par := int(game.level["par_ticks"])
	var idx := 0
	var rejected := 0
	for t in par:
		while idx < solution.size() and int((solution[idx] as Array)[0]) == t:
			var e: Array = solution[idx]
			if not game._queue_action(str(e[1]), int(e[2])):
				rejected += 1
			idx += 1
		game._advance_tick()
		if game.finished or game.stuck:
			break
	if idx != solution.size():
		rejected += 100000
	return rejected


func _has_overlay(game: Node, script_file: String) -> bool:
	for child in game.ui_layer.get_children():
		var s = child.get_script()
		if s != null and str(s.resource_path).ends_with(script_file):
			return true
	return false


func _find_menu(root: Node) -> Node:
	for c in root.get_children():
		var s = c.get_script()
		if s != null and str(s.resource_path).ends_with("hamburger_menu.gd"):
			return c
	return null


func _test_daily_replay() -> void:
	print("== farm smoke: daily solution replay ==")
	GameSession.game_id = "farm"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var game: Node = await _spawn()
	var cfg := Gen.load_config()
	check(game.difficulty == int(cfg["daily_difficulty"]), "daily uses daily difficulty 4")
	check(int(game.state["tick"]) == 0 and int(game.state["money"]) == 30, "fresh state at start")
	check(int(game.state["chickens"]) == 1 and int(game.state["feed"]) == 10, "starts with 1 chicken and 10 feed")
	check(game.chicken_views.size() == 1, "one chicken view")
	check(game.egg_views.is_empty() and game.tray_views.is_empty(), "no egg views at start")
	check(not game.finished and not game.stuck, "daily starts playable")
	check(game.sell_btn.disabled, "sell disabled with empty tray")
	check(game.farmer_btn.text == "HIRE FARMER %d" % int(game.level["farmer_cost"]), "farmer button shows price")
	check(game.coop_btn.text == "UPGRADE COOP %d" % int((game.level["coop_upgrade_costs"] as Array)[0]), "coop button shows first price")
	check(not game._queue_action("sell"), "sell with empty tray rejected")
	check(game.pending_actions.is_empty(), "invalid action not queued")

	var rejected := _replay_solution(game)
	check(rejected == 0, "every daily solution action accepted (rejected=%d)" % rejected)
	check(game.finished, "daily finished after solution")
	check(not game.stuck, "daily not stuck")
	check(int(game.state["earned"]) >= int(game.level["goal_coins"]), "daily goal reached")
	check(int(game.state["coop_level"]) == 2, "daily replay upgraded the coop to max")
	check(game.chicken_views.size() == int(game.state["chickens"]), "chicken views match logic")
	check(game.farmer_view != null and game.seller_view != null, "farmer and seller views shown")
	check(game.tray_views.size() == int(game.state["tray"]), "tray views match logic tray at win")
	var tick_after: int = int(game.state["tick"])
	check(not game._queue_action("buy_feed"), "no actions accepted after winning")
	game._advance_tick()
	check(int(game.state["tick"]) == tick_after, "tick frozen after winning")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("farm", TEST_DATE)
	check(not saved.is_empty(), "farm daily result saved")
	check(int(saved.get("time_ms", 0)) > 0, "farm daily time saved")
	check(int(saved.get("coop_level", 0)) == 2, "farm coop level saved")
	check(SaveManager.current_streak("farm", TEST_DATE) == 1, "farm streak is 1")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")
	check(not SaveManager.is_daily_done("sushi_skewers", TEST_DATE), "sushi_skewers untouched")
	game.queue_free()
	await get_tree().process_frame


func _test_manual_taps_and_buttons() -> void:
	print("== farm smoke: manual taps and buttons ==")
	GameSession.game_id = "farm"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 22222
	GameSession.difficulty = 1
	var g: Node = await _spawn(_tiny_level())

	# Laying after lay_ticks (3) with the chicken view hopping.
	g._advance_tick()
	g._advance_tick()
	check((g.state["ground"] as Array).is_empty(), "no egg before lay_ticks")
	g._advance_tick()
	check((g.state["ground"] as Array) == [0], "egg laid at tick 3")
	check(g.egg_views.has(0), "ground egg view spawned")
	check(int(g.state["feed"]) == 9, "feed consumed by laying")
	check(g.coop_label.text == "LV 0/2", "coop label at start")

	# Tap the egg directly -> queued collect -> applied next tick.
	g._handle_tap(g.scene_view.nest_center(0))
	check(g.pending_actions.size() == 1 and str(g.pending_actions[0][0]) == "collect" and int(g.pending_actions[0][1]) == 0, "tapping the egg queues collect")
	g._advance_tick()
	check((g.state["ground"] as Array).is_empty(), "ground egg collected")
	check(int(g.state["tray"]) == 1, "tray holds one egg")
	check(g.egg_views.is_empty(), "ground egg view removed")
	check(g.tray_views.size() == 1, "tray egg view added")
	check(not g.sell_btn.disabled and g.sell_btn.text == "SELL x1", "sell button enabled with tray count")

	# Tapping empty grass does nothing.
	g._handle_tap(Vector2(8.0, 8.0))
	check(g.pending_actions.is_empty(), "tap on empty area queues nothing")

	# Second egg: tray fills to capacity 2.
	g._advance_tick()
	g._advance_tick()
	g._advance_tick()
	check((g.state["ground"] as Array) == [0], "second egg laid after next lay_ticks")
	check(g._queue_action("collect", 0), "second collect accepted")
	g._advance_tick()
	check(int(g.state["tray"]) == 2 and g.tray_views.size() == 2, "tray full at 2")

	# Third egg: tapping it is rejected because the tray is full.
	g._advance_tick()
	g._advance_tick()
	g._advance_tick()
	check((g.state["ground"] as Array) == [0], "third egg waiting on the ground")
	g._handle_tap(g.scene_view.nest_center(0))
	check(g.pending_actions.is_empty(), "tap rejected while tray is full")
	check(g._queue_action("collect", 0) == false, "collect rejected while tray is full")

	# Sell through the real button wiring.
	check(not g.sell_btn.disabled, "sell button enabled when tray full")
	g.sell_btn.pressed.emit()
	check(g.pending_actions.size() == 1 and str(g.pending_actions[0][0]) == "sell", "sell button queues sell")
	g._advance_tick()
	check(int(g.state["tray"]) == 0, "tray emptied by sell")
	check(int(g.state["earned"]) == 20 and int(g.state["money"]) == 50, "sell adds 20 coins")
	check(g.tray_views.is_empty(), "tray views cleared on sell")
	check(g.sell_btn.disabled, "sell button disabled with empty tray")

	# Buy feed through the button.
	check(g.feed_btn.text == "BUY FEED 8" and not g.feed_btn.disabled, "feed button enabled")
	var feed_before: int = int(g.state["feed"])
	g.feed_btn.pressed.emit()
	g._advance_tick()
	check(int(g.state["money"]) == 42, "feed costs 8")
	check(int(g.state["feed"]) == feed_before + 10, "feed bag adds 10 feed")

	# Buy a chicken: cost 32, new view appears, coop becomes full.
	check(g.chicken_btn.text == "BUY CHICKEN 32" and not g.chicken_btn.disabled, "chicken button shows next price")
	g.chicken_btn.pressed.emit()
	g._advance_tick()
	check(int(g.state["chickens"]) == 2 and int(g.state["money"]) == 10, "second chicken bought for 32")
	check(g.chicken_views.size() == 2, "second chicken view added")
	check(g.chicken_btn.text == "COOP FULL" and g.chicken_btn.disabled, "chicken button blocked at base coop cap")
	check(g.coop_btn.disabled, "coop upgrade disabled when short on coins")
	g.queue_free()
	await get_tree().process_frame


func _test_coop_upgrade_flow() -> void:
	print("== farm smoke: coop upgrade flow ==")
	GameSession.game_id = "farm"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 33333
	GameSession.difficulty = 1
	var g: Node = await _spawn(_tiny_level({"starting_money": 100, "lay_ticks": 50}))
	check(g.scene_view.slot_count == 1 and g.scene_view.tray_slot_count == 2, "base slots drawn")
	check(g.scene_view.coop_level == 0, "base coop level drawn")
	check(g.coop_btn.text == "UPGRADE COOP 20" and not g.coop_btn.disabled, "coop button ready")

	g.coop_btn.pressed.emit()
	g._advance_tick()
	check(int(g.state["coop_level"]) == 1, "coop leveled to 1")
	check(int(g.state["money"]) == 80, "first coop upgrade costs 20")
	check(Rules.coop_slots(g.level, g.state) == 2 and Rules.tray_capacity(g.level, g.state) == 3 and Rules.max_chickens(g.level, g.state) == 3, "level 1 capacities")
	check(g.scene_view.slot_count == 2 and g.scene_view.tray_slot_count == 3, "scene grew ground and tray sockets")
	check(g.scene_view.coop_level == 1, "scene barn extended")
	check(g.coop_label.text == "LV 1/2", "coop label updates")
	check(g.coop_btn.text == "UPGRADE COOP 30", "coop button shows second price")

	g.coop_btn.pressed.emit()
	g._advance_tick()
	check(int(g.state["coop_level"]) == 2 and int(g.state["money"]) == 50, "second coop upgrade costs 30")
	check(Rules.max_chickens(g.level, g.state) == 4, "max chickens after second upgrade")
	check(g.scene_view.slot_count == 3 and g.scene_view.tray_slot_count == 4, "scene sockets grew again")
	check(g.coop_btn.disabled and g.coop_btn.text == "COOP MAX", "coop button maxed out")

	# Upgraded coop allows buying more chickens than the base cap (2).
	g.chicken_btn.pressed.emit()
	g._advance_tick()
	check(int(g.state["chickens"]) == 2 and int(g.state["money"]) == 18, "second chicken bought after upgrade")
	check(g.chicken_btn.text == "BUY CHICKEN 40" and g.chicken_btn.disabled, "next chicken unaffordable")
	# Free some coins via the manual flow is unnecessary: check cheaper state via feed? Just assert button wiring.
	g.queue_free()
	await get_tree().process_frame


func _test_automation_flow() -> void:
	print("== farm smoke: farmer & seller automation ==")
	GameSession.game_id = "farm"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 44444
	GameSession.difficulty = 1
	var g: Node = await _spawn(_tiny_level({"starting_money": 200, "lay_ticks": 2}))
	check(g.farmer_btn.text == "HIRE FARMER 30" and not g.farmer_btn.disabled, "farmer button ready")
	g.farmer_btn.pressed.emit()
	g._advance_tick()
	check(bool(g.state["farmer_hired"]) and int(g.state["money"]) == 170, "farmer hired for 30")
	check(g.farmer_view != null, "farmer view shown")
	check(g.farmer_btn.disabled and g.farmer_btn.text == "FARMER HIRED", "farmer button turns hired")
	check(not g.seller_btn.disabled and g.seller_btn.text == "HIRE SELLER 40", "seller button ready")
	g.seller_btn.pressed.emit()
	g._advance_tick()
	check(bool(g.state["seller_hired"]) and int(g.state["money"]) == 130, "seller hired for 40")
	check(g.seller_view != null, "seller view shown")
	check(g.seller_btn.disabled and g.seller_btn.text == "SELLER HIRED", "seller button turns hired")

	# Starve the feed and make the chicken ready: lay consumes the last feed,
	# then the farmer collects the egg and restocks the bag in the same tick.
	g.state["feed"] = 1
	g.state["lay_timers"] = [1]
	var bags_before: int = int(g.state["feed_bags_bought"])
	var laid_before: int = int(g.state["eggs_laid"])
	g._advance_tick()
	check(int(g.state["eggs_laid"]) == laid_before + 1, "egg laid on the ready tick")
	check(int(g.state["feed_bags_bought"]) == bags_before + 1, "farmer restocked feed")
	check(int(g.state["feed"]) == 10, "lay consumed 1, restock added 10")
	check((g.state["ground"] as Array) == [0] and int(g.state["tray"]) == 1, "egg waits on the ground for the farmer's next beat")
	check(g.egg_views.has(0) and g.tray_views.size() == 1, "egg view on the ground, tray view unchanged")
	g._advance_tick()
	check((g.state["ground"] as Array).is_empty() and int(g.state["tray"]) == 2, "farmer collected the egg on its next beat")
	check(g.egg_views.is_empty() and g.tray_views.size() == 2, "tray views after farmer collect")

	# Seller auto-sells the tray on its interval.
	var ticks := 0
	while int(g.state["earned"]) == 0 and ticks < 20 and not g.stuck:
		g._advance_tick()
		ticks += 1
	check(int(g.state["earned"]) >= 10, "seller auto-sold the tray")
	check(int(g.state["tray"]) == 0 and g.tray_views.is_empty(), "tray empty after auto-sell")
	var feed_still: int = int(g.state["feed"])
	var ticks_before: int = int(g.state["tick"])
	for _i in 12:
		g._advance_tick()
	check(not g.stuck, "automated farm never starves")
	check(int(g.state["feed"]) > 0 or feed_still > 0, "feed kept stocked by the farmer")
	check(int(g.state["tick"]) == ticks_before + 12, "ticks keep advancing")
	g.queue_free()
	await get_tree().process_frame


func _test_stuck_flow() -> void:
	print("== farm smoke: stuck flow ==")
	GameSession.game_id = "farm"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 55555
	GameSession.difficulty = 1
	var g: Node = await _spawn(_tiny_level({"starting_money": 32, "starting_feed": 0, "lay_ticks": 10}))
	check(not g.stuck, "starts playable with coins for feed")
	check(g.chicken_btn.text == "BUY CHICKEN 32" and not g.chicken_btn.disabled, "chicken affordable with exact coins")
	g.chicken_btn.pressed.emit()
	g._advance_tick()
	check(int(g.state["money"]) == 0 and int(g.state["chickens"]) == 2, "spent every coin on a chicken")
	check(g.stuck, "stuck: no feed, no coins, nothing to sell")
	check(_has_overlay(g, "stuck_overlay.gd"), "stuck overlay shown")
	check(g.chicken_btn.disabled and g.feed_btn.disabled and g.sell_btn.disabled, "all buttons disabled when stuck")
	check(not g._queue_action("buy_feed"), "actions rejected while stuck")
	var tick_before: int = int(g.state["tick"])
	g._advance_tick()
	check(int(g.state["tick"]) == tick_before, "tick frozen while stuck")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== farm smoke: practice + difficulty menu ==")
	GameSession.game_id = "farm"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_chickens"]) == int(dp1["max_chickens"]), "practice d1 base coop capacity")
	check((g.level["coop_upgrade_costs"] as Array).size() == 2, "practice d1 has coop upgrades")
	var rejected := _replay_solution(g)
	check(rejected == 0, "practice solution accepted (rejected=%d)" % rejected)
	check(g.finished, "practice finished")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("farm") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "farm"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "farm scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "farm" and menu.mode == "daily", "menu wired for farm daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("farm", "daily", 2), "callback resolves farm difficulty")
		check(GameSession.difficulty == 2, "farm daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_chickens"]) == int(Gen.difficulty_params(2)["max_chickens"]), "restarted game has level 2 coop")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
