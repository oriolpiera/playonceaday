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
