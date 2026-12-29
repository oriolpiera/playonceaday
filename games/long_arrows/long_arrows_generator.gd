class_name LongArrowsGenerator
extends RefCounted
## Pure, deterministic generator for Long Arrows.
## No scene tree access: unit-testable headless.
##
## Constructive solver-free generation: arrows are placed in a removal order.
## A cell is either free (0), claimed by an already placed arrow (1), or
## reserved because an earlier arrow's head ray passes through it (2).
## A new arrow grows as a random self-avoiding path over free cells; its head
## ray may cross already placed arrows (they leave earlier) and empty/reserved
## cells, but not its own body. Every free cell on its ray becomes reserved, so
## no later arrow can ever block it. The placement order is therefore a valid
## solution by construction. Several candidate layouts are generated per face
## and the densest (tie: most arrows) is kept.

const Rules := preload("res://games/long_arrows/long_arrows_rules.gd")
const CONFIG_PATH := "res://data/long_arrows/difficulty.json"
const FACE_COUNT := 6
const CANDIDATES := 24
const MAX_STALLS := 40
const GROW_DIRS := [[-1, 0], [1, 0], [0, -1], [0, 1]]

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

	var arrows: Array = []
	for face in FACE_COUNT:
		var layout := _best_face_layout(rng, size, min_len, max_len)
		for local_arrow in layout:
			arrows.append({
				"face": face,
				"dir": int(local_arrow["dir"]),
				"cells": (local_arrow["cells"] as Array).duplicate(),
			})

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


static func _best_face_layout(rng: RandomNumberGenerator, size: int, min_len: int, max_len: int) -> Array:
	var best: Array = []
	var best_cov := -1
	for _attempt in CANDIDATES:
		var layout := _face_layout(rng, size, min_len, max_len)
		var cov := _layout_coverage(layout)
		if cov > best_cov or (cov == best_cov and layout.size() > best.size()):
			best = layout
			best_cov = cov
	if best.is_empty():
		# Safety fallback: one straight arrow along the top row.
		best.append({"dir": 1, "cells": [0, 1]})
	return best


static func _layout_coverage(layout: Array) -> int:
	var cov := 0
	for arrow in layout:
		cov += (arrow["cells"] as Array).size()
	return cov


static func _face_layout(rng: RandomNumberGenerator, size: int, min_len: int, max_len: int) -> Array:
	var total := size * size
	var state: Array[int] = []
	for _i in total:
		state.append(0)
	var arrows: Array = []
	var avail: Array[int] = []
	for i in total:
		avail.append(i)
	var stalls := 0
	while not avail.is_empty() and stalls < MAX_STALLS:
		var start: int = avail[rng.randi_range(0, avail.size() - 1)]
		var target_len := rng.randi_range(min_len, max_len)
		var path: Array[int] = [start]
		var cur := start
		while path.size() < target_len:
			var r := cur / size
			var c := cur % size
			var cands: Array[int] = []
			for d in GROW_DIRS:
				var rr: int = r + int(d[0])
				var cc: int = c + int(d[1])
				if rr < 0 or rr >= size or cc < 0 or cc >= size:
					continue
				var nxt := rr * size + cc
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
		var dir := Rules.direction_between(size, prev, head)
		if dir < 0:
			stalls += 1
			continue
		var ray := Rules.ray_cells(size, head, dir)
		var self_blocked := false
		for cell in ray:
			if path.has(cell):
				self_blocked = true
				break
		if self_blocked:
			stalls += 1
			continue
		for cell in path:
			state[cell] = 1
		for cell in ray:
			if state[cell] == 0:
				state[cell] = 2
		arrows.append({"dir": dir, "cells": path.duplicate()})
		avail.clear()
		for i in total:
			if state[i] == 0:
				avail.append(i)
		stalls = 0
	return arrows
