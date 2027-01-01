extends Node
## Headless smoke test for the hamburger difficulty menu and override plumbing.
## Run: godot --headless --path . tests/smoke_menu.tscn

const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_menu_progress.json"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()
	check(SaveManager.get_difficulty_override() == 0, "default difficulty override is 0")

	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	await get_tree().process_frame

	var menu = _find_menu(home)
	check(menu != null, "home has hamburger menu")
	check(menu.owns_point(Vector2(1006, 82)), "menu owns hamburger button point")
	check(not menu.owns_point(Vector2(100, 100)), "menu does not own background point")
	var home_scroll = home.get("_scroll")
	check(home_scroll != null and home_scroll.pointer_blocked.is_valid(), "home wires pointer blocker into drag scroll")
	check(home.difficulty_label.text == "Difficulty: Default", "home shows default difficulty (%s)" % home.difficulty_label.text)
	menu.open_drawer()
	check(menu.is_open(), "menu opens")
	await get_tree().create_timer(0.25).timeout
	check(absf(menu._panel.position.x - (1080.0 - 560.0)) < 0.5, "drawer slid in (x=%.1f)" % menu._panel.position.x)

	menu.select_level(4)
	check(SaveManager.get_difficulty_override() == 4, "selecting level 4 saves override")
	check(not menu.is_open(), "menu closes after selecting")
	await get_tree().process_frame
	check(home.difficulty_label.text == "Difficulty: Level 4", "home label updated (%s)" % home.difficulty_label.text)

	SaveManager.data = SaveManager._default_data()
	SaveManager.load_data()
	check(SaveManager.get_difficulty_override() == 4, "override persisted in save file")

	# resolution rules (override / default / clamping)
	check(Registry.resolve_difficulty("pipe_rotate", "daily", 4) == 4, "pipe daily override 4")
	check(Registry.resolve_difficulty("bolt_sort", "daily", 6) == 6, "bolt supports level 6")
	check(Registry.resolve_difficulty("pipe_rotate", "practice", 6) == 5, "pipe clamps level 6 to 5")
	check(Registry.resolve_difficulty("lights_out", "daily", 0) == 4, "lights default daily level 4")
	check(Registry.resolve_difficulty("lights_out", "practice", 0) == 4, "lights default practice level 4")
	check(Registry.resolve_difficulty("bolt_sort", "practice", 0) == 5, "bolt default practice level 5")
	check(Registry.resolve_difficulty("pipe_rotate", "daily", 0) == 4, "pipe default daily level 4")
	check(Registry.resolve_difficulty("pipe_rotate", "practice", 0) == 3, "pipe default practice level 3")
	check(Registry.resolve_difficulty("pixel_pop", "daily", 0) == 4, "pixel default daily level 4")
	check(Registry.resolve_difficulty("sand_sort", "daily", 0) == 4, "sand default daily level 4")
	check(Registry.resolve_difficulty("cube_arrows", "daily", 0) == 4, "cube daily default level 4")
	check(Registry.resolve_difficulty("cube_arrows", "practice", 0) == 3, "cube practice default level 3")
	check(Registry.resolve_difficulty("long_arrows", "daily", 0) == 4, "long arrows daily default level 4")
	check(Registry.resolve_difficulty("long_arrows", "practice", 0) == 3, "long arrows practice default level 3")

	# a daily game controller honours GameSession.difficulty
	GameSession.game_id = "sand_sort"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-01"
	GameSession.difficulty = 1
	GameSession.seed_value = 0
	var sand: Node = load("res://games/sand_sort/sand_sort_game.tscn").instantiate()
	add_child(sand)
	await get_tree().process_frame
	check(sand.difficulty == 1 and sand.total_buckets == 4, "daily with difficulty 1 uses d1 (4 buckets)")
	var sand_menu = _find_menu(sand)
	check(sand_menu != null, "game scene has hamburger menu")
	if sand_menu != null:
		check(not sand_menu.is_confirm_open(), "confirm hidden initially")
		sand_menu.open_drawer()
		check(sand_menu.is_open(), "drawer opens in game")
		sand_menu.handle_back(false)
		check(not sand_menu.is_open(), "back closes open drawer")
		sand_menu.handle_back(false)
		check(sand_menu.is_confirm_open(), "back opens leave confirmation")
		sand_menu.cancel_confirm()
		check(not sand_menu.is_confirm_open(), "cancel closes confirmation")
		sand_menu.request_reset()
		check(sand_menu.is_confirm_open(), "reset asks confirmation")
		sand_menu.handle_back(false)
		check(not sand_menu.is_confirm_open(), "back cancels confirmation")
		sand_menu.request_home()
		check(sand_menu.is_confirm_open(), "home asks confirmation")
		sand_menu.cancel_confirm()
		var accepted := [false]
		sand_menu._ask("TITLE", "MESSAGE", "OK", func() -> void: accepted[0] = true)
		sand_menu.confirm_accept()
		check(accepted[0], "confirm executes callback")
		check(not sand_menu.is_confirm_open(), "confirm closes dialog")
	sand.queue_free()
	await get_tree().process_frame

	# default option restores 0 and refreshes the hub
	menu.select_level(0)
	await get_tree().process_frame
	check(SaveManager.get_difficulty_override() == 0, "Default restores override 0")
	check(home.difficulty_label.text == "Difficulty: Default", "home label back to Default (%s)" % home.difficulty_label.text)

	home.queue_free()
	await get_tree().process_frame
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("smoke_menu: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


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
