extends SceneTree
## Headless tests for the shared core: GameRegistry, DailySchedule, DailySeed.

const Registry := preload("res://core/game_registry.gd")
const Schedule := preload("res://core/daily_schedule.gd")
const Daily := preload("res://core/daily_seed.gd")

var _failures := 0
var _checks := 0


func _initialize() -> void:
	print("== registry ==")
	check(Registry.ids() == ["bolt_sort", "pipe_rotate"], "registry ids")
	check(Registry.has_game("bolt_sort") and Registry.has_game("pipe_rotate"), "has_game true")
	check(not Registry.has_game("nope"), "has_game false for unknown")
	for gid in Registry.ids():
		check(ResourceLoader.exists(Registry.scene_path(gid)), "scene exists for %s" % gid)
		check(Registry.title(gid).length() > 0, "title for %s" % gid)
		check(Registry.practice_difficulty(gid) >= 1, "practice difficulty for %s" % gid)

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
	check(seen.size() == 2, "both games appear in the rotation")

	print("== seeds ==")
	for dt in ["2026-12-28", "2026-12-29", "2027-01-01"]:
		check(Daily.for_date("bolt_sort", dt) != Daily.for_date("pipe_rotate", dt), "seeds differ per game (%s)" % dt)
		check(Daily.for_date("pipe_rotate", dt) == Daily.for_date("pipe_rotate", dt), "pipe seed stable (%s)" % dt)
	check(Daily.for_date("bolt_sort", "2026-12-28") == 912738216, "bolt locked seed unchanged")

	print("\n%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
