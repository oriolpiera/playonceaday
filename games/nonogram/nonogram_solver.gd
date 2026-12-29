class_name NonogramSolver
extends RefCounted
## Pure Nonogram solver: line propagation first, then backtracking fallback.
## Grid states: -1 unknown, 0 empty, 1 filled.

static var _pattern_cache: Dictionary = {}


static func patterns_for_clue(clue: Array, length: int) -> Array:
	var parts: PackedStringArray = []
	var clean: Array[int] = []
	for v in clue:
		var n := int(v)
		if n > 0:
			clean.append(n)
			parts.append(str(n))
	var key := "%d|%s" % [length, ",".join(parts)]
	if _pattern_cache.has(key):
		return _pattern_cache[key]
	var out: Array = []
	var cur := PackedByteArray()
	cur.resize(length)
	_gen_patterns(clean, 0, 0, length, cur, out)
	_pattern_cache[key] = out
	return out


static func _gen_patterns(clue: Array[int], idx: int, pos: int, length: int, cur: PackedByteArray, out: Array) -> void:
	if idx >= clue.size():
		out.append(cur.duplicate())
		return
	var run: int = clue[idx]
	var rest_min := 0
	for j in range(idx + 1, clue.size()):
		rest_min += clue[j] + 1
	var max_start := length - rest_min - run
	for start in range(pos, max_start + 1):
		var nxt := cur.duplicate()
		for k in range(start, start + run):
			nxt[k] = 1
		var next_pos := start + run
		if idx + 1 < clue.size():
			next_pos += 1
		_gen_patterns(clue, idx + 1, next_pos, length, nxt, out)


static func _filter_line(line: PackedInt32Array, clue: Array) -> Array:
	var out: Array = []
	for pat in patterns_for_clue(clue, line.size()):
		var ok := true
		for i in line.size():
			var v: int = int(line[i])
			if v != -1 and v != int(pat[i]):
				ok = false
				break
		if ok:
			out.append(pat)
	return out


static func _row_line(grid: PackedInt32Array, width: int, y: int) -> PackedInt32Array:
	var line := PackedInt32Array()
	line.resize(width)
	for x in width:
		line[x] = grid[y * width + x]
	return line


static func _col_line(grid: PackedInt32Array, width: int, height: int, x: int) -> PackedInt32Array:
	var line := PackedInt32Array()
	line.resize(height)
	for y in height:
		line[y] = grid[y * width + x]
	return line


## Line-solver pass: repeatedly forces cells common to all valid line patterns.
## Returns false on contradiction.
static func propagate(grid: PackedInt32Array, clues: Dictionary, width: int, height: int) -> bool:
	var rows: Array = clues["rows"]
	var cols: Array = clues["cols"]
	var changed := true
	while changed:
		changed = false
		for y in height:
			var line := _row_line(grid, width, y)
			var pats := _filter_line(line, rows[y])
			if pats.is_empty():
				return false
			for x in width:
				if line[x] != -1:
					continue
				var has0 := false
				var has1 := false
				for p in pats:
					if int(p[x]) == 1:
						has1 = true
					else:
						has0 = true
					if has0 and has1:
						break
				if not (has0 and has1):
					var val := 1 if has1 else 0
					grid[y * width + x] = val
					changed = true
		for x in width:
			var line := _col_line(grid, width, height, x)
			var pats := _filter_line(line, cols[x])
			if pats.is_empty():
				return false
			for y in height:
				if line[y] != -1:
					continue
				var has0 := false
				var has1 := false
				for p in pats:
					if int(p[y]) == 1:
						has1 = true
					else:
						has0 = true
					if has0 and has1:
						break
				if not (has0 and has1):
					var val := 1 if has1 else 0
					grid[y * width + x] = val
					changed = true
	return true


static func _is_complete(grid: PackedInt32Array) -> bool:
	for v in grid:
		if int(v) == -1:
			return false
	return true


static func solve(clues: Dictionary, width: int, height: int) -> PackedByteArray:
	var sols := _solve_all(clues, width, height, 1)
	if sols.is_empty():
		return PackedByteArray()
	return sols[0]


static func count_solutions(clues: Dictionary, width: int, height: int, limit: int = 2) -> int:
	return _solve_all(clues, width, height, limit).size()


static func _solve_all(clues: Dictionary, width: int, height: int, limit: int) -> Array:
	var grid := PackedInt32Array()
	grid.resize(width * height)
	grid.fill(-1)
	var out: Array = []
	_search(grid, clues, width, height, limit, out)
	return out


static func _search(grid: PackedInt32Array, clues: Dictionary, width: int, height: int, limit: int, out: Array) -> void:
	if out.size() >= limit:
		return
	if not propagate(grid, clues, width, height):
		return
	if _is_complete(grid):
		var sol := PackedByteArray()
		sol.resize(grid.size())
		for i in grid.size():
			sol[i] = 1 if int(grid[i]) == 1 else 0
		out.append(sol)
		return
	var rows: Array = clues["rows"]
	var cols: Array = clues["cols"]
	var best_kind := "row"
	var best_idx := -1
	var best_count := 1 << 30
	for y in height:
		var pats := _filter_line(_row_line(grid, width, y), rows[y])
		if pats.is_empty():
			return
		if pats.size() > 1 and pats.size() < best_count:
			best_count = pats.size()
			best_kind = "row"
			best_idx = y
	for x in width:
		var pats := _filter_line(_col_line(grid, width, height, x), cols[x])
		if pats.is_empty():
			return
		if pats.size() > 1 and pats.size() < best_count:
			best_count = pats.size()
			best_kind = "col"
			best_idx = x
	var branch_idx := -1
	if best_idx >= 0:
		if best_kind == "row":
			for x in width:
				var idx := best_idx * width + x
				if grid[idx] == -1:
					branch_idx = idx
					break
		else:
			for y in height:
				var idx := y * width + best_idx
				if grid[idx] == -1:
					branch_idx = idx
					break
	if branch_idx < 0:
		for i in grid.size():
			if grid[i] == -1:
				branch_idx = i
				break
	if branch_idx < 0:
		return
	for v in [1, 0]:
		if out.size() >= limit:
			return
		var next := grid.duplicate()
		next[branch_idx] = v
		_search(next, clues, width, height, limit, out)


## True if some placement of the clue is compatible with player states
## (0 = undecided, 1 = filled, 2 = marked X).
static func line_possible(clue: Array, states: PackedInt32Array) -> bool:
	var fixed := PackedInt32Array()
	fixed.resize(states.size())
	for i in states.size():
		var s: int = int(states[i])
		if s == 0:
			fixed[i] = -1
		elif s == 1:
			fixed[i] = 1
		else:
			fixed[i] = 0
	for pat in patterns_for_clue(clue, states.size()):
		var ok := true
		for i in states.size():
			if fixed[i] != -1 and fixed[i] != int(pat[i]):
				ok = false
				break
		if ok:
			return true
	return false
