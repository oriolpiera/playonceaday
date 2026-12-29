extends SceneTree
## Headless tests for Block Jam rules, solver, generator and validator.
## Run: godot --headless --path . -s tests/test_block_jam_generator.gd

const Gen := preload("res://games/block_jam/block_jam_generator.gd")
const Validator := preload("res://games/block_jam/block_jam_validator.gd")
const Rules := preload("res://games/block_jam/block_jam_rules.gd")
const Solver := preload("res://games/block_jam/block_jam_solver.gd")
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
	test_solver_agreement()
	test_sweep()
	test_daily()
	print("\n%d checks, %d failures, %d ms" % [_checks, _failures, Time.get_ticks_msec() - t0])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level() -> Dictionary:
	return {
		"version": 1, "game": "block_jam", "seed": 1, "difficulty": 1,
		"width": 4, "height": 4, "colors": 2,
		"walls": [[1, 2]],
		"gates": [
			{"side": "top", "index": 0, "span": 2, "color": 0},
			{"side": "right", "index": 1, "span": 2, "color": 1},
		],
		"blocks": [
			{"x": 0, "y": 2, "w": 1, "h": 1, "color": 0},
			{"x": 2, "y": 1, "w": 2, "h": 1, "color": 1},
		],
		"solution": [
			{"block": 0, "dir": 0, "exit": true},
			{"block": 1, "dir": 1, "exit": true},
		],
	}


func test_rules() -> void:
	print("== block jam rules ==")
	var lvl := _tiny_level()
	var st := Rules.make_state(lvl)
	check(Rules.blocks_left(st) == 2, "two blocks present")
	check(Rules.max_in_board_steps(lvl, st, 0, 3) == 0, "left border stops 1x1")
	check(Rules.max_in_board_steps(lvl, st, 0, 2) == 1, "slide down one step")
	check(Rules.max_in_board_steps(lvl, st, 0, 1) == 0, "wall at 1,2 blocks right of block 0")
	check(not Rules.can_exit_in_dir(lvl, st, 0, 2), "bottom has no gate")
	check(Rules.can_exit_in_dir(lvl, st, 0, 0), "matching top gate clear path")
	check(Rules.can_exit_in_dir(lvl, st, 1, 1), "matching right gate clear path")
	check(not Rules.can_exit_in_dir(lvl, st, 1, 3), "no left gate")

	# Sliding into a wall is rejected and leaves state unchanged.
	var res := Rules.apply_move(lvl, st, 0, 1, 1, false)
	check(not res["ok"], "blocked slide into wall rejected")
	check(int(st[0]["x"]) == 0 and int(st[0]["y"]) == 2, "blocked move leaves state unchanged")
	res = Rules.apply_move(lvl, st, 0, 2, 2, false)
	check(not res["ok"], "slide past board edge rejected")
	res = Rules.apply_move(lvl, st, 0, 2, 1, false)
	check(res["ok"] and int(st[0]["y"]) == 3, "legal slide by one step")
	# reset and test exit
	st = Rules.make_state(lvl)
	res = Rules.apply_move(lvl, st, 0, 0, 0, true)
	check(res["ok"] and bool(res["exited"]), "matching exit accepted")
	check(not bool(st[0]["present"]), "exited block removed")
	check(Rules.blocks_left(st) == 1, "one block left")
	check(Rules.can_exit_in_dir(lvl, st, 1, 1), "second block still exits")
	check(not Rules.is_stuck(lvl, st), "not stuck while moves remain")
	res = Rules.apply_move(lvl, st, 1, 1, 0, true)
	check(res["ok"] and Rules.blocks_left(st) == 0, "all blocks exited")
	check(not Rules.is_stuck(lvl, st), "empty board is not stuck")
	check(not Rules.has_any_legal_move(lvl, st), "empty board has no moves")

	# Mismatched gate blocks exit.
	var mismatch := _tiny_level()
	mismatch["gates"] = [
		{"side": "top", "index": 0, "span": 2, "color": 1},
		{"side": "bottom", "index": 0, "span": 2, "color": 0},
	]
	var mst := Rules.make_state(mismatch)
	check(not Rules.can_exit_in_dir(mismatch, mst, 0, 0), "mismatched top gate blocks block 0")
	check(Rules.can_exit_in_dir(mismatch, mst, 0, 2), "matching bottom gate works")

	# Blocking by another block.
	var block_lvl := {
		"version": 1, "game": "block_jam", "seed": 2, "difficulty": 1,
		"width": 4, "height": 4, "colors": 2,
		"walls": [],
		"gates": [
			{"side": "top", "index": 1, "span": 2, "color": 0},
			{"side": "bottom", "index": 0, "span": 2, "color": 1},
		],
		"blocks": [
			{"x": 1, "y": 2, "w": 1, "h": 1, "color": 0},
			{"x": 1, "y": 0, "w": 1, "h": 1, "color": 1},
		],
		"solution": [],
	}
	var bst := Rules.make_state(block_lvl)
	check(not Rules.can_exit_in_dir(block_lvl, bst, 0, 0), "blocker in gate path stops exit")
	check(Rules.max_in_board_steps(block_lvl, bst, 0, 0) == 1, "can slide up one below blocker")
	check(Rules.apply_move(block_lvl, bst, 0, 0, 1, false)["ok"], "slide below blocker")
	check(Rules.blocks_left(bst) == 2, "still two blocks")
	# A 2x2 needs a gate wide enough for its leading edge.
	var wide := {
		"version": 1, "game": "block_jam", "seed": 3, "difficulty": 1,
		"width": 4, "height": 4, "colors": 1,
		"walls": [],
		"gates": [{"side": "top", "index": 0, "span": 1, "color": 0}],
		"blocks": [{"x": 0, "y": 1, "w": 2, "h": 2, "color": 0}],
		"solution": [],
	}
	var wst := Rules.make_state(wide)
	check(not Rules.can_exit_in_dir(wide, wst, 0, 0), "narrow gate does not fit wide block")
	wide["gates"][0]["span"] = 2
	check(Rules.can_exit_in_dir(wide, wst, 0, 0), "wide gate fits 2x2 block")


func test_determinism() -> void:
	print("== block jam determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== block jam invariants ==")
	var expect := {
		1: {"w": 6, "blocks": 4, "colors": 3},
		2: {"w": 6, "blocks": 5, "colors": 3},
		3: {"w": 7, "blocks": 7, "colors": 4},
		4: {"w": 8, "blocks": 8, "colors": 5},
		5: {"w": 8, "blocks": 10, "colors": 5},
		6: {"w": 9, "blocks": 12, "colors": 6},
	}
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var e: Dictionary = expect[d]
		check(str(lvl["game"]) == "block_jam", "game id")
		check(int(lvl["width"]) == int(e["w"]) and int(lvl["height"]) == int(e["w"]), "d=%d board size" % d)
		check((lvl["blocks"] as Array).size() == int(e["blocks"]), "d=%d block count" % d)
		check(int(lvl["colors"]) == int(e["colors"]), "d=%d colors" % d)
		check((lvl["gates"] as Array).size() == (lvl["blocks"] as Array).size(), "d=%d one gate per block" % d)
		check((lvl["solution"] as Array).size() >= int(e["blocks"]), "d=%d solution clears blocks" % d)
		check((lvl["walls"] as Array).size() == int(Gen.difficulty_params(d)["walls"]), "d=%d wall count" % d)
		var res := Validator.validate(lvl)
		check(res["ok"], "d=%d valid: %s" % [d, str(res["errors"])])
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and Validator.validate(parsed)["ok"], "d=%d valid after JSON roundtrip" % d)


func test_rejects_bad_levels() -> void:
	print("== block jam validator rejects bad levels ==")
	var base := Gen.generate(777, 2)

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "bolt_sort"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")

	var missing: Dictionary = JSON.parse_string(JSON.stringify(base))
	missing.erase("gates")
	check(not Validator.validate(missing)["ok"], "missing gates rejected")

	var bad_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	bad_solution["solution"] = []
	check(not Validator.validate(bad_solution)["ok"], "empty solution rejected")

	var bad_move: Dictionary = JSON.parse_string(JSON.stringify(base))
	var sol: Array = bad_move["solution"]
	(sol[0] as Dictionary)["dir"] = 2
	check(not Validator.validate(bad_move)["ok"], "illegal first move rejected")

	var out_of_range: Dictionary = JSON.parse_string(JSON.stringify(base))
	((out_of_range["solution"] as Array)[0] as Dictionary)["block"] = 99
	check(not Validator.validate(out_of_range)["ok"], "out-of-range block rejected")

	var overlap: Dictionary = JSON.parse_string(JSON.stringify(base))
	var blocks: Array = overlap["blocks"]
	((blocks[1] as Dictionary))["x"] = int((blocks[0] as Dictionary)["x"])
	((blocks[1] as Dictionary))["y"] = int((blocks[0] as Dictionary)["y"])
	check(not Validator.validate(overlap)["ok"], "overlapping blocks rejected")

	var wall_overlap: Dictionary = JSON.parse_string(JSON.stringify(base))
	var b0: Dictionary = (wall_overlap["blocks"] as Array)[0]
	(wall_overlap["walls"] as Array).append([int(b0["x"]), int(b0["y"])])
	check(not Validator.validate(wall_overlap)["ok"], "block overlapping wall rejected")

	var bad_gate: Dictionary = JSON.parse_string(JSON.stringify(base))
	((bad_gate["gates"] as Array)[0] as Dictionary)["side"] = "middle"
	check(not Validator.validate(bad_gate)["ok"], "invalid gate side rejected")

	var gate_overlap: Dictionary = JSON.parse_string(JSON.stringify(base))
	var g0: Dictionary = (gate_overlap["gates"] as Array)[0]
	var g1: Dictionary = (gate_overlap["gates"] as Array)[1]
	(g1 as Dictionary)["side"] = g0["side"]
	(g1 as Dictionary)["index"] = g0["index"]
	check(not Validator.validate(gate_overlap)["ok"], "overlapping gates rejected")

	var tiny := _tiny_level()
	check(Validator.validate(tiny)["ok"], "tiny hand-written level valid")

	var whole_float: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	(whole_float["blocks"][0] as Dictionary)["x"] = 0.0
	check(Validator.validate(whole_float)["ok"], "integer-valued float accepted from JSON")

	var frac_block: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	(frac_block["blocks"][0] as Dictionary)["x"] = 0.9
	check(not Validator.validate(frac_block)["ok"], "fractional block coordinate rejected")

	var frac_gate: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	(frac_gate["gates"][0] as Dictionary)["index"] = 0.5
	check(not Validator.validate(frac_gate)["ok"], "fractional gate index rejected")

	var frac_wall: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	(frac_wall["walls"][0] as Array)[0] = 0.5
	check(not Validator.validate(frac_wall)["ok"], "fractional wall coordinate rejected")

	var frac_move: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	((frac_move["solution"] as Array)[0] as Dictionary)["block"] = 0.5
	check(not Validator.validate(frac_move)["ok"], "fractional solution block index rejected")

	var tiny_bad: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	((tiny_bad["solution"] as Array)[0] as Dictionary)["dir"] = 2
	check(not Validator.validate(tiny_bad)["ok"], "blocked exit in solution rejected")

	var tiny_blocked: Dictionary = _tiny_level()
	tiny_blocked["blocks"][1]["x"] = 1
	tiny_blocked["blocks"][1]["y"] = 2
	tiny_blocked["blocks"][0]["x"] = 0
	tiny_blocked["blocks"][0]["y"] = 1
	check(not Validator.validate(tiny_blocked)["ok"], "mismatched/blocked solution rejected")


func test_solver_agreement() -> void:
	print("== block jam solver vs validator ==")
	var tiny := _tiny_level()
	var solver := Solver.new()
	var sol := solver.solve(tiny, 10000)
	check(not sol.is_empty(), "solver solves tiny level")
	var with_sol: Dictionary = tiny.duplicate(true)
	with_sol["solution"] = sol
	check(Validator.validate(with_sol)["ok"], "validator accepts solver solution")

	var unsolvable := _tiny_level()
	unsolvable["gates"] = [
		{"side": "top", "index": 0, "span": 2, "color": 1},
		{"side": "right", "index": 1, "span": 2, "color": 1},
	]
	check(solver.solve(unsolvable, 10000).is_empty(), "solver rejects unsolvable level")
	unsolvable["solution"] = [{"block": 0, "dir": 0, "exit": true}]
	check(not Validator.validate(unsolvable)["ok"], "validator rejects unsolvable solution")

	var boxed := {
		"version": 1, "game": "block_jam", "seed": 4, "difficulty": 1,
		"width": 4, "height": 4, "colors": 1,
		"walls": [[1, 2], [3, 2], [2, 1], [2, 3]],
		"gates": [{"side": "top", "index": 0, "span": 2, "color": 0}],
		"blocks": [{"x": 2, "y": 2, "w": 1, "h": 1, "color": 0}],
		"solution": [],
	}
	check(Rules.is_stuck(boxed, Rules.make_state(boxed)), "fully boxed block is stuck")
	check(Solver.new().solve(boxed, 10000).is_empty(), "solver rejects boxed stuck board")


func test_sweep() -> void:
	print("== block jam sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var solver_bad := 0
		var min_blocks := 999999
		var max_blocks := 0
		var min_ms := 999999
		var max_ms := 0
		var min_sol := 999999
		var max_sol := 0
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
			var solver := Solver.new()
			var solved: Array = solver.solve(lvl, 60000)
			if solved.is_empty():
				solver_bad += 1
			else:
				var check_lvl: Dictionary = lvl.duplicate(true)
				check_lvl["solution"] = solved
				if not Validator.validate(check_lvl)["ok"]:
					solver_bad += 1
			var blocks_n := (lvl["blocks"] as Array).size()
			var sol_n := (lvl["solution"] as Array).size()
			min_blocks = mini(min_blocks, blocks_n)
			max_blocks = maxi(max_blocks, blocks_n)
			min_sol = mini(min_sol, sol_n)
			max_sol = maxi(max_sol, sol_n)
		check(bad == 0, "block jam d=%d all seeds valid (bad=%d)" % [d, bad])
		check(solver_bad == 0, "block jam d=%d solver agrees with validator (bad=%d)" % [d, solver_bad])
		print("  d=%d  blocks=%d..%d  moves=%d..%d  gen=%d..%d ms  total=%d ms  invalid=%d" % [
			d, min_blocks, max_blocks, min_sol, max_sol, min_ms, max_ms, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	print("== block jam daily (50 dates, difficulty %d, %dx%d, %d blocks) ==" % [
		daily_d, int(dp["width"]), int(dp["height"]), int(dp["blocks"])])
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("block_jam", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		check((lvl["blocks"] as Array).size() == int(dp["blocks"]), "daily %d blocks (%s)" % [int(dp["blocks"]), dt])
		check(Validator.validate(lvl)["ok"], "daily block jam level valid (%s)" % dt)
	print("  block_jam seed 2026-12-28 = %d" % Daily.for_date("block_jam", "2026-12-28"))
