extends SceneTree
## Headless tests for Sushi Skewers rules, generator and validator.
## Run: godot --headless --path . -s tests/test_sushi_skewers_generator.gd

const Gen := preload("res://games/sushi_skewers/sushi_generator.gd")
const Validator := preload("res://games/sushi_skewers/sushi_validator.gd")
const Rules := preload("res://games/sushi_skewers/sushi_rules.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const EXPECTED := {
	1: {"skewers": 5, "kinds": 3, "active": 2, "belt": 10, "orders": 4, "min": 2, "max": 3},
	2: {"skewers": 5, "kinds": 4, "active": 2, "belt": 10, "orders": 6, "min": 2, "max": 4},
	3: {"skewers": 5, "kinds": 4, "active": 3, "belt": 10, "orders": 8, "min": 3, "max": 5},
	4: {"skewers": 5, "kinds": 5, "active": 3, "belt": 10, "orders": 10, "min": 4, "max": 6},
	5: {"skewers": 5, "kinds": 5, "active": 3, "belt": 10, "orders": 11, "min": 4, "max": 6},
	6: {"skewers": 5, "kinds": 6, "active": 4, "belt": 10, "orders": 12, "min": 5, "max": 7},
}

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_rules()
	test_closure()
	test_pick_and_stuck()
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


func test_config() -> void:
	print("== sushi config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var row: Dictionary = (cfg["difficulties"] as Array)[d - 1]
		check(int(row["level"]) == d, "row %d has level %d" % [d, d])
		check(int(row["skewer_count"]) == 5, "row %d uses 5 skewers" % d)
		check(int(row["belt_capacity"]) >= 2, "row %d has belt capacity" % d)
	check(Registry.title("sushi_skewers") == "SUSHI SKEWERS", "registry title")
	check(Registry.resolve_difficulty("sushi_skewers", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("sushi_skewers") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("sushi_skewers", "practice", 0) == 3, "registry practice default")


func test_rules() -> void:
	print("== sushi rules ==")
	check(Rules.total_pieces([[0, 1], [2]]) == 3, "total_pieces")
	check(Rules.remaining_pieces([[0, 1], [], [2]]) == 3, "remaining_pieces")
	var orders: Array = [[0, 1], [2], [1, 1]]
	var progress: Array = [2, 0, 0]
	check(Rules.active_order_ids(orders, progress, 2) == [1, 2], "active order ids skip served")
	check(Rules.active_order_ids(orders, progress, 1) == [1], "active window of 1")
	check(Rules.next_need(orders, [1, 0, 0], 0) == 1, "next_need returns recipe piece")
	check(Rules.next_need(orders, [2, 0, 0], 0) == -1, "next_need -1 for served order")
	check(not Rules.all_served(orders, [2, 1, 1]), "all_served false")
	check(Rules.all_served([[0], [1]], [1, 1]), "all_served true")
	check(Rules.served_pieces(orders, [1, 1, 2]) == 4, "served_pieces")
	check(Rules.orders_served(orders, [2, 0, 2]) == 2, "orders_served")
	var grouped := Rules.group_recipe([0, 0, 5], 1)
	check(grouped.size() == 2, "group_recipe merges repeated kinds")
	check(int(grouped[0]["kind"]) == 0 and int(grouped[0]["count"]) == 2 and int(grouped[0]["served"]) == 1, "group_recipe first group")
	check(int(grouped[1]["kind"]) == 5 and int(grouped[1]["count"]) == 1 and int(grouped[1]["served"]) == 0, "group_recipe second group")
	check(Rules.can_pick([[0], []], [], 3, 0), "can pick non-empty skewer")
	check(not Rules.can_pick([[0], []], [], 3, 1), "cannot pick empty skewer")
	check(not Rules.can_pick([[0], []], [1, 2], 2, 0), "cannot pick when belt full")
	check(not Rules.can_pick([[0], []], [], 3, -1) and not Rules.can_pick([[0], []], [], 3, 5), "out-of-range skewer rejected")
	check(Rules.top_kind([[1, 2], []], 0) == 2, "top_kind returns top")
	check(Rules.top_kind([[1, 2], []], 1) == -1, "top_kind -1 empty")
	check(Rules.has_any_action([[0], []], [], 2), "has_any_action true")
	check(not Rules.has_any_action([[], []], [], 2), "no action without pieces")
	check(not Rules.has_any_action([[0]], [1, 2], 2), "no action with full belt")

	# Deep clones.
	var skewers: Array = [[1, 2]]
	var clone := Rules.clone_skewers(skewers)
	(clone[0] as Array).pop_back()
	check(skewers[0] == [1, 2] and clone[0] == [1], "skewer clone is deep")
	var orders_clone := Rules.clone_orders([[0, 1]])
	(orders_clone[0] as Array).append(2)
	check((orders[0] as Array).size() == 2 and (orders_clone[0] as Array).size() == 3, "order clone is deep")


func test_closure() -> void:
	print("== sushi service closure ==")
	# Greedy scan in active order, taking the earliest matching belt piece.
	var belt: Array = [1, 0, 1]
	var orders: Array = [[0]]
	var progress: Array = [0]
	var events := Rules.resolve_closure(belt, orders, progress, 1)
	check(events.size() == 1, "one event")
	check(int(events[0]["order_id"]) == 0 and int(events[0]["piece_index"]) == 0 and int(events[0]["belt_index"]) == 1, "event fields")
	check(int(events[0]["kind"]) == 0, "event kind")
	check(belt == [1, 1], "earliest matching belt piece removed")
	check(progress == [1], "progress advanced")

	# Orders complete one after another and the active window shifts.
	var belt2: Array = [0, 1, 2]
	var orders2: Array = [[0, 1], [2]]
	var progress2: Array = [0, 0]
	var events2 := Rules.resolve_closure(belt2, orders2, progress2, 1)
	check(events2.size() == 3, "three events across two orders")
	check(belt2.is_empty(), "belt emptied")
	check(progress2 == [2, 1], "all orders served")
	check(int(events2[0]["order_id"]) == 0 and int(events2[1]["order_id"]) == 0 and int(events2[2]["order_id"]) == 1, "order sequence")
	check(Rules.all_served(orders2, progress2), "all_served after closure")

	# Active window restricts who can take from the belt.
	var belt3: Array = [1]
	var orders3: Array = [[0], [1]]
	var progress3: Array = [0, 0]
	var events3 := Rules.resolve_closure(belt3, orders3, progress3, 1)
	check(events3.is_empty(), "inactive order cannot consume")
	check(belt3 == [1] and progress3 == [0, 0], "state unchanged when no active match")

	# Order requiring the same kind twice takes two pieces.
	var belt4: Array = [0, 0, 0]
	var orders4: Array = [[0, 0]]
	var progress4: Array = [0]
	var events4 := Rules.resolve_closure(belt4, orders4, progress4, 2)
	check(events4.size() == 2 and progress4 == [2] and belt4 == [0], "repeated kind consumption")


func test_pick_and_stuck() -> void:
	print("== sushi pick and stuck ==")
	var skewers: Array = [[2, 0], [1]]
	var orders: Array = [[0, 1]]
	var progress: Array = [0]
	var belt: Array = []
	var res := Rules.apply_pick(skewers, belt, orders, progress, 1, 3, 0)
	check(bool(res["ok"]), "valid pick applied")
	check(int(res["kind"]) == 0, "picked top kind")
	check((res["events"] as Array).size() == 1, "pick served front order")
	check(belt.is_empty() and progress == [1], "served piece did not stay on belt")
	check(skewers[0] == [2], "skewer popped")

	# Blocking pick goes to belt.
	var orders_b: Array = [[0]]
	var progress_b: Array = [0]
	var belt_b: Array = []
	var res_b := Rules.apply_pick(skewers, belt_b, orders_b, progress_b, 1, 3, 0)
	check(bool(res_b["ok"]) and int(res_b["kind"]) == 2, "blocker picked")
	check((res_b["events"] as Array).is_empty(), "blocker not served")
	check(belt_b == [2] and progress_b == [0], "blocker stays on belt")

	# Invalid picks leave state untouched.
	var before := JSON.stringify([skewers, belt_b, progress_b])
	check(not bool(Rules.apply_pick(skewers, belt_b, orders_b, progress_b, 1, 3, 0)["ok"]), "empty skewer rejected")
	check(not bool(Rules.apply_pick(skewers, belt_b, orders_b, progress_b, 1, 3, 9)["ok"]), "out-of-range skewer rejected")
	check(not bool(Rules.apply_pick([[0]], [1, 2], orders_b, progress_b, 1, 2, 0)["ok"]), "full belt rejected")
	check(JSON.stringify([skewers, belt_b, progress_b]) == before, "invalid picks are no-ops")

	# Stuck conditions.
	check(not Rules.is_stuck([[0]], [[0]], [0], [], 2), "not stuck with room")
	check(Rules.is_stuck([[0]], [[0]], [0], [1, 2], 2), "stuck when belt full")
	check(Rules.is_stuck([[], []], [[0]], [0], [1], 3), "stuck when no skewer pieces remain")
	check(not Rules.is_stuck([[0]], [[0]], [1], [1, 2], 2), "not stuck when orders are served")


func test_determinism() -> void:
	print("== sushi determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== sushi invariants ==")
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var e: Dictionary = EXPECTED[d]
		check(str(lvl["game"]) == "sushi_skewers", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["skewer_count"]) == int(e["skewers"]), "d=%d skewer_count" % d)
		check(int(lvl["ingredient_kinds"]) == int(e["kinds"]), "d=%d ingredient_kinds" % d)
		check(int(lvl["active_customers"]) == int(e["active"]), "d=%d active_customers" % d)
		check(int(lvl["belt_capacity"]) == int(e["belt"]), "d=%d belt_capacity" % d)
		check(int(lvl["order_count"]) == int(e["orders"]), "d=%d order_count" % d)
		check(int(lvl["min_recipe"]) == int(e["min"]), "d=%d min_recipe" % d)
		check(int(lvl["max_recipe"]) == int(e["max"]), "d=%d max_recipe" % d)

		var skewers: Array = lvl["skewers"]
		var orders: Array = lvl["orders"]
		check(skewers.size() == int(e["skewers"]), "d=%d skewers array size" % d)
		check(orders.size() == int(e["orders"]), "d=%d orders array size" % d)
		var skewer_counts: Array[int] = []
		var order_counts: Array[int] = []
		for _k in int(e["kinds"]):
			skewer_counts.append(0)
			order_counts.append(0)
		var total := 0
		for s in skewers.size():
			var stack: Array = skewers[s]
			check(not stack.is_empty(), "d=%d skewer %d not empty" % [d, s])
			for kind_v in stack:
				var kind := int(kind_v)
				check(kind >= 0 and kind < int(e["kinds"]), "d=%d skewer %d valid kind" % [d, s])
				if kind >= 0 and kind < int(e["kinds"]):
					skewer_counts[kind] += 1
				total += 1
		var order_total := 0
		for oid in orders.size():
			var recipe: Array = orders[oid]
			check(recipe.size() >= int(e["min"]) and recipe.size() <= int(e["max"]), "d=%d order %d length in range" % [d, oid])
			var order_kinds: Dictionary = {}
			for i in recipe.size():
				var kind := int(recipe[i])
				order_kinds[kind] = true
				check(kind >= 0 and kind < int(e["kinds"]), "d=%d order %d valid kind" % [d, oid])
				if kind >= 0 and kind < int(e["kinds"]):
					order_counts[kind] += 1
				order_total += 1
				if i > 0:
					check(int(recipe[i - 1]) == kind, "d=%d order %d single kind grouped" % [d, oid])
			check(order_kinds.size() == 1, "d=%d order %d has one kind" % [d, oid])
			var grouped := Rules.group_recipe(recipe, 0)
			check(grouped.size() == 1, "d=%d order %d groups one kind" % [d, oid])
			var grouped_total := 0
			for g_v in grouped:
				grouped_total += int(g_v["count"])
			check(grouped_total == recipe.size(), "d=%d order %d groups sum to recipe" % [d, oid])
		check(total == order_total and total == int(lvl["total_pieces"]), "d=%d total pieces consistent" % d)
		for kind in int(e["kinds"]):
			check(order_counts[kind] > 0, "d=%d kind %d present" % [d, kind])
			check(skewer_counts[kind] == order_counts[kind], "d=%d kind %d multiset matches" % [d, kind])
		var solution: Array = lvl["solution"]
		check(solution.size() == total, "d=%d solution length == total pieces" % d)
		check(_replay(lvl), "d=%d solution replays to win" % d)
		var res := Validator.validate(lvl)
		check(bool(res["ok"]), "d=%d valid: %s" % [d, str(res["errors"])])
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and bool(Validator.validate(parsed)["ok"]), "d=%d valid after JSON roundtrip" % d)


func _replay(lvl: Dictionary) -> bool:
	var skewers: Array = Rules.clone_skewers(lvl["skewers"])
	var orders: Array = Rules.clone_orders(lvl["orders"])
	var progress: Array = []
	for _i in orders.size():
		progress.append(0)
	var belt: Array = []
	var active := int(lvl["active_customers"])
	var cap := int(lvl["belt_capacity"])
	for step in (lvl["solution"] as Array):
		var idx := int(step)
		if not Rules.can_pick(skewers, belt, cap, idx):
			return false
		var res := Rules.apply_pick(skewers, belt, orders, progress, active, cap, idx)
		if not bool(res["ok"]):
			return false
		if not Rules.all_served(orders, progress) and Rules.is_stuck(skewers, orders, progress, belt, cap):
			return false
	return Rules.all_served(orders, progress) and belt.is_empty() and Rules.remaining_pieces(skewers) == 0


func test_rejects_bad_levels() -> void:
	print("== sushi validator rejects bad levels ==")
	var base := Gen.generate(777, 3)
	check(bool(Validator.validate(base)["ok"]), "base level valid")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(base))
	wrong_game["game"] = "bolt_sort"
	check(not bool(Validator.validate(wrong_game)["ok"]), "wrong game id rejected")

	var missing_key: Dictionary = JSON.parse_string(JSON.stringify(base))
	missing_key.erase("belt_capacity")
	check(not bool(Validator.validate(missing_key)["ok"]), "missing key rejected")

	var bad_schema: Dictionary = JSON.parse_string(JSON.stringify(base))
	bad_schema["skewer_count"] = int(bad_schema["skewer_count"]) + 1
	check(not bool(Validator.validate(bad_schema)["ok"]), "skewer_count mismatch rejected")

	var bad_kind: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_kind["skewers"][0] as Array)[0] = int(bad_kind["ingredient_kinds"]) + 3
	check(not bool(Validator.validate(bad_kind)["ok"]), "out-of-range ingredient rejected")

	var bad_total: Dictionary = JSON.parse_string(JSON.stringify(base))
	bad_total["total_pieces"] = int(bad_total["total_pieces"]) + 1
	check(not bool(Validator.validate(bad_total)["ok"]), "total_pieces mismatch rejected")

	var bad_multiset: Dictionary = JSON.parse_string(JSON.stringify(base))
	var stack0: Array = bad_multiset["skewers"][0]
	stack0[0] = (int(stack0[0]) + 1) % int(bad_multiset["ingredient_kinds"])
	check(not bool(Validator.validate(bad_multiset)["ok"]), "skewer/order multiset mismatch rejected")

	var short_solution: Dictionary = JSON.parse_string(JSON.stringify(base))
	(short_solution["solution"] as Array).pop_back()
	check(not bool(Validator.validate(short_solution)["ok"]), "short solution rejected")

	var bad_index: Dictionary = JSON.parse_string(JSON.stringify(base))
	(bad_index["solution"] as Array)[0] = 99
	check(not bool(Validator.validate(bad_index)["ok"]), "out-of-range solution pick rejected")

	var empty_skewer: Dictionary = {
		"version": 1, "game": "sushi_skewers", "seed": 1, "difficulty": 1,
		"skewer_count": 2, "ingredient_kinds": 2, "active_customers": 1,
		"belt_capacity": 2, "order_count": 2, "min_recipe": 1, "max_recipe": 3,
		"total_pieces": 2, "skewers": [[0], []], "orders": [[0], [1]], "solution": [0, 0],
	}
	check(not bool(Validator.validate(empty_skewer)["ok"]), "empty skewer rejected")

	var unserved_kind: Dictionary = {
		"version": 1, "game": "sushi_skewers", "seed": 1, "difficulty": 1,
		"skewer_count": 2, "ingredient_kinds": 2, "active_customers": 1,
		"belt_capacity": 2, "order_count": 2, "min_recipe": 1, "max_recipe": 3,
		"total_pieces": 3, "skewers": [[0, 0], [0]], "orders": [[0, 0], [1]], "solution": [0, 0, 0],
	}
	check(not bool(Validator.validate(unserved_kind)["ok"]), "missing ingredient kind/multiset rejected")

	var mixed_order: Dictionary = {
		"version": 1, "game": "sushi_skewers", "seed": 1, "difficulty": 1,
		"skewer_count": 2, "ingredient_kinds": 2, "active_customers": 1,
		"belt_capacity": 2, "order_count": 1, "min_recipe": 1, "max_recipe": 3,
		"total_pieces": 2, "skewers": [[1], [0]], "orders": [[0, 1]], "solution": [1, 0],
	}
	check(not bool(Validator.validate(mixed_order)["ok"]), "mixed-kind order rejected")

	var valid_tiny: Dictionary = {
		"version": 1, "game": "sushi_skewers", "seed": 1, "difficulty": 1,
		"skewer_count": 2, "ingredient_kinds": 2, "active_customers": 2,
		"belt_capacity": 2, "order_count": 2, "min_recipe": 1, "max_recipe": 3,
		"total_pieces": 2, "skewers": [[1], [0]], "orders": [[0], [1]], "solution": [1, 0],
	}
	check(bool(Validator.validate(valid_tiny)["ok"]), "handcrafted tiny level valid")

	var jam_solution: Dictionary = {
		"version": 1, "game": "sushi_skewers", "seed": 1, "difficulty": 1,
		"skewer_count": 3, "ingredient_kinds": 3, "active_customers": 1,
		"belt_capacity": 2, "order_count": 3, "min_recipe": 1, "max_recipe": 4,
		"total_pieces": 5, "skewers": [[1], [2], [0, 0, 0]], "orders": [[0, 0, 0], [1], [2]],
		"solution": [0, 1, 2, 2, 2],
	}
	check(not bool(Validator.validate(jam_solution)["ok"]), "solution that jams the belt rejected")

	var busy_solution: Dictionary = JSON.parse_string(JSON.stringify(valid_tiny))
	busy_solution["solution"] = [0, 0]
	check(not bool(Validator.validate(busy_solution)["ok"]), "solution picking an empty skewer rejected")


func test_sweep() -> void:
	print("== sushi sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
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
		check(bad == 0, "sushi d=%d all seeds valid (bad=%d)" % [d, bad])
		print("  d=%d  gen=%d..%d ms  total=%d ms  invalid=%d" % [
			d, min_ms, max_ms, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var dp := Gen.difficulty_params(daily_d)
	var exp_orders := int(dp["order_count"])
	var min_pieces := exp_orders * int(dp["min_recipe"])
	var max_pieces := exp_orders * int(dp["max_recipe"])
	print("== sushi daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("sushi_skewers", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var total := int(lvl["total_pieces"])
		check((lvl["orders"] as Array).size() == exp_orders, "daily %d orders (%s)" % [exp_orders, dt])
		check(total >= min_pieces and total <= max_pieces, "daily pieces in range (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily sushi level valid (%s)" % dt)
	var locked_seed := Daily.for_date("sushi_skewers", "2026-12-28")
	print("  sushi seed 2026-12-28 = %d" % locked_seed)
