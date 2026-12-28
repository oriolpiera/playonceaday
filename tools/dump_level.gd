extends SceneTree
## Print a Bolt Sort level as JSON.
## Usage:
##   godot --headless --path . -s tools/dump_level.gd -- --date 2026-12-28
##   godot --headless --path . -s tools/dump_level.gd -- --seed 42 --difficulty 3

const Gen := preload("res://games/bolt_sort/level_generator.gd")
const Daily := preload("res://core/daily_seed.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var date := ""
	var seed_value := -1
	var difficulty := -1
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a == "--date" and i + 1 < args.size():
			date = args[i + 1]
			i += 2
		elif a == "--seed" and i + 1 < args.size():
			seed_value = int(args[i + 1])
			i += 2
		elif a == "--difficulty" and i + 1 < args.size():
			difficulty = int(args[i + 1])
			i += 2
		else:
			i += 1

	if date != "":
		seed_value = Daily.for_date("bolt_sort", date)
		if difficulty < 0:
			difficulty = int(Gen.load_config()["daily_difficulty"])
	if seed_value < 0:
		printerr("Usage: --date YYYY-MM-DD | --seed N [--difficulty 1..6]")
		quit(2)
		return
	if difficulty < 0:
		difficulty = 1

	var level := Gen.generate(seed_value, difficulty)
	print(JSON.stringify(level, "  "))
	quit(0)
