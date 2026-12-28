class_name LightSolver
extends RefCounted
## Exact Lights Out solver over GF(2).
## State and press sets are bitmasks: bit (y * n + x) = cell (x, y).
## Pressing a cell toggles it and its orthogonal neighbours.
## n <= 6 -> up to 36 variables, fits in a 64-bit int (augmented rows use bit m = RHS).


static func press_masks(n: int) -> PackedInt64Array:
	var m := n * n
	var masks := PackedInt64Array()
	masks.resize(m)
	for y in n:
		for x in n:
			var idx := y * n + x
			var mask := 1 << idx
			if x > 0:
				mask |= 1 << (idx - 1)
			if x < n - 1:
				mask |= 1 << (idx + 1)
			if y > 0:
				mask |= 1 << (idx - n)
			if y < n - 1:
				mask |= 1 << (idx + n)
			masks[idx] = mask
	return masks


static func lit_count(state: int) -> int:
	var c := 0
	var x := state
	while x != 0:
		x &= x - 1
		c += 1
	return c


## Minimal number of presses to turn every light off, or -1 if unsolvable.
static func solve_min(state: int, n: int) -> int:
	if state == 0:
		return 0
	var best := _best_solution(state, n)
	if best < 0:
		return -1
	return lit_count(best)


## One optimal press set (bitmask of cells to press), or -1 if unsolvable.
static func solve_bits(state: int, n: int) -> int:
	if state == 0:
		return 0
	return _best_solution(state, n)


## Convenience: optimal press cells as a flat list of cell indices.
static func solve_cells(state: int, n: int) -> Array[int]:
	var out: Array[int] = []
	var bits := solve_bits(state, n)
	if bits < 0:
		return out
	for i in n * n:
		if (bits >> i) & 1:
			out.append(i)
	return out


static func apply_presses(state: int, press_bits: int, n: int) -> int:
	var masks := press_masks(n)
	var out := state
	for i in n * n:
		if (press_bits >> i) & 1:
			out ^= int(masks[i])
	return out


static func _best_solution(state: int, n: int) -> int:
	var m := n * n
	var pmasks := press_masks(n)
	var var_mask := (1 << m) - 1
	var rows: Array[int] = []
	for i in m:
		var row: int = int(pmasks[i]) & var_mask
		if (state >> i) & 1:
			row |= 1 << m
		rows.append(row)

	# Gauss-Jordan to reduced row echelon form.
	var pivot_cols: Array[int] = []
	var rank := 0
	for col in m:
		var piv := -1
		for r in range(rank, m):
			if (rows[r] >> col) & 1:
				piv = r
				break
		if piv < 0:
			continue
		var tmp := rows[rank]
		rows[rank] = rows[piv]
		rows[piv] = tmp
		for r in m:
			if r != rank and ((rows[r] >> col) & 1):
				rows[r] = rows[r] ^ rows[rank]
		pivot_cols.append(col)
		rank += 1

	for r in range(rank, m):
		if (rows[r] & var_mask) == 0 and ((rows[r] >> m) & 1):
			return -1

	var particular := 0
	for r in rank:
		if (rows[r] >> m) & 1:
			particular |= 1 << pivot_cols[r]

	var is_pivot := {}
	for c in pivot_cols:
		is_pivot[c] = true
	var basis: Array[int] = []
	for f in m:
		if is_pivot.has(f):
			continue
		var vec := 1 << f
		for r in rank:
			if (rows[r] >> f) & 1:
				vec |= 1 << pivot_cols[r]
		basis.append(vec)

	var dim := basis.size()
	if dim > 14:
		# Safety valve; n <= 6 has nullity <= 4.
		return particular
	var best := particular
	var best_count := lit_count(particular)
	for comb in range(1, 1 << dim):
		var x := particular
		for b in dim:
			if (comb >> b) & 1:
				x ^= basis[b]
		var pc := lit_count(x)
		if pc < best_count:
			best = x
			best_count = pc
	return best
