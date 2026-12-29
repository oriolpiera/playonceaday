class_name ParkingJamValidator
extends RefCounted
## Pure validator for Parking Jam levels (schema, bounds, overlaps, solution replay).

const Rules := preload("res://games/parking_jam/parking_jam_rules.gd")


static func _is_whole_number(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		var f := float(v)
		return is_finite(f) and floor(f) == f
	return false


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	for key in ["version", "game", "seed", "difficulty", "rows", "cols", "obstacles", "vehicles", "solution"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "parking_jam":
		errors.append("wrong game id: %s" % str(level["game"]))

	if not _is_whole_number(level["rows"]) or not _is_whole_number(level["cols"]):
		errors.append("rows/cols must be whole numbers")
		return {"ok": false, "errors": errors}
	var rows := int(level["rows"])
	var cols := int(level["cols"])
	if rows < 3 or rows > 12 or cols < 3 or cols > 12:
		errors.append("grid size out of range: %dx%d" % [rows, cols])
		return {"ok": false, "errors": errors}

	var obstacle_cells := {}
	if not (level["obstacles"] is Array):
		errors.append("obstacles is not an array")
	else:
		for raw in level["obstacles"]:
			if not (raw is Array) or (raw as Array).size() != 2:
				errors.append("obstacle is not a [row, col] pair")
				continue
			var pair: Array = raw
			if not _is_whole_number(pair[0]) or not _is_whole_number(pair[1]):
				errors.append("obstacle coordinates must be whole numbers")
				continue
			var r := int(pair[0])
			var c := int(pair[1])
			if not Rules.in_bounds(r, c, rows, cols):
				errors.append("obstacle out of bounds: %d,%d" % [r, c])
				continue
			var key := r * cols + c
			if obstacle_cells.has(key):
				errors.append("duplicate obstacle at %d,%d" % [r, c])
				continue
			obstacle_cells[key] = true

	if not (level["vehicles"] is Array):
		errors.append("vehicles is not an array")
		return {"ok": false, "errors": errors}
	var vehicles: Array = level["vehicles"]
	if vehicles.is_empty():
		errors.append("no vehicles on the board")

	var occupied := {}
	var seen_ids := {}
	for idx in vehicles.size():
		var raw_v: Variant = vehicles[idx]
		if not (raw_v is Dictionary):
			errors.append("vehicle %d is not an object" % idx)
			continue
		var v: Dictionary = raw_v
		for key in ["id", "row", "col", "dir", "length", "color"]:
			if not v.has(key):
				errors.append("vehicle %d missing key: %s" % [idx, key])
		if not (v.has("id") and v.has("row") and v.has("col") and v.has("dir") and v.has("length") and v.has("color")):
			continue
		if not (_is_whole_number(v["id"]) and _is_whole_number(v["row"]) and _is_whole_number(v["col"]) and _is_whole_number(v["dir"]) and _is_whole_number(v["length"]) and _is_whole_number(v["color"])):
			errors.append("vehicle %d fields must be whole numbers" % idx)
			continue
		var id := int(v["id"])
		if id < 0 or id >= vehicles.size():
			errors.append("vehicle %d id out of range: %d" % [idx, id])
		elif seen_ids.has(id):
			errors.append("duplicate vehicle id: %d" % id)
		elif id != idx:
			errors.append("vehicle %d id must match its index" % idx)
		seen_ids[id] = true
		var dir := int(v["dir"])
		if dir < 0 or dir >= Rules.DIR_COUNT:
			errors.append("vehicle %d invalid direction %d" % [id, dir])
		var length := int(v["length"])
		if length != 2 and length != 3:
			errors.append("vehicle %d invalid length %d" % [id, length])
		if int(v["color"]) < 0:
			errors.append("vehicle %d invalid color" % id)
		if dir < 0 or dir >= Rules.DIR_COUNT or (length != 2 and length != 3):
			continue
		for cell in Rules.vehicle_cells(v):
			if not Rules.in_bounds(cell.y, cell.x, rows, cols):
				errors.append("vehicle %d cell out of bounds: %d,%d" % [id, cell.y, cell.x])
				continue
			var key := cell.y * cols + cell.x
			if obstacle_cells.has(key):
				errors.append("vehicle %d overlaps obstacle at %d,%d" % [id, cell.y, cell.x])
			if occupied.has(key):
				errors.append("vehicle %d overlaps vehicle %d at %d,%d" % [id, int(occupied[key]), cell.y, cell.x])
			occupied[key] = id

	if not (level["solution"] is Array):
		errors.append("solution is not an array")
		return {"ok": false, "errors": errors}
	var solution: Array = level["solution"]
	for raw_id in solution:
		if not _is_whole_number(raw_id):
			errors.append("solution contains a non-integer vehicle id")
			return {"ok": false, "errors": errors}
	if solution.size() != vehicles.size():
		errors.append("solution length %d != vehicle count %d" % [solution.size(), vehicles.size()])

	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	_replay(level, rows, cols, errors)
	return {"ok": errors.is_empty(), "errors": errors}


static func _replay(level: Dictionary, rows: int, cols: int, errors: Array[String]) -> void:
	var vehicles: Array = level["vehicles"]
	var by_id := {}
	for v in vehicles:
		by_id[int((v as Dictionary)["id"])] = v
	var alive: Array = []
	alive.resize(vehicles.size())
	alive.fill(true)
	var grid := Rules.build_grid(rows, cols, level["obstacles"], vehicles, alive)
	var seen := {}
	for step in (level["solution"] as Array).size():
		var id := int(level["solution"][step])
		if not by_id.has(id):
			errors.append("step %d: unknown vehicle id %d" % [step, id])
			return
		if seen.has(id):
			errors.append("step %d: vehicle %d already exited" % [step, id])
			return
		seen[id] = true
		if not Rules.is_vehicle_removable(id, vehicles, alive, rows, cols, grid):
			errors.append("step %d: vehicle %d is blocked" % [step, id])
			return
		alive[id] = false
		Rules.clear_vehicle(by_id[id], rows, cols, grid)
	for id in vehicles.size():
		if bool(alive[id]):
			errors.append("vehicles remain after solution")
			return
