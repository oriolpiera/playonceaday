class_name LongArrowsValidator
extends RefCounted
## Pure validator for Long Arrows levels (schema, invariants, solution replay).

const Rules := preload("res://games/long_arrows/long_arrows_rules.gd")
const FACE_COUNT := 6


static func _is_number(v: Variant) -> bool:
	return (v is int) or (v is float)


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []

	for key in ["version", "game", "seed", "difficulty", "size", "arrows", "solution"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "long_arrows":
		errors.append("wrong game id: %s" % str(level["game"]))

	if not _is_number(level["size"]):
		errors.append("size is not a number")
		return {"ok": false, "errors": errors}
	var size := int(level["size"])
	if size < 2 or size > 8:
		errors.append("size out of range: %d" % size)
		return {"ok": false, "errors": errors}

	if not (level["arrows"] is Array):
		errors.append("arrows is not an array")
		return {"ok": false, "errors": errors}
	var arrows: Array = level["arrows"]
	if arrows.is_empty():
		errors.append("no arrows")
		return {"ok": false, "errors": errors}

	var per_face := size * size
	var owners: Array = []
	for _f in FACE_COUNT:
		var face_cells: Array = []
		for _i in per_face:
			face_cells.append(-1)
		owners.append(face_cells)

	for arrow_id in arrows.size():
		var entry: Variant = arrows[arrow_id]
		if not (entry is Dictionary):
			errors.append("arrow %d is not a dictionary" % arrow_id)
			continue
		var arrow: Dictionary = entry
		if not arrow.has("face") or not arrow.has("dir") or not arrow.has("cells"):
			errors.append("arrow %d missing face/dir/cells" % arrow_id)
			continue
		if not _is_number(arrow["face"]) or not _is_number(arrow["dir"]):
			errors.append("arrow %d face/dir is not a number" % arrow_id)
			continue
		var face := int(arrow["face"])
		if face < 0 or face >= FACE_COUNT:
			errors.append("arrow %d invalid face %d" % [arrow_id, face])
			continue
		var dir := int(arrow["dir"])
		if dir < 0 or dir > 3:
			errors.append("arrow %d invalid dir %d" % [arrow_id, dir])
			continue
		if not (arrow["cells"] is Array):
			errors.append("arrow %d cells is not an array" % arrow_id)
			continue
		var cells: Array = arrow["cells"]
		if cells.is_empty():
			errors.append("arrow %d has no cells" % arrow_id)
			continue
		var seen_cells := {}
		var prev := -1
		var cells_numeric := true
		for cell_val in cells:
			if not _is_number(cell_val):
				errors.append("arrow %d has a non-numeric cell" % arrow_id)
				cells_numeric = false
				continue
			var cell := int(cell_val)
			if cell < 0 or cell >= per_face:
				errors.append("arrow %d cell %d out of range" % [arrow_id, cell])
				continue
			if seen_cells.has(cell):
				errors.append("arrow %d repeats cell %d" % [arrow_id, cell])
			seen_cells[cell] = true
			if int((owners[face] as Array)[cell]) != -1:
				errors.append("arrow %d overlaps cell %d on face %d" % [arrow_id, cell, face])
			else:
				(owners[face] as Array)[cell] = arrow_id
			if prev >= 0:
				if Rules.direction_between(size, prev, cell) < 0:
					errors.append("arrow %d cells %d -> %d are not adjacent" % [arrow_id, prev, cell])
			prev = cell
		if cells_numeric and cells.size() >= 2:
			var expected_dir := Rules.direction_between(size, int(cells[cells.size() - 2]), int(cells[cells.size() - 1]))
			if dir != expected_dir:
				errors.append("arrow %d dir %d does not match head segment %d" % [arrow_id, dir, expected_dir])

	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if not (level["solution"] is Array):
		errors.append("solution is not an array")
		return {"ok": false, "errors": errors}
	var solution: Array = level["solution"]
	for v in solution:
		if not _is_number(v):
			errors.append("solution contains a non-numeric arrow id")
			return {"ok": false, "errors": errors}
	if solution.size() != arrows.size():
		errors.append("solution length %d != arrow count %d" % [solution.size(), arrows.size()])
		return {"ok": false, "errors": errors}

	_replay(level, errors)
	return {"ok": errors.is_empty(), "errors": errors}


static func _replay(level: Dictionary, errors: Array[String]) -> void:
	var size := int(level["size"])
	var arrows: Array = level["arrows"]
	var occupancy := Rules.build_occupancy(arrows, size)
	var seen := {}
	var solution: Array = level["solution"]
	for step in solution.size():
		var arrow_id := int(solution[step])
		if arrow_id < 0 or arrow_id >= arrows.size():
			errors.append("step %d: invalid arrow id %d" % [step, arrow_id])
			return
		if seen.has(arrow_id):
			errors.append("step %d: arrow %d already removed" % [step, arrow_id])
			return
		seen[arrow_id] = true
		var arrow: Dictionary = arrows[arrow_id]
		var face := int(arrow["face"])
		if not Rules.is_arrow_removable(arrow, occupancy[face], size):
			errors.append("step %d: arrow %d is blocked" % [step, arrow_id])
			return
		Rules.clear_arrow(arrow, occupancy[face])

	for face in FACE_COUNT:
		for owner in (occupancy[face] as Array):
			if int(owner) != -1:
				errors.append("arrows remain after solution")
				return
