extends Node
## Headless end-to-end smoke test of Sushi Skewers.
## Run: godot --headless --path . tests/smoke_sushi_skewers_game.tscn

const Rules := preload("res://games/sushi_skewers/sushi_rules.gd")
const Gen := preload("res://games/sushi_skewers/sushi_generator.gd")
const IngredientView := preload("res://games/sushi_skewers/sushi_ingredient_view.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_sushi_progress.json"
const TEST_DATE := "2001-01-01"
const SUSHI_SCENE := "res://games/sushi_skewers/sushi_skewers_game.tscn"

var _failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "sushi_skewers"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(SUSHI_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var cfg := Gen.load_config()
	var dp := Gen.difficulty_params(int(cfg["daily_difficulty"]))
	check(game.difficulty == int(cfg["daily_difficulty"]), "daily uses daily difficulty")
	check(game.skewer_count == int(dp["skewer_count"]), "daily has configured skewers")
	check(game.skewer_count == 5, "daily has 5 skewer rows")
	check(game.active_customers == int(dp["active_customers"]), "daily active customers")
	check(game.belt_capacity == int(dp["belt_capacity"]), "daily belt capacity")
	check(game.order_count == int(dp["order_count"]), "daily order count")
	check(game.orders_logic.size() == game.order_count, "logic orders match order_count")
	check(game.skewers_logic.size() == 5, "logic skewers count")
	check(game.skewer_views.size() == 5, "skewer views built")
	check(game.order_views.size() == game.active_customers, "order card views built")
	check(game.piece_views.size() == 5, "piece view lists built")
	check(game.total_pieces == Rules.total_pieces(game.orders_logic), "total pieces counted")
	check(game.total_pieces == int(game.level["total_pieces"]), "level total pieces matches")
	check(game.belt_logic.is_empty() and game.belt_piece_views.is_empty(), "belt starts empty")
	check(game.order_views[0].has_order(), "first customer card shows an order")
	check(game.order_views[0].avatar_r >= 60.0, "customer avatar is big")
	check(game.progress_label.text.contains("Served 0/%d" % game.total_pieces), "progress label shows 0 served")
	for sv in game.piece_views:
		check((sv as Array).size() > 0, "active skewer chunk not empty")
		check((sv as Array).size() <= game.SKEWER_CAPACITY, "active skewer chunk limited to capacity")
		check((sv as Array).size() <= 5, "skewers restock at five big pieces")
	# Orders ask for one ingredient kind per customer.
	for recipe in game.orders_logic:
		var kinds_seen := {}
		for kind_v in recipe:
			kinds_seen[int(kind_v)] = true
		check(kinds_seen.size() == 1, "customer order has a single kind")
	# Per-skewer visual refill indicator.
	var initial_refills := 0
	for i in game.skewer_count:
		var deeper := maxi(0, (game.skewers_logic[i] as Array).size() - (game.piece_views[i] as Array).size())
		var expected_refills := int(ceil(float(deeper) / float(game.SKEWER_CAPACITY)))
		check(int(game.skewer_views[i].get("refills")) == expected_refills, "skewer %d refill indicator" % i)
		initial_refills += expected_refills
	check(initial_refills > 0, "refill indicators visible on daily board")
	# Belt slots sit on a fixed circle with slot 0 at the bottom entry point.
	var seen_slots := {}
	for i in game.belt_capacity:
		var slot_center: Vector2 = game.belt_slot_center(i)
		check(absf(slot_center.distance_to(game.TABLE_CENTER) - game.TABLE_RING_R) < 0.01, "belt slot %d on ring radius" % i)
		seen_slots[Vector2i(slot_center.round())] = true
	check(seen_slots.size() == game.belt_capacity, "belt slots are distinct around the circle")
	var bottom_slot: Vector2 = game.belt_slot_center(0)
	check(absf(bottom_slot.x - game.TABLE_CENTER.x) < 0.01 and bottom_slot.y > game.TABLE_CENTER.y, "slot 0 is the bottom belt point")
	check(game.belt_capacity == 10, "daily belt holds ten sushi pieces")
	var rot_start: Vector2 = game.belt_slot_center(0)
	await get_tree().create_timer(0.25).timeout
	var rot_end: Vector2 = game.belt_slot_center(0)
	check(rot_start.distance_to(rot_end) < 0.01, "belt slots stay fixed")
	# Fixed departure point just below the requesting customer card.
	var card_rect: Rect2 = game.order_card_rects[0]
	var exit_pt: Vector2 = game.order_exit_point(0)
	var card_bottom := Vector2(card_rect.position.x + card_rect.size.x * 0.5, card_rect.position.y + card_rect.size.y)
	check(exit_pt.distance_to(card_bottom) <= 10.0, "sushi exits near the customer card")
	check(exit_pt == game.order_exit_point(0), "customer exit point is fixed")
	# Vector fallback path still exposes the quantity badge when a sprite is missing.
	var fallback_icon = IngredientView.new()
	fallback_icon.setup(0, 64.0)
	fallback_icon.texture = null
	fallback_icon.set_count_badge(2)
	add_child(fallback_icon)
	await get_tree().process_frame
	check(fallback_icon.texture == null and fallback_icon.count_badge == 2, "vector fallback keeps quantity badge")
	fallback_icon.queue_free()
	await get_tree().process_frame

	# Illegal picks leave the state untouched.
	var before_state := JSON.stringify([game.skewers_logic, game.belt_logic, game.progress])
	check(not game._try_pick(-1), "negative skewer rejected")
	check(not game._try_pick(99), "out-of-range skewer rejected")
	check(JSON.stringify([game.skewers_logic, game.belt_logic, game.progress]) == before_state, "illegal picks are no-ops")
	check(game.picks == 0, "illegal picks do not count")

	# Replay the generated solution to win.
	var solution: Array = game.level["solution"]
	check(solution.size() == game.total_pieces, "daily solution covers every piece")
	for idx_v in solution:
		var idx := int(idx_v)
		check(game._try_pick(idx), "daily solution pick skewer %d accepted" % idx)
		await _wait_idle(game)
	check(game.finished, "daily finished after solution")
	check(game.stuck == false, "daily not stuck")
	check(Rules.all_served(game.orders_logic, game.progress), "all orders served")
	check(Rules.remaining_pieces(game.skewers_logic) == 0, "skewers empty")
	check(game.belt_logic.is_empty() and game.belt_piece_views.is_empty(), "belt empty at win")
	check(game.picks == solution.size(), "pick counter matches solution length")
	check(game.served_count == game.total_pieces and game.orders_served == game.order_count, "served counters complete")
	check(not game._try_pick(0), "pick after finish rejected")

	await get_tree().create_timer(0.8).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("sushi_skewers", TEST_DATE)
	check(not saved.is_empty(), "sushi daily result saved")
	check(int(saved.get("orders", 0)) == game.order_count, "orders saved")
	check(int(saved.get("pieces", 0)) == game.total_pieces, "pieces saved")
	check(SaveManager.current_streak("sushi_skewers", TEST_DATE) == 1, "sushi streak is 1")
	check(not SaveManager.is_daily_done("goods_sort", TEST_DATE), "goods_sort untouched")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")
	game.queue_free()
	await get_tree().process_frame

	# --- tap flow + automatic serving (tiny level) -----------------------------
	GameSession.game_id = "sushi_skewers"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 22222
	GameSession.difficulty = 1
	var tiny_level := {
		"version": 1, "game": "sushi_skewers", "seed": 1, "difficulty": 1,
		"skewer_count": 2, "ingredient_kinds": 2, "active_customers": 2,
		"belt_capacity": 2, "order_count": 2, "min_recipe": 1, "max_recipe": 3,
		"total_pieces": 2, "skewers": [[0], [1]], "orders": [[0], [1]], "solution": [0, 1],
	}
	var game2: Node = scene.instantiate()
	game2.level_override = tiny_level
	add_child(game2)
	await get_tree().process_frame
	check(game2.skewer_count == 2, "tiny level has 2 skewers")
	check(game2.total_pieces == 2, "tiny level has 2 pieces")
	check(game2.order_views[0].has_order(), "tiny order card shown")
	# Tap skewer 0 top (kind 0) -> immediately served to order 0.
	game2._handle_tap(game2.skewer_top_center(0))
	check(game2.busy, "tap starts serving animation")
	await _wait_idle(game2)
	check(game2.progress[0] == 1, "tapped piece served first order slot")
	check(game2.served_count == 1, "served counter is 1")
	check(game2.belt_piece_views.is_empty(), "served piece does not stay on belt")
	check(game2.orders_served == 1, "first order completed")
	check((game2.piece_views[0] as Array).is_empty(), "skewer 0 emptied")
	check(not game2.finished, "game continues after first piece")
	# Tap empty skewer -> invalid, no change.
	check(not game2._try_pick(0), "empty skewer rejected")
	check(game2.picks == 1, "invalid tap does not count as pick")
	# Tap skewer 1 top (kind 1) -> completes order and wins.
	game2._handle_tap(game2.skewer_top_center(1))
	await _wait_idle(game2)
	check(game2.finished, "tiny level finished")
	check(game2.orders_served == 2, "tiny orders served")
	check((game2.piece_views[1] as Array).is_empty(), "skewer 1 emptied")
	await get_tree().create_timer(0.8).timeout
	check(_has_overlay(game2, "win_overlay.gd"), "tiny win overlay shown")
	game2.queue_free()
	await get_tree().process_frame

	# --- blocking piece stays on belt until later order needs it --------------
	var buffer_level := {
		"version": 1, "game": "sushi_skewers", "seed": 2, "difficulty": 1,
		"skewer_count": 2, "ingredient_kinds": 2, "active_customers": 1,
		"belt_capacity": 2, "order_count": 2, "min_recipe": 1, "max_recipe": 3,
		"total_pieces": 2, "skewers": [[0], [1]], "orders": [[0], [1]], "solution": [0, 1],
	}
	var game3: Node = scene.instantiate()
	game3.level_override = buffer_level
	add_child(game3)
	await get_tree().process_frame
	# Order 0 wants 0; tapping skewer 1 (top 1) puts a blocker on the belt.
	check(game3._try_pick(1), "blocker pick accepted")
	await _wait_idle(game3)
	check(game3.progress == [0, 0], "blocker did not serve order 0")
	check(game3.belt_logic == [1], "blocker sits on belt")
	check(game3.belt_piece_views.size() == 1, "belt piece view created")
	var blocker_view = game3.belt_piece_views[0]
	var blocker_start: Vector2 = blocker_view.position
	check(blocker_start.distance_to(game3.belt_slot_center(0)) < 0.5, "new piece enters at fixed bottom point")
	await get_tree().create_timer(0.25).timeout
	check(is_instance_valid(blocker_view) and blocker_view.position.distance_to(blocker_start) < 0.01, "belt piece stays fixed on the belt")
	check(not game3.stuck, "belt not full yet")
	check(game3._try_pick(0), "serving piece accepted")
	await _wait_idle(game3)
	check(game3.progress == [1, 1], "stored piece auto-served second order")
	check(game3.finished, "buffer level finished")
	game3.queue_free()
	await get_tree().process_frame

	# --- stuck flow (full belt) -------------------------------------------------
	var stuck_level := {
		"version": 1, "game": "sushi_skewers", "seed": 3, "difficulty": 1,
		"skewer_count": 3, "ingredient_kinds": 3, "active_customers": 1,
		"belt_capacity": 2, "order_count": 3, "min_recipe": 1, "max_recipe": 4,
		"total_pieces": 5, "skewers": [[1], [2], [0, 0, 0]], "orders": [[0, 0, 0], [1], [2]], "solution": [2, 2, 2, 0, 1],
	}
	var game4: Node = scene.instantiate()
	game4.level_override = stuck_level
	add_child(game4)
	await get_tree().process_frame
	check(game4._try_pick(0), "first blocker pick accepted")
	await _wait_idle(game4)
	check(game4.belt_logic == [1] and not game4.stuck, "one blocker on belt")
	check(game4._try_pick(1), "second blocker pick fills the belt")
	await _wait_idle(game4)
	check(game4.belt_logic.size() == 2, "belt full")
	check(game4.stuck, "full belt with orders left is stuck")
	check(_has_overlay(game4, "stuck_overlay.gd"), "stuck overlay shown")
	check(game4.belt_piece_views[0].position.distance_to(game4.belt_slot_center(1)) < 0.5, "older piece shifts to second belt slot")
	check(game4.belt_piece_views[1].position.distance_to(game4.belt_slot_center(0)) < 0.5, "newest piece stays at bottom entry point")
	# Full-belt rejection is a no-op with a subtle belt pulse.
	game4.stuck = false
	var full_before := JSON.stringify([game4.skewers_logic, game4.belt_logic, game4.progress])
	check(not game4._try_pick(2), "full belt rejects placement")
	check(float(game4.belt_view.get("_deny_time")) > 0.0, "full belt shows subtle denial feedback")
	check(JSON.stringify([game4.skewers_logic, game4.belt_logic, game4.progress]) == full_before, "full belt rejection is a no-op")
	game4.stuck = true
	check(not game4._try_pick(2), "picks rejected while stuck")
	check(game4.progress == [0, 0, 0], "no progress while stuck")
	game4.queue_free()
	await get_tree().process_frame

	# --- practice run -----------------------------------------------------------
	GameSession.game_id = "sushi_skewers"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game5: Node = scene.instantiate()
	add_child(game5)
	await get_tree().process_frame
	var dp1 := Gen.difficulty_params(1)
	check(game5.difficulty == 1, "practice difficulty 1")
	check(game5.order_count == int(dp1["order_count"]), "practice d1 orders")
	check(game5.belt_capacity == int(dp1["belt_capacity"]), "practice d1 belt capacity")
	for idx_v in game5.level["solution"]:
		check(game5._try_pick(int(idx_v)), "practice solution pick accepted")
		await _wait_idle(game5)
	check(game5.finished, "practice finished")
	await get_tree().create_timer(0.8).timeout
	check(_has_overlay(game5, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("sushi_skewers") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")
	game5.queue_free()
	await get_tree().process_frame

	# --- difficulty menu exists and changing it restarts with new level --------
	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "sushi_skewers"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var game6: Node = scene.instantiate()
	game6.test_skip_reload = true
	add_child(game6)
	await get_tree().process_frame
	var menu = _find_menu(game6)
	check(menu != null, "sushi scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "sushi_skewers" and menu.mode == "daily", "menu wired for sushi daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("sushi_skewers", "daily", 2), "callback resolves sushi difficulty")
		check(GameSession.difficulty == 2, "sushi daily override level 2")
	var game7: Node = scene.instantiate()
	add_child(game7)
	await get_tree().process_frame
	check(game7.difficulty == 2, "restarted game uses new difficulty")
	check(game7.order_count == int(Gen.difficulty_params(2)["order_count"]), "restarted game has level 2 orders")
	check(game7.belt_capacity == int(Gen.difficulty_params(2)["belt_capacity"]), "restarted game has level 2 belt")
	game7.queue_free()
	game6.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_sushi_skewers_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _wait_idle(game: Node) -> void:
	await get_tree().process_frame
	while game.busy:
		await get_tree().process_frame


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


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
