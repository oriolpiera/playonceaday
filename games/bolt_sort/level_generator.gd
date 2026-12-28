class_name BoltLevelGenerator
extends RefCounted
## Pure, deterministic level generator for Bolt Sort.
## No scene tree access: unit-testable headless.
##
## Generation contract:
##  - same (seed, difficulty) -> identical level dictionary
##  - every colour appears exactly `capacity` times (one box per colour, filled exactly)
##  - every plate has at least one screw
##  - screws are at least SCREW_SPACING apart
##  - only the first `open_boxes` boxes of `boxes` are open at start; completing
##    one unlocks the next box in order. Colours are assigned while walking plates
##    top-to-bottom and only from currently open colours, so the generated level
##    is guaranteed solvable (but a wrong order can still deadlock the player).

const BOARD := Vector2i(1080, 1920)
const PLAYFIELD := Rect2(40, 260, 1000, 1120)
const SCREW_SPACING := 96.0
const HOLE_MARGIN := 56.0
const PLATE_MIN := Vector2(300, 260)
const PLATE_MAX := Vector2(520, 460)
const FIRST_PLATE_MIN := Vector2(420, 360)
const PLATE_OVERLAP_MIN := 0.35
const MAX_ATTEMPTS := 128
const DIFFICULTY_PATH := "res://data/bolt_sort/difficulty.json"

const PALETTE := [
	"#e74c3c", "#3498db", "#2ecc71", "#f1c40f",
	"#9b59b6", "#e67e22", "#ff5fa2", "#00b8d4",
	"#f5f5f5", "#a16207",
]

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(DIFFICULTY_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % DIFFICULTY_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var colors: int = int(row["colors"])
	return {
		"level": int(row["level"]),
		"colors": colors,
		"capacity": int(cfg["capacity"]),
		"plates_base": int(row["plates_base"]),
		"plates_jitter": int(row["plates_jitter"]),
		"max_plates": int(cfg["max_plates"]),
		"open_boxes": clampi(int(row["open_boxes"]), 1, colors),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var colors: int = params["colors"]
	var capacity: int = params["capacity"]
	var total_screws: int = colors * capacity

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	for _attempt in MAX_ATTEMPTS:
		var plate_count: int = _plate_count(rng, params, total_screws)
		if plate_count <= 0:
			continue
		var rects := _generate_plates(rng, plate_count)
		if rects.is_empty():
			continue
		var holes := _sample_holes(rng, rects, total_screws)
		if holes.size() < total_screws:
			continue
		var chosen := _choose_screw_holes(rng, holes, plate_count, total_screws)
		if chosen.is_empty():
			continue
		return _build_level(seed, params, rng, rects, chosen)

	assert(false, "BoltLevelGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


# --- steps -----------------------------------------------------------------

static func _plate_count(rng: RandomNumberGenerator, params: Dictionary, total_screws: int) -> int:
	var jitter: int = 0 if params["plates_jitter"] <= 0 else rng.randi_range(0, params["plates_jitter"])
	var count: int = params["plates_base"] + jitter
	count = mini(count, params["max_plates"])
	return mini(count, total_screws)


static func _generate_plates(rng: RandomNumberGenerator, count: int) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for i in count:
		var w: float
		var h: float
		var placed: Rect2
		if i == 0:
			w = rng.randf_range(FIRST_PLATE_MIN.x, PLATE_MAX.x)
			h = rng.randf_range(FIRST_PLATE_MIN.y, PLATE_MAX.y)
			var cx := PLAYFIELD.position.x + PLAYFIELD.size.x * rng.randf_range(0.38, 0.62)
			var cy := PLAYFIELD.position.y + PLAYFIELD.size.y * rng.randf_range(0.38, 0.62)
			placed = Rect2(cx - w * 0.5, cy - h * 0.5, w, h)
			placed.position.x = clampf(placed.position.x, PLAYFIELD.position.x, PLAYFIELD.end.x - w)
			placed.position.y = clampf(placed.position.y, PLAYFIELD.position.y, PLAYFIELD.end.y - h)
			rects.append(_round_rect(placed))
			continue

		var anchor: Rect2 = rects[rng.randi_range(0, rects.size() - 1)]
		var ok := false
		for _try in 200:
			w = rng.randf_range(PLATE_MIN.x, PLATE_MAX.x)
			h = rng.randf_range(PLATE_MIN.y, PLATE_MAX.y)
			var rx_min := maxf(PLAYFIELD.position.x, anchor.position.x - w + 80.0)
			var rx_max := minf(PLAYFIELD.end.x - w, anchor.end.x - 80.0)
			var ry_min := maxf(PLAYFIELD.position.y, anchor.position.y - h + 80.0)
			var ry_max := minf(PLAYFIELD.end.y - h, anchor.end.y - 80.0)
			if rx_min > rx_max or ry_min > ry_max:
				continue
			var cand := Rect2(rng.randf_range(rx_min, rx_max), rng.randf_range(ry_min, ry_max), w, h)
			var area := cand.size.x * cand.size.y
			if _intersection_area(cand, anchor) / area < PLATE_OVERLAP_MIN:
				continue
			# avoid being (almost) identical to a plate already placed
			var duplicate := false
			for other in rects:
				if _intersection_area(cand, other) / area > 0.92:
					duplicate = true
					break
			if duplicate:
				continue
			placed = cand
			ok = true
			break
		if not ok:
			return []
		rects.append(_round_rect(placed))
	return rects


static func _round_rect(r: Rect2) -> Rect2:
	return Rect2(roundf(r.position.x), roundf(r.position.y), roundf(r.size.x), roundf(r.size.y))


static func _intersection_area(a: Rect2, b: Rect2) -> float:
	var inter := a.intersection(b)
	if inter.size.x <= 0.0 or inter.size.y <= 0.0:
		return 0.0
	return inter.size.x * inter.size.y


static func _sample_holes(rng: RandomNumberGenerator, rects: Array[Rect2], total_screws: int) -> Array[Dictionary]:
	var per_plate_cap: int = maxi(4, ceili(float(total_screws) / float(rects.size())) + 1)
	var holes: Array[Dictionary] = []
	for p in rects.size():
		var r: Rect2 = rects[p]
		var x0 := r.position.x + HOLE_MARGIN
		var x1 := r.end.x - HOLE_MARGIN
		var y0 := r.position.y + HOLE_MARGIN
		var y1 := r.end.y - HOLE_MARGIN
		if x1 <= x0 or y1 <= y0:
			return []
		var nx: int = int(floor((x1 - x0) / SCREW_SPACING)) + 1
		var ny: int = int(floor((y1 - y0) / SCREW_SPACING)) + 1
		var xs: Array[float] = []
		var ys: Array[float] = []
		for ix in nx:
			xs.append(_lerp_or_same(x0, x1, ix, nx))
		for iy in ny:
			ys.append(_lerp_or_same(y0, y1, iy, ny))
		var candidates: Array[Vector2] = []
		for x in xs:
			for y in ys:
				candidates.append(Vector2(x, y).round())
		_shuffle(candidates, rng)
		var accepted := 0
		for cand in candidates:
			if accepted >= per_plate_cap:
				break
			var too_close := false
			for other in holes:
				if cand.distance_to(other["pos"]) < SCREW_SPACING - 0.01:
					too_close = true
					break
			if too_close:
				continue
			holes.append({"plate": p, "pos": cand})
			accepted += 1
	return holes


static func _lerp_or_same(a: float, b: float, i: int, n: int) -> float:
	if n <= 1:
		return (a + b) * 0.5
	return lerpf(a, b, float(i) / float(n - 1))


static func _choose_screw_holes(rng: RandomNumberGenerator, holes: Array[Dictionary], plate_count: int, total_screws: int) -> Array[Dictionary]:
	# group hole indices by plate
	var by_plate: Array = []
	for p in plate_count:
		by_plate.append([])
	for i in holes.size():
		by_plate[holes[i]["plate"]].append(i)

	# one guaranteed screw per plate
	var picked: Array[int] = []
	var used := {}
	for p in plate_count:
		var list: Array = by_plate[p]
		if list.is_empty():
			return []
		var idx: int = list[rng.randi_range(0, list.size() - 1)]
		picked.append(idx)
		used[idx] = true

	# remaining screws from the leftover pool
	var pool: Array[int] = []
	for i in holes.size():
		if not used.has(i):
			pool.append(i)
	_shuffle(pool, rng)
	for i in pool:
		if picked.size() >= total_screws:
			break
		picked.append(i)
	if picked.size() < total_screws:
		return []

	var result: Array[Dictionary] = []
	for idx in picked:
		result.append(holes[idx])
	return result


static func _build_level(seed: int, params: Dictionary, rng: RandomNumberGenerator, rects: Array[Rect2], chosen: Array[Dictionary]) -> Dictionary:
	var colors: int = params["colors"]
	var capacity: int = params["capacity"]
	var open_boxes: int = params["open_boxes"]

	var plates: Array = []
	for i in rects.size():
		var r: Rect2 = rects[i]
		plates.append({
			"id": "p%d" % i,
			"z": i,
			"rect": [int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)],
		})

	# Unlock order: boxes[i] for i < open_boxes start open; each completed box
	# unlocks the next colour in queue.
	var queue_idx: Array[int] = []
	for c in colors:
		queue_idx.append(c)
	_shuffle(queue_idx, rng)
	var box_colors: Array[String] = []
	for c in queue_idx:
		box_colors.append(PALETTE[c])

	# Assign colours by simulating a valid solution: walk plates top-to-bottom
	# (highest z first) and only use colours whose box is currently open.
	var chosen_by_plate: Array = []
	for p in rects.size():
		chosen_by_plate.append([])
	for h in chosen:
		(chosen_by_plate[int(h["plate"])] as Array).append(h)

	var play_order: Array = []
	for p in range(rects.size() - 1, -1, -1):
		var plate_holes: Array = chosen_by_plate[p]
		_shuffle(plate_holes, rng)
		for h in plate_holes:
			play_order.append(h)

	var quota: Array[int] = []
	for q in colors:
		quota.append(capacity)
	var completed := 0
	var unlocked: int = mini(open_boxes, colors)
	var hole_color := {}
	for h in play_order:
		var candidates: Array[int] = []
		for q in range(unlocked):
			if quota[q] > 0:
				candidates.append(q)
		assert(not candidates.is_empty(), "Generator invariant broken: no open colour with quota")
		var pick: int = candidates[rng.randi_range(0, candidates.size() - 1)]
		hole_color[h] = box_colors[pick]
		quota[pick] -= 1
		if quota[pick] == 0:
			completed += 1
			unlocked = mini(colors, completed + open_boxes)

	# shuffle screw output order so colours are not correlated with redraw order
	_shuffle(chosen, rng)
	var screws: Array = []
	for i in chosen.size():
		var pos: Vector2 = chosen[i]["pos"]
		var h: Dictionary = chosen[i]
		screws.append({
			"id": "s%d" % i,
			"plate": "p%d" % int(h["plate"]),
			"pos": [int(pos.x), int(pos.y)],
			"color": str(hole_color[h]),
		})

	var boxes: Array = []
	for color in box_colors:
		boxes.append({"color": color, "capacity": capacity})

	return {
		"version": 2,
		"seed": seed,
		"difficulty": int(params["level"]),
		"capacity": capacity,
		"board": {"width": BOARD.x, "height": BOARD.y},
		"playfield": [int(PLAYFIELD.position.x), int(PLAYFIELD.position.y), int(PLAYFIELD.size.x), int(PLAYFIELD.size.y)],
		"open_boxes": open_boxes,
		"boxes": boxes,
		"plates": plates,
		"screws": screws,
	}


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		if i != j:
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
