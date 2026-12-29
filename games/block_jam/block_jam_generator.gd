class_name BlockJamGenerator
extends RefCounted
## Pure, deterministic generator for Block Jam.
## No scene tree access: unit-testable headless.
##
## Boards are constructed backwards from an empty board:
##  - place a block on a clear straight line to a matching-colour gate (its
##    forward move will be an exit through that gate);
##  - optionally reverse-slide an already placed block to an earlier position
##    (its forward move will slide back);
##  - undo the action log in reverse to get a valid winning solution.
## The candidate is then independently verified by BlockJamSolver; candidates
## the solver cannot clear within the node budget are rejected and re-rolled.

const Solver := preload("res://games/block_jam/block_jam_solver.gd")
const Rules := preload("res://games/block_jam/block_jam_rules.gd")
const CONFIG_PATH := "res://data/block_jam/difficulty.json"
const PALETTE := ["#ff5d73", "#ffc531", "#22d39a", "#3d9bff", "#a56bff", "#ff8c42"]
const GATE_SPAN := 2
const MAX_ATTEMPTS := 200
const SOLVER_NODE_LIMIT := 40000

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid block jam difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {
		"level": int(row["level"]),
		"width": int(row["width"]),
		"height": int(row["height"]),
		"colors": int(row["colors"]),
		"blocks": int(row["blocks"]),
		"one_by_one": int(row["one_by_one"]),
		"two_by_two": int(row["two_by_two"]),
		"walls": int(row["walls"]),
		"extra_moves": int(row["extra_moves"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var width: int = params["width"]
	var height: int = params["height"]
	var colors: int = params["colors"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	for _attempt in MAX_ATTEMPTS:
		var specs := _make_specs(rng, params)
		if specs.is_empty():
			continue
		var walls := _random_walls(rng, width, height, int(params["walls"]))
		var gates := _make_gates(rng, width, height, specs)
		if gates.is_empty():
			continue
		var base := {
			"version": 1,
			"game": "block_jam",
			"seed": seed,
			"difficulty": int(params["level"]),
			"width": width,
			"height": height,
			"colors": colors,
			"walls": walls,
			"gates": gates,
		}
		var built := _construct(rng, base, specs, int(params["extra_moves"]))
		if built.is_empty():
			continue
		var level: Dictionary = base.duplicate(true)
		level["blocks"] = built["blocks"]
		var solver := Solver.new()
		var solved: Array = solver.solve(level, SOLVER_NODE_LIMIT)
		if solved.is_empty():
			continue
		level["solution"] = solved
		return level

	assert(false, "BlockJamGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _make_specs(rng: RandomNumberGenerator, params: Dictionary) -> Array:
	var blocks: int = int(params["blocks"])
	var colors: int = int(params["colors"])
	var one_by_one: int = int(params["one_by_one"])
	var two_by_two: int = int(params["two_by_two"])
	if blocks < 1 or colors < 1 or colors > blocks or one_by_one + two_by_two > blocks:
		return []
	var shapes: Array = []
	for _i in one_by_one:
		shapes.append([1, 1])
	for _i in two_by_two:
		shapes.append([2, 2])
	for _i in blocks - one_by_one - two_by_two:
		if rng.randf() < 0.5:
			shapes.append([2, 1])
		else:
			shapes.append([1, 2])
	_shuffle(shapes, rng)

	# Balanced colour counts (each colour gets floor/ceil(blocks/colors) blocks).
	var color_order: Array[int] = []
	for c in colors:
		color_order.append(c)
	_shuffle(color_order, rng)
	var cols: Array[int] = []
	for i in colors:
		var c: int = color_order[i]
		var count := blocks / colors + (1 if i < blocks % colors else 0)
		for _n in count:
			cols.append(c)
	_shuffle(cols, rng)

	var specs: Array = []
	for i in blocks:
		specs.append({
			"w": int(shapes[i][0]),
			"h": int(shapes[i][1]),
			"color": int(cols[i]),
		})
	return specs


static func _random_walls(rng: RandomNumberGenerator, width: int, height: int, count: int) -> Array:
	# Keep walls away from the outer ring so every gate has a clear approach lane.
	var cells: Array = []
	for y in range(2, height - 2):
		for x in range(2, width - 2):
			cells.append(Vector2i(x, y))
	if cells.is_empty():
		for y in range(1, height - 1):
			for x in range(1, width - 1):
				cells.append(Vector2i(x, y))
	_shuffle(cells, rng)
	var out: Array = []
	for i in mini(count, cells.size()):
		var c: Vector2i = cells[i]
		out.append([c.x, c.y])
	return out


static func _gate_overlaps(candidate: Dictionary, existing: Array) -> bool:
	var side := str(candidate["side"])
	var a0 := int(candidate["index"])
	var a1 := a0 + int(candidate["span"])
	for g in existing:
		if str(g["side"]) != side:
			continue
		var b0 := int(g["index"])
		var b1 := b0 + int(g.get("span", 1))
		if a0 < b1 and b0 < a1:
			return true
	return false


static func _make_gates(rng: RandomNumberGenerator, width: int, height: int, specs: Array) -> Array:
	# One gate per block keeps placement reliable and gives every block colour a
	# clear exit lane (multiple gates can share the same colour).
	var colors: Array[int] = []
	for s in specs:
		colors.append(int(s["color"]))
	_shuffle(colors, rng)
	var gates: Array = []
	for c in colors:
		var candidates: Array = []
		for side in Rules.SIDES:
			var length := width if (side == "top" or side == "bottom") else height
			if length < GATE_SPAN:
				continue
			for idx in range(0, length - GATE_SPAN + 1):
				var candidate := {
					"side": side,
					"index": idx,
					"span": GATE_SPAN,
					"color": c,
				}
				if not _gate_overlaps(candidate, gates):
					candidates.append(candidate)
		if candidates.is_empty():
			return []
		gates.append(candidates[rng.randi_range(0, candidates.size() - 1)])
	return gates


static func _construct(rng: RandomNumberGenerator, base: Dictionary, specs: Array, extra_moves: int) -> Dictionary:
	var n := specs.size()
	var state: Array = []
	for s in specs:
		state.append({
			"x": 0,
			"y": 0,
			"w": int(s["w"]),
			"h": int(s["h"]),
			"color": int(s["color"]),
			"present": false,
		})
	var gates_by_color: Dictionary = {}
	for g in base["gates"]:
		var gc := int(g["color"])
		if not gates_by_color.has(gc):
			gates_by_color[gc] = []
		(gates_by_color[gc] as Array).append(g)

	var order: Array[int] = []
	for i in n:
		order.append(i)
	_shuffle(order, rng)
	var placed_ids: Array[int] = []
	var actions: Array = []
	var slides_left := extra_moves

	while not order.is_empty() or slides_left > 0:
		var do_place := false
		if placed_ids.is_empty():
			do_place = true
		elif order.is_empty():
			do_place = false
		elif slides_left <= 0:
			do_place = true
		else:
			var p := float(order.size()) / float(order.size() + slides_left)
			do_place = rng.randf() < p

		if do_place:
			var id: int = order.pop_back()
			var b: Dictionary = state[id]
			var width := int(base["width"])
			var height := int(base["height"])
			var bw := int(b["w"])
			var bh := int(b["h"])
			var candidates: Array = []
			for gate in gates_by_color[int(b["color"])]:
				var dir: int = Rules.SIDES.find(str(gate["side"]))
				for y in range(0, height - bh + 1):
					for x in range(0, width - bw + 1):
						b["x"] = x
						b["y"] = y
						b["present"] = true
						if Rules.placement_clear(base, state, id) and Rules.can_exit_in_dir(base, state, id, dir):
							candidates.append({"x": x, "y": y, "dir": dir})
			b["present"] = false
			if candidates.is_empty():
				return {}
			var pick: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
			b["x"] = int(pick["x"])
			b["y"] = int(pick["y"])
			b["present"] = true
			placed_ids.append(id)
			actions.append({"kind": "place", "block": id, "dir": int(pick["dir"])})
		else:
			var moves: Array = []
			for id in placed_ids:
				for dir in 4:
					var max_steps := Rules.max_in_board_steps(base, state, id, dir)
					for steps in range(1, max_steps + 1):
						moves.append({"block": id, "dir": dir, "steps": steps})
			if moves.is_empty():
				return {}
			var mv: Dictionary = moves[rng.randi_range(0, moves.size() - 1)]
			var mb: Dictionary = state[int(mv["block"])]
			var d: Vector2i = Rules.DIR_VECS[int(mv["dir"])]
			var mv_steps := int(mv["steps"])
			mb["x"] = int(mb["x"]) + d.x * mv_steps
			mb["y"] = int(mb["y"]) + d.y * mv_steps
			actions.append({"kind": "slide", "block": int(mv["block"]), "dir": int(mv["dir"]), "steps": mv_steps})
			slides_left -= 1

	var blocks: Array = []
	for i in n:
		var s: Dictionary = state[i]
		blocks.append({
			"x": int(s["x"]),
			"y": int(s["y"]),
			"w": int(s["w"]),
			"h": int(s["h"]),
			"color": int(s["color"]),
		})
	return {"blocks": blocks}


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		if i != j:
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
