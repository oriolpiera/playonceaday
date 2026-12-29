class_name CubeRules
extends RefCounted
## Pure rules for Cube Arrows.
## The cube has 6 faces; every face is a face_size x face_size grid of cells.
## Each cell is -1 (empty) or an arrow direction:
##   0 = up, 1 = right, 2 = down, 3 = left (in the face's local grid).
## An arrow can slide out if every cell between it and the face edge in its
## direction is empty. Removal only frees cells, so availabilities are monotone.

const FACE_COUNT := 6
const STEP_ROW := [-1, 0, 1, 0]
const STEP_COL := [0, 1, 0, -1]


static func cell_index(face_size: int, row: int, col: int) -> int:
	return row * face_size + col


static func is_removable(cells: Array, face_size: int, idx: int) -> bool:
	if idx < 0 or idx >= cells.size():
		return false
	var dir := int(cells[idx])
	if dir < 0 or dir > 3:
		return false
	var r := idx / face_size
	var c := idx % face_size
	var dr: int = STEP_ROW[dir]
	var dc: int = STEP_COL[dir]
	r += dr
	c += dc
	while r >= 0 and r < face_size and c >= 0 and c < face_size:
		if int(cells[r * face_size + c]) >= 0:
			return false
		r += dr
		c += dc
	return true


static func count_face_arrows(cells: Array) -> int:
	var total := 0
	for v in cells:
		if int(v) >= 0:
			total += 1
	return total


static func count_arrows(faces: Array) -> int:
	var total := 0
	for face in faces:
		total += count_face_arrows(face)
	return total


## Greedy solve of one face. Because removal is monotone, any legal move keeps
## the board solvable iff it was solvable. Returns the removal order, or [] if
## the face cannot be cleared (or is empty).
static func solve_face(cells: Array, face_size: int) -> Array[int]:
	var work: Array = []
	for v in cells:
		work.append(int(v))
	var remaining := count_face_arrows(work)
	if remaining == 0:
		return []
	var order: Array[int] = []
	while remaining > 0:
		var found := -1
		for idx in work.size():
			if int(work[idx]) >= 0 and is_removable(work, face_size, idx):
				found = idx
				break
		if found < 0:
			return []
		work[found] = -1
		order.append(found)
		remaining -= 1
	return order


## Returns a global removal order (face * face_size * face_size + local index)
## that clears every face, or [] when at least one non-empty face is stuck.
static func solve_level(faces: Array, face_size: int) -> Array[int]:
	var out: Array[int] = []
	var per_face := face_size * face_size
	for face in faces.size():
		var cells: Array = faces[face]
		var order := solve_face(cells, face_size)
		var count := count_face_arrows(cells)
		if count > 0 and order.is_empty():
			return []
		for idx in order:
			out.append(face * per_face + idx)
	return out


static func has_any_move(faces: Array, face_size: int) -> bool:
	for face in faces:
		var cells: Array = face
		for idx in cells.size():
			if int(cells[idx]) >= 0 and is_removable(cells, face_size, idx):
				return true
	return false
