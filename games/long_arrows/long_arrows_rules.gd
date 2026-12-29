class_name LongArrowsRules
extends RefCounted
## Pure rules for Long Arrows.
## The cube has 6 faces; each face is a face_size x face_size grid.
## Every arrow is a contiguous orthogonal path of cells (tail -> head), stored
## as {"face": int, "dir": int, "cells": Array[int]} where:
##   - cells are local row-major indices, ordered from tail to head;
##   - dir is the exit direction at the head: 0 up, 1 right, 2 down, 3 left.
## An arrow can leave when every cell from its head to the face edge in its
## direction is empty (no other arrow, and not its own body).

const FACE_COUNT := 6
const STEP_ROW := [-1, 0, 1, 0]
const STEP_COL := [0, 1, 0, -1]


static func direction_between(size: int, from_cell: int, to_cell: int) -> int:
	var r0 := from_cell / size
	var c0 := from_cell % size
	var r1 := to_cell / size
	var c1 := to_cell % size
	for dir in 4:
		if r0 + int(STEP_ROW[dir]) == r1 and c0 + int(STEP_COL[dir]) == c1:
			return dir
	return -1


static func ray_cells(size: int, head_cell: int, dir: int) -> Array[int]:
	var out: Array[int] = []
	if dir < 0 or dir > 3:
		return out
	var r := head_cell / size + int(STEP_ROW[dir])
	var c := head_cell % size + int(STEP_COL[dir])
	while r >= 0 and r < size and c >= 0 and c < size:
		out.append(r * size + c)
		r += int(STEP_ROW[dir])
		c += int(STEP_COL[dir])
	return out


static func build_occupancy(arrows: Array, size: int) -> Array:
	var occupancy: Array = []
	for _f in FACE_COUNT:
		var face_cells: Array = []
		for _i in size * size:
			face_cells.append(-1)
		occupancy.append(face_cells)
	for arrow_id in arrows.size():
		var arrow: Dictionary = arrows[arrow_id]
		var face := int(arrow["face"])
		if face < 0 or face >= FACE_COUNT:
			continue
		var face_cells: Array = occupancy[face]
		for cell in arrow["cells"]:
			var idx := int(cell)
			if idx >= 0 and idx < face_cells.size():
				face_cells[idx] = arrow_id
	return occupancy


static func is_arrow_removable(arrow: Dictionary, occupancy_face: Array, size: int) -> bool:
	var cells: Array = arrow.get("cells", [])
	if cells.is_empty():
		return false
	var dir := int(arrow.get("dir", -1))
	if dir < 0 or dir > 3:
		return false
	var head := int(cells[cells.size() - 1])
	for cell in ray_cells(size, head, dir):
		if int(occupancy_face[cell]) != -1:
			return false
	return true


static func clear_arrow(arrow: Dictionary, occupancy_face: Array) -> void:
	for cell in arrow["cells"]:
		var idx := int(cell)
		if idx >= 0 and idx < occupancy_face.size():
			occupancy_face[idx] = -1


## Greedy solve. Removal only frees cells, so a legal move never ruins a
## solvable board; greedy succeeds iff the layout is solvable.
static func solve(arrows: Array, size: int) -> Array[int]:
	var occupancy := build_occupancy(arrows, size)
	var alive: Array[bool] = []
	for _i in arrows.size():
		alive.append(true)
	var order: Array[int] = []
	var remaining := arrows.size()
	while remaining > 0:
		var found := -1
		for arrow_id in arrows.size():
			if not alive[arrow_id]:
				continue
			var arrow: Dictionary = arrows[arrow_id]
			var face := int(arrow["face"])
			if is_arrow_removable(arrow, occupancy[face], size):
				found = arrow_id
				break
		if found < 0:
			return []
		alive[found] = false
		var picked: Dictionary = arrows[found]
		clear_arrow(picked, occupancy[int(picked["face"])])
		order.append(found)
		remaining -= 1
	return order


static func has_any_move(arrows: Array, alive: Array, occupancy: Array, size: int) -> bool:
	for arrow_id in arrows.size():
		if not bool(alive[arrow_id]):
			continue
		var arrow: Dictionary = arrows[arrow_id]
		var face := int(arrow["face"])
		if is_arrow_removable(arrow, occupancy[face], size):
			return true
	return false
