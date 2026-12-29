class_name BlockJamRules
extends RefCounted
## Pure rules for Block Jam.
## Board is width x height grid. Walls are fixed obstacle cells. Gates are
## coloured openings on a border side covering `span` consecutive border cells.
## Blocks are rectangles (1x1, 1x2, 2x1, 2x2) that slide inside the grid or exit
## through a matching-colour gate on the border.
## Directions: 0 = up, 1 = right, 2 = down, 3 = left.

const SIDES := ["top", "right", "bottom", "left"]
const DIR_VECS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


static func make_state(level: Dictionary) -> Array:
	var out: Array = []
	for b in level["blocks"]:
		out.append({
			"x": int(b["x"]),
			"y": int(b["y"]),
			"w": int(b["w"]),
			"h": int(b["h"]),
			"color": int(b["color"]),
			"present": true,
		})
	return out


static func copy_state(state: Array) -> Array:
	var out: Array = []
	for b in state:
		out.append({
			"x": int(b["x"]),
			"y": int(b["y"]),
			"w": int(b["w"]),
			"h": int(b["h"]),
			"color": int(b["color"]),
			"present": bool(b["present"]),
		})
	return out


static func opposite_dir(dir: int) -> int:
	return (dir + 2) % 4


static func blocks_left(state: Array) -> int:
	var n := 0
	for b in state:
		if bool(b["present"]):
			n += 1
	return n


static func is_wall(level: Dictionary, x: int, y: int) -> bool:
	for w in level["walls"]:
		if int(w[0]) == x and int(w[1]) == y:
			return true
	return false


static func is_occupied(level: Dictionary, state: Array, x: int, y: int, ignore_id: int = -1) -> bool:
	if is_wall(level, x, y):
		return true
	for i in state.size():
		if i == ignore_id:
			continue
		var b: Dictionary = state[i]
		if not bool(b["present"]):
			continue
		var bx := int(b["x"])
		var by := int(b["y"])
		if x >= bx and x < bx + int(b["w"]) and y >= by and y < by + int(b["h"]):
			return true
	return false


static func placement_clear(level: Dictionary, state: Array, block_id: int) -> bool:
	var b: Dictionary = state[block_id]
	var bx := int(b["x"])
	var by := int(b["y"])
	var bw := int(b["w"])
	var bh := int(b["h"])
	if bx < 0 or by < 0 or bx + bw > int(level["width"]) or by + bh > int(level["height"]):
		return false
	for yy in range(by, by + bh):
		for xx in range(bx, bx + bw):
			if is_occupied(level, state, xx, yy, block_id):
				return false
	return true


static func find_matching_gate(level: Dictionary, side: String, start: int, length: int, color: int) -> Dictionary:
	for g in level["gates"]:
		if str(g["side"]) != side:
			continue
		if int(g.get("color", -1)) != color:
			continue
		var gi := int(g["index"])
		var gs := int(g.get("span", 1))
		if start >= gi and start + length <= gi + gs:
			return g
	return {}


static func _leading_range(block: Dictionary, side: String) -> Array:
	if side == "top" or side == "bottom":
		return [int(block["x"]), int(block["w"])]
	return [int(block["y"]), int(block["h"])]


## True if the block has a clear straight path to the border in `dir` and a
## matching-colour gate covering its full leading edge.
static func can_exit_in_dir(level: Dictionary, state: Array, block_id: int, dir: int) -> bool:
	if block_id < 0 or block_id >= state.size():
		return false
	var b: Dictionary = state[block_id]
	if not bool(b["present"]):
		return false
	var side: String = SIDES[dir]
	var lead := _leading_range(b, side)
	var gate := find_matching_gate(level, side, int(lead[0]), int(lead[1]), int(b["color"]))
	if gate.is_empty():
		return false
	var bx := int(b["x"])
	var by := int(b["y"])
	var bw := int(b["w"])
	var bh := int(b["h"])
	var width := int(level["width"])
	var height := int(level["height"])
	match dir:
		0:
			for py in range(0, by):
				for px in range(bx, bx + bw):
					if is_occupied(level, state, px, py, block_id):
						return false
		1:
			for py in range(by, by + bh):
				for px in range(bx + bw, width):
					if is_occupied(level, state, px, py, block_id):
						return false
		2:
			for py in range(by + bh, height):
				for px in range(bx, bx + bw):
					if is_occupied(level, state, px, py, block_id):
						return false
		3:
			for py in range(by, by + bh):
				for px in range(0, bx):
					if is_occupied(level, state, px, py, block_id):
						return false
	return true


static func can_exit_any(level: Dictionary, state: Array, block_id: int) -> bool:
	for dir in 4:
		if can_exit_in_dir(level, state, block_id, dir):
			return true
	return false


static func max_in_board_steps(level: Dictionary, state: Array, block_id: int, dir: int) -> int:
	if block_id < 0 or block_id >= state.size():
		return 0
	var b: Dictionary = state[block_id]
	if not bool(b["present"]):
		return 0
	var d: Vector2i = DIR_VECS[dir]
	var bw := int(b["w"])
	var bh := int(b["h"])
	var width := int(level["width"])
	var height := int(level["height"])
	var bx := int(b["x"])
	var by := int(b["y"])
	var count := 0
	for k in range(1, maxi(width, height) + 1):
		var nx := bx + d.x * k
		var ny := by + d.y * k
		if nx < 0 or ny < 0 or nx + bw > width or ny + bh > height:
			break
		var blocked := false
		for yy in range(ny, ny + bh):
			for xx in range(nx, nx + bw):
				if is_occupied(level, state, xx, yy, block_id):
					blocked = true
					break
			if blocked:
				break
		if blocked:
			break
		count += 1
	return count


## Applies a move to `state` in place. Returns { ok, reason?, exited, from, to, ... }.
## `exit` moves slide the block straight out through its matching gate.
static func apply_move(level: Dictionary, state: Array, block_id: int, dir: int, steps: int = 0, exit: bool = false) -> Dictionary:
	if block_id < 0 or block_id >= state.size():
		return {"ok": false, "reason": "bad_block"}
	var b: Dictionary = state[block_id]
	if not bool(b["present"]):
		return {"ok": false, "reason": "exited"}
	if dir < 0 or dir > 3:
		return {"ok": false, "reason": "bad_dir"}
	var from := Vector2i(int(b["x"]), int(b["y"]))
	if exit:
		if not can_exit_in_dir(level, state, block_id, dir):
			return {"ok": false, "reason": "blocked"}
		var side: String = SIDES[dir]
		var lead := _leading_range(b, side)
		var gate := find_matching_gate(level, side, int(lead[0]), int(lead[1]), int(b["color"]))
		b["present"] = false
		return {
			"ok": true,
			"exited": true,
			"block": block_id,
			"dir": dir,
			"from": from,
			"to": from,
			"steps": 0,
			"gate": gate,
		}
	if steps < 1:
		return {"ok": false, "reason": "no_movement"}
	var max_steps := max_in_board_steps(level, state, block_id, dir)
	if steps > max_steps:
		return {"ok": false, "reason": "blocked"}
	var d: Vector2i = DIR_VECS[dir]
	var to := from + d * steps
	b["x"] = to.x
	b["y"] = to.y
	return {
		"ok": true,
		"exited": false,
		"block": block_id,
		"dir": dir,
		"from": from,
		"to": to,
		"steps": steps,
	}


static func has_any_legal_move(level: Dictionary, state: Array) -> bool:
	for i in state.size():
		if not bool(state[i]["present"]):
			continue
		for dir in 4:
			if can_exit_in_dir(level, state, i, dir):
				return true
			if max_in_board_steps(level, state, i, dir) >= 1:
				return true
	return false


static func is_stuck(level: Dictionary, state: Array) -> bool:
	if blocks_left(state) <= 0:
		return false
	return not has_any_legal_move(level, state)
