extends Node
## Headless end-to-end smoke test of Goods Sort.
## Run: godot --headless --path . tests/smoke_goods_sort_game.tscn

const Rules := preload("res://games/goods_sort/goods_rules.gd")
const Gen := preload("res://games/goods_sort/goods_generator.gd")
const ItemView := preload("res://games/goods_sort/goods_item_view.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_goods_progress.json"
const TEST_DATE := "2001-01-01"
const GOODS_SCENE := "res://games/goods_sort/goods_sort_game.tscn"

var _failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	# --- daily run -----------------------------------------------------------
	GameSession.game_id = "goods_sort"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0

	var scene: PackedScene = load(GOODS_SCENE)
	var game: Node = scene.instantiate()
	add_child(game)
	await get_tree().process_frame

	var cfg := Gen.load_config()
	var dp := Gen.difficulty_params(int(cfg["daily_difficulty"]))
	var exp_shelves: int = int(dp["shelf_count"])
	var exp_capacity: int = int(dp["shelf_capacity"])
	var exp_triples: int = int(dp["triple_count"])
	var exp_goods: int = exp_triples * 3
	check(game.shelf_count == exp_shelves, "daily has %d shelves" % exp_shelves)
	check(game.capacity == exp_capacity, "daily capacity %d" % exp_capacity)
	check(game.triple_count == exp_triples, "daily has %d triples" % exp_triples)
	check(game.total_goods == exp_goods and game.goods_left == exp_goods, "daily has %d goods" % exp_goods)
	check(game.shelves_logic.size() == exp_shelves, "%d logic shelves" % exp_shelves)
	check(game.shelf_views.size() == exp_shelves, "%d shelf views" % exp_shelves)
	check(game.item_views.size() == exp_shelves, "%d item view lists" % exp_shelves)
	check(game.difficulty == int(cfg["daily_difficulty"]), "daily uses daily difficulty")
	check(ResourceLoader.exists("res://assets/goods_sort/supermarket_bg.png"), "supermarket backdrop asset exists")
	for k in 6:
		check(ItemView.sprite_for(k) != null, "goods product sprite %d loads" % k)
	var fallback_item = ItemView.new()
	fallback_item.setup(0, Gen.PALETTE[0], 90.0)
	fallback_item.texture = null
	add_child(fallback_item)
	await get_tree().process_frame
	check(fallback_item.texture == null, "vector fallback item still renders without sprite")
	fallback_item.queue_free()
	await get_tree().process_frame

	var solution: Array = game.level["solution"]
	check(solution.size() > 0, "daily solution present")
	# illegal move is a no-op
	var shelves_before := Rules.clone_shelves(game.shelves_logic)
	var moves_before: int = game.moves
	check(not game._try_move(0, 0), "same-shelf move rejected")
	check(not game._try_move(-1, 0), "negative source rejected")
	check(not game._try_move(0, 99), "out-of-range target rejected")
	check(JSON.stringify(game.shelves_logic) == JSON.stringify(shelves_before), "illegal moves leave shelves unchanged")
	check(game.moves == moves_before, "illegal moves do not count")

	for mv in solution:
		var pair: Array = mv
		var from_idx := int(pair[0])
		var to_idx := int(pair[1])
		check(game._try_move(from_idx, to_idx), "daily solution move %d -> %d accepted" % [from_idx, to_idx])
		await _wait_idle(game)
	check(game.finished, "daily finished after solution")
	check(game.goods_left == 0 and Rules.all_empty(game.shelves_logic), "all goods cleared")
	check(game.moves == solution.size(), "moves match solution length")
	var moves_after_finish: int = game.moves
	check(not game._try_move(0, 1), "move after finish rejected")
	check(game.moves == moves_after_finish, "moves unchanged after finish")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("goods_sort", TEST_DATE)
	check(not saved.is_empty(), "goods daily result saved")
	check(int(saved.get("triples", 0)) == exp_triples, "triples saved")
	check(int(saved.get("goods", 0)) == exp_goods, "goods saved")
	check(SaveManager.current_streak("goods_sort", TEST_DATE) == 1, "goods streak is 1")
	check(not SaveManager.is_daily_done("bolt_sort", TEST_DATE), "bolt_sort untouched")
	check(not SaveManager.is_daily_done("sand_sort", TEST_DATE), "sand_sort untouched")
	game.queue_free()
	await get_tree().process_frame

	# --- triple clear + tap select/cancel + winning tap flow (tiny level) -----
	GameSession.game_id = "goods_sort"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 22222
	GameSession.difficulty = 1
	var tiny_level := {
		"version": 1, "game": "goods_sort", "seed": 1, "difficulty": 1,
		"shelf_count": 4, "shelf_capacity": 4, "item_kinds": 2,
		"shuffle_depth": 0, "triple_count": 2,
		"shelves": [[0, 0], [0], [1, 1], [1]],
		"solution": [[1, 0], [3, 2]],
	}
	var game2: Node = scene.instantiate()
	game2.level_override = tiny_level
	add_child(game2)
	await get_tree().process_frame
	check(game2.goods_left == 6, "tiny level starts with 6 goods")
	# tap shelf 1 to pick its exposed 0, tap same shelf cancels
	game2._handle_tap(game2.shelf_center(1))
	check(game2.selected_shelf == 1, "tap selects shelf")
	check((game2.shelf_views[1] as Node2D).get("selected") == true, "selected shelf highlighted")
	game2._handle_tap(game2.shelf_center(1))
	check(game2.selected_shelf == -1, "tap same shelf cancels selection")
	check((game2.shelf_views[1] as Node2D).get("selected") == false, "selection cleared")
	# pick shelf 1 then tap shelf 0 -> triple clears
	game2._handle_tap(game2.shelf_center(1))
	game2._handle_tap(game2.shelf_center(0))
	await _wait_idle(game2)
	check(game2.moves == 1, "tap move counted")
	check((game2.shelves_logic[0] as Array).is_empty(), "destination shelf emptied by clear")
	check((game2.shelves_logic[1] as Array).is_empty(), "source shelf emptied")
	check(game2.goods_left == 3, "triple clear removes 3 goods")
	check(game2.clears_done == 1, "one triple clear counted")
	check((game2.item_views[0] as Array).is_empty(), "cleared views removed from dest")
	check((game2.item_views[1] as Array).is_empty(), "source views empty")
	check(not game2.finished and not game2.stuck, "still playing after first clear")
	game2.queue_free()
	await get_tree().process_frame

	# --- illegal move to a full shelf is a no-op ------------------------------
	var full_dest_level := {
		"version": 1, "game": "goods_sort", "seed": 2, "difficulty": 1,
		"shelf_count": 3, "shelf_capacity": 3, "item_kinds": 3,
		"shuffle_depth": 0, "triple_count": 1,
		"shelves": [[0, 0, 0], [1, 1, 1], [2]],
		"solution": [],
	}
	var game3: Node = scene.instantiate()
	game3.level_override = full_dest_level
	add_child(game3)
	await get_tree().process_frame
	check(not game3.stuck, "full-destination board is playable")
	var shelves3 := Rules.clone_shelves(game3.shelves_logic)
	check(not game3._try_move(2, 0), "move onto full shelf rejected")
	check(JSON.stringify(game3.shelves_logic) == JSON.stringify(shelves3), "full-shelf rejection keeps shelves")
	check(game3.moves == 0 and game3.goods_left == 7, "full-shelf rejection keeps counters")
	game3.queue_free()
	await get_tree().process_frame

	# --- stuck flow (full board, no legal move) --------------------------------
	var stuck_level := {
		"version": 1, "game": "goods_sort", "seed": 3, "difficulty": 1,
		"shelf_count": 2, "shelf_capacity": 2, "item_kinds": 3,
		"shuffle_depth": 0, "triple_count": 1,
		"shelves": [[0, 1], [2, 0]],
		"solution": [],
	}
	var game4: Node = scene.instantiate()
	game4.level_override = stuck_level
	add_child(game4)
	await get_tree().process_frame
	check(game4.stuck, "stuck detected when no shelf has room")
	check(_has_overlay(game4, "stuck_overlay.gd"), "stuck overlay shown")
	check(not game4._try_move(0, 1), "moves rejected while stuck")
	game4.queue_free()
	await get_tree().process_frame

	# --- practice run ---------------------------------------------------------
	GameSession.game_id = "goods_sort"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var game5: Node = scene.instantiate()
	add_child(game5)
	await get_tree().process_frame
	var dp1 := Gen.difficulty_params(1)
	check(game5.difficulty == 1, "practice difficulty 1")
	check(game5.triple_count == int(dp1["triple_count"]), "practice d1 triples")
	check(game5.total_goods == int(dp1["triple_count"]) * 3, "practice d1 goods count")
	for mv in game5.level["solution"]:
		var pair2: Array = mv
		check(game5._try_move(int(pair2[0]), int(pair2[1])), "practice solution move accepted")
		await _wait_idle(game5)
	check(game5.finished, "practice finished")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(game5, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("goods_sort") > 0, "practice best recorded")
	check(SaveManager.practice_best_time_ms("bolt_sort") == 0, "practice best isolated per game")
	game5.queue_free()
	await get_tree().process_frame

	# --- difficulty menu exists and changing it restarts with new level --------
	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "goods_sort"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var game6: Node = scene.instantiate()
	game6.test_skip_reload = true
	add_child(game6)
	await get_tree().process_frame
	var menu = _find_menu(game6)
	check(menu != null, "goods scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "goods_sort" and menu.mode == "daily", "menu wired for goods daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("goods_sort", "daily", 2), "callback resolves goods difficulty")
		check(GameSession.difficulty == 2, "goods daily override level 2")
	# Simulate the scene reload with the updated GameSession.
	var game7: Node = scene.instantiate()
	add_child(game7)
	await get_tree().process_frame
	check(game7.difficulty == 2, "restarted game uses new difficulty")
	check(game7.shelf_count == int(Gen.difficulty_params(2)["shelf_count"]), "restarted game has level 2 shelves")
	check(game7.triple_count == int(Gen.difficulty_params(2)["triple_count"]), "restarted game has level 2 triples")
	game7.queue_free()
	game6.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_goods_sort_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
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
