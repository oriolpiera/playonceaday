class_name SandValidator
extends RefCounted
## Pure validator for Sand Sort levels (schema, invariants, solution replay).

const Gen := preload("res://games/sand_sort/sand_generator.gd")
const Rules := preload("res://games/sand_sort/sand_rules.gd")


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []

	for key in ["version", "game", "seed", "difficulty", "colors", "conveyor_capacity", "columns", "grid_cols", "grid_rows", "buckets", "solution"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not level.has("color_capacities") and not level.has("bucket_capacity"):
		errors.append("missing key: color_capacities")
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "sand_sort":
		errors.append("wrong game id: %s" % str(level["game"]))
	var color_count := int(level["colors"])
	if color_count < 2 or color_count > Gen.PALETTE.size():
		errors.append("colors out of range: %d" % color_count)
		return {"ok": false, "errors": errors}
	var capacities := _read_capacities(level, color_count, errors)
	if capacities.is_empty():
		return {"ok": false, "errors": errors}
	var conv_cap := int(level["conveyor_capacity"])
	if conv_cap < 1 or conv_cap > 8:
		errors.append("conveyor_capacity out of range: %d" % conv_cap)

	var grid_cols := int(level["grid_cols"])
	var grid_rows := int(level["grid_rows"])
	var buckets: Array = level["buckets"]
	if buckets.size() != grid_cols * grid_rows:
		errors.append("bucket count %d != grid %dx%d" % [buckets.size(), grid_cols, grid_rows])
		return {"ok": false, "errors": errors}
	var n := buckets.size()

	var bucket_count_by_color: Array[int] = []
	for c in color_count:
		bucket_count_by_color.append(0)
	var unlocked_count := 0
	for i in n:
		var b: Dictionary = buckets[i]
		var bc := int(b.get("color", -1))
		if bc < 0 or bc >= color_count:
			errors.append("bucket %d invalid colour %d" % [i, bc])
		else:
			bucket_count_by_color[bc] += 1
		if not bool(b.get("locked", false)):
			unlocked_count += 1
	if unlocked_count < 1:
		errors.append("all buckets are locked")

	var columns: Array = level["columns"]
	if columns.is_empty():
		errors.append("no columns")
	var blocks_by_color: Array[int] = []
	for c in color_count:
		blocks_by_color.append(0)
	for w in columns.size():
		var stack: Array = columns[w]
		if stack.is_empty():
			errors.append("column %d is empty" % w)
		for c in stack:
			var color := int(c)
			if color < 0 or color >= color_count:
				errors.append("column %d has invalid colour %d" % [w, color])
			else:
				blocks_by_color[color] += 1
	for c in color_count:
		var capacity_total := capacities[c] * bucket_count_by_color[c]
		if blocks_by_color[c] != capacity_total:
			errors.append("colour %d blocks %d != bucket capacity %d" % [c, blocks_by_color[c], capacity_total])

	var solution: Array = level["solution"]
	if solution.size() != n:
		errors.append("solution length %d != bucket count %d" % [solution.size(), n])

	if errors.is_empty():
		_replay(level, capacities, errors)

	return {"ok": errors.is_empty(), "errors": errors}


static func _read_capacities(level: Dictionary, color_count: int, errors: Array[String]) -> Array[int]:
	var out: Array[int] = []
	if level.has("color_capacities"):
		var raw: Variant = level["color_capacities"]
		if not (raw is Array) or (raw as Array).size() != color_count:
			errors.append("color_capacities must have %d entries" % color_count)
			return []
		for c in color_count:
			var cap := int((raw as Array)[c])
			if cap < 1 or cap > 1000:
				errors.append("color_capacities[%d] out of range: %d" % [c, cap])
				return []
			out.append(cap)
		return out
	var uniform := int(level.get("bucket_capacity", 0))
	if uniform < 1 or uniform > 1000:
		errors.append("bucket_capacity out of range: %d" % uniform)
		return []
	for c in color_count:
		out.append(uniform)
	return out


static func _replay(level: Dictionary, capacities: Array[int], errors: Array[String]) -> void:
	var conv_cap := int(level["conveyor_capacity"])
	var grid_cols := int(level["grid_cols"])
	var grid_rows := int(level["grid_rows"])
	var buckets: Array = level["buckets"]
	var n := buckets.size()
	var columns: Array = []
	for col in level["columns"]:
		columns.append((col as Array).duplicate())
	var present_bits := (1 << n) - 1
	var locked_bits := 0
	for i in n:
		if bool((buckets[i] as Dictionary).get("locked", false)):
			locked_bits |= 1 << i
	var conveyor: Array = []
	var solution: Array = level["solution"]
	for step in solution.size():
		var idx := int(solution[step])
		if idx < 0 or idx >= n:
			errors.append("step %d: invalid bucket index %d" % [step, idx])
			return
		if (present_bits & (1 << idx)) == 0:
			errors.append("step %d: bucket %d already sent" % [step, idx])
			return
		if (locked_bits & (1 << idx)) != 0:
			errors.append("step %d: bucket %d is still locked" % [step, idx])
			return
		if not Rules.is_top_bucket(present_bits, idx, grid_cols, grid_rows):
			errors.append("step %d: bucket %d is not in the top row" % [step, idx])
			return
		if conveyor.size() >= conv_cap:
			errors.append("step %d: conveyor already full" % step)
			return
		# sending unlocks current orthogonal neighbours (top row left/right and the bucket below)
		for nb in Rules.unlock_targets(present_bits, idx, grid_cols, grid_rows):
			locked_bits &= ~(1 << nb)
		present_bits &= ~(1 << idx)
		var bucket_color := int((buckets[idx] as Dictionary)["color"])
		conveyor.append({"id": idx, "color": bucket_color, "remaining": capacities[bucket_color]})
		Rules.full_resolve(columns, conveyor)
		if conveyor.size() >= conv_cap and step < solution.size() - 1:
			errors.append("step %d: conveyor clogged (stuck)" % step)
			return
	if not Rules.columns_empty(columns):
		errors.append("sand remains after solution")
	if not conveyor.is_empty():
		errors.append("unfilled buckets remain on the conveyor")
