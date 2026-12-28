extends SceneTree
## Headless tests for Pipe Rotate generator + validator.
## Run: godot --headless --path . -s tests/test_pipe_generator.gd

const Gen := preload("res://games/pipe_rotate/pipe_generator.gd")
const Validator := preload("res://games/pipe_rotate/pipe_validator.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 150

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_determinism()
	test_invariants()
	test_rejects_bad_levels()
	test_sweep()
	test_daily()
	print("\n%d checks, %d failures, %d ms" % [_checks, _failures, Time.get_ticks_msec() - t0])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func test_determinism() -> void:
	print("== pipe determinism ==")
	for d in range(1, 6):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 5)), "difficulty clamped high")


func test_invariants() -> void:
	print("== pipe invariants ==")
	var sizes := {1: 4, 2: 5, 3: 6, 4: 7, 5: 8}
	for d in range(1, 6):
		var lvl := Gen.generate(4242, d)
		var expected_size: int = sizes[d]
		check(int(lvl["size"]) == expected_size, "d=%d size %d" % [d, expected_size])
		check((lvl["tiles"] as Array).size() == expected_size * expected_size, "d=%d tile count" % d)
		check(str(lvl["game"]) == "pipe_rotate", "game id")
		var par := 0
		for t in lvl["tiles"]:
			var need := posmod(4 - int(t["rot"]), 4)
			check(need >= 1, "tile starts unsolved")
			par += need
		check(par == int(lvl["par"]), "par equals sum of needed taps")
		check(Validator.validate(lvl)["ok"], "d=%d valid: %s" % [d, str(Validator.validate(lvl)["errors"])])


func test_rejects_bad_levels() -> void:
	print("== pipe validator rejects bad levels ==")
	var base := Gen.generate(777, 2)
	var bad_par: Dictionary = JSON.parse_string(JSON.stringify(base))
	bad_par["par"] = int(bad_par["par"]) + 1
	check(not Validator.validate(bad_par)["ok"], "wrong par rejected")

	var bad_tiles: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_tiles["tiles"] as Array).pop_back()
	check(not Validator.validate(bad_tiles)["ok"], "wrong tile count rejected")

	var solved_tile: Dictionary = JSON.parse_string(JSON.stringify(base))
	((solved_tile["tiles"] as Array)[0] as Dictionary)["rot"] = 0
	check(not Validator.validate(solved_tile)["ok"], "tile with rot=0 rejected")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "bolt_sort"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")


func test_sweep() -> void:
	print("== pipe sweep: %d seeds x 5 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 6):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var min_par := 99999
		var max_par := 0
		for i in SEEDS_PER_DIFFICULTY:
			var seed_value: int = i * 7919 + d * 104729 + 1
			var lvl: Dictionary = Gen.generate(seed_value, d)
			var res: Dictionary = Validator.validate(lvl)
			if not res["ok"]:
				bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d errors=%s" % [seed_value, d, str(res["errors"])])
			min_par = mini(min_par, int(lvl["par"]))
			max_par = maxi(max_par, int(lvl["par"]))
		check(bad == 0, "pipe d=%d all seeds valid (bad=%d)" % [d, bad])
		print("  d=%d  par=%d..%d  invalid=%d  %d ms" % [d, min_par, max_par, bad, Time.get_ticks_msec() - t0])


func test_daily() -> void:
	print("== pipe daily (100 dates) ==")
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	for i in 100:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("pipe_rotate", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		var exp_size: int = int(dp["size"])
		check(int(lvl["size"]) == exp_size and (lvl["tiles"] as Array).size() == exp_size * exp_size, "daily %dx%d (%s)" % [exp_size, exp_size, dt])
		check(Validator.validate(lvl)["ok"], "daily pipe level valid (%s)" % dt)
	print("  pipe seed 2026-12-28 = %d" % Daily.for_date("pipe_rotate", "2026-12-28"))
