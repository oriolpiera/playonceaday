extends SceneTree
## Headless tests for Sand Sort rules, solver, generator and validator.
## Run: godot --headless --path . -s tests/test_sand_generator.gd

const Gen := preload("res://games/sand_sort/sand_generator.gd")
const Validator := preload("res://games/sand_sort/sand_validator.gd")
const Rules := preload("res://games/sand_sort/sand_rules.gd")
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


func test_rules() -> void:
	print("== sand rules ==")
	# columns bottom -> top
	var cols: Array = [[0], [1, 1, 0]]
	var conv: Array = [{"id": 0, "color": 0, "remaining": 2}]
	var events := Rules.full_resolve(cols, conv)
	# bucket 0 collects col0's 0, then nothing else is colour 0 at a bottom -> stays with 1 remaining
	check(events.size() == 1, "only one accessible 0 collected (got %d)" % events.size())
	check(conv.size() == 1 and int(conv[0]["remaining"]) == 1, "bucket keeps leftover ammo")
	check((cols[0] as Array).is_empty() and int((cols[1] as Array)[0]) == 1, "col0 emptied, col1 bottom still 1")

	# round robin: two buckets share accessible blocks in conveyor order
	var cols2: Array = [[2, 2], [2, 2]]
	var conv2: Array = [
		{"id": 0, "color": 2, "remaining": 1},
		{"id": 1, "color": 2, "remaining": 1},
	]
	# each bucket needs 1; pass: b0 takes col0 (col0 now [2]); b1 takes col0 again (col0 empty) -> both leave
	var events2 := Rules.full_resolve(cols2, conv2)
	check(events2.size() == 2, "both buckets collect once (got %d)" % events2.size())
	check(conv2.is_empty(), "full buckets leave the conveyor")
	check(events2[0]["column"] == 0 and events2[1]["column"] == 0, "leftmost matching column drains first")

	# blocked sand: the second 1 sits above a 0 and is NOT accessible until a 0-bucket clears it
	var cols3: Array = [[1], [0, 1]]
	var conv3: Array = [{"id": 0, "color": 1, "remaining": 2}]
	var events3 := Rules.full_resolve(cols3, conv3)
	check(events3.size() == 1, "only the exposed 1 is collected (got %d)" % events3.size())
	check(int(conv3[0]["remaining"]) == 1, "bucket waits with leftover ammo")
	check(not Rules.columns_empty(cols3), "sand remains blocked")
	# add a 0-bucket: it clears the 0, which exposes the second 1 for the parked 1-bucket
	conv3.append({"id": 1, "color": 0, "remaining": 1})
	var events4 := Rules.full_resolve(cols3, conv3)
	check(events4.size() == 2, "0-bucket then parked 1-bucket both collect (got %d)" % events4.size())
	check(Rules.columns_empty(cols3) and conv3.is_empty(), "column emptied and both buckets removed")


func test_determinism() -> void:
	print("== sand determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== sand invariants ==")
	var expect := {
		1: {"colors": 2, "cap": 3, "buckets": 4, "cols": 4},
		2: {"colors": 3, "cap": 3, "buckets": 6, "cols": 5},
		3: {"colors": 3, "cap": 4, "buckets": 9, "cols": 6},
		4: {"colors": 4, "cap": 4, "buckets": 12, "cols": 7},
		5: {"colors": 4, "cap": 5, "buckets": 12, "cols": 7},
		6: {"colors": 5, "cap": 4, "buckets": 15, "cols": 8},
	}
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var e: Dictionary = expect[d]
		check(str(lvl["game"]) == "sand_sort", "game id")
		check(int(lvl["colors"]) == int(e["colors"]), "d=%d colors" % d)
		check(int(lvl["bucket_capacity"]) == int(e["cap"]), "d=%d capacity" % d)
		check((lvl["buckets"] as Array).size() == int(e["buckets"]), "d=%d bucket count" % d)
		check((lvl["columns"] as Array).size() == int(e["cols"]), "d=%d columns" % d)
		check((lvl["solution"] as Array).size() == int(e["buckets"]), "d=%d solution length" % d)
		check(int(lvl["conveyor_capacity"]) == 5, "d=%d conveyor capacity" % d)
		var res := Validator.validate(lvl)
		check(res["ok"], "d=%d valid: %s" % [d, str(res["errors"])])
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and Validator.validate(parsed)["ok"], "d=%d valid after JSON roundtrip" % d)
		var unlocked := 0
		for b in lvl["buckets"]:
			if not bool(b["locked"]):
				unlocked += 1
		check(unlocked >= 1, "d=%d at least one unlocked bucket" % d)


func test_rejects_bad_levels() -> void:
	print("== sand validator rejects bad levels ==")
	var base := Gen.generate(777, 2)

	var bad_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	var sol: Array = bad_solution["solution"]
	var tmp = sol[0]
	sol[0] = sol[sol.size() - 1]
	sol[sol.size() - 1] = tmp
	# swapping is not guaranteed to fail; instead duplicate a bucket index
	sol[sol.size() - 1] = sol[0]
	check(not Validator.validate(bad_solution)["ok"], "duplicate bucket in solution rejected")

	var bad_blocks: Dictionary = JSON.parse_string(JSON.stringify(base))
	((bad_blocks["columns"] as Array)[0] as Array).pop_back()
	check(not Validator.validate(bad_blocks)["ok"], "block count mismatch rejected")

	var all_locked: Dictionary = JSON.parse_string(JSON.stringify(base))
	for b in all_locked["buckets"]:
		(b as Dictionary)["locked"] = true
	check(not Validator.validate(all_locked)["ok"], "all buckets locked rejected")

	var short_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	(short_solution["solution"] as Array).pop_back()
	check(not Validator.validate(short_solution)["ok"], "short solution rejected")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "bolt_sort"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")

	# force sending a locked bucket: solution starts with a locked bucket
	var locked_first: Dictionary = JSON.parse_string(JSON.stringify(base))
	var locked_idx := -1
	for i in (locked_first["buckets"] as Array).size():
		if (locked_first["buckets"] as Array)[i].has("locked") and bool((locked_first["buckets"] as Array)[i]["locked"]):
			locked_idx = i
			break
	if locked_idx >= 0:
		var sol_lf: Array = locked_first["solution"]
		var pos := sol_lf.find(locked_idx)
		if pos > 0:
			sol_lf.remove_at(pos)
			sol_lf.push_front(locked_idx)
			check(not Validator.validate(locked_first)["ok"], "sending a locked bucket rejected")


func test_sweep() -> void:
	print("== sand sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var max_h := 0
		var locked_tot := 0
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
			for col in lvl["columns"]:
				max_h = maxi(max_h, (col as Array).size())
			for b in lvl["buckets"]:
				if bool(b["locked"]):
					locked_tot += 1
		check(bad == 0, "sand d=%d all seeds valid (bad=%d)" % [d, bad])
		print("  d=%d  max_height=%d  avg_locked=%.1f  gen=%d..%d ms  total=%d ms  invalid=%d" % [
			d, max_h, float(locked_tot) / float(SEEDS_PER_DIFFICULTY), min_ms, max_ms, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d: int = int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	var exp_buckets: int = int(dp["colors"]) * int(dp["per_color"])
	print("== sand daily (50 dates, difficulty %d, %d buckets) ==" % [daily_d, exp_buckets])
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("sand_sort", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		check((lvl["buckets"] as Array).size() == exp_buckets, "daily %d buckets (%s)" % [exp_buckets, dt])
		check(Validator.validate(lvl)["ok"], "daily sand level valid (%s)" % dt)
	print("  sand seed 2026-12-28 = %d" % Daily.for_date("sand_sort", "2026-12-28"))
