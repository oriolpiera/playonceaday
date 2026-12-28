extends SceneTree
## Headless tests for Lights Out solver, generator and validator.
## Run: godot --headless --path . -s tests/test_lights_generator.gd

const Gen := preload("res://games/lights_out/lights_generator.gd")
const Validator := preload("res://games/lights_out/lights_validator.gd")
const Solver := preload("res://games/lights_out/light_solver.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 120

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_solver_vs_bfs(3)
	test_solver_vs_bfs(4)
	test_solver_consistency(5)
	test_solver_consistency(6)
	test_solver_consistency(7)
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


func test_solver_vs_bfs(n: int) -> void:
	print("== solver vs brute-force BFS (%dx%d) ==" % [n, n])
	var m := n * n
	var pmasks := Solver.press_masks(n)
	var dist := {0: 0}
	var queue: Array[int] = [0]
	var head := 0
	while head < queue.size():
		var s: int = queue[head]
		head += 1
		var d: int = int(dist[s]) + 1
		for k in m:
			var t: int = s ^ int(pmasks[k])
			if not dist.has(t):
				dist[t] = d
				queue.append(t)
	var bad := 0
	for state in dist:
		var expected: int = dist[state]
		var got: int = Solver.solve_min(int(state), n)
		if got != expected:
			bad += 1
			if bad <= 3:
				printerr("  state=%d expected=%d got=%d" % [int(state), expected, got])
	check(bad == 0, "solver matches BFS distance for all %d reachable %dx%d states" % [dist.size(), n, n])
	# sample unsolvable states
	var unsolvable_tested := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 99 + n
	for _i in 200:
		var s := rng.randi_range(0, (1 << m) - 1)
		if not dist.has(s):
			check(Solver.solve_min(s, n) == -1, "unsolvable state rejected (%dx%d)" % [n, n])
			unsolvable_tested += 1
			if unsolvable_tested >= 20:
				break
	print("  reachable=%d unsolvable_samples=%d" % [dist.size(), unsolvable_tested])


func test_solver_consistency(n: int) -> void:
	print("== solver consistency (%dx%d) ==" % [n, n])
	var m := n * n
	var rng := RandomNumberGenerator.new()
	rng.seed = 555 + n
	var par_min := 999
	var par_max := 0
	for i in 300:
		var state := _random_bits(rng, m)
		if state == 0:
			continue
		var min_taps := Solver.solve_min(state, n)
		if min_taps < 0:
			continue
		var bits := Solver.solve_bits(state, n)
		check(bits >= 0, "solvable state has press bits")
		check(Solver.lit_count(bits) == min_taps, "press count equals solve_min")
		check(Solver.apply_presses(state, bits, n) == 0, "press bits clear the board")
		check(Solver.solve_cells(state, n).size() == min_taps, "solve_cells size matches")
		par_min = mini(par_min, min_taps)
		par_max = maxi(par_max, min_taps)
	print("  min taps range %d..%d" % [par_min, par_max])


func _random_bits(rng: RandomNumberGenerator, bits: int) -> int:
	# randi_range breaks above 2^31; build the mask bit by bit instead.
	var x := 0
	for i in bits:
		if (rng.randi() & 1) == 1:
			x |= 1 << i
	return x


func test_determinism() -> void:
	print("== lights determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== lights invariants ==")
	var sizes := {1: 4, 2: 5, 3: 6, 4: 6, 5: 7, 6: 7}
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "lights_out", "game id")
		check(int(lvl["size"]) == int(sizes[d]), "d=%d size" % d)
		var params := Gen.difficulty_params(d)
		check(int(lvl["par"]) >= 1 and int(lvl["par"]) <= int(params["scramble_max"]), "d=%d par in 1..scramble_max" % d)
		var res := Validator.validate(lvl)
		check(res["ok"], "d=%d valid: %s" % [d, str(res["errors"])])
		# state survives JSON roundtrip
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and Validator.validate(parsed)["ok"], "d=%d valid after JSON roundtrip" % d)


func test_rejects_bad_levels() -> void:
	print("== lights validator rejects bad levels ==")
	var base := Gen.generate(777, 2)
	var wrong_par: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_par["par"] = int(wrong_par["par"]) + 1
	check(not Validator.validate(wrong_par)["ok"], "wrong par rejected")

	var zero: Dictionary = JSON.parse_string(JSON.stringify(base))
	zero["state"] = 0
	check(not Validator.validate(zero)["ok"], "state 0 rejected")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "pipe_rotate"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")

	var too_big: Dictionary = JSON.parse_string(JSON.stringify(base))
	too_big["size"] = 8
	check(not Validator.validate(too_big)["ok"], "size 8 rejected")

	# an unsolvable state on 5x5 (dim nullspace -> many unreachable states)
	var unsolvable_level := {
		"version": 1, "game": "lights_out", "seed": 1, "difficulty": 2,
		"size": 5, "state": _find_unsolvable(5), "par": 1,
	}
	check(not Validator.validate(unsolvable_level)["ok"], "unsolvable state rejected")


func _find_unsolvable(n: int) -> int:
	for s in range(1, 5000):
		if Solver.solve_min(s, n) < 0:
			return s
	return 1


func test_sweep() -> void:
	print("== lights sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var min_par := 999
		var max_par := 0
		var min_lit := 999
		var max_lit := 0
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
			var lit := Solver.lit_count(int(lvl["state"]))
			min_lit = mini(min_lit, lit)
			max_lit = maxi(max_lit, lit)
		check(bad == 0, "lights d=%d all seeds valid (bad=%d)" % [d, bad])
		print("  d=%d  par=%d..%d  lit=%d..%d  invalid=%d  %d ms" % [d, min_par, max_par, min_lit, max_lit, bad, Time.get_ticks_msec() - t0])


func test_daily() -> void:
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	var exp_size: int = int(dp["size"])
	print("== lights daily (100 dates, difficulty %d, %dx%d) ==" % [daily_d, exp_size, exp_size])
	for i in 100:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("lights_out", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		check(int(lvl["size"]) == exp_size, "daily %dx%d (%s)" % [exp_size, exp_size, dt])
		check(Validator.validate(lvl)["ok"], "daily lights level valid (%s)" % dt)
	print("  lights seed 2026-12-28 = %d" % Daily.for_date("lights_out", "2026-12-28"))
