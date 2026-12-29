extends SceneTree
## Headless tests for Nonogram pictures, rules, solver, generator and validator.
## Run: godot --headless --path . -s tests/test_nonogram_generator.gd

const Gen := preload("res://games/nonogram/nonogram_generator.gd")
const Validator := preload("res://games/nonogram/nonogram_validator.gd")
const Rules := preload("res://games/nonogram/nonogram_rules.gd")
const Solver := preload("res://games/nonogram/nonogram_solver.gd")
const Pictures := preload("res://games/nonogram/nonogram_pictures.gd")
const Daily := preload("res://core/daily_seed.gd")
const Registry := preload("res://core/game_registry.gd")

const SEEDS_PER_DIFFICULTY := 60
const EXPECTED_SIZES := {1: 5, 2: 6, 3: 7, 4: 8, 5: 10, 6: 12}

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_clues()
	test_solver()
	test_pictures()
	test_determinism()
	test_invariants()
	test_rejects_bad_levels()
	test_sweep()
	test_daily()
	test_registry()
	print("\n%d checks, %d failures, %d ms" % [_checks, _failures, Time.get_ticks_msec() - t0])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func test_clues() -> void:
	print("== clues ==")
	check(Rules.clues_for_line([]) == [], "empty line has empty clues")
	check(Rules.clues_for_line([0, 0, 0, 0]) == [], "all-empty line has empty clues")
	check(Rules.clues_for_line([1, 1, 1]) == [3], "full line is one run")
	check(Rules.clues_for_line([1, 1, 0, 1, 0, 1, 1, 1]) == [2, 1, 3], "runs split by gaps")
	check(Rules.clues_for_line([0, 1, 0, 0, 1, 1, 0]) == [1, 2], "runs at edges")
	check(Rules.clues_for_packed(PackedByteArray([1, 0, 1, 1])) == [1, 2], "packed line clues")
	var sol := PackedByteArray([
		1, 0, 1,
		1, 1, 0,
		0, 1, 0,
	])
	var clues := Rules.compute_clues(sol, 3, 3)
	check(clues["rows"] == [[1, 1], [2], [1]], "row clues computed")
	check(clues["cols"] == [[2], [2], [1]], "column clues computed")
	var states := PackedInt32Array([1, 1, 2, 0, 0])
	check(Rules.states_line_matches_clue(states, [2]), "player states matching clue")
	check(not Rules.states_line_matches_clue(states, [1, 1]), "player states mismatch clue")


func test_solver() -> void:
	print("== solver (line propagation + backtracking) ==")
	var pats := Solver.patterns_for_clue([1, 1], 5)
	check(pats.size() == 6, "clue [1,1] in 5 has 6 placements (got %d)" % pats.size())
	check(Solver.patterns_for_clue([], 4).size() == 1, "empty clue has one placement")
	check(Solver.patterns_for_clue([5], 5).size() == 1, "full line clue has one placement")
	# Ambiguous identity puzzle: one 1 per row/column -> permutation ambiguity.
	var diag := PackedByteArray([
		1, 0, 0, 0, 0,
		0, 1, 0, 0, 0,
		0, 0, 1, 0, 0,
		0, 0, 0, 1, 0,
		0, 0, 0, 0, 1,
	])
	var diag_clues := Rules.compute_clues(diag, 5, 5)
	check(Solver.count_solutions(diag_clues, 5, 5, 2) == 2, "ambiguous clues detect 2+ solutions")
	var house := Pictures.by_name("house")
	var house_mask := Pictures.mask_for(house)
	var house_clues := Rules.compute_clues(house_mask, 5, 5)
	check(Solver.count_solutions(house_clues, 5, 5, 2) == 1, "house 5x5 has a unique solution")
	check(Solver.solve(house_clues, 5, 5) == house_mask, "solver reconstructs house picture")
	# Line feasibility for player contradiction feedback.
	var states_ok := PackedInt32Array([0, 0, 1, 0, 0])
	check(Solver.line_possible([3], states_ok), "line still possible with matching fill")
	var states_bad := PackedInt32Array([1, 0, 1, 0, 1])
	check(not Solver.line_possible([2], states_bad), "separated fills impossible for clue [2]")
	var states_x := PackedInt32Array([2, 2, 2, 2, 2])
	check(not Solver.line_possible([1], states_x), "all-X line impossible for clue [1]")


func test_pictures() -> void:
	print("== pictures ==")
	for d in range(1, 7):
		var n: int = int(Gen.difficulty_params(d)["size"])
		var pool := Pictures.for_size(n)
		check(pool.size() >= 4, "d=%d has 4+ pictures for %dx%d (got %d)" % [d, n, n, pool.size()])
		for picture in pool:
			var pic_name := str(picture["name"])
			check(Pictures.size_of(picture) == n, "%s size matches %d" % [pic_name, n])
			var rows: Array = picture["rows"]
			check(rows.size() == n, "%s has %d rows" % [pic_name, n])
			for row in rows:
				check(str(row).length() == n, "%s row width %d" % [pic_name, n])
			var mask := Pictures.mask_for(picture)
			check(mask.size() == n * n, "%s mask size" % pic_name)
			check(Pictures.filled_count(picture) > 0, "%s has filled pixels" % pic_name)
			var clues := Rules.compute_clues(mask, n, n)
			check(Solver.count_solutions(clues, n, n, 2) == 1, "%s clues are unique" % pic_name)


func test_determinism() -> void:
	print("== determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
		var seen_pictures := {}
		for s in range(1, 13):
			seen_pictures[str(Gen.generate(s, d)["picture"])] = true
		check(seen_pictures.size() >= 2, "d=%d different seeds vary pictures (%d seen)" % [d, seen_pictures.size()])
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== invariants ==")
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var n := int(lvl["size"])
		check(str(lvl["game"]) == "nonogram", "d=%d game id" % d)
		check(n == int(EXPECTED_SIZES[d]), "d=%d size is %d (got %d)" % [d, int(EXPECTED_SIZES[d]), n])
		check(int(lvl["difficulty"]) == d, "d=%d difficulty stored" % d)
		check((lvl["row_clues"] as Array).size() == n, "d=%d row clue count" % d)
		check((lvl["col_clues"] as Array).size() == n, "d=%d col clue count" % d)
		check((lvl["solution"] as Array).size() == n * n, "d=%d solution length" % d)
		check(not str(lvl["picture"]).is_empty(), "d=%d has picture name" % d)
		var res := Validator.validate(lvl)
		check(res["ok"], "d=%d valid: %s" % [d, str(res["errors"])])
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and Validator.validate(parsed)["ok"], "d=%d valid after JSON roundtrip" % d)
		var picture := Pictures.by_name(str(lvl["picture"]))
		check(not picture.is_empty(), "d=%d picture resolves: %s" % [d, str(lvl["picture"])])
		if not picture.is_empty():
			var mask := Pictures.mask_for(picture)
			var sol := PackedByteArray()
			for v in lvl["solution"]:
				sol.append(int(v))
			check(sol == mask, "d=%d solution matches picture %s" % [d, str(lvl["picture"])])
			var clues := Rules.compute_clues(sol, n, n)
			var rows_ok := true
			var cols_ok := true
			for i in n:
				if not Rules.clues_equal((clues["rows"] as Array)[i], (lvl["row_clues"] as Array)[i]):
					rows_ok = false
				if not Rules.clues_equal((clues["cols"] as Array)[i], (lvl["col_clues"] as Array)[i]):
					cols_ok = false
			check(rows_ok, "d=%d row clues match solution" % d)
			check(cols_ok, "d=%d col clues match solution" % d)


func test_rejects_bad_levels() -> void:
	print("== validator rejects bad levels ==")
	var base: Dictionary = Gen.generate(777, 2)

	var bad_row: Dictionary = JSON.parse_string(JSON.stringify(base))
	((bad_row["row_clues"] as Array)[0] as Array).append(9)
	check(not Validator.validate(bad_row)["ok"], "wrong row clue rejected")

	var bad_col: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_col["col_clues"] as Array)[0] = [1]
	check(not Validator.validate(bad_col)["ok"], "wrong column clue rejected")

	var bad_sol: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_sol["solution"] as Array)[0] = 1 - int((bad_sol["solution"] as Array)[0])
	check(not Validator.validate(bad_sol)["ok"], "solution flipped cell rejected")

	var bad_sol_len: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_sol_len["solution"] as Array).pop_back()
	check(not Validator.validate(bad_sol_len)["ok"], "wrong solution length rejected")

	var bad_value: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_value["solution"] as Array)[0] = 2
	check(not Validator.validate(bad_value)["ok"], "invalid solution value rejected")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "pixel_pop"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")

	var missing: Dictionary = JSON.parse_string(JSON.stringify(base))
	missing.erase("row_clues")
	check(not Validator.validate(missing)["ok"], "missing key rejected")

	var bad_picture: Dictionary = JSON.parse_string(JSON.stringify(base))
	bad_picture["picture"] = "flower"
	check(not Validator.validate(bad_picture)["ok"], "solution not matching picture rejected")

	var unknown_picture: Dictionary = JSON.parse_string(JSON.stringify(base))
	unknown_picture["picture"] = "nope"
	check(not Validator.validate(unknown_picture)["ok"], "unknown picture rejected")

	var bad_size: Dictionary = JSON.parse_string(JSON.stringify(base))
	bad_size["difficulty"] = 3
	check(not Validator.validate(bad_size)["ok"], "size/difficulty mismatch rejected")

	# Fallback picture names must still match their expected seed_bar mask.
	var house_mask := Pictures.mask_for(Pictures.by_name("house"))
	var house_arr: Array = []
	for v in house_mask:
		house_arr.append(int(v))
	var house_clues := Rules.compute_clues(house_mask, 5, 5)
	var house_level := {
		"version": 1, "game": "nonogram", "seed": 1, "difficulty": 1,
		"size": 5, "picture": "house",
		"row_clues": house_clues["rows"],
		"col_clues": house_clues["cols"],
		"solution": house_arr,
	}
	check(Validator.validate(house_level)["ok"], "house fixture valid")
	var fake_fallback: Dictionary = house_level.duplicate(true)
	fake_fallback["picture"] = "seed_bar_5"
	var fake_res := Validator.validate(fake_fallback)
	check(not fake_res["ok"], "seed_bar picture with wrong mask rejected")

	var bar_mask := Pictures.fallback_mask(5, "seed_bar_5")
	check(not bar_mask.is_empty(), "seed_bar_5 fallback mask parsed")
	var bar_arr: Array = []
	for v in bar_mask:
		bar_arr.append(int(v))
	var bar_clues := Rules.compute_clues(bar_mask, 5, 5)
	var bar_level := {
		"version": 1, "game": "nonogram", "seed": 1, "difficulty": 1,
		"size": 5, "picture": "seed_bar_5",
		"row_clues": bar_clues["rows"],
		"col_clues": bar_clues["cols"],
		"solution": bar_arr,
	}
	check(Validator.validate(bar_level)["ok"], "valid seed_bar_5 fallback accepted")
	var bar1_mask := Pictures.fallback_mask(5, "seed_bar_5_1")
	check(not bar1_mask.is_empty(), "seed_bar_5_1 fallback mask parsed")
	var bar1_arr: Array = []
	for v in bar1_mask:
		bar1_arr.append(int(v))
	var bar1_clues := Rules.compute_clues(bar1_mask, 5, 5)
	var bar1_level := {
		"version": 1, "game": "nonogram", "seed": 1, "difficulty": 1,
		"size": 5, "picture": "seed_bar_5_1",
		"row_clues": bar1_clues["rows"],
		"col_clues": bar1_clues["cols"],
		"solution": bar1_arr,
	}
	check(Validator.validate(bar1_level)["ok"], "valid seed_bar_5_1 fallback accepted")
	var bad_bar: Dictionary = bar_level.duplicate(true)
	bad_bar["picture"] = "seed_bar_5_9"
	check(not Validator.validate(bad_bar)["ok"], "out-of-range fallback row rejected")
	bad_bar["picture"] = "seed_bar_5_bad"
	check(not Validator.validate(bad_bar)["ok"], "malformed fallback name rejected")

	# Clues + solution consistent but non-unique (permutation ambiguity).
	var diag_sol: Array = []
	for y in 5:
		for x in 5:
			diag_sol.append(1 if x == y else 0)
	var ambiguous := {
		"version": 1, "game": "nonogram", "seed": 1, "difficulty": 1,
		"size": 5, "picture": "seed_bar_5",
		"row_clues": [[1], [1], [1], [1], [1]],
		"col_clues": [[1], [1], [1], [1], [1]],
		"solution": diag_sol,
	}
	var amb_res := Validator.validate(ambiguous)
	check(not amb_res["ok"], "non-unique clues rejected")
	var has_unique_error := false
	for e in amb_res["errors"]:
		if str(e).contains("not unique"):
			has_unique_error = true
	check(has_unique_error, "non-unique rejection mentions uniqueness (%s)" % str(amb_res["errors"]))


func test_sweep() -> void:
	print("== sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	var total_bad := 0
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var min_filled := 9999
		var max_filled := 0
		for i in SEEDS_PER_DIFFICULTY:
			var seed_value: int = i * 7919 + d * 104729 + 1
			var lvl: Dictionary = Gen.generate(seed_value, d)
			var res := Validator.validate(lvl)
			if not res["ok"]:
				bad += 1
				total_bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d errors=%s" % [seed_value, d, str(res["errors"])])
			var filled := 0
			for v in lvl["solution"]:
				filled += int(v)
			min_filled = mini(min_filled, filled)
			max_filled = maxi(max_filled, filled)
		check(bad == 0, "nonogram d=%d all %d seeds valid (bad=%d)" % [d, SEEDS_PER_DIFFICULTY, bad])
		print("  d=%d  size=%d  filled=%d..%d  invalid=%d  %d ms" % [d, int(EXPECTED_SIZES[d]), min_filled, max_filled, bad, Time.get_ticks_msec() - t0])
	check(total_bad == 0, "300+ seed uniqueness sweep clean (%d bad)" % total_bad)


func test_daily() -> void:
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var exp_size: int = int(Gen.difficulty_params(daily_d)["size"])
	print("== daily (60 dates, difficulty %d, %dx%d) ==" % [daily_d, exp_size, exp_size])
	for i in 60:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("nonogram", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		check(int(lvl["size"]) == exp_size, "daily size %dx%d (%s)" % [exp_size, exp_size, dt])
		check(Validator.validate(lvl)["ok"], "daily nonogram level valid (%s)" % dt)
	print("  nonogram seed 2026-12-28 = %d" % Daily.for_date("nonogram", "2026-12-28"))


func test_registry() -> void:
	print("== registry ==")
	check(Registry.has_game("nonogram"), "nonogram registered")
	check(Registry.title("nonogram") == "NONOGRAM", "nonogram title")
	check(Registry.daily_difficulty("nonogram") == int(Gen.load_config()["daily_difficulty"]), "daily difficulty from config")
	check(Registry.practice_difficulty("nonogram") == Registry.daily_difficulty("nonogram") - 1, "practice default one notch lower")
	check(Registry.max_difficulty("nonogram") == 6, "max difficulty 6")
	check(ResourceLoader.exists(Registry.scene_path("nonogram")), "scene exists")
