extends SceneTree
## Headless tests for Water Sort rules, solver, generator and validator.
## Run: godot --headless --path . -s tests/test_water_sort_generator.gd

const Gen := preload("res://games/water_sort/water_generator.gd")
const Rules := preload("res://games/water_sort/water_rules.gd")
const Validator := preload("res://games/water_sort/water_validator.gd")
const Solver := preload("res://games/water_sort/water_solver.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60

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


func test_rules() -> void:
	print("== water rules ==")
	# top run / pour amount capped by target space
	var bottles: Array = [[0, 0, 1, 1], [1], []]
	check(Rules.top_color(bottles[0]) == 1, "top color")
	check(Rules.top_run(bottles[0]) == 2, "top run length")
	check(Rules.top_run(bottles[2]) == 0 and Rules.top_color(bottles[2]) == -1, "empty bottle")
	check(Rules.can_pour(bottles, 0, 1, 4), "same top colour legal")
	check(Rules.pour_amount(bottles, 0, 1, 4) == 2, "contiguous top run moves")
	check(Rules.can_pour(bottles, 0, 2, 4), "empty target legal")
	check(not Rules.can_pour(bottles, 0, 0, 4), "same bottle illegal")
	check(not Rules.can_pour(bottles, 2, 0, 4), "empty source illegal")

	var capped: Array = [[0, 0, 1, 1], [1, 1, 1], []]
	check(Rules.pour_amount(capped, 0, 1, 4) == 1, "amount capped by free capacity")
	var moved := Rules.pour(capped, 0, 1, 4)
	check(moved == 1, "capped pour moves 1")
	check(capped[0] == [0, 0, 1] and capped[1] == [1, 1, 1, 1], "capped pour stacks correctly")
	check(not Rules.can_pour(capped, 0, 1, 4), "full target illegal")

	var mixed: Array = [[2, 0, 0, 1], []]
	check(Rules.pour(mixed, 0, 1, 4) == 1, "single top unit pours")
	check(mixed[0] == [2, 0, 0] and mixed[1] == [1], "whole top run moved")

	var diff: Array = [[0, 1], [2, 2], []]
	check(not Rules.can_pour(diff, 0, 1, 4), "different top colour illegal")
	check(Rules.pour(diff, 0, 1, 4) == 0, "illegal pour returns 0")
	check(diff[0] == [0, 1] and diff[1] == [2, 2], "illegal pour mutates nothing")

	# completion / solved / stuck
	check(Rules.is_complete([0, 0, 0, 0], 4), "complete bottle")
	check(not Rules.is_complete([0, 0, 1, 1], 4), "mixed bottle not complete")
	check(not Rules.is_complete([0, 0, 0], 4), "short bottle not complete")
	check(Rules.is_solved([[0, 0, 0, 0], [1, 1, 1, 1], []], 4), "solved state")
	check(not Rules.is_solved([[0, 0, 0, 0], [1, 1, 0, 1], []], 4), "mixed state not solved")
	check(Rules.is_stuck([[0, 1], [1, 0]], 2), "full deadlock is stuck")
	check(not Rules.is_stuck([[0, 1], [1, 0], []], 2), "empty bottle gives a legal move")
	check(not Rules.is_stuck([[0, 0, 0, 0], [1, 1, 1, 1], []], 4), "solved is not stuck")
	check(Rules.has_legal_move([[0, 1], [1, 0], []], 2), "legal move detected")
	check(Rules.completed_count([[0, 0, 0, 0], [1, 1, 1, 1], [2]], 4) == 2, "completed count")


func test_determinism() -> void:
	print("== water determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== water invariants ==")
	var expect := {
		1: {"colors": 2, "capacity": 4, "empty": 1, "bottles": 3},
		2: {"colors": 3, "capacity": 4, "empty": 1, "bottles": 4},
		3: {"colors": 4, "capacity": 4, "empty": 2, "bottles": 6},
		4: {"colors": 5, "capacity": 4, "empty": 2, "bottles": 7},
		5: {"colors": 5, "capacity": 5, "empty": 2, "bottles": 7},
		6: {"colors": 6, "capacity": 5, "empty": 2, "bottles": 8},
	}
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var e: Dictionary = expect[d]
		check(str(lvl["game"]) == "water_sort", "game id")
		check(int(lvl["colors"]) == int(e["colors"]), "d=%d colors" % d)
		check(int(lvl["capacity"]) == int(e["capacity"]), "d=%d capacity" % d)
		check(int(lvl["empty_bottles"]) == int(e["empty"]) and int(Gen.difficulty_params(d)["bottles"]) == int(e["bottles"]), "d=%d bottle layout" % d)
		var bottles: Array = lvl["bottles"]
		check(bottles.size() == int(e["bottles"]), "d=%d bottles count" % d)
		var empty := 0
		var counts: Array[int] = []
		for _c in int(e["colors"]):
			counts.append(0)
		for b in bottles:
			var bottle: Array = b
			if bottle.is_empty():
				empty += 1
				continue
			check(bottle.size() == int(e["capacity"]), "d=%d full bottle" % d)
			for c in bottle:
				var ci := int(c)
				check(ci >= 0 and ci < int(e["colors"]), "d=%d colour range" % d)
				counts[ci] += 1
		check(empty == int(e["empty"]), "d=%d empty bottles" % d)
		for c in counts.size():
			check(counts[c] == int(e["capacity"]), "d=%d colour %d count" % [d, c])
		check(not Rules.is_solved(bottles, int(e["capacity"])), "d=%d starts unsolved" % d)
		check((lvl["solution"] as Array).size() > 0, "d=%d solution non-empty" % d)
		var res := Validator.validate(lvl)
		check(res["ok"], "d=%d valid: %s" % [d, str(res["errors"])])
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and Validator.validate(parsed)["ok"], "d=%d valid after JSON roundtrip" % d)


func test_rejects_bad_levels() -> void:
	print("== water validator rejects bad levels ==")
	var base := Gen.generate(777, 2)

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "sand_sort"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")

	var missing_key: Dictionary = JSON.parse_string(JSON.stringify(base))
	missing_key.erase("solution")
	check(not Validator.validate(missing_key)["ok"], "missing solution rejected")

	var bad_color: Dictionary = JSON.parse_string(JSON.stringify(base))
	((bad_color["bottles"] as Array)[0] as Array)[0] = 99
	check(not Validator.validate(bad_color)["ok"], "invalid colour rejected")

	var bad_counts: Dictionary = JSON.parse_string(JSON.stringify(base))
	var first_bottle: Array = (bad_counts["bottles"] as Array)[0]
	first_bottle[0] = (int(first_bottle[0]) + 1) % int(bad_counts["colors"])
	check(not Validator.validate(bad_counts)["ok"], "colour count mismatch rejected")

	var bad_capacity: Dictionary = JSON.parse_string(JSON.stringify(base))
	((bad_capacity["bottles"] as Array)[0] as Array).append(0)
	check(not Validator.validate(bad_capacity)["ok"], "over-capacity bottle rejected")

	var bad_empties: Dictionary = JSON.parse_string(JSON.stringify(base))
	bad_empties["empty_bottles"] = 2
	check(not Validator.validate(bad_empties)["ok"], "empty bottle count mismatch rejected")

	var bad_step: Dictionary = JSON.parse_string(JSON.stringify(base))
	var sol: Array = bad_step["solution"]
	(sol[0] as Dictionary)["to"] = int((sol[0] as Dictionary)["from"])
	check(not Validator.validate(bad_step)["ok"], "self-pour in solution rejected")

	var short_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	(short_solution["solution"] as Array).pop_back()
	check(not Validator.validate(short_solution)["ok"], "incomplete solution rejected")

	var wrong_bottles: Dictionary = JSON.parse_string(JSON.stringify(base))
	(wrong_bottles["bottles"] as Array).pop_back()
	check(not Validator.validate(wrong_bottles)["ok"], "wrong bottle count rejected")

	var already_solved: Dictionary = JSON.parse_string(JSON.stringify(base))
	already_solved["bottles"] = [[0, 0, 0, 0], [1, 1, 1, 1], [2, 2, 2, 2], []]
	already_solved["colors"] = 3
	already_solved["empty_bottles"] = 1
	already_solved["solution"] = []
	check(not Validator.validate(already_solved)["ok"], "already-solved / empty solution rejected")

	# solver output replays through the validator as well
	var solver := Solver.new()
	var solved_sol := solver.solve(base["bottles"], int(base["capacity"]), 6000)
	check(not solved_sol.is_empty(), "solver finds solution for a generated level")
	var from_solver: Dictionary = JSON.parse_string(JSON.stringify(base))
	from_solver["solution"] = solved_sol
	check(Validator.validate(from_solver)["ok"], "solver solution is a legal pour sequence")


func test_sweep() -> void:
	print("== water sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	var total_seeds := 0
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var solver_bad := 0
		var min_moves := 999999
		var max_moves := 0
		var move_total := 0
		var max_ms := 0
		for i in SEEDS_PER_DIFFICULTY:
			var seed_value: int = i * 7919 + d * 104729 + 1
			var s0 := Time.get_ticks_msec()
			var lvl: Dictionary = Gen.generate(seed_value, d)
			max_ms = maxi(max_ms, Time.get_ticks_msec() - s0)
			total_seeds += 1
			if not Validator.validate(lvl)["ok"]:
				bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d invalid=%s" % [seed_value, d, str(Validator.validate(lvl)["errors"])])
			var solver := Solver.new()
			var sol := solver.solve(lvl["bottles"], int(lvl["capacity"]), 6000)
			if sol.is_empty():
				solver_bad += 1
			else:
				var check_level: Dictionary = JSON.parse_string(JSON.stringify(lvl))
				check_level["solution"] = sol
				if not Validator.validate(check_level)["ok"]:
					solver_bad += 1
			var moves: int = (lvl["solution"] as Array).size()
			min_moves = mini(min_moves, moves)
			max_moves = maxi(max_moves, moves)
			move_total += moves
		check(bad == 0, "water d=%d all generated seeds valid (bad=%d)" % [d, bad])
		check(solver_bad == 0, "water d=%d solver replay valid (bad=%d)" % [d, solver_bad])
		print("  d=%d  moves=%d..%d avg=%.1f  max_gen=%d ms  total=%d ms  invalid=%d solver_invalid=%d" % [
			d, min_moves, max_moves, float(move_total) / float(SEEDS_PER_DIFFICULTY),
			max_ms, Time.get_ticks_msec() - t0, bad, solver_bad])
	check(total_seeds >= 300, "sweep covers 300+ seeds (%d)" % total_seeds)


func test_daily() -> void:
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	var exp_bottles: int = int(dp["bottles"])
	print("== water daily (50 dates, difficulty %d, %d bottles) ==" % [daily_d, exp_bottles])
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("water_sort", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		check((lvl["bottles"] as Array).size() == exp_bottles, "daily %d bottles (%s)" % [exp_bottles, dt])
		check(Validator.validate(lvl)["ok"], "daily water level valid (%s)" % dt)
	print("  water seed 2026-12-28 = %d" % Daily.for_date("water_sort", "2026-12-28"))
