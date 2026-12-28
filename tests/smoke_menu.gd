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
	check(_find_menu(sand) != null, "game scene has hamburger menu")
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
