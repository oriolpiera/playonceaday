extends SceneTree
## Headless tests for Cube Arrows rules, generator and validator.
## Run: godot --headless --path . -s tests/test_cube_generator.gd

const Gen := preload("res://games/cube_arrows/cube_generator.gd")
const Validator := preload("res://games/cube_arrows/cube_validator.gd")
const Rules := preload("res://games/cube_arrows/cube_rules.gd")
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


func _empty_faces(size: int) -> Array:
	var out: Array = []
	for _f in 6:
		var face: Array = []
		for _i in size * size:
			face.append(-1)
		out.append(face)
	return out


func test_rules() -> void:
	print("== cube rules ==")
	# 2x2: top-left points right into top-right (blocked), top-right points up (free).
	var face: Array = [1, 0, -1, -1]
	check(not Rules.is_removable(face, 2, 0), "arrow blocked by cell ahead")
	check(Rules.is_removable(face, 2, 1), "arrow pointing off the edge is free")
	check(Rules.solve_face(face, 2) == [1, 0], "greedy order clears the face")
	check(Rules.count_face_arrows(face) == 2, "arrow count")

	# 2x2 clockwise cycle: every arrow points at another arrow -> deadlock.
	var cycle: Array = [1, 2, 0, 3]
	for i in 4:
		check(not Rules.is_removable(cycle, 2, i), "cycle arrow %d blocked" % i)
	check(Rules.solve_face(cycle, 2).is_empty(), "cycle is unsolvable")

	# Multi-face level: global solution offsets by face * n * n.
	var faces := _empty_faces(2)
	faces[0][0] = 0
	faces[3][3] = 2
	check(Rules.count_arrows(faces) == 2, "two arrows across faces")
	check(Rules.solve_level(faces, 2) == [0, 15], "solution uses global indices")
	faces[1] = cycle.duplicate()
	check(Rules.solve_level(faces, 2).is_empty(), "one deadlocked face fails the cube")
	check(Rules.has_any_move(faces, 2), "other faces still have moves")
	check(not Rules.has_any_move(_empty_faces(2), 2), "empty cube has no moves")


func test_determinism() -> void:
	print("== cube determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== cube invariants ==")
	var expect_sizes := {1: 2, 2: 3, 3: 3, 4: 4, 5: 4, 6: 5}
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var n := int(expect_sizes[d])
		var dp := Gen.difficulty_params(d)
		check(str(lvl["game"]) == "cube_arrows", "game id")
		check(int(lvl["size"]) == n and int(lvl["size"]) == int(dp["size"]), "d=%d size" % d)
		check((lvl["faces"] as Array).size() == 6, "d=%d six faces" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty stored" % d)
		var total := 0
		for face in lvl["faces"]:
			check((face as Array).size() == n * n, "d=%d face grid" % d)
			var face_count := Rules.count_face_arrows(face)
			check(face_count >= 1, "d=%d face not empty" % d)
			for v in face:
				check(int(v) >= -1 and int(v) <= 3, "d=%d direction in range" % d)
			total += face_count
		check(total == Rules.count_arrows(lvl["faces"]), "d=%d arrow count matches" % d)
		check(total > 0, "d=%d arrows present" % d)
		check((lvl["solution"] as Array).size() == total, "d=%d solution length == arrows" % d)
		var res := Validator.validate(lvl)
		check(res["ok"], "d=%d valid: %s" % [d, str(res["errors"])])
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and Validator.validate(parsed)["ok"], "d=%d valid after JSON roundtrip" % d)


func test_rejects_bad_levels() -> void:
	print("== cube validator rejects bad levels ==")
	var base := Gen.generate(777, 2)

	var dup: Dictionary = JSON.parse_string(JSON.stringify(base))
	var sol: Array = dup["solution"]
	sol[sol.size() - 1] = sol[0]
	check(not Validator.validate(dup)["ok"], "duplicate arrow in solution rejected")

	var short_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	(short_solution["solution"] as Array).pop_back()
	check(not Validator.validate(short_solution)["ok"], "short solution rejected")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "sand_sort"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")

	var faces_not_array: Dictionary = JSON.parse_string(JSON.stringify(base))
	faces_not_array["faces"] = "nope"
	check(not Validator.validate(faces_not_array)["ok"], "faces not an array rejected")

	var face_not_array: Dictionary = JSON.parse_string(JSON.stringify(base))
	(face_not_array["faces"] as Array)[0] = "nope"
	check(not Validator.validate(face_not_array)["ok"], "face not an array rejected")

	var solution_not_array: Dictionary = JSON.parse_string(JSON.stringify(base))
	solution_not_array["solution"] = "nope"
	check(not Validator.validate(solution_not_array)["ok"], "solution not an array rejected")

	var solution_non_numeric: Dictionary = JSON.parse_string(JSON.stringify(base))
	(solution_non_numeric["solution"] as Array)[0] = [1]
	check(not Validator.validate(solution_non_numeric)["ok"], "non-numeric solution entry rejected")

	var size_not_number: Dictionary = JSON.parse_string(JSON.stringify(base))
	size_not_number["size"] = "big"
	check(not Validator.validate(size_not_number)["ok"], "non-numeric size rejected")

	var missing_key: Dictionary = JSON.parse_string(JSON.stringify(base))
	missing_key.erase("faces")
	check(not Validator.validate(missing_key)["ok"], "missing faces key rejected")

	var wrong_face_count: Dictionary = JSON.parse_string(JSON.stringify(base))
	(wrong_face_count["faces"] as Array).pop_back()
	check(not Validator.validate(wrong_face_count)["ok"], "five faces rejected")

	var wrong_cell_count: Dictionary = JSON.parse_string(JSON.stringify(base))
	((wrong_cell_count["faces"] as Array)[0] as Array).pop_back()
	check(not Validator.validate(wrong_cell_count)["ok"], "wrong face cell count rejected")

	var bad_dir: Dictionary = JSON.parse_string(JSON.stringify(base))
	((bad_dir["faces"] as Array)[0] as Array)[0] = 9
	check(not Validator.validate(bad_dir)["ok"], "invalid arrow direction rejected")

	var tiny: Dictionary = {
		"version": 1, "game": "cube_arrows", "seed": 1, "difficulty": 1, "size": 2,
		"faces": _empty_faces(2), "solution": [1, 0],
	}
	tiny["faces"][0] = [1, 0, -1, -1]
	check(Validator.validate(tiny)["ok"], "tiny hand-written level valid")

	var blocked_first: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	blocked_first["solution"] = [0, 1]
	check(not Validator.validate(blocked_first)["ok"], "blocked arrow in solution rejected")

	var empty_cell: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	empty_cell["faces"][0] = [0, -1, -1, -1]
	empty_cell["solution"] = [1]
	check(not Validator.validate(empty_cell)["ok"], "solution targeting an empty cell rejected")

	var out_of_range: Dictionary = JSON.parse_string(JSON.stringify(tiny))
	out_of_range["solution"] = [24]
	check(not Validator.validate(out_of_range)["ok"], "out-of-range arrow index rejected")

	var empty_cube: Dictionary = {
		"version": 1, "game": "cube_arrows", "seed": 1, "difficulty": 1, "size": 2,
		"faces": _empty_faces(2), "solution": [],
	}
	check(not Validator.validate(empty_cube)["ok"], "cube with no arrows rejected")


func test_sweep() -> void:
	print("== cube sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var min_arrows := 999999
		var max_arrows := 0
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
			var arrows := Rules.count_arrows(lvl["faces"])
			min_arrows = mini(min_arrows, arrows)
			max_arrows = maxi(max_arrows, arrows)
		check(bad == 0, "cube d=%d all seeds valid (bad=%d)" % [d, bad])
		print("  d=%d  arrows=%d..%d  gen=%d..%d ms  total=%d ms  invalid=%d" % [
			d, min_arrows, max_arrows, min_ms, max_ms, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	var exp_size: int = int(dp["size"])
	print("== cube daily (50 dates, difficulty %d, size %d) ==" % [daily_d, exp_size])
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("cube_arrows", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		check(int(lvl["size"]) == exp_size, "daily size %d (%s)" % [exp_size, dt])
		check(Validator.validate(lvl)["ok"], "daily cube level valid (%s)" % dt)
	print("  cube seed 2026-12-28 = %d" % Daily.for_date("cube_arrows", "2026-12-28"))
