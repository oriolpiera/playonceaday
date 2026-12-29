extends SceneTree
## Headless tests for Goods Sort rules, solver, generator and validator.
## Run: godot --headless --path . -s tests/test_goods_sort_generator.gd

const Gen := preload("res://games/goods_sort/goods_generator.gd")
const Validator := preload("res://games/goods_sort/goods_validator.gd")
const Rules := preload("res://games/goods_sort/goods_rules.gd")
const Solver := preload("res://games/goods_sort/goods_solver.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const EXPECTED := {
	1: {"shelves": 5, "capacity": 4, "kinds": 3, "triples": 4, "shuffle": 0},
	2: {"shelves": 5, "capacity": 4, "kinds": 4, "triples": 5, "shuffle": 1},
	3: {"shelves": 6, "capacity": 4, "kinds": 4, "triples": 6, "shuffle": 2},
	4: {"shelves": 6, "capacity": 5, "kinds": 5, "triples": 9, "shuffle": 3},
	5: {"shelves": 7, "capacity": 5, "kinds": 5, "triples": 10, "shuffle": 4},
	6: {"shelves": 7, "capacity": 5, "kinds": 6, "triples": 11, "shuffle": 5},
}

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_rules()
	test_solver_basics()
	test_determinism()
	test_invariants()
	test_rejects_bad_levels()
	test_solver_solution_replay()
	test_sweep()
	test_daily()
	print("\n%d checks, %d failures, %d ms" % [_checks, _failures, Time.get_ticks_msec() - t0])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func test_config() -> void:
	print("== goods config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	var daily := int(cfg["daily_difficulty"])
	check(daily == 4, "daily default level 4")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var row: Dictionary = (cfg["difficulties"] as Array)[d - 1]
		check(int(row["level"]) == d, "row %d has level %d" % [d, d])
	check(Registry.title("goods_sort") == "GOODS SORT", "registry title")
	check(Registry.resolve_difficulty("goods_sort", "daily", 0) == daily, "registry daily default")
	check(Registry.practice_difficulty("goods_sort") == daily - 1, "practice default one notch lower")
	check(Registry.resolve_difficulty("goods_sort", "practice", 0) == daily - 1, "registry practice default")


func test_rules() -> void:
	print("== goods rules ==")
	var shelves: Array = [[0, 0], [0], [2]]
	check(Rules.can_move(shelves, 1, 0, 4), "move to shelf with room allowed")
	check(not Rules.can_move(shelves, 1, 1, 4), "same shelf rejected")
	check(Rules.can_move(shelves, 2, 0, 4), "valid move from non-empty allowed")
	check(not Rules.can_move([[], [0]], 0, 1, 4), "empty source rejected")
	check(not Rules.can_move([[0, 0, 0, 0], [1]], 1, 0, 4), "full destination rejected")
	check(not Rules.can_move(shelves, -1, 0, 4) and not Rules.can_move(shelves, 0, 9, 4), "out of range rejected")

	# Triple clear after a move, leaving unrelated goods in order.
	var board: Array = [[0, 0, 1], [0]]
	var res := Rules.apply_move(board, 1, 0, 4)
	check(bool(res["ok"]), "triple move applied")
	check(int(res["item"]) == 0 and int(res["slot"]) == 3, "moved item kind/slot reported")
	check((board[0] as Array) == [1] and (board[1] as Array).is_empty(), "triple cleared, other good remains")
	var clears: Array = res["clears"]
	check(clears.size() == 1, "one triple event")
	check((clears[0]["removed"] as Array) == [0, 1, 3], "removed indices reported ascending")

	# Cascade resolves one group at a time.
	var cascade_shelves: Array = [[0, 0, 1, 1, 0, 1]]
	var events := Rules.resolve_triples(cascade_shelves, 0)
	check(events.size() == 2, "cascade emits two events (got %d)" % events.size())
	check((cascade_shelves[0] as Array).is_empty(), "cascade empties shelf")

	check(Rules.goods_count([[0], [1, 2]]) == 3, "goods_count")
	check(Rules.all_empty([[], []]), "all_empty true")
	check(not Rules.all_empty([[0], []]), "all_empty false")
	check(Rules.has_any_move([[0], []], 2), "has_any_move with free slot")
	check(not Rules.has_any_move([[0, 1], [2, 3]], 2), "no move on full board")
	check(not Rules.has_any_move([[], []], 2), "no move on empty board")

	# Cloning is deep.
	var clone := Rules.clone_shelves([[1, 2]])
	(clone[0] as Array).pop_back()
	check(clone[0] == [1], "clone mutated")
	check(clone.size() == 1, "clone keeps shelf count")


func test_solver_basics() -> void:
	print("== goods solver basics ==")
	var solver := Solver.new()
	var tiny: Array = [[0, 0], [0]]
	var solution := solver.solve(tiny, 4, 5000, 32)
	check(solution.size() == 1, "tiny board solved in one move")
	if solution.size() == 1:
		check(int((solution[0] as Array)[0]) == 1 and int((solution[0] as Array)[1]) == 0, "tiny solution moves 1 -> 0")
	var stuck := solver.solve([[0, 1], [2, 0]], 2, 5000, 32)
	check(stuck.is_empty() and not solver.limit_hit, "full board reported unsolvable")
	var mixed: Array = [[1, 0], [0, 0], [2, 1], [1], [2, 2]]
	var found := solver.solve(mixed, 4, 20000, 64)
	check(not found.is_empty(), "multi-kind tiny board solvable")
	check(_replay_solution(mixed, found, 4), "solver tiny move list replays to empty")


func test_determinism() -> void:
	print("== goods determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== goods invariants ==")
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var e: Dictionary = EXPECTED[d]
		check(str(lvl["game"]) == "goods_sort", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["shelf_count"]) == int(e["shelves"]), "d=%d shelf_count" % d)
		check(int(lvl["shelf_capacity"]) == int(e["capacity"]), "d=%d shelf_capacity" % d)
		check(int(lvl["item_kinds"]) == int(e["kinds"]), "d=%d item_kinds" % d)
		check(int(lvl["triple_count"]) == int(e["triples"]), "d=%d triple_count" % d)
		check(int(lvl["shuffle_depth"]) == int(e["shuffle"]), "d=%d shuffle_depth" % d)

		var shelves: Array = lvl["shelves"]
		check(shelves.size() == int(e["shelves"]), "d=%d shelves array size" % d)
		var counts: Array[int] = []
		for _k in int(e["kinds"]):
			counts.append(0)
		var total := 0
		for s in shelves.size():
			var stack: Array = shelves[s]
			check(not stack.is_empty(), "d=%d shelf %d not empty" % [d, s])
			check(stack.size() <= int(e["capacity"]), "d=%d shelf %d within capacity" % [d, s])
			var per_kind: Dictionary = {}
			for value in stack:
				var kind := int(value)
				check(kind >= 0 and kind < int(e["kinds"]), "d=%d shelf %d valid kind" % [d, s])
				if kind >= 0 and kind < counts.size():
					counts[kind] += 1
				per_kind[kind] = int(per_kind.get(kind, 0)) + 1
				total += 1
			for kind in per_kind.keys():
				check(int(per_kind[kind]) < 3, "d=%d shelf %d has no starting triple" % [d, s])
		check(total == int(e["triples"]) * 3, "d=%d total goods is 3 * triples" % d)
		check(total < int(e["shelves"]) * int(e["capacity"]), "d=%d at least one free slot" % d)
		for kind in counts.size():
			check(counts[kind] > 0, "d=%d kind %d present" % [d, kind])
			check(counts[kind] % 3 == 0, "d=%d kind %d count multiple of 3" % [d, kind])
		check((lvl["solution"] as Array).size() > 0, "d=%d has a solution" % d)
		var res := Validator.validate(lvl)
		check(bool(res["ok"]), "d=%d valid: %s" % [d, str(res["errors"])])
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and bool(Validator.validate(parsed)["ok"]), "d=%d valid after JSON roundtrip" % d)


func test_rejects_bad_levels() -> void:
	print("== goods validator rejects bad levels ==")
	var base := Gen.generate(777, 3)
	check(bool(Validator.validate(base)["ok"]), "base level valid")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "bolt_sort"
	check(not bool(Validator.validate(wrong_game)["ok"]), "wrong game id rejected")

	var missing_key: Dictionary = JSON.parse_string(JSON.stringify(base))
	missing_key.erase("shuffle_depth")
	check(not bool(Validator.validate(missing_key)["ok"]), "missing key rejected")

	var short_schema: Dictionary = JSON.parse_string(JSON.stringify(base))
	short_schema["shelf_count"] = int(short_schema["shelf_count"]) + 1
	check(not bool(Validator.validate(short_schema)["ok"]), "shelf_count mismatch rejected")

	var over_cap: Dictionary = JSON.parse_string(JSON.stringify(base))
	over_cap["shelf_capacity"] = 1
	check(not bool(Validator.validate(over_cap)["ok"]), "shelf over capacity rejected")

	var bad_kind_count: Dictionary = JSON.parse_string(JSON.stringify(base))
	var shelf0: Array = bad_kind_count["shelves"][0]
	var old_kind := int(shelf0[0])
	shelf0[0] = (old_kind + 1) % int(bad_kind_count["item_kinds"])
	check(not bool(Validator.validate(bad_kind_count)["ok"]), "non-triple kind counts rejected")

	var starting_triple: Dictionary = JSON.parse_string(JSON.stringify(base))
	starting_triple["shelves"][0] = [0, 0, 0]
	check(not bool(Validator.validate(starting_triple)["ok"]), "initial triple on shelf rejected")

	var empty_shelf: Dictionary = {
		"version": 1, "game": "goods_sort", "seed": 1, "difficulty": 1,
		"shelf_count": 3, "shelf_capacity": 4, "item_kinds": 1,
		"shuffle_depth": 0, "triple_count": 1,
		"shelves": [[0, 0], [0], []],
		"solution": [[1, 0]],
	}
	var empty_res := Validator.validate(empty_shelf)
	check(not bool(empty_res["ok"]), "empty starting shelf rejected")
	check(str(empty_res["errors"]).contains("is empty"), "empty shelf error reported")

	var bad_triple_count: Dictionary = JSON.parse_string(JSON.stringify(base))
	bad_triple_count["triple_count"] = int(bad_triple_count["triple_count"]) + 1
	check(not bool(Validator.validate(bad_triple_count)["ok"]), "triple_count mismatch rejected")

	var short_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	(short_solution["solution"] as Array).pop_back()
	check(not bool(Validator.validate(short_solution)["ok"]), "short solution rejected")

	var same_shelf_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	(same_shelf_solution["solution"] as Array)[0] = [0, 0]
	check(not bool(Validator.validate(same_shelf_solution)["ok"]), "same-shelf solution move rejected")

	var bad_index_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_index_solution["solution"] as Array)[0] = [0, 99]
	check(not bool(Validator.validate(bad_index_solution)["ok"]), "out-of-range solution move rejected")


func test_solver_solution_replay() -> void:
	print("== goods solver solution replay ==")
	for d in range(1, 7):
		for i in 4:
			var seed_value := 5000 + d * 97 + i * 7919
			var lvl := Gen.generate(seed_value, d)
			var capacity := int(lvl["shelf_capacity"])
			var solver := Solver.new()
			var sol: Array = solver.solve(lvl["shelves"], capacity, 30000, 80)
			check(not sol.is_empty() and not solver.limit_hit, "d=%d seed %d solver finds solution" % [d, seed_value])
			check(_replay_solution(lvl["shelves"], sol, capacity), "d=%d seed %d solver solution replays" % [d, seed_value])
			var copy: Dictionary = JSON.parse_string(JSON.stringify(lvl))
			copy["solution"] = sol
			check(bool(Validator.validate(copy)["ok"]), "d=%d seed %d validator accepts solver solution" % [d, seed_value])


func _replay_solution(shelves_in: Array, solution: Array, capacity: int) -> bool:
	var shelves := Rules.clone_shelves(shelves_in)
	for mv in solution:
		if not (mv is Array) or (mv as Array).size() != 2:
			return false
		var from_idx := int((mv as Array)[0])
		var to_idx := int((mv as Array)[1])
		if not Rules.can_move(shelves, from_idx, to_idx, capacity):
			return false
		if not bool(Rules.apply_move(shelves, from_idx, to_idx, capacity)["ok"]):
			return false
	return Rules.all_empty(shelves)


func test_sweep() -> void:
	print("== goods sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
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
			if not bool(res["ok"]):
				bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d errors=%s" % [seed_value, d, str(res["errors"])])
		check(bad == 0, "goods d=%d all seeds valid (bad=%d)" % [d, bad])
		print("  d=%d  gen=%d..%d ms  total=%d ms  invalid=%d" % [
			d, min_ms, max_ms, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	var exp_goods := int(dp["triple_count"]) * 3
	print("== goods daily (50 dates, difficulty %d, %d goods) ==" % [daily_d, exp_goods])
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("goods_sort", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		check(Rules.goods_count(lvl["shelves"]) == exp_goods, "daily %d goods (%s)" % [exp_goods, dt])
		check(bool(Validator.validate(lvl)["ok"]), "daily goods level valid (%s)" % dt)
	var locked_seed := Daily.for_date("goods_sort", "2026-12-28")
	check(locked_seed == 1723968019, "goods sort locked seed for 2026-12-28")
	print("  goods seed 2026-12-28 = %d" % locked_seed)
