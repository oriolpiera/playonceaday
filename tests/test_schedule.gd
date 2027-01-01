extends SceneTree
## Headless tests for the shared core: GameRegistry, DailySchedule, DailySeed.

const Registry := preload("res://core/game_registry.gd")
const Schedule := preload("res://core/daily_schedule.gd")
const Daily := preload("res://core/daily_seed.gd")

var _failures := 0
var _checks := 0


func _initialize() -> void:
	print("== registry ==")
	check(Registry.ids() == ["block_jam", "bolt_sort", "cube_arrows", "farm", "goods_sort", "lights_out", "long_arrows", "nonogram", "parking_jam", "pipe_rotate", "pixel_pop", "sand_sort", "sushi_skewers", "water_sort"], "registry ids")
	check(Registry.has_game("bolt_sort") and Registry.has_game("pipe_rotate") and Registry.has_game("lights_out") and Registry.has_game("pixel_pop") and Registry.has_game("sand_sort") and Registry.has_game("cube_arrows") and Registry.has_game("long_arrows") and Registry.has_game("nonogram") and Registry.has_game("parking_jam") and Registry.has_game("water_sort") and Registry.has_game("block_jam") and Registry.has_game("goods_sort") and Registry.has_game("sushi_skewers") and Registry.has_game("farm"), "has_game true")
	check(not Registry.has_game("nope"), "has_game false for unknown")
	for gid in Registry.ids():
		check(ResourceLoader.exists(Registry.scene_path(gid)), "scene exists for %s" % gid)
		check(Registry.image_path(gid) == "res://assets/game_cards/%s.png" % gid, "card image path for %s" % gid)
		check(Registry.image_path(gid) != "" and ResourceLoader.exists(Registry.image_path(gid)), "card image exists for %s" % gid)
		check(Registry.title(gid).length() > 0, "title for %s" % gid)
		check(Registry.practice_difficulty(gid) >= 1, "practice difficulty for %s" % gid)
		var mx: int = Registry.max_difficulty(gid)
		var dd: int = Registry.daily_difficulty(gid)
		check(mx >= 1, "max difficulty for %s" % gid)
		check(dd >= 1 and dd <= mx, "daily difficulty in range for %s" % gid)
		check(Registry.practice_difficulty(gid) <= mx, "practice difficulty in range for %s" % gid)
		check(Registry.resolve_difficulty(gid, "daily", 0) == dd, "resolve daily default for %s" % gid)
		check(Registry.resolve_difficulty(gid, "practice", 0) == Registry.practice_difficulty(gid), "resolve practice default for %s" % gid)
		check(Registry.resolve_difficulty(gid, "daily", 99) == mx, "override clamps to max for %s" % gid)
		check(Registry.resolve_difficulty(gid, "practice", 1) == 1, "override level 1 for %s" % gid)
	check(Registry.global_max_difficulty() == 6, "global max difficulty is 6 (bolt sort)")

	print("== schedule ==")
	var seen := {}
	var prev := ""
	var start := Time.get_unix_time_from_datetime_string("2026-01-01T00:00:00")
	for i in 60:
		var dt: String = Time.get_date_string_from_unix_time(start + i * 86400)
		var gid: String = Schedule.game_for_date(dt)
		check(Registry.has_game(gid), "schedule returns valid game (%s)" % dt)
		check(Schedule.game_for_date(dt) == gid, "schedule stable for %s" % dt)
		seen[gid] = true
		if prev != "":
			check(gid != prev, "schedule rotates consecutive days (%s -> %s)" % [prev, gid])
		prev = gid
		if i == 0:
			print("  first scheduled date %s -> %s" % [dt, gid])
	check(seen.size() == 14, "all fourteen games appear in the rotation")

	print("== seeds ==")
	for dt in ["2026-12-28", "2026-12-29", "2027-01-01"]:
		var seeds := {}
		for gid in Registry.ids():
			seeds[Daily.for_date(gid, dt)] = true
		check(seeds.size() == Registry.ids().size(), "seeds differ per game (%s)" % dt)
		check(Daily.for_date("pipe_rotate", dt) == Daily.for_date("pipe_rotate", dt), "pipe seed stable (%s)" % dt)
	check(Daily.for_date("bolt_sort", "2026-12-28") == 912738216, "bolt locked seed unchanged")
	check(Daily.for_date("pipe_rotate", "2026-12-28") == 934964396, "pipe locked seed unchanged")
	check(Daily.for_date("lights_out", "2026-12-28") == 405155794, "lights locked seed unchanged")
	check(Daily.for_date("pixel_pop", "2026-12-28") == 807847904, "pixel locked seed unchanged")
	check(Daily.for_date("sand_sort", "2026-12-28") == 1201531069, "sand locked seed unchanged")
	check(Daily.for_date("cube_arrows", "2026-12-28") == 2113522156, "cube locked seed unchanged")
	check(Daily.for_date("long_arrows", "2026-12-28") == 323322781, "long arrows locked seed unchanged")
	check(Daily.for_date("nonogram", "2026-12-28") == 2000377009, "nonogram locked seed unchanged")
	check(Daily.for_date("parking_jam", "2026-12-28") == 1618949491, "parking jam locked seed unchanged")
	check(Daily.for_date("water_sort", "2026-12-28") == 485296186, "water sort locked seed unchanged")
	check(Daily.for_date("block_jam", "2026-12-28") == 978541906, "block jam locked seed unchanged")
	check(Daily.for_date("goods_sort", "2026-12-28") == 1723968019, "goods sort locked seed unchanged")
	check(Daily.for_date("sushi_skewers", "2026-12-28") == 87333951, "sushi skewers locked seed unchanged")
	check(Daily.for_date("farm", "2026-12-28") == 1903674646, "farm locked seed unchanged")

	print("\n%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
