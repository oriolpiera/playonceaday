class_name SandRules
extends RefCounted
## Pure rules for Sand Sort.
## - columns: Array of Array[int]; each column holds sand colours bottom (index 0) -> top.
## - conveyor: Array of Dictionary {"id": int, "color": int, "remaining": int}; max size handled by caller.
## Resolution: round-robin passes. On each pass every conveyor bucket (in order) collects one
## accessible block (bottom of the leftmost column with that colour); buckets that reach
## remaining == 0 leave the conveyor immediately. Passes repeat until one pass collects nothing.


static func full_resolve(columns: Array, conveyor: Array) -> Array:
	var events: Array = []
	while true:
		var progressed := false
		var i := 0
		while i < conveyor.size():
			var bucket: Dictionary = conveyor[i]
			var remaining := int(bucket["remaining"])
			if remaining <= 0:
				conveyor.remove_at(i)
				continue
			var col := _find_column(columns, int(bucket["color"]))
			if col < 0:
				i += 1
				continue
			var stack: Array = columns[col]
			var color: int = int(stack[0])
			stack.remove_at(0)
			bucket["remaining"] = remaining - 1
			events.append({"id": int(bucket["id"]), "column": col, "color": color})
			progressed = true
			if remaining - 1 <= 0:
				conveyor.remove_at(i)
				continue
			i += 1
		if not progressed:
			break
	return events


static func _find_column(columns: Array, color: int) -> int:
	for i in columns.size():
		var stack: Array = columns[i]
		if not stack.is_empty() and int(stack[0]) == color:
			return i
	return -1


static func columns_empty(columns: Array) -> bool:
	for col in columns:
		if not (col as Array).is_empty():
			return false
	return true


static func bottom_colors(columns: Array) -> Array[int]:
	var out: Array[int] = []
	for col in columns:
		var stack: Array = col
		if not stack.is_empty():
			out.append(int(stack[0]))
	return out


## Board helpers (bitmask `present_bits` over row-major bucket ids).
## Only the topmost remaining bucket of each column is selectable; when a bucket
## is sent, the column compacts upward so the next one becomes part of the top row.

static func is_top_bucket(present_bits: int, idx: int, grid_cols: int, _grid_rows: int) -> bool:
	var x := idx % grid_cols
	var y := idx / grid_cols
	for row in y:
		if (present_bits & (1 << (row * grid_cols + x))) != 0:
			return false
	return true


static func top_bucket_in_column(present_bits: int, col: int, grid_cols: int, grid_rows: int) -> int:
	for row in grid_rows:
		var idx := row * grid_cols + col
		if (present_bits & (1 << idx)) != 0:
			return idx
	return -1


static func unlock_targets(present_bits: int, idx: int, grid_cols: int, grid_rows: int) -> Array[int]:
	var out: Array[int] = []
	var x := idx % grid_cols
	var y := idx / grid_cols
	if x > 0:
		var nb := top_bucket_in_column(present_bits, x - 1, grid_cols, grid_rows)
		if nb >= 0:
			out.append(nb)
	if x < grid_cols - 1:
		var nb := top_bucket_in_column(present_bits, x + 1, grid_cols, grid_rows)
		if nb >= 0:
			out.append(nb)
	for row in range(y + 1, grid_rows):
		var nb := row * grid_cols + x
		if (present_bits & (1 << nb)) != 0:
			out.append(nb)
			break
	return out
