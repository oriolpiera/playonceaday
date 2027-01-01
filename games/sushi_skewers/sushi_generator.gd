class_name SushiGenerator
extends RefCounted
## Pure, deterministic generator for Sushi Skewers.
##
## 1. Random customer recipes (orders) using every ingredient kind, sorted by
##    kind so repeated pieces are grouped into counts (2 rice + 1 shrimp).
## 2. Random pick sequence simulation: repeatedly choose a remaining piece to
##    place on the belt, run the serving closure, and reject picks that would
##    jam the belt (belt reaches capacity with orders left). A pick of the next
##    needed piece for the front active order is always legal, so a complete
##    pick sequence always exists.
## 3. Push the pick sequence in reverse onto balanced skewers, so every pick is
##    on top of its skewer when the solution needs it. This yields a guaranteed
##    solution of skewer indices.

const CONFIG_PATH := "res://data/sushi_skewers/difficulty.json"
const Validator := preload("res://games/sushi_skewers/sushi_validator.gd")
const Rules := preload("res://games/sushi_skewers/sushi_rules.gd")
const PALETTE := ["#fff3d9", "#ff8a4c", "#ef476f", "#ffd23f", "#52c96a", "#f78fb3"]
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid sushi skewers difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {
		"level": int(row["level"]),
		"skewer_count": int(row["skewer_count"]),
		"ingredient_kinds": int(row["ingredient_kinds"]),
		"active_customers": int(row["active_customers"]),
		"belt_capacity": int(row["belt_capacity"]),
		"order_count": int(row["order_count"]),
		"min_recipe": int(row["min_recipe"]),
		"max_recipe": int(row["max_recipe"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var attempt_seed := seed
	for attempt in MAX_ATTEMPTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = attempt_seed
		var candidate := _build(rng, params, seed)
		if not candidate.is_empty() and bool(Validator.validate(candidate)["ok"]):
			return candidate
		attempt_seed = (attempt_seed * 1103515245 + 12345 + (attempt + 1) * 7919) & 0x7fffffff

	assert(false, "SushiGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var order_count: int = params["order_count"]
	var kinds: int = params["ingredient_kinds"]
	var active_customers: int = params["active_customers"]
	var belt_capacity: int = params["belt_capacity"]
	var skewer_count: int = params["skewer_count"]

	var orders := _gen_orders(rng, order_count, kinds, int(params["min_recipe"]), int(params["max_recipe"]))
	if orders.is_empty():
		return {}

	var picks := _build_pick_sequence(rng, orders, active_customers, belt_capacity)
	if picks.is_empty():
		return {}

	var total: int = picks.size()
	var skewers: Array = []
	for _s in skewer_count:
		skewers.append([])
	var solution: Array = []
	for _i in total:
		solution.append(-1)
	# Push in reverse along the planned pick sequence; balance loads by always
	# choosing among the least-loaded skewers (random tie-break).
	for i in range(total - 1, -1, -1):
		var min_load := 1 << 30
		for s in skewer_count:
			min_load = mini(min_load, (skewers[s] as Array).size())
		var candidates: Array[int] = []
		for s in skewer_count:
			if (skewers[s] as Array).size() == min_load:
				candidates.append(s)
		var chosen: int = candidates[rng.randi_range(0, candidates.size() - 1)]
		(skewers[chosen] as Array).append(int(picks[i]))
		solution[i] = chosen

	return {
		"version": 1,
		"game": "sushi_skewers",
		"seed": seed,
		"difficulty": int(params["level"]),
		"skewer_count": skewer_count,
		"ingredient_kinds": kinds,
		"active_customers": active_customers,
		"belt_capacity": belt_capacity,
		"order_count": order_count,
		"min_recipe": int(params["min_recipe"]),
		"max_recipe": int(params["max_recipe"]),
		"total_pieces": total,
		"skewers": skewers,
		"orders": orders,
		"solution": solution,
	}


static func _gen_orders(rng: RandomNumberGenerator, order_count: int, kinds: int, min_len: int, max_len: int) -> Array:
	var orders: Array = []
	for _i in order_count:
		var length := rng.randi_range(min_len, max_len)
		var recipe: Array = []
		var first_kind := rng.randi_range(0, kinds - 1)
		var two_kinds := length >= 2 and rng.randf() < 0.6
		if two_kinds:
			var second_kind := rng.randi_range(0, kinds - 2)
			if second_kind >= first_kind:
				second_kind += 1
			var first_count := rng.randi_range(1, length - 1)
			for _j in first_count:
				recipe.append(first_kind)
			for _j in length - first_count:
				recipe.append(second_kind)
		else:
			for _j in length:
				recipe.append(first_kind)
		recipe.sort()
		orders.append(recipe)

	var counts: Array[int] = []
	for _k in kinds:
		counts.append(0)
	for recipe in orders:
		for kind_v in recipe:
			counts[int(kind_v)] += 1

	# Guarantee every ingredient kind appears while keeping each order to 1-2 kinds.
	for missing in kinds:
		if counts[missing] > 0:
			continue
		var candidates: Array = []
		for oid in order_count:
			var recipe: Array = orders[oid]
			var local: Dictionary = {}
			for kind_v in recipe:
				var kind := int(kind_v)
				local[kind] = int(local.get(kind, 0)) + 1
			if local.size() >= 2:
				for kind_v in local.keys():
					var donor := int(kind_v)
					if counts[donor] > int(local[donor]):
						candidates.append({"order": oid, "kind": donor, "single": false})
			elif recipe.size() >= 2:
				candidates.append({"order": oid, "kind": int(recipe[0]), "single": true})
		if candidates.is_empty():
			return []
		var pick: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
		var target: Array = orders[int(pick["order"])]
		var donor_kind := int(pick["kind"])
		if bool(pick["single"]):
			# Replace one piece in a single-kind order: it becomes a 2-kind order.
			for i in target.size():
				if int(target[i]) == donor_kind:
					target[i] = missing
					break
		else:
			# Replace the whole donor kind in a 2-kind order: it becomes 2 kinds.
			for i in target.size():
				if int(target[i]) == donor_kind:
					target[i] = missing
		target.sort()
		for k in kinds:
			counts[k] = 0
		for recipe in orders:
			for kind_v in recipe:
				counts[int(kind_v)] += 1
	return orders


## Build a complete sequence of piece kinds such that placing them on the belt
## one by one never jams the belt before all orders are served.
static func _build_pick_sequence(
	rng: RandomNumberGenerator,
	orders: Array,
	active_customers: int,
	belt_capacity: int
) -> Array:
	var kinds := 0
	for recipe in orders:
		for kind_v in recipe:
			kinds = maxi(kinds, int(kind_v) + 1)
	var remaining: Array[int] = []
	for _k in kinds:
		remaining.append(0)
	for recipe in orders:
		for kind_v in recipe:
			remaining[int(kind_v)] += 1

	var total := Rules.total_pieces(orders)
	var belt: Array = []
	var progress: Array = []
	for _i in orders.size():
		progress.append(0)
	var picks: Array = []

	for step in total:
		var candidates: Array = []
		for kind in kinds:
			if remaining[kind] > 0:
				candidates.append(kind)
		_shuffle(candidates, rng)
		var chosen := -1
		for kind_v in candidates:
			var kind := int(kind_v)
			var sim_belt: Array = belt.duplicate()
			var sim_progress: Array = progress.duplicate()
			sim_belt.append(kind)
			Rules.resolve_closure(sim_belt, orders, sim_progress, active_customers)
			var won := Rules.all_served(orders, sim_progress)
			if won or sim_belt.size() < belt_capacity:
				chosen = kind
				break
		if chosen < 0:
			return []
		remaining[chosen] -= 1
		belt.append(chosen)
		Rules.resolve_closure(belt, orders, progress, active_customers)
		picks.append(chosen)

	if not Rules.all_served(orders, progress) or not belt.is_empty():
		return []
	return picks


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		if i != j:
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
