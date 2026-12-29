class_name WaterValidator
extends RefCounted
## Pure validator for Water Sort levels (schema, invariants, solution replay).

const Rules := preload("res://games/water_sort/water_rules.gd")


static func _is_number(v: Variant) -> bool:
	return (v is int) or (v is float)


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []

	for key in ["version", "game", "seed", "difficulty", "colors", "capacity", "empty_bottles", "bottles", "solution"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "water_sort":
		errors.append("wrong game id: %s" % str(level["game"]))

	if not _is_number(level["colors"]) or not _is_number(level["capacity"]) or not _is_number(level["empty_bottles"]):
		errors.append("colors/capacity/empty_bottles must be numbers")
		return {"ok": false, "errors": errors}

	var color_count := int(level["colors"])
	var capacity := int(level["capacity"])
	var empty_bottles := int(level["empty_bottles"])
	if color_count < 2 or color_count > Rules.PALETTE.size():
		errors.append("colors out of range: %d" % color_count)
	if capacity < 2 or capacity > 8:
		errors.append("capacity out of range: %d" % capacity)
	if empty_bottles < 1 or empty_bottles > 4:
		errors.append("empty_bottles out of range: %d" % empty_bottles)
	if color_count < 2 or capacity < 2 or empty_bottles < 1:
		return {"ok": false, "errors": errors}

	if not (level["bottles"] is Array):
		errors.append("bottles is not an array")
		return {"ok": false, "errors": errors}
	var bottles: Array = level["bottles"]
	var expected_bottles := color_count + empty_bottles
	if bottles.size() != expected_bottles:
		errors.append("bottle count %d != colors + empty_bottles (%d)" % [bottles.size(), expected_bottles])
		return {"ok": false, "errors": errors}

	var color_counts: Array[int] = []
	for _c in color_count:
		color_counts.append(0)
	var empty_count := 0
	for bi in bottles.size():
		var raw_bottle: Variant = bottles[bi]
		if not (raw_bottle is Array):
			errors.append("bottle %d is not an array" % bi)
			continue
		var bottle: Array = raw_bottle
		if bottle.is_empty():
			empty_count += 1
			continue
		if bottle.size() != capacity:
			errors.append("bottle %d has %d units, expected full capacity %d" % [bi, bottle.size(), capacity])
		for ci in bottle.size():
			var raw_color: Variant = bottle[ci]
			if not _is_number(raw_color):
				errors.append("bottle %d unit %d is not a number" % [bi, ci])
				continue
			var color := int(raw_color)
			if color < 0 or color >= color_count:
				errors.append("bottle %d unit %d invalid colour %d" % [bi, ci, color])
			else:
				color_counts[color] += 1
	if empty_count != empty_bottles:
		errors.append("empty bottle count %d != %d" % [empty_count, empty_bottles])
	for color in color_count:
		if color_counts[color] != capacity:
			errors.append("colour %d has %d units, expected %d" % [color, color_counts[color], capacity])

	if errors.is_empty() and Rules.is_solved(bottles, capacity):
		errors.append("level is already solved")

	if not (level["solution"] is Array):
		errors.append("solution is not an array")
		return {"ok": false, "errors": errors}
	var solution: Array = level["solution"]
	for i in solution.size():
		if not (solution[i] is Dictionary):
			errors.append("solution step %d is not a dictionary" % i)
			return {"ok": false, "errors": errors}
		var step: Dictionary = solution[i]
		if not step.has("from") or not step.has("to"):
			errors.append("solution step %d missing from/to" % i)
			return {"ok": false, "errors": errors}
		if not _is_number(step["from"]) or not _is_number(step["to"]):
			errors.append("solution step %d has non-numeric indices" % i)
			return {"ok": false, "errors": errors}

	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	_replay(level, errors)
	return {"ok": errors.is_empty(), "errors": errors}


static func _replay(level: Dictionary, errors: Array[String]) -> void:
	var capacity := int(level["capacity"])
	var bottles := Rules.clone_bottles(level["bottles"])
	var solution: Array = level["solution"]
	if solution.is_empty():
		errors.append("solution is empty")
		return
	for step_idx in solution.size():
		var step: Dictionary = solution[step_idx]
		var from_idx := int(step["from"])
		var to_idx := int(step["to"])
		if from_idx < 0 or to_idx < 0 or from_idx >= bottles.size() or to_idx >= bottles.size():
			errors.append("step %d: bottle index out of range (%d -> %d)" % [step_idx, from_idx, to_idx])
			return
		if not Rules.can_pour(bottles, from_idx, to_idx, capacity):
			errors.append("step %d: illegal pour %d -> %d" % [step_idx, from_idx, to_idx])
			return
		var moved := Rules.pour(bottles, from_idx, to_idx, capacity)
		if moved <= 0:
			errors.append("step %d: pour moved nothing" % step_idx)
			return
	if not Rules.is_solved(bottles, capacity):
		errors.append("bottles are not solved after solution")
