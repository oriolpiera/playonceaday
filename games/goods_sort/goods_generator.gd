class_name GoodsGenerator
extends RefCounted
## Pure, deterministic generator for Goods Sort.
## No scene-tree access: unit-testable headless.
##
## Boards are built by reverse-dealing/clearing triples from an empty board:
##  - reverse of a triple-clearing move: append two goods of kind k to shelf B
##    and one to shelf A (both shelves must stay triple-free);
##  - reverse of a non-clearing move (`shuffle_depth` of them): move the top
##    item of shelf B onto shelf A with room, keeping shelves triple-free.
## The forward sequence (reverse of those operations) is a guaranteed solution.
## The DFS solver independently confirms solvability and produces `solution`;
## candidates that fail building, solving or validation are rejected and the
## generator deterministically reseeds.

const CONFIG_PATH := "res://data/goods_sort/difficulty.json"
const Solver := preload("res://games/goods_sort/goods_solver.gd")
const Validator := preload("res://games/goods_sort/goods_validator.gd")
const Rules := preload("res://games/goods_sort/goods_rules.gd")
const PALETTE := ["#ff5d73", "#ffc531", "#22d39a", "#3d9bff", "#a56bff", "#ff7ad9"]
const MAX_ATTEMPTS := 200
const SOLVER_NODE_LIMIT := 30000
const SOLVER_DEPTH_LIMIT := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid goods sort difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {
		"level": int(row["level"]),
		"shelf_count": int(row["shelf_count"]),
		"shelf_capacity": int(row["shelf_capacity"]),
		"item_kinds": int(row["item_kinds"]),
		"triple_count": int(row["triple_count"]),
		"shuffle_depth": int(row["shuffle_depth"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var attempt_seed := seed
	for attempt in MAX_ATTEMPTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = attempt_seed
		var candidate := _build_reverse(rng, params, seed)
		if not candidate.is_empty():
			var solver := Solver.new()
			var solution: Array = solver.solve(
				candidate["shelves"],
				int(params["shelf_capacity"]),
				SOLVER_NODE_LIMIT,
				SOLVER_DEPTH_LIMIT
			)
			if not solution.is_empty():
				candidate["solution"] = solution
				if bool(Validator.validate(candidate)["ok"]):
					return candidate
		# Deterministic reseed for the next attempt.
		attempt_seed = (attempt_seed * 1103515245 + 12345 + (attempt + 1) * 7919) & 0x7fffffff

	assert(false, "GoodsGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build_reverse(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var shelf_count: int = params["shelf_count"]
	var capacity: int = params["shelf_capacity"]
	var item_kinds: int = params["item_kinds"]
	var triple_count: int = params["triple_count"]
	var shuffle_depth: int = params["shuffle_depth"]

	var shelves: Array = []
	for _s in shelf_count:
		shelves.append([])

	# Distribute triples between kinds (each kind at least once, capped so the
	# reverse clear construction always has eligible shelves).
	var per_kind: Array[int] = []
	for _k in item_kinds:
		per_kind.append(1)
	var max_per_kind := int(shelf_count / 2)
	if triple_count < item_kinds or triple_count > item_kinds * max_per_kind:
		return {}
	var remaining := triple_count - item_kinds
	while remaining > 0:
		var options: Array[int] = []
		for kind in item_kinds:
			if per_kind[kind] < max_per_kind:
				options.append(kind)
		if options.is_empty():
			return {}
		var chosen: int = options[rng.randi_range(0, options.size() - 1)]
		per_kind[chosen] += 1
		remaining -= 1

	var kind_queue: Array[int] = []
	for kind in item_kinds:
		for _n in per_kind[kind]:
			kind_queue.append(kind)
	_shuffle(kind_queue, rng)

	# Reverse-deal triples.
	for kind in kind_queue:
		var b_candidates: Array[int] = []
		var a_candidates: Array[int] = []
		for s in shelf_count:
			var stack: Array = shelves[s]
			var count := _count_kind(stack, kind)
			if stack.size() <= capacity - 2 and count == 0:
				b_candidates.append(s)
			if stack.size() <= capacity - 1 and count <= 1:
				a_candidates.append(s)
		_order_by_load(b_candidates, shelves, rng)
		_order_by_load(a_candidates, shelves, rng)
		var picked_b := -1
		var picked_a := -1
		for b in b_candidates:
			for a in a_candidates:
				if a != b:
					picked_b = b
					picked_a = a
					break
			if picked_b >= 0:
				break
		if picked_b < 0:
			return {}
		(shelves[picked_a] as Array).append(kind)
		(shelves[picked_b] as Array).append(kind)
		(shelves[picked_b] as Array).append(kind)

	# Reverse-shuffle with non-clearing moves to add depth.
	for _d in shuffle_depth:
		var moved := false
		var sources: Array[int] = []
		for s in shelf_count:
			if not (shelves[s] as Array).is_empty():
				sources.append(s)
		_shuffle(sources, rng)
		for b in sources:
			var stack_b: Array = shelves[b]
			var item := int(stack_b[stack_b.size() - 1])
			var targets: Array[int] = []
			for a in shelf_count:
				if a == b:
					continue
				var stack_a: Array = shelves[a]
				if stack_a.size() >= capacity:
					continue
				if _count_kind(stack_a, item) > 1:
					continue
				if stack_b.size() == 1 and stack_a.is_empty():
					continue
				targets.append(a)
			if targets.is_empty():
				continue
			_shuffle(targets, rng)
			var target: int = targets[0]
			stack_b.pop_back()
			(shelves[target] as Array).append(item)
			moved = true
			break
		if not moved:
			return {}

	for shelf in shelves:
		if (shelf as Array).is_empty():
			return {}

	return {
		"version": 1,
		"game": "goods_sort",
		"seed": seed,
		"difficulty": int(params["level"]),
		"shelf_count": shelf_count,
		"shelf_capacity": capacity,
		"item_kinds": item_kinds,
		"shuffle_depth": shuffle_depth,
		"triple_count": triple_count,
		"shelves": shelves,
		"solution": [],
	}


static func _count_kind(shelf: Array, kind: int) -> int:
	var count := 0
	for item in shelf:
		if int(item) == kind:
			count += 1
	return count


## Shuffle then stable-sort candidates by shelf load so early operations spread
## goods across shelves and every shelf ends up populated.
static func _order_by_load(candidates: Array[int], shelves: Array, rng: RandomNumberGenerator) -> void:
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		if i != j:
			var tmp := candidates[i]
			candidates[i] = candidates[j]
			candidates[j] = tmp
	for i in range(1, candidates.size()):
		var value: int = candidates[i]
		var load := ((shelves[value]) as Array).size()
		var j := i - 1
		while j >= 0 and ((shelves[candidates[j]]) as Array).size() > load:
			candidates[j + 1] = candidates[j]
			j -= 1
		candidates[j + 1] = value


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		if i != j:
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
