extends SceneTree
## Headless tests for Long Arrows rules, generator and validator.
## Run: godot --headless --path . -s tests/test_long_arrows_generator.gd

const Gen := preload("res://games/long_arrows/long_arrows_generator.gd")
const Validator := preload("res://games/long_arrows/long_arrows_validator.gd")
const Rules := preload("res://games/long_arrows/long_arrows_rules.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 30

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_rules()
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


func _tiny_level(blocked_first: bool = false) -> Dictionary:
	return {
		"version": 1, "game": "long_arrows", "seed": 1, "difficulty": 1, "size": 3,
		"arrows": [
			{"face": 0, "dir": 1, "cells": [0, 1]},
			{"face": 0, "dir": 0, "cells": [4, 5, 2]},
		],
		"solution": [0, 1] if blocked_first else [1, 0],
	}


func test_rules() -> void:
	print("== long arrows rules ==")
	check(Rules.direction_between(3, 0, 1) == 1, "0 -> 1 is right")
	check(Rules.direction_between(3, 0, 3) == 2, "0 -> 3 is down")
	check(Rules.direction_between(3, 4, 1) == 0, "4 -> 1 is up")
	check(Rules.direction_between(3, 4, 3) == 3, "4 -> 3 is left")
	check(Rules.direction_between(3, 0, 4) == -1, "diagonal invalid direction")
	check(Rules.ray_cells(3, 1, 1) == [2], "ray right from top-middle")
	check(Rules.ray_cells(3, 4, 0) == [1], "ray up from centre")
	check(Rules.ray_cells(3, 8, 1).is_empty(), "ray off the edge is empty")
	check(Rules.ray_cells(3, 0, 2) == [3, 6], "ray down from top-left")

	# A straight 2-cell arrow blocked by a bent arrow that is free.
	var arrows := [
		{"face": 0, "dir": 1, "cells": [0, 1]},
		{"face": 0, "dir": 0, "cells": [4, 5, 2]},
	]
	var occ := Rules.build_occupancy(arrows, 3)
	check(int((occ[0] as Array)[0]) == 0 and int((occ[0] as Array)[2]) == 1, "occupancy built")
	check(int((occ[0] as Array)[3]) == -1, "empty cell stays -1")
	check(not Rules.is_arrow_removable(arrows[0], occ[0], 3), "blocked long arrow rejected")
	check(Rules.is_arrow_removable(arrows[1], occ[0], 3), "free bent arrow accepted")
	check(Rules.solve(arrows, 3) == [1, 0], "greedy clears blocker then blocked arrow")

	# Clearing the blocker frees the first arrow.
	var occ2 := Rules.build_occupancy(arrows, 3)
	Rules.clear_arrow(arrows[1], occ2[0])
	check(Rules.is_arrow_removable(arrows[0], occ2[0], 3), "arrow freed after blocker clears")

	# An arrow whose own body sits in its head ray cannot leave.
	var self_block := [{"face": 0, "dir": 1, "cells": [2, 5, 4, 3, 0, 1]}]
	var occ_self := Rules.build_occupancy(self_block, 3)
	check(not Rules.is_arrow_removable(self_block[0], occ_self[0], 3), "self-blocking body blocks the arrow")

	# 2x2 single-cell cycle: no legal move.
	var cycle := [
		{"face": 1, "dir": 1, "cells": [0]},
		{"face": 1, "dir": 2, "cells": [1]},
		{"face": 1, "dir": 0, "cells": [2]},
		{"face": 1, "dir": 3, "cells": [3]},
	]
	check(Rules.solve(cycle, 2).is_empty(), "blocked cycle unsolvable")
	check(not Rules.has_any_move(cycle, [true, true, true, true], Rules.build_occupancy(cycle, 2), 2), "cycle has no move")


func test_determinism() -> void:
	print("== long arrows determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== long arrows invariants ==")
	var expect_sizes := {1: 3, 2: 3, 3: 4, 4: 4, 5: 5, 6: 6}
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var n := int(expect_sizes[d])
		var dp := Gen.difficulty_params(d)
		check(str(lvl["game"]) == "long_arrows", "game id")
		check(int(lvl["size"]) == n and int(lvl["size"]) == int(dp["size"]), "d=%d size" % d)
		var arrows: Array = lvl["arrows"]
		check(not arrows.is_empty(), "d=%d arrows present" % d)
		check((lvl["solution"] as Array).size() == arrows.size(), "d=%d solution length == arrows" % d)
		var face_cells: Array = []
		for _f in 6:
			var count: Array = []
			for _i in n * n:
				count.append(0)
			face_cells.append(count)
		for arrow in arrows:
			var cells: Array = arrow["cells"]
			check(cells.size() >= int(dp["min_len"]) and cells.size() <= int(dp["max_len"]), "d=%d arrow length in range" % d)
			check(int(arrow["dir"]) >= 0 and int(arrow["dir"]) <= 3, "d=%d arrow dir in range" % d)
			for cell in cells:
				face_cells[int(arrow["face"])][int(cell)] = 1
		for f in 6:
			var covered := 0
			for v in (face_cells[f] as Array):
				covered += int(v)
			check(covered >= int(floor(float(n * n) * 0.70)), "d=%d face %d coverage %d/%d" % [d, f, covered, n * n])
		var res := Validator.validate(lvl)
		check(res["ok"], "d=%d valid: %s" % [d, str(res["errors"])])
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and Validator.validate(parsed)["ok"], "d=%d valid after JSON roundtrip" % d)


func test_rejects_bad_levels() -> void:
	print("== long arrows validator rejects bad levels ==")
	var base := Gen.generate(777, 2)

	var dup: Dictionary = JSON.parse_string(JSON.stringify(base))
	var sol: Array = dup["solution"]
	sol[sol.size() - 1] = sol[0]
	check(not Validator.validate(dup)["ok"], "duplicate arrow in solution rejected")

	var short_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	(short_solution["solution"] as Array).pop_back()
	check(not Validator.validate(short_solution)["ok"], "short solution rejected")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "cube_arrows"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")

	var arrows_not_array: Dictionary = JSON.parse_string(JSON.stringify(base))
	arrows_not_array["arrows"] = "nope"
	check(not Validator.validate(arrows_not_array)["ok"], "arrows not an array rejected")

	var arrow_cells_not_array: Dictionary = JSON.parse_string(JSON.stringify(base))
	((arrow_cells_not_array["arrows"] as Array)[0] as Dictionary)["cells"] = "nope"
	check(not Validator.validate(arrow_cells_not_array)["ok"], "arrow cells not an array rejected")

	var solution_not_array: Dictionary = JSON.parse_string(JSON.stringify(base))
	solution_not_array["solution"] = "nope"
	check(not Validator.validate(solution_not_array)["ok"], "solution not an array rejected")

	var solution_non_numeric: Dictionary = JSON.parse_string(JSON.stringify(base))
	(solution_non_numeric["solution"] as Array)[0] = [1]
	check(not Validator.validate(solution_non_numeric)["ok"], "non-numeric solution entry rejected")

	var arrow_cell_non_numeric: Dictionary = JSON.parse_string(JSON.stringify(base))
	(((arrow_cell_non_numeric["arrows"] as Array)[0] as Dictionary)["cells"] as Array)[0] = "x"
	check(not Validator.validate(arrow_cell_non_numeric)["ok"], "non-numeric arrow cell rejected")

	var size_not_number: Dictionary = JSON.parse_string(JSON.stringify(base))
	size_not_number["size"] = "big"
	check(not Validator.validate(size_not_number)["ok"], "non-numeric size rejected")

	var missing_key: Dictionary = JSON.parse_string(JSON.stringify(base))
	missing_key.erase("arrows")
	check(not Validator.validate(missing_key)["ok"], "missing arrows key rejected")

	var empty_arrows: Dictionary = JSON.parse_string(JSON.stringify(base))
	empty_arrows["arrows"] = []
	empty_arrows["solution"] = []
	check(not Validator.validate(empty_arrows)["ok"], "cube with no arrows rejected")

	var tiny := _tiny_level()
	check(Validator.validate(tiny)["ok"], "tiny hand-written level valid")

	var blocked_first := _tiny_level(true)
	check(not Validator.validate(blocked_first)["ok"], "blocked arrow in solution rejected")

	var wrong_dir: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	((wrong_dir["arrows"] as Array)[1] as Dictionary)["dir"] = 1
	check(not Validator.validate(wrong_dir)["ok"], "dir not matching head segment rejected")

	var non_contiguous: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	((non_contiguous["arrows"] as Array)[1] as Dictionary)["cells"] = [4, 8, 5]
	check(not Validator.validate(non_contiguous)["ok"], "non-adjacent arrow cells rejected")

	var overlap: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	var o_arrow: Dictionary = (overlap["arrows"] as Array)[1]
	o_arrow["cells"] = [1, 2]
	o_arrow["dir"] = 1
	check(not Validator.validate(overlap)["ok"], "overlapping arrows rejected")

	var out_of_range_cell: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	((out_of_range_cell["arrows"] as Array)[0] as Dictionary)["cells"] = [0, 9]
	check(not Validator.validate(out_of_range_cell)["ok"], "cell out of range rejected")

	var repeated_cell: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	((repeated_cell["arrows"] as Array)[1] as Dictionary)["cells"] = [4, 5, 5]
	check(not Validator.validate(repeated_cell)["ok"], "repeated cell inside arrow rejected")

	var bad_face: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	((bad_face["arrows"] as Array)[0] as Dictionary)["face"] = 6
	check(not Validator.validate(bad_face)["ok"], "invalid face rejected")

	var bad_id: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	bad_id["solution"] = [1, 7]
	check(not Validator.validate(bad_id)["ok"], "out-of-range arrow id rejected")

	var dup_id: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	dup_id["solution"] = [1, 1]
	check(not Validator.validate(dup_id)["ok"], "duplicate arrow id rejected")


func test_sweep() -> void:
	print("== long arrows sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var min_arrows := 999999
		var max_arrows := 0
		var min_cov := 1.0
		var max_cov := 0.0
		var min_ms := 999999
		var max_ms := 0
		for i in SEEDS_PER_DIFFICULTY:
			var seed_value: int = i * 7919 + d * 104729 + 1
			var s0 := Time.get_ticks_msec()
			var lvl: Dictionary = Gen.generate(seed_value, d)
			var took := Time.get_ticks_msec() - s0
			min_ms = mini(min_ms, took)
			max_ms = maxi(max_ms, took)
			var res := Validator.validate(lvl)
			if not res["ok"]:
				bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d errors=%s" % [seed_value, d, str(res["errors"])])
			var arrows: Array = lvl["arrows"]
			min_arrows = mini(min_arrows, arrows.size())
			max_arrows = maxi(max_arrows, arrows.size())
			var cells := 0
			for arrow in arrows:
				cells += (arrow["cells"] as Array).size()
			var cov := float(cells) / float(6 * int(lvl["size"]) * int(lvl["size"]))
			min_cov = minf(min_cov, cov)
			max_cov = maxf(max_cov, cov)
		check(bad == 0, "long arrows d=%d all seeds valid (bad=%d)" % [d, bad])
		print("  d=%d  arrows=%d..%d  coverage=%.2f..%.2f  gen=%d..%d ms  total=%d ms  invalid=%d" % [
			d, min_arrows, max_arrows, min_cov, max_cov, min_ms, max_ms, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	var exp_size: int = int(dp["size"])
	print("== long arrows daily (50 dates, difficulty %d, size %d) ==" % [daily_d, exp_size])
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("long_arrows", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		check(int(lvl["size"]) == exp_size, "daily size %d (%s)" % [exp_size, dt])
		check(Validator.validate(lvl)["ok"], "daily long arrows level valid (%s)" % dt)
	print("  long_arrows seed 2026-12-28 = %d" % Daily.for_date("long_arrows", "2026-12-28"))
