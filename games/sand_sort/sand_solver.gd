class_name SandSolver
extends RefCounted
## DFS search for a legal bucket-send order that clears the board without clogging the conveyor.
## Used by the generator; deterministic and node-limited.

const Rules := preload("res://games/sand_sort/sand_rules.gd")

var conveyor_cap := 5
var capacity := 3
var grid_cols := 3
var grid_rows := 2
var bucket_colors: Array[int] = []
var solution: Array[int] = []

var nodes := 0
var node_limit := 30000
var limit_hit := false
var memo: Dictionary = {}


func solve(columns_in: Array, p_bucket_colors: Array[int], locked_in: Array[bool], p_capacity: int, p_conv_cap: int, p_cols: int, p_rows: int, p_limit: int) -> Array[int]:
	bucket_colors = p_bucket_colors
	capacity = p_capacity
	conveyor_cap = p_conv_cap
	grid_cols = p_cols
	grid_rows = p_rows
	node_limit = p_limit
	nodes = 0
	limit_hit = false
	memo.clear()
	solution.clear()

	var columns: Array = []
	for col in columns_in:
		columns.append((col as Array).duplicate())
	var n := bucket_colors.size()
	var present := (1 << n) - 1
	var locked := 0
	for i in n:
		if bool(locked_in[i]):
			locked |= 1 << i
	var path: Array[int] = []
	if _dfs(columns, present, locked, [], path):
		solution = path.duplicate()
		return solution
	return []


func _dfs(columns: Array, present: int, locked: int, conveyor: Array, path: Array[int]) -> bool:
	nodes += 1
	if nodes > node_limit:
		limit_hit = true
		return false
	if present == 0:
		if conveyor.is_empty() and Rules.columns_empty(columns):
			solution = path.duplicate()
			return true
		return false
	if conveyor.size() >= conveyor_cap:
		return false

	var key := _state_key(columns, present, locked, conveyor)
	if memo.has(key):
		return false

	var bottom := {}
	for col in columns:
		var stack: Array = col
		if not stack.is_empty():
			bottom[int(stack[0])] = true

	var cand: Array[int] = []
	for i in bucket_colors.size():
		if (present & (1 << i)) == 0:
			continue
		if (locked & (1 << i)) != 0:
			continue
		cand.append(i)
	if cand.is_empty():
		memo[key] = true
		return false
	# prefer buckets whose colour is accessible right now
	cand.sort_custom(func(a: int, b: int) -> bool:
		var ra := 0 if bottom.has(bucket_colors[a]) else 1
		var rb := 0 if bottom.has(bucket_colors[b]) else 1
		if ra != rb:
			return ra < rb
		return a < b
	)

	for idx in cand:
		if limit_hit:
			return false
		var cols_copy: Array = []
		for col in columns:
			cols_copy.append((col as Array).duplicate())
		var conv_copy: Array = []
		for e in conveyor:
			conv_copy.append({"id": e["id"], "color": e["color"], "remaining": e["remaining"]})
		var color: int = bucket_colors[idx]
		conv_copy.append({"id": idx, "color": color, "remaining": capacity})
		Rules.full_resolve(cols_copy, conv_copy)
		if conv_copy.size() >= conveyor_cap:
			continue  # would clog the conveyor
		var new_present: int = present & ~(1 << idx)
		var new_locked: int = locked & ~(1 << idx)
		for nb in _neighbors(idx):
			if (new_present & (1 << nb)) != 0:
				new_locked &= ~(1 << nb)
		path.append(idx)
		if _dfs(cols_copy, new_present, new_locked, conv_copy, path):
			return true
		path.pop_back()

	if not limit_hit:
		memo[key] = true
	return false


func _neighbors(idx: int) -> Array[int]:
	var out: Array[int] = []
	var x := idx % grid_cols
	var y := idx / grid_cols
	if x > 0:
		out.append(idx - 1)
	if x < grid_cols - 1:
		out.append(idx + 1)
	if y > 0:
		out.append(idx - grid_cols)
	if y < grid_rows - 1:
		out.append(idx + grid_cols)
	return out


func _state_key(columns: Array, present: int, locked: int, conveyor: Array) -> String:
	var parts := PackedStringArray()
	parts.append(str(present))
	parts.append(str(locked))
	for col in columns:
		var s := ""
		for c in col:
			s += str(int(c))
		parts.append(s)
	for e in conveyor:
		parts.append("%d:%d:%d" % [int(e["color"]), int(e["remaining"]), int(e["id"])])
	return "|".join(parts)
