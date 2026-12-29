class_name CubeValidator
extends RefCounted
## Pure validator for Cube Arrows levels (schema, invariants, solution replay).

const Rules := preload("res://games/cube_arrows/cube_rules.gd")
const FACE_COUNT := 6


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []

	for key in ["version", "game", "seed", "difficulty", "size", "faces", "solution"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "cube_arrows":
		errors.append("wrong game id: %s" % str(level["game"]))

	var size := int(level["size"])
	if size < 2 or size > 8:
		errors.append("size out of range: %d" % size)
		return {"ok": false, "errors": errors}

	var per_face := size * size
	var total_cells := FACE_COUNT * per_face
	var faces: Array = level["faces"]
	if faces.size() != FACE_COUNT:
		errors.append("expected %d faces, got %d" % [FACE_COUNT, faces.size()])
		return {"ok": false, "errors": errors}

	var arrow_count := 0
	for f in FACE_COUNT:
		var cells: Variant = faces[f]
		if not (cells is Array):
			errors.append("face %d is not an array" % f)
			continue
		var face_cells: Array = cells
		if face_cells.size() != per_face:
			errors.append("face %d has %d cells, expected %d" % [f, face_cells.size(), per_face])
			continue
		for idx in per_face:
			var dir := int(face_cells[idx])
			if dir < -1 or dir > 3:
				errors.append("face %d cell %d invalid direction %d" % [f, idx, dir])
			elif dir >= 0:
				arrow_count += 1

	if arrow_count < 1:
		errors.append("no arrows on the cube")

	var solution: Array = level["solution"]
	if solution.size() != arrow_count:
		errors.append("solution length %d != arrow count %d" % [solution.size(), arrow_count])

	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	_replay(level, errors)
	return {"ok": errors.is_empty(), "errors": errors}


static func _replay(level: Dictionary, errors: Array[String]) -> void:
	var size := int(level["size"])
	var per_face := size * size
	var work: Array = []
	for f in FACE_COUNT:
		var copy: Array = []
		for v in level["faces"][f]:
			copy.append(int(v))
		work.append(copy)

	var solution: Array = level["solution"]
	var seen := {}
	for step in solution.size():
		var gidx := int(solution[step])
		if gidx < 0 or gidx >= FACE_COUNT * per_face:
			errors.append("step %d: invalid arrow index %d" % [step, gidx])
			return
		if seen.has(gidx):
			errors.append("step %d: arrow %d already removed" % [step, gidx])
			return
		seen[gidx] = true
		var face := gidx / per_face
		var local := gidx % per_face
		var cells: Array = work[face]
		if int(cells[local]) < 0:
			errors.append("step %d: arrow %d is on an empty cell" % [step, gidx])
			return
		if not Rules.is_removable(cells, size, local):
			errors.append("step %d: arrow %d is blocked" % [step, gidx])
			return
		cells[local] = -1

	for f in FACE_COUNT:
		for v in (work[f] as Array):
			if int(v) >= 0:
				errors.append("arrows remain after solution")
				return
