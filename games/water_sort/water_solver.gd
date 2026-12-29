class_name WaterSolver
extends RefCounted
## Deterministic DFS solver for Water Sort.
## Explores pours with a heuristic move order and a canonical visited set
## (bottle order is irrelevant to solvability). Returns a list of
## {"from": int, "to": int} moves, or [] when no solution is found within the
## node limit (or when the board is already solved).

const Rules := preload("res://games/water_sort/water_rules.gd")
const DEFAULT_NODE_LIMIT := 6000

var nodes := 0
var node_limit := DEFAULT_NODE_LIMIT
var hit_limit := false


func solve(bottles_in: Array, capacity: int, limit: int = DEFAULT_NODE_LIMIT) -> Array:
	nodes = 1
	node_limit = limit
	hit_limit = false
	var start := Rules.clone_bottles(bottles_in)
	if Rules.is_solved(start, capacity):
		return []
	var root := {
		"bottles": start,
		"moves": _ordered_moves(start, capacity),
		"next": 0,
		"from": -1,
		"to": -1,
	}
	var frames: Array = [root]
	var visited: Dictionary = {_state_key(start): true}
	while not frames.is_empty():
		if nodes > node_limit:
			hit_limit = true
			return []
		var frame: Dictionary = frames[frames.size() - 1]
		var moves: Array = frame["moves"]
		var next: int = int(frame["next"])
		if next >= moves.size():
			frames.pop_back()
			continue
		var mv: Array = moves[next]
		frame["next"] = next + 1
		var from_idx := int(mv[0])
		var to_idx := int(mv[1])
		var nb := Rules.clone_bottles(frame["bottles"])
		Rules.pour(nb, from_idx, to_idx, capacity)
		var key := _state_key(nb)
		if visited.has(key):
			continue
		visited[key] = true
		nodes += 1
		if Rules.is_solved(nb, capacity):
			var solution: Array = []
			for i in range(1, frames.size()):
				var prev: Dictionary = frames[i]
				solution.append({"from": int(prev["from"]), "to": int(prev["to"])})
			solution.append({"from": from_idx, "to": to_idx})
			return solution
		frames.append({
			"bottles": nb,
			"moves": _ordered_moves(nb, capacity),
			"next": 0,
			"from": from_idx,
			"to": to_idx,
		})
	return []


static func _ordered_moves(bottles: Array, capacity: int) -> Array:
	var scored: Array = []
	var n := bottles.size()
	for i in n:
		var src: Array = bottles[i]
		if src.is_empty():
			continue
		# Never tear apart an already completed bottle while solving.
		if Rules.is_complete(src, capacity):
			continue
		var src_run := Rules.top_run(src)
		var src_size := src.size()
		for j in n:
			if i == j:
				continue
			if not Rules.can_pour(bottles, i, j, capacity):
				continue
			var dst: Array = bottles[j]
			var dst_free := capacity - dst.size()
			var amount := mini(src_run, dst_free)
			if dst.is_empty() and src_run == src_size:
				continue  # relocating a pure bottle changes nothing
			var score := 30
			if not dst.is_empty():
				if amount == src_run:
					score = 0  # uncover the next colour
				elif amount == dst_free:
					score = 1  # fill the target
				else:
					score = 2  # merge runs
			scored.append([score, i, j])
	scored.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[0]) != int(b[0]):
			return int(a[0]) < int(b[0])
		if int(a[1]) != int(b[1]):
			return int(a[1]) < int(b[1])
		return int(a[2]) < int(b[2])
	)
	var out: Array = []
	for m in scored:
		out.append([int(m[1]), int(m[2])])
	return out


static func _state_key(bottles: Array) -> String:
	var parts := PackedStringArray()
	for bottle in bottles:
		var s := ""
		for color in bottle:
			s += str(int(color))
		parts.append(s)
	parts.sort()
	return "|".join(parts)
