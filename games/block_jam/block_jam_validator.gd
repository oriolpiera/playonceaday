class_name BlockJamValidator
extends RefCounted
## Pure validator for Block Jam levels (schema, invariants, solution replay).

const Rules := preload("res://games/block_jam/block_jam_rules.gd")
const SIDE_LIST := ["top", "right", "bottom", "left"]


static func _is_whole_number(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		var fv := float(v)
		return is_finite(fv) and fv == floorf(fv)
	return false


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	for key in ["version", "game", "seed", "difficulty", "width", "height", "colors", "walls", "gates", "blocks", "solution"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "block_jam":
		errors.append("wrong game id: %s" % str(level["game"]))
	for key in ["width", "height", "colors", "version", "seed", "difficulty"]:
		if not _is_whole_number(level[key]):
			errors.append("%s is not a whole number" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	var width := int(level["width"])
	var height := int(level["height"])
	var color_count := int(level["colors"])
	var version := int(level["version"])
	if version != 1:
		errors.append("unsupported version: %d" % version)
	if width < 4 or width > 12 or height < 4 or height > 12:
		errors.append("board size out of range: %dx%d" % [width, height])
	if color_count < 1 or color_count > 8:
		errors.append("colors out of range: %d" % color_count)

	if not (level["walls"] is Array):
		errors.append("walls is not an array")
		return {"ok": false, "errors": errors}
	if not (level["gates"] is Array):
		errors.append("gates is not an array")
		return {"ok": false, "errors": errors}
	if not (level["blocks"] is Array):
		errors.append("blocks is not an array")
		return {"ok": false, "errors": errors}
	if not (level["solution"] is Array):
		errors.append("solution is not an array")
		return {"ok": false, "errors": errors}

	var wall_cells := {}
	for w in level["walls"]:
		if not (w is Array) or (w as Array).size() != 2 or not _is_whole_number(w[0]) or not _is_whole_number(w[1]):
			errors.append("wall is not an [x, y] pair")
			continue
		var wx := int(w[0])
		var wy := int(w[1])
		if wx < 0 or wx >= width or wy < 0 or wy >= height:
			errors.append("wall out of bounds: %d,%d" % [wx, wy])
			continue
		var key := "%d,%d" % [wx, wy]
		if wall_cells.has(key):
			errors.append("duplicate wall at %s" % key)
		wall_cells[key] = true

	if (level["gates"] as Array).is_empty():
		errors.append("no gates")
	var gates: Array = level["gates"]
	for gi in gates.size():
		var g: Variant = gates[gi]
		if not (g is Dictionary):
			errors.append("gate %d is not a dictionary" % gi)
			continue
		var gd: Dictionary = g
		if not gd.has("side") or not (str(gd["side"]) in SIDE_LIST):
			errors.append("gate %d has invalid side" % gi)
			continue
		var side := str(gd["side"])
		var length := width if (side == "top" or side == "bottom") else height
		if not _is_whole_number(gd.get("index", "x")) or not _is_whole_number(gd.get("span", "x")):
			errors.append("gate %d index/span is not numeric" % gi)
			continue
		if not _is_whole_number(gd.get("color", "x")):
			errors.append("gate %d color is not numeric" % gi)
			continue
		var index := int(gd["index"])
		var span := int(gd["span"])
		var color := int(gd["color"])
		if span < 1 or index < 0 or index + span > length:
			errors.append("gate %d out of bounds" % gi)
		if color < 0 or color >= color_count:
			errors.append("gate %d invalid colour %d" % [gi, color])
		for gj in range(gi + 1, gates.size()):
			var other: Variant = gates[gj]
			if not (other is Dictionary):
				continue
			var od: Dictionary = other
			if str(od.get("side", "")) != side:
				continue
			if not _is_whole_number(od.get("index", "x")) or not _is_whole_number(od.get("span", "x")):
				continue
			var oi := int(od["index"])
			var os := int(od["span"])
			if index < oi + os and oi < index + span:
				errors.append("gates %d and %d overlap" % [gi, gj])

	var blocks: Array = level["blocks"]
	if blocks.is_empty():
		errors.append("no blocks")
	var occupied := {}
	for bi in blocks.size():
		var raw: Variant = blocks[bi]
		if not (raw is Dictionary):
			errors.append("block %d is not a dictionary" % bi)
			continue
		var b: Dictionary = raw
		for key in ["x", "y", "w", "h", "color"]:
			if not b.has(key) or not _is_whole_number(b[key]):
				errors.append("block %d missing/invalid %s" % [bi, key])
				continue
		var bx := int(b.get("x", 0))
		var by := int(b.get("y", 0))
		var bw := int(b.get("w", 0))
		var bh := int(b.get("h", 0))
		var bc := int(b.get("color", -1))
		if bw < 1 or bw > 2 or bh < 1 or bh > 2:
			errors.append("block %d invalid size %dx%d" % [bi, bw, bh])
		if bx < 0 or by < 0 or bx + bw > width or by + bh > height:
			errors.append("block %d out of bounds" % bi)
		if bc < 0 or bc >= color_count:
			errors.append("block %d invalid colour %d" % [bi, bc])
		for yy in range(by, by + bh):
			for xx in range(bx, bx + bw):
				var key := "%d,%d" % [xx, yy]
				if wall_cells.has(key):
					errors.append("block %d overlaps wall at %s" % [bi, key])
				if occupied.has(key):
					errors.append("blocks %d and %d overlap at %s" % [int(occupied[key]), bi, key])
				occupied[key] = bi

	var solution: Array = level["solution"]
	for si in solution.size():
		var mv: Variant = solution[si]
		if not (mv is Dictionary):
			errors.append("solution move %d is not a dictionary" % si)
			return {"ok": false, "errors": errors}
		var m: Dictionary = mv
		if not _is_whole_number(m.get("block", "x")) or not _is_whole_number(m.get("dir", "x")):
			errors.append("solution move %d missing block/dir" % si)
			return {"ok": false, "errors": errors}
		if not _is_whole_number(m.get("steps", 0)) and not bool(m.get("exit", false)):
			errors.append("solution move %d missing steps/exit" % si)
			return {"ok": false, "errors": errors}

	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	_replay(level, errors)
	return {"ok": errors.is_empty(), "errors": errors}


static func _replay(level: Dictionary, errors: Array[String]) -> void:
	var state := Rules.make_state(level)
	var blocks: Array = level["blocks"]
	var solution: Array = level["solution"]
	for step in solution.size():
		var mv: Dictionary = solution[step]
		var block_id := int(mv["block"])
		var dir := int(mv["dir"])
		if block_id < 0 or block_id >= blocks.size():
			errors.append("step %d: invalid block %d" % [step, block_id])
			return
		if not bool(state[block_id]["present"]):
			errors.append("step %d: block %d already exited" % [step, block_id])
			return
		var is_exit := bool(mv.get("exit", false))
		var steps := int(mv.get("steps", 0))
		var res := Rules.apply_move(level, state, block_id, dir, steps, is_exit)
		if not bool(res["ok"]):
			errors.append("step %d: illegal move for block %d (%s)" % [step, block_id, str(res.get("reason", "?"))])
			return
		if is_exit and steps != 0:
			errors.append("step %d: exit move must have steps 0" % step)
			return
		if not is_exit and steps < 1:
			errors.append("step %d: slide move needs steps >= 1" % step)
			return
	if Rules.blocks_left(state) > 0:
		errors.append("blocks remain after solution")
