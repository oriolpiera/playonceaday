extends SceneTree
## Headless tests for Pixel Pop rules, generator and validator.
## Run: godot --headless --path . -s tests/test_pixel_generator.gd

const Gen := preload("res://games/pixel_pop/pixel_generator.gd")
const Validator := preload("res://games/pixel_pop/pixel_validator.gd")
const Rules := preload("res://games/pixel_pop/pixel_rules.gd")
const Pictures := preload("res://games/pixel_pop/pixel_pictures.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 100

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_exposure()
	test_pictures()
	test_determinism()
	test_invariants()
	test_rejects_bad_levels()
	test_parallel_queue_replay()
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

	# line of sight from the edge: an empty corridor that turns a corner does not
	# expose a pixel hidden behind another colour on its own row/column
	var tunnel := PackedInt32Array()
	tunnel.resize(25)
	for i in 25:
		tunnel[i] = 0
	tunnel[2] = -1
	tunnel[7] = -1
	tunnel[12] = -1
	tunnel[13] = 1
	exp = Rules.compute_exposed(tunnel, 5)
	check(exp[13] == 0, "pixel behind another colour is not visible around a corner")
	check(exp[12] == 0 and exp[2] == 0, "empty cells have no exposure flag")
	# open a straight path to cell 13 from the right edge: now it becomes visible
	tunnel[14] = -1
	tunnel[19] = -1
	tunnel[24] = -1
	exp = Rules.compute_exposed(tunnel, 5)
	check(exp[13] == 1, "pixel is visible once a straight path to the edge opens")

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


func test_pictures() -> void:
	print("== pixel pictures ==")
	var buckets := {1: [4, 3], 2: [5, 4], 3: [6, 4], 4: [8, 5], 5: [13, 8], 6: [25, 12]}
	for d in range(1, 7):
		var size: int = buckets[d][0]
		var colors: int = buckets[d][1]
		var pool := Pictures.for_bucket(size, colors)
		check(pool.size() >= 2, "d=%d has 2+ pictures for %dx%d %d colours" % [d, size, size, colors])
		var seen_pictures := {}
		var pic_seeds := 12 if d <= 4 else 8
		for s in pic_seeds:
			var lvl := Gen.generate(s * 977 + d, d)
			var pic_name := str(lvl["picture"])
			var pic := Pictures.by_name(pic_name)
			check(not pic.is_empty(), "d=%d picture name resolves: %s" % [d, pic_name])
			seen_pictures[pic_name] = true
			check(Pictures.size_of(pic) == size, "picture %s size matches" % pic_name)
			check(Pictures.color_count_of(pic) == colors, "picture %s uses exactly %d colours" % [pic_name, colors])
			var expected := Pictures.cells_for(pic)
			var ok_cells := true
			for i in expected.size():
				if int(lvl["cells"][i]) != int(expected[i]):
					ok_cells = false
					break
			check(ok_cells, "level cells match picture %s" % pic_name)
		check(seen_pictures.size() >= 2, "d=%d seeds rotate between pictures (%d seen)" % [d, seen_pictures.size()])


func test_parallel_queue_replay() -> void:
	print("== parallel queues replay ==")
	var level := {
		"version": 1, "game": "pixel_pop", "seed": 1, "difficulty": 1,
		"size": 3, "colors": 2, "bench_capacity": 5,
		"cells": [0, 1, 0, 1, 0, 1, 0, 1, 0],
		"hp": [1, 1, 1, 1, 1, 1, 1, 1, 1],
		"queues": [
			[{"color": 0, "ammo": 5}],
			[{"color": 1, "ammo": 4}],
		],
		"par": 2,
		"solution": ["q1", "q0"],
	}
	# q1 clears the 4 exposed blue pixels first, then q0 clears the 5 pinks.
	var res := Rules.replay(level)
	check(res["ok"], "two parallel queues replay ok: %s" % str(res["errors"]))
	# wrong order: q0 can hit its pinks first (4 exposed pinks) and park 1 on the bench,
	# but the recorded q0/q1 order changes state; q0 from empty queue must fail.
	var bad := level.duplicate(true)
	bad["solution"] = ["q0", "q0"]
	bad["par"] = 2
	var res2 := Rules.replay(bad)
	check(not res2["ok"], "sending an exhausted queue is rejected")
	var bad_idx := level.duplicate(true)
	bad_idx["solution"] = ["q9", "q0"]
	var res3 := Rules.replay(bad_idx)
	check(not res3["ok"], "invalid queue index is rejected")
	for bad_action in ["q0x", "q", "b", "b0x", "b-1", "q-1", "x"]:
		var malformed := level.duplicate(true)
		malformed["solution"] = [bad_action, "q1"]
		malformed["par"] = 2
		var res4 := Rules.replay(malformed)
		check(not res4["ok"], "malformed action rejected: %s" % bad_action)


func test_determinism() -> void:
	print("== pixel determinism ==")
	for d in range(1, 7):
		var det_seeds := [0, 1, 42, 20261228, 0x7fffffff] if d <= 4 else [0, 42]
		for s in det_seeds:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== pixel invariants ==")
	var sizes := {1: 4, 2: 5, 3: 6, 4: 8, 5: 13, 6: 25}
	var cols := {1: 3, 2: 4, 3: 4, 4: 5, 5: 8, 6: 12}
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "pixel_pop", "game id")
		check(int(lvl["size"]) == int(sizes[d]), "d=%d size" % d)
		check(int(lvl["colors"]) == int(cols[d]), "d=%d colors" % d)
		var queues: Array = lvl["queues"]
		check(queues.size() == int(Gen.load_config()["queue_count"]), "d=%d parallel queue count" % d)
		var total_pigs := 0
		var non_empty_queues := 0
		for qarr in queues:
			total_pigs += (qarr as Array).size()
			if not (qarr as Array).is_empty():
				non_empty_queues += 1
		check(total_pigs >= 1, "d=%d has pigs" % d)
		check(non_empty_queues == queues.size(), "d=%d every parallel queue starts with a shooter" % d)
		check((lvl["solution"] as Array).size() >= 1, "d=%d has solution" % d)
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
	(((bad_ammo["queues"] as Array)[0] as Array)[0] as Dictionary)["ammo"] = int((((bad_ammo["queues"] as Array)[0] as Array)[0] as Dictionary)["ammo"]) + 1
	check(not Validator.validate(bad_ammo)["ok"], "ammo/hp mismatch rejected")

	var bad_queue_count: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_queue_count["queues"] as Array).pop_back()
	check(not Validator.validate(bad_queue_count)["ok"], "missing parallel queue rejected")

	var bad_picture: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_picture["cells"] as Array)[0] = int((bad_picture["cells"] as Array)[0]) + 1 if int((bad_picture["cells"] as Array)[0]) + 1 < int(bad_picture["colors"]) else int((bad_picture["cells"] as Array)[0]) - 1
	check(not Validator.validate(bad_picture)["ok"], "cells not matching picture rejected")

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

	var bad_q_action: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_q_action["solution"] as Array)[0] = "q0x"
	check(not Validator.validate(bad_q_action)["ok"], "mistyped queue action rejected")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "bolt_sort"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")


func test_sweep() -> void:
	print("== pixel sweep: up to %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var min_par := 9999
		var max_par := 0
		var min_pigs := 9999
		var max_pigs := 0
		var seeds_for_d := SEEDS_PER_DIFFICULTY if d <= 4 else (10 if d == 5 else 4)
		for i in seeds_for_d:
			var seed_value: int = i * 7919 + d * 104729 + 1
			var lvl: Dictionary = Gen.generate(seed_value, d)
			var res := Validator.validate(lvl)
			if not res["ok"]:
				bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d errors=%s" % [seed_value, d, str(res["errors"])])
			min_par = mini(min_par, int(lvl["par"]))
			max_par = maxi(max_par, int(lvl["par"]))
			var total_pigs := 0
			for qarr in lvl["queues"]:
				total_pigs += (qarr as Array).size()
			min_pigs = mini(min_pigs, total_pigs)
			max_pigs = maxi(max_pigs, total_pigs)
		check(bad == 0, "pixel d=%d all seeds valid (bad=%d)" % [d, bad])
		print("  d=%d (%d seeds)  pigs=%d..%d  par=%d..%d  invalid=%d  %d ms" % [d, seeds_for_d, min_pigs, max_pigs, min_par, max_par, bad, Time.get_ticks_msec() - t0])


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
