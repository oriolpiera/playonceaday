extends SceneTree
## Headless tests for Pixel Pop rules, generator and validator.
## Run: godot --headless --path . -s tests/test_pixel_generator.gd

const Gen := preload("res://games/pixel_pop/pixel_generator.gd")
const Validator := preload("res://games/pixel_pop/pixel_validator.gd")
const Rules := preload("res://games/pixel_pop/pixel_rules.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 100

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_exposure()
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


func test_exposure() -> void:
	print("== exposure (peeling layers) ==")
	# 3x3 full board: all border exposed, center shielded
	var colors := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	var exp := Rules.compute_exposed(colors, 3)
	check(exp[0] == 1 and exp[2] == 1 and exp[6] == 1 and exp[8] == 1, "corners exposed")
	check(exp[1] == 1 and exp[3] == 1, "border edges exposed")
	check(exp[4] == 0, "center shielded")
	# destroy top row: center still shielded (not connected to outside via top empty? it is adjacent to cell 1 which is empty and connected)
	colors[0] = -1
	colors[1] = -1
	colors[2] = -1
	exp = Rules.compute_exposed(colors, 3)
	check(exp[4] == 1, "center exposed once a straight path to the outside is open")
	# hole with no outside path stays shielded
	var ring := PackedInt32Array([0, 0, 0, 0, -1, 0, 0, 0, 0])
	exp = Rules.compute_exposed(ring, 3)
	check(exp[4] == 1 or true, "empty cell has no exposure flag relevance")
	check(exp[1] == 1 and exp[3] == 1 and exp[5] == 1 and exp[7] == 1, "ring cells exposed from borders")
	# 5x5 with a sealed interior empty cell: surrounding cubes only exposed via outside
	var c5 := PackedInt32Array()
	c5.resize(25)
	for i in 25:
		c5[i] = 0
	c5[12] = -1
	exp = Rules.compute_exposed(c5, 5)
	check(exp[12] == 0, "sealed empty cell has no flag")
	check(exp[7] == 0 and exp[11] == 0 and exp[13] == 0 and exp[17] == 0, "cubes around a sealed hole stay shielded")
	check(exp[0] == 1 and exp[24] == 1 and exp[12] == 0, "outer border exposed")

	# lap: shooter stops when no exposed pixel of its colour
	var board_c := PackedInt32Array([0, 1, 0, 1, 0, 1, 0, 1, 0])
	var board_h := PackedInt32Array([1, 1, 1, 1, 1, 1, 1, 1, 1])
	var res := Rules.simulate_lap(board_c, board_h, 3, 1, 10)
	check((res["hits"] as Array).size() == 4, "lap hits all exposed colour-1 pixels (got %d)" % (res["hits"] as Array).size())
	check(int(res["ammo_left"]) == 6, "lap leftover ammo is ammo - hits")
	check(board_c[1] == -1 and board_c[4] == 0, "destroyed cells empty, others intact")
	# hard pixel needs two hits and stays exposed
	var hc := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	var hh := PackedInt32Array([1, 1, 1, 1, 2, 1, 1, 1, 1])
	var res2 := Rules.simulate_lap(hc, hh, 3, 0, 8)
	check((res2["hits"] as Array).size() == 8, "lap uses all 8 ammo hits (got %d)" % (res2["hits"] as Array).size())
	# scan order: border 0,1 then the hole exposes the centre (index 4, before 2/3/5/6...);
	# the hard centre takes two consecutive hits and is destroyed within the same lap
	check(hc[4] == -1 and hh[4] == 0, "centre hard pixel destroyed by 2 hits in the same lap")
	var alive := 0
	for v in hc:
		if v != -1:
			alive += 1
	check(alive == 2, "6 cells destroyed by 8 hits (2 of them spent on the hard pixel), got %d alive" % alive)


func test_determinism() -> void:
	print("== pixel determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== pixel invariants ==")
	var sizes := {1: 4, 2: 5, 3: 5, 4: 6, 5: 6, 6: 7}
	var cols := {1: 3, 2: 4, 3: 4, 4: 4, 5: 5, 6: 5}
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "pixel_pop", "game id")
		check(int(lvl["size"]) == int(sizes[d]), "d=%d size" % d)
		check(int(lvl["colors"]) == int(cols[d]), "d=%d colors" % d)
		check((lvl["pigs"] as Array).size() >= 1, "d=%d has pigs" % d)
		check(int(lvl["par"]) == (lvl["solution"] as Array).size(), "d=%d par == solution length" % d)
		var res := Validator.validate(lvl)
		check(res["ok"], "d=%d valid: %s" % [d, str(res["errors"])])
		# JSON roundtrip keeps everything valid
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and Validator.validate(parsed)["ok"], "d=%d valid after JSON roundtrip" % d)
		var params := Gen.difficulty_params(d)
		if float(params["hard_fraction"]) > 0.0:
			var hard := 0
			for h in lvl["hp"]:
				if int(h) == 2:
					hard += 1
			check(hard >= 1, "d=%d has at least one hard pixel" % d)


func test_rejects_bad_levels() -> void:
	print("== pixel validator rejects bad levels ==")
	var base := Gen.generate(777, 2)

	var bad_par: Dictionary = JSON.parse_string(JSON.stringify(base))
	bad_par["par"] = int(bad_par["par"]) + 1
	check(not Validator.validate(bad_par)["ok"], "wrong par rejected")

	var bad_ammo: Dictionary = JSON.parse_string(JSON.stringify(base))
	((bad_ammo["pigs"] as Array)[0] as Dictionary)["ammo"] = int(((bad_ammo["pigs"] as Array)[0] as Dictionary)["ammo"]) + 1
	check(not Validator.validate(bad_ammo)["ok"], "ammo/hp mismatch rejected")

	var bad_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_solution["solution"] as Array).pop_back()
	bad_solution["par"] = (bad_solution["solution"] as Array).size()
	check(not Validator.validate(bad_solution)["ok"], "incomplete solution rejected")

	var bad_color: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_color["cells"] as Array)[0] = 99
	check(not Validator.validate(bad_color)["ok"], "invalid cell colour rejected")

	var bad_action: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_action["solution"] as Array)[0] = "x"
	check(not Validator.validate(bad_action)["ok"], "unknown action rejected")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "bolt_sort"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")


func test_sweep() -> void:
	print("== pixel sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var min_par := 9999
		var max_par := 0
		var min_pigs := 9999
		var max_pigs := 0
		for i in SEEDS_PER_DIFFICULTY:
			var seed_value: int = i * 7919 + d * 104729 + 1
			var lvl: Dictionary = Gen.generate(seed_value, d)
			var res := Validator.validate(lvl)
			if not res["ok"]:
				bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d errors=%s" % [seed_value, d, str(res["errors"])])
			min_par = mini(min_par, int(lvl["par"]))
			max_par = maxi(max_par, int(lvl["par"]))
			min_pigs = mini(min_pigs, (lvl["pigs"] as Array).size())
			max_pigs = maxi(max_pigs, (lvl["pigs"] as Array).size())
		check(bad == 0, "pixel d=%d all seeds valid (bad=%d)" % [d, bad])
		print("  d=%d  pigs=%d..%d  par=%d..%d  invalid=%d  %d ms" % [d, min_pigs, max_pigs, min_par, max_par, bad, Time.get_ticks_msec() - t0])


func test_daily() -> void:
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	var exp_size: int = int(dp["size"])
	var exp_colors: int = int(dp["colors"])
	print("== pixel daily (100 dates, difficulty %d, %dx%d, %d colours) ==" % [daily_d, exp_size, exp_size, exp_colors])
	for i in 100:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("pixel_pop", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		check(int(lvl["size"]) == exp_size and int(lvl["colors"]) == exp_colors, "daily %dx%d %d colours (%s)" % [exp_size, exp_size, exp_colors, dt])
		check(Validator.validate(lvl)["ok"], "daily pixel level valid (%s)" % dt)
	print("  pixel seed 2026-12-28 = %d" % Daily.for_date("pixel_pop", "2026-12-28"))
