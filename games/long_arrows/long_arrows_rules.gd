class_name LongArrowsRules
extends RefCounted
## Pure rules for Long Arrows.
## The cube has 6 faces; each face is size x size cells. Cells are addressed by
## global index = face * size * size + local row-major index.
## Every arrow is a contiguous orthogonal path of global cells (tail -> head),
## stored as {"dir": int, "cells": Array[int]} where dir is the exit direction
## at the head on the head's face: 0 up, 1 right, 2 down, 3 left.
## Paths may cross cube edges onto another face, but the exit ray is straight
## ahead from the head on the head's own face only.

const Surface := preload("res://games/long_arrows/long_arrows_surface.gd")
const FACE_COUNT := 6
const STEP_ROW := [-1, 0, 1, 0]
const STEP_COL := [0, 1, 0, -1]


## Direction between two cells of the same face (local indices); kept as a
## convenience wrapper. Cross-face adjacency uses Surface.surface_direction_between.
static func direction_between(size: int, from_cell: int, to_cell: int) -> int:
	return Surface.local_direction_between(size, from_cell, to_cell)


## Cells on the same face ahead of `head_cell` (local index) in `dir`, up to
## the face edge (excluding the head cell).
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
	for _i in Surface.total_cells(size):
		occupancy.append(-1)
	for arrow_id in arrows.size():
		var arrow: Dictionary = arrows[arrow_id]
		for cell in arrow["cells"]:
			var idx := int(cell)
			if idx >= 0 and idx < occupancy.size():
				occupancy[idx] = arrow_id
	return occupancy


static func is_arrow_removable(arrow: Dictionary, occupancy: Array, size: int) -> bool:
	var cells: Array = arrow.get("cells", [])
	if cells.is_empty():
		return false
	var dir := int(arrow.get("dir", -1))
	if dir < 0 or dir > 3:
		return false
	var head_g := int(cells[cells.size() - 1])
	if head_g < 0 or head_g >= Surface.total_cells(size):
		return false
	var face := Surface.face_of(size, head_g)
	var head_local := Surface.local_of(size, head_g)
	for local_cell in ray_cells(size, head_local, dir):
		var g := Surface.global_index(size, face, local_cell)
		if int(occupancy[g]) != -1:
			return false
	return true


static func clear_arrow(arrow: Dictionary, occupancy: Array) -> void:
	for cell in arrow["cells"]:
		var idx := int(cell)
		if idx >= 0 and idx < occupancy.size():
			occupancy[idx] = -1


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
			if is_arrow_removable(arrow, occupancy, size):
				found = arrow_id
				break
		if found < 0:
			return []
		alive[found] = false
		clear_arrow(arrows[found], occupancy)
		order.append(found)
		remaining -= 1
	return order


static func has_any_move(arrows: Array, alive: Array, occupancy: Array, size: int) -> bool:
	for arrow_id in arrows.size():
		if not bool(alive[arrow_id]):
			continue
		var arrow: Dictionary = arrows[arrow_id]
		if is_arrow_removable(arrow, occupancy, size):
			return true
	return false
