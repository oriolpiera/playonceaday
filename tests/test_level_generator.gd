extends SceneTree
## Headless test suite for the Bolt Sort generator, validator and daily seed.
## Run: godot --headless --path . -s tests/test_level_generator.gd

const Gen := preload("res://games/bolt_sort/level_generator.gd")
const Validator := preload("res://games/bolt_sort/level_validator.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 200

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_determinism()
	test_daily_seed()
	test_sweep()
	test_json_roundtrip()
	test_invariants_detailed()
	var ms := Time.get_ticks_msec() - t0
	print("\n%d checks, %d failures, %d ms" % [_checks, _failures, ms])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func test_determinism() -> void:
	print("== determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty must yield identical level (seed=%d d=%d)" % [s, d])
	# different seeds should (practically always) differ
	var x := JSON.stringify(Gen.generate(111, 3))
	var y := JSON.stringify(Gen.generate(112, 3))
	check(x != y, "different seeds should yield different levels")
	# different difficulty yields different params
	var l1 := Gen.generate(999, 1)
	var l6 := Gen.generate(999, 6)
	check(int(l1["screws"].size()) == 9, "difficulty 1 -> 9 screws")
	check(int(l6["screws"].size()) == 30, "difficulty 6 -> 30 screws")
	check(l1["boxes"].size() == 3, "difficulty 1 -> 3 boxes")
	check(l6["boxes"].size() == 10, "difficulty 6 -> 10 boxes")
	check(int(l1["open_boxes"]) == 3, "difficulty 1 opens all 3 boxes (tutorial)")
	check(int(l6["open_boxes"]) == 5, "difficulty 6 opens 5 of 10 boxes")
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var cfg: Dictionary = Gen.difficulty_params(d)
		check(int(lvl["open_boxes"]) == int(cfg["open_boxes"]), "open_boxes matches config at d=%d" % d)
		check(int(lvl["open_boxes"]) <= (lvl["boxes"] as Array).size(), "open_boxes <= boxes at d=%d" % d)
	# difficulty clamped
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_daily_seed() -> void:
	print("== daily seed ==")
	var dates := ["2026-12-28", "2026-12-29", "2027-01-01", "2026-02-28", "2026-03-01"]
	for ds in dates:
		var a: int = Daily.for_date("bolt_sort", ds)
		var b: int = Daily.for_date("bolt_sort", ds)
		check(a == b, "daily seed stable for %s" % ds)
		check(a >= 0 and a <= 0x7fffffff, "daily seed in int32 positive range for %s" % ds)
	check(Daily.for_date("bolt_sort", "2026-12-28") != Daily.for_date("bolt_sort", "2026-12-29"), "consecutive dates differ")
	check(Daily.for_date("bolt_sort", "2026-12-28") != Daily.for_date("pipe_rotate", "2026-12-28"), "games get different seeds for the same date")
	check(Daily.today_string().length() == 10 and Daily.today_string().count("-") == 2, "today_string format YYYY-MM-DD")
	# lock the exact value so a future Godot upgrade cannot silently change daily puzzles
	var locked := Daily.for_date("bolt_sort", "2026-12-28")
	check(locked == 912738216, "locked daily seed for 2026-12-28 changed: %d" % locked)


func test_sweep() -> void:
	print("== sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var min_screws := 999
		var max_screws := 0
		var min_plates := 999
		var max_plates := 0
		for i in SEEDS_PER_DIFFICULTY:
			var seed_value: int = i * 7919 + d * 104729 + 1
			var level: Dictionary = Gen.generate(seed_value, d)
			var res: Dictionary = Validator.validate(level)
			if not res["ok"]:
				bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d errors=%s" % [seed_value, d, str(res["errors"])])
			min_screws = mini(min_screws, level["screws"].size())
			max_screws = maxi(max_screws, level["screws"].size())
			min_plates = mini(min_plates, level["plates"].size())
			max_plates = maxi(max_plates, level["plates"].size())
		check(bad == 0, "difficulty %d: all %d seeds valid (got %d bad)" % [d, SEEDS_PER_DIFFICULTY, bad])
		print("  d=%d  screws=%d  plates=%d..%d  invalid=%d  %d ms" % [d, min_screws, min_plates, max_plates, bad, Time.get_ticks_msec() - t0])


func test_json_roundtrip() -> void:
	print("== json roundtrip ==")
	for d in range(1, 7):
		for i in 10:
			var level := Gen.generate(7000 + i + d * 100, d)
			var text := JSON.stringify(level)
			var parsed: Variant = JSON.parse_string(text)
			check(parsed is Dictionary, "parsed JSON is dictionary")
			if parsed is Dictionary:
				var res := Validator.validate(parsed)
				check(res["ok"], "JSON-parsed level validates (d=%d seed=%d): %s" % [d, 7000 + i + d * 100, str(res["errors"])])
				# Godot parses JSON numbers as floats (1 -> 1.0), so compare after a second parse
				var twice: Variant = JSON.parse_string(JSON.stringify(parsed))
				check(twice is Dictionary and JSON.stringify(twice) == JSON.stringify(parsed), "JSON serialization stable after first parse (d=%d)" % d)


func test_invariants_detailed() -> void:
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	var cap := int(Gen.load_config()["capacity"])
	var exp_colors: int = int(dp["colors"])
	print("== invariants (daily difficulty %d, 100 dates) ==" % daily_d)
	var plates_hist := {}
	for i in 100:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var level := Gen.generate(Daily.for_date("bolt_sort", dt), daily_d)
		check(level["screws"].size() == exp_colors * cap, "daily has %d screws (%s)" % [exp_colors * cap, dt])
		check(level["boxes"].size() == exp_colors, "daily has %d boxes (%s)" % [exp_colors, dt])
		check(int(level["open_boxes"]) == int(dp["open_boxes"]), "daily opens configured boxes (%s)" % dt)
		var plates: int = level["plates"].size()
		plates_hist[plates] = int(plates_hist.get(plates, 0)) + 1
		check(plates >= int(dp["plates_base"]) and plates <= int(dp["plates_base"]) + int(dp["plates_jitter"]), "daily plates in configured range (%s got %d)" % [dt, plates])
		check(Validator.validate(level)["ok"], "daily level valid (%s)" % dt)
	print("  daily plates histogram: %s" % str(plates_hist))
