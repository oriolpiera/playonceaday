class_name BlockJamSolver
extends RefCounted
## Iterative DFS solver for Block Jam. Deterministic, memoised/visited on block
## positions and node-limited. Returns a list of move dictionaries that clears
## the board, or [] when unsolvable (or the node limit is reached).

const Rules := preload("res://games/block_jam/block_jam_rules.gd")

var nodes := 0
var node_limit := 60000
var limit_hit := false
var solution: Array = []


func solve(level: Dictionary, p_limit: int = 60000) -> Array:
	var state := Rules.make_state(level)
	return solve_state(level, state, p_limit)


func solve_state(level: Dictionary, state: Array, p_limit: int = 60000) -> Array:
	node_limit = p_limit
	nodes = 0
	limit_hit = false
	solution = []
	var start_state := Rules.copy_state(state)
	if Rules.blocks_left(start_state) <= 0:
		return []
	var visited := {}
	visited[_state_key(start_state)] = true
	var root := {
		"state": start_state,
		"moves": _candidates(level, start_state),
		"next": 0,
	}
	var stack: Array = [root]
	var path: Array = []
	nodes = 1

	while not stack.is_empty():
		if nodes > node_limit:
			limit_hit = true
			return []
		var frame: Dictionary = stack[stack.size() - 1]
		var moves: Array = frame["moves"]
		var next_idx := int(frame["next"])
		if next_idx >= moves.size():
			stack.pop_back()
			if not path.is_empty():
				path.pop_back()
			continue
		frame["next"] = next_idx + 1
		var move: Dictionary = moves[next_idx]["move"]
		var next_state := Rules.copy_state(frame["state"])
		var res := Rules.apply_move(
			level,
			next_state,
			int(move["block"]),
			int(move["dir"]),
			int(move.get("steps", 0)),
			bool(move.get("exit", false))
		)
		if not bool(res["ok"]):
			continue
		path.append(move.duplicate())
		if Rules.blocks_left(next_state) == 0:
			solution = path.duplicate(true)
			return solution
		var key := _state_key(next_state)
		if visited.has(key):
			path.pop_back()
			continue
		visited[key] = true
		nodes += 1
		stack.append({
			"state": next_state,
			"moves": _candidates(level, next_state),
			"next": 0,
		})
	return []


func _candidates(level: Dictionary, state: Array) -> Array:
	var out: Array = []
	for i in state.size():
		var b: Dictionary = state[i]
		if not bool(b["present"]):
			continue
		var before_dist := _gate_distance(level, b)
		for dir in 4:
			if Rules.can_exit_in_dir(level, state, i, dir):
				out.append({"move": {"block": i, "dir": dir, "exit": true}, "score": 1000000.0 + float(i)})
				continue
			var max_steps := Rules.max_in_board_steps(level, state, i, dir)
			if max_steps <= 0:
				continue
			var ox := int(b["x"])
			var oy := int(b["y"])
			for steps in range(1, max_steps + 1):
				var d: Vector2i = Rules.DIR_VECS[dir]
				b["x"] = ox + d.x * steps
				b["y"] = oy + d.y * steps
				var exit_next := Rules.can_exit_any(level, state, i)
				var after_dist := _gate_distance(level, b)
				b["x"] = ox
				b["y"] = oy
				var score := 0.0
				if exit_next:
					score += 200000.0
				score += float(before_dist - after_dist) * 1000.0
				score -= float(after_dist) * 10.0
				score += float(steps) * 0.2
				out.append({"move": {"block": i, "dir": dir, "steps": steps}, "score": score})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := float(a["score"])
		var sb := float(b["score"])
		if sa != sb:
			return sa > sb
		var ma: Dictionary = a["move"]
		var mb: Dictionary = b["move"]
		if int(ma["block"]) != int(mb["block"]):
			return int(ma["block"]) < int(mb["block"])
		if int(ma["dir"]) != int(mb["dir"]):
			return int(ma["dir"]) < int(mb["dir"])
		return int(ma.get("steps", 0)) > int(mb.get("steps", 0))
	)
	return out


## Rough number of cells the block must travel to line up with a matching gate.
func _gate_distance(level: Dictionary, block: Dictionary) -> int:
	var color := int(block["color"])
	var bx := int(block["x"])
	var by := int(block["y"])
	var bw := int(block["w"])
	var bh := int(block["h"])
	var width := int(level["width"])
	var height := int(level["height"])
	var best := width + height
	for g in level["gates"]:
		if int(g.get("color", -1)) != color:
			continue
		var side := str(g["side"])
		var gi := int(g["index"])
		var gs := int(g.get("span", 1))
		var d := 0
		if side == "top":
			var dx := 0
			if bx < gi:
				dx = gi - bx
			elif bx + bw > gi + gs:
				dx = bx + bw - (gi + gs)
			d = dx + by
		elif side == "bottom":
			var dx2 := 0
			if bx < gi:
				dx2 = gi - bx
			elif bx + bw > gi + gs:
				dx2 = bx + bw - (gi + gs)
			d = dx2 + (height - (by + bh))
		elif side == "left":
			var dy := 0
			if by < gi:
				dy = gi - by
			elif by + bh > gi + gs:
				dy = by + bh - (gi + gs)
			d = dy + bx
		else:
			var dy2 := 0
			if by < gi:
				dy2 = gi - by
			elif by + bh > gi + gs:
				dy2 = by + bh - (gi + gs)
			d = dy2 + (width - (bx + bw))
		best = mini(best, d)
	return best


func _state_key(state: Array) -> String:
	var parts := PackedStringArray()
	for b in state:
		if bool(b["present"]):
			parts.append("%d,%d" % [int(b["x"]), int(b["y"])])
		else:
			parts.append("x")
	return "|".join(parts)
