class_name LongArrowsGenerator
extends RefCounted
## Pure, deterministic generator for Long Arrows.
## No scene tree access: unit-testable headless.
##
## Constructive solver-free generation over the connected cube surface:
## arrows are placed in a removal order. A cell is free (0), claimed by an
## already placed arrow (1), or reserved because an earlier arrow's head ray
## crosses it (2). A new arrow grows as a random self-avoiding path over free
## cells (it may cross cube edges onto adjacent faces); its head direction is
## the direction of the last step on the head's face. Its exit ray is checked
## on that face only; free cells on the ray become reserved so no later arrow
## blocks it. The placement order is therefore a valid solution by
## construction. Several candidate cubes are generated and the densest one
## with at least one cross-face arrow is kept.

const Rules := preload("res://games/long_arrows/long_arrows_rules.gd")
const Surface := preload("res://games/long_arrows/long_arrows_surface.gd")
const CONFIG_PATH := "res://data/long_arrows/difficulty.json"
const FACE_COUNT := 6
const CANDIDATES := 24
const MAX_STALLS := 40

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid long arrows difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {
		"level": int(row["level"]),
		"size": int(row["size"]),
		"min_len": int(row["min_len"]),
		"max_len": int(row["max_len"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var size: int = params["size"]
	var min_len: int = params["min_len"]
	var max_len: int = params["max_len"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var arrows := _best_cube_layout(rng, size, min_len, max_len)
	var solution := Rules.solve(arrows, size)
	assert(solution.size() == arrows.size(), "LongArrowsGenerator: constructed an unsolvable cube")
	return {
		"version": 1,
		"game": "long_arrows",
		"seed": seed,
		"difficulty": int(params["level"]),
		"size": size,
		"min_len": min_len,
		"max_len": max_len,
		"arrows": arrows,
		"solution": solution,
	}


static func _best_cube_layout(rng: RandomNumberGenerator, size: int, min_len: int, max_len: int) -> Array:
	var best: Array = []
	var best_cross := 0
	var best_cov := -1
	for _attempt in CANDIDATES:
		var layout := _cube_layout(rng, size, min_len, max_len)
		var cov := _layout_coverage(layout)
		var cross := _crossing_arrow_count(layout, size)
		var has_cross := 1 if cross > 0 else 0
		var better := false
		if best.is_empty():
			better = true
		elif has_cross > best_cross:
			better = true
		elif has_cross == best_cross:
			if cov > best_cov:
				better = true
			elif cov == best_cov and layout.size() > best.size():
				better = true
		if better:
			best = layout
			best_cross = has_cross
			best_cov = cov
	if best.is_empty():
		# Safety fallback: one straight arrow along the top row of face 0.
		best.append({"dir": 1, "cells": [0, 1]})
	return best


static func _layout_coverage(layout: Array) -> int:
	var cov := 0
	for arrow in layout:
		cov += (arrow["cells"] as Array).size()
	return cov


static func _crossing_arrow_count(layout: Array, size: int) -> int:
	var count := 0
	for arrow in layout:
		var cells: Array = arrow["cells"]
		var first_face := Surface.face_of(size, int(cells[0]))
		for i in range(1, cells.size()):
			if Surface.face_of(size, int(cells[i])) != first_face:
				count += 1
				break
	return count


static func _cube_layout(rng: RandomNumberGenerator, size: int, min_len: int, max_len: int) -> Array:
	var total := Surface.total_cells(size)
	var state: Array[int] = []
	var avail: Array[int] = []
	for i in total:
		state.append(0)
		avail.append(i)
	var arrows: Array = []
	var stalls := 0
	while not avail.is_empty() and stalls < MAX_STALLS:
		var start: int = avail[rng.randi_range(0, avail.size() - 1)]
		var target_len := rng.randi_range(min_len, max_len)
		var path: Array[int] = [start]
		var cur := start
		while path.size() < target_len:
			var cands: Array[int] = []
			for dir in 4:
				var nxt := Surface.neighbor(size, cur, dir)
				if state[nxt] == 0 and not path.has(nxt):
					cands.append(nxt)
			if cands.is_empty():
				break
			cur = cands[rng.randi_range(0, cands.size() - 1)]
			path.append(cur)
		if path.size() < min_len:
			stalls += 1
			continue
		var head: int = path[path.size() - 1]
		var prev: int = path[path.size() - 2]
		var dir := Surface.surface_direction_between(size, prev, head)
		if dir < 0:
			stalls += 1
			continue
		var head_face := Surface.face_of(size, head)
		var head_local := Surface.local_of(size, head)
		var head_ray_local := Rules.ray_cells(size, head_local, dir)
		var ray_global: Array[int] = []
		var self_blocked := false
		for local_cell in head_ray_local:
			var g := Surface.global_index(size, head_face, local_cell)
			ray_global.append(g)
			if path.has(g):
				self_blocked = true
				break
		if self_blocked:
			stalls += 1
			continue
		for g in path:
			state[g] = 1
		for g in ray_global:
			if state[g] == 0:
				state[g] = 2
		arrows.append({"dir": dir, "cells": path.duplicate()})
		avail.clear()
		for i in total:
			if state[i] == 0:
				avail.append(i)
		stalls = 0
	return arrows
