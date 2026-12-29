class_name WaterGenerator
extends RefCounted
## Pure, deterministic generator for Water Sort.
## No scene tree access: unit-testable headless.
##
## Construction is by reverse pours from the solved state. A reverse move takes
## the top contiguous run of colour x from a donor bottle and puts some amount
## back on a receiver; only moves that are the exact inverse of a legal forward
## pour are allowed. Starting from colour-sorted full bottles plus empty
## bottles, a reverse walk times out into a standard puzzle shape (full mixed
## bottles + exactly `empty_bottles` empty bottles). Every such state is
## solvable by reversing the reverse walk. A solver then finds a clean solution
## and the validator replays it; failed candidates are rejected deterministically.

const Rules := preload("res://games/water_sort/water_rules.gd")
const Solver := preload("res://games/water_sort/water_solver.gd")
const Validator := preload("res://games/water_sort/water_validator.gd")

const CONFIG_PATH := "res://data/water_sort/difficulty.json"
const MAX_SCRAMBLE_ATTEMPTS := 180
const MAX_FALLBACK_ATTEMPTS := 80
const DFS_NODE_LIMIT := 2500
const RESTORE_LIMIT := 140
const SOLVER_NODE_LIMIT := 6000

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid water sort difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {
		"level": int(row["level"]),
		"colors": int(row["colors"]),
		"capacity": int(row["capacity"]),
		"empty_bottles": int(row["empty_bottles"]),
		"bottles": int(row["bottles"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var color_count: int = params["colors"]
	var capacity: int = params["capacity"]
	var empty_bottles: int = params["empty_bottles"]
	var bottle_count: int = params["bottles"]
	assert(bottle_count == color_count + empty_bottles, "bottle count must equal colors + empty_bottles")

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	for _attempt in MAX_SCRAMBLE_ATTEMPTS:
		var candidate: Array
		if empty_bottles <= 1:
			candidate = _direct_scramble(rng, color_count, capacity, empty_bottles, maxi(1, color_count - 1))
		else:
			var mix_steps := color_count * 2 + capacity + empty_bottles
			candidate = _scatter_scramble(rng, color_count, capacity, empty_bottles, mix_steps)
		if candidate.is_empty():
			continue
		if _mixed_count(candidate) < maxi(1, color_count - 1):
			continue
		var level := _finalize(candidate, seed, params)
		if not level.is_empty():
			return level

	# Deterministic fallback: a direct biased reverse walk (less scrambled, but
	# still mixed, solvable by construction and solver-verified).
	for _attempt in MAX_FALLBACK_ATTEMPTS:
		var candidate := _direct_scramble(rng, color_count, capacity, empty_bottles, 1)
		if candidate.is_empty():
			continue
		var level := _finalize(candidate, seed, params)
		if not level.is_empty():
			return level

	assert(false, "WaterGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _finalize(candidate: Array, seed: int, params: Dictionary) -> Dictionary:
	var capacity: int = params["capacity"]
	var solver := Solver.new()
	var solution: Array = solver.solve(candidate, capacity, SOLVER_NODE_LIMIT)
	if solution.is_empty():
		return {}
	var level := {
		"version": 1,
		"game": "water_sort",
		"seed": seed,
		"difficulty": int(params["level"]),
		"colors": int(params["colors"]),
		"capacity": capacity,
		"empty_bottles": int(params["empty_bottles"]),
		"bottles": candidate,
		"solution": solution,
	}
	if not bool(Validator.validate(level)["ok"]):
		return {}
	return level


static func _solved_bottles(color_count: int, capacity: int, empty_bottles: int) -> Array:
	var bottles: Array = []
	for color in color_count:
		var bottle: Array = []
		for _i in capacity:
			bottle.append(color)
		bottles.append(bottle)
	for _e in empty_bottles:
		bottles.append([])
	return bottles


## Biased reverse walk from the solved state until it lands on a standard
## scrambled board (all non-empty bottles full, `empty_bottles` empty).
static func _direct_scramble(rng: RandomNumberGenerator, color_count: int, capacity: int, empty_bottles: int, min_mixed: int) -> Array:
	var bottles := _solved_bottles(color_count, capacity, empty_bottles)
	for _step in RESTORE_LIMIT:
		var opts := _reverse_options(bottles, capacity)
		if opts.is_empty():
			return []
		var best := 999999
		var best_moves: Array = []
		for mv in opts:
			var pc := _partial_after(bottles, capacity, mv)
			if pc < best:
				best = pc
				best_moves = [mv]
			elif pc == best:
				best_moves.append(mv)
		var chosen: Array
		if not best_moves.is_empty() and rng.randf() < 0.9:
			chosen = best_moves[rng.randi_range(0, best_moves.size() - 1)]
		else:
			chosen = opts[rng.randi_range(0, opts.size() - 1)]
		_apply_reverse(bottles, chosen)
		if _partial_count(bottles, capacity) == 0:
			if _mixed_count(bottles) >= min_mixed:
				return bottles
			var next_opts := _reverse_options(bottles, capacity)
			if next_opts.is_empty():
				return []
			_apply_reverse(bottles, next_opts[rng.randi_range(0, next_opts.size() - 1)])
	return []


## Deep reverse walk: a self-avoiding random reverse path of `mix_steps` moves,
## then a biased restore walk back to the standard full/empty board shape.
static func _scatter_scramble(rng: RandomNumberGenerator, color_count: int, capacity: int, empty_bottles: int, mix_steps: int) -> Array:
	var start := _solved_bottles(color_count, capacity, empty_bottles)
	var seen: Dictionary = {_state_key_ordered(start): true}
	var search: Dictionary = {"nodes": 0}
	var deep := _dfs_reverse(start, 0, mix_steps, capacity, rng, seen, search)
	if deep.is_empty():
		return []
	var bottles := Rules.clone_bottles(deep)
	for _step in RESTORE_LIMIT:
		var opts := _reverse_options(bottles, capacity)
		if opts.is_empty():
			return []
		var best := 999999
		var best_moves: Array = []
		for mv in opts:
			var pc := _partial_after(bottles, capacity, mv)
			if pc < best:
				best = pc
				best_moves = [mv]
			elif pc == best:
				best_moves.append(mv)
		var chosen: Array
		if not best_moves.is_empty() and rng.randf() < 0.88:
			chosen = best_moves[rng.randi_range(0, best_moves.size() - 1)]
		else:
			chosen = opts[rng.randi_range(0, opts.size() - 1)]
		_apply_reverse(bottles, chosen)
		if _partial_count(bottles, capacity) == 0:
			if _mixed_count(bottles) >= maxi(1, color_count - 1):
				return bottles
			var next_opts := _reverse_options(bottles, capacity)
			if next_opts.is_empty():
				return []
			_apply_reverse(bottles, next_opts[rng.randi_range(0, next_opts.size() - 1)])
	return []


static func _dfs_reverse(state: Array, depth: int, target: int, capacity: int, rng: RandomNumberGenerator, seen: Dictionary, search: Dictionary) -> Array:
	search["nodes"] = int(search["nodes"]) + 1
	if int(search["nodes"]) > DFS_NODE_LIMIT:
		return []
	if depth >= target:
		return state
	var opts := _reverse_options(state, capacity)
	_shuffle(opts, rng)
	for mv in opts:
		var nb := Rules.clone_bottles(state)
		_apply_reverse(nb, mv)
		var key := _state_key_ordered(nb)
		if seen.has(key):
			continue
		seen[key] = true
		var found := _dfs_reverse(nb, depth + 1, target, capacity, rng, seen, search)
		if not found.is_empty():
			return found
		seen.erase(key)
		if int(search["nodes"]) > DFS_NODE_LIMIT:
			return []
	return []


## All reverse moves that are the exact inverse of a legal forward pour.
static func _reverse_options(bottles: Array, capacity: int) -> Array:
	var out: Array = []
	var n := bottles.size()
	for t in n:
		var bt: Array = bottles[t]
		if bt.is_empty():
			continue
		var x := Rules.top_color(bt)
		var run_len := Rules.top_run(bt)
		var size_t := bt.size()
		for s in n:
			if s == t:
				continue
			var bs: Array = bottles[s]
			var free_s := capacity - bs.size()
			if free_s <= 0:
				continue
			if not bs.is_empty() and Rules.top_color(bs) == x and size_t != capacity:
				continue
			var max_k := mini(run_len, free_s)
			for k in range(1, max_k + 1):
				if k == run_len and size_t > k:
					continue
				out.append([t, s, k])
	return out


static func _apply_reverse(bottles: Array, move: Array) -> void:
	var t := int(move[0])
	var s := int(move[1])
	var k := int(move[2])
	var src: Array = bottles[t]
	var color := Rules.top_color(src)
	for _i in k:
		src.pop_back()
	var dst: Array = bottles[s]
	for _i in k:
		dst.append(color)


static func _partial_count(bottles: Array, capacity: int) -> int:
	var count := 0
	for bottle in bottles:
		var size := (bottle as Array).size()
		if size > 0 and size < capacity:
			count += 1
	return count


static func _partial_after(bottles: Array, capacity: int, move: Array) -> int:
	var t := int(move[0])
	var s := int(move[1])
	var k := int(move[2])
	var cur := _partial_count(bottles, capacity)
	var lt := (bottles[t] as Array).size()
	var ls := (bottles[s] as Array).size()
	if lt > 0 and lt < capacity:
		cur -= 1
	if ls > 0 and ls < capacity:
		cur -= 1
	var nt := lt - k
	var ns := ls + k
	if nt > 0 and nt < capacity:
		cur += 1
	if ns > 0 and ns < capacity:
		cur += 1
	return cur


static func _mixed_count(bottles: Array) -> int:
	var count := 0
	for bottle in bottles:
		var arr: Array = bottle
		if arr.is_empty():
			continue
		var first := int(arr[0])
		for i in range(1, arr.size()):
			if int(arr[i]) != first:
				count += 1
				break
	return count


static func _state_key_ordered(bottles: Array) -> String:
	var parts := PackedStringArray()
	for bottle in bottles:
		var s := ""
		for color in bottle:
			s += str(int(color))
		parts.append(s)
	return ",".join(parts)


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		if i != j:
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
