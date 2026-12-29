class_name ParkingJamGenerator
extends RefCounted
## Pure, deterministic constructive generator for Parking Jam.
## No scene tree access: unit-testable headless.
##
## Obstacles are placed first. Vehicles are then placed in reverse exit order:
## the vehicle that exits LAST is placed first, and each later placement must
## have a clear forward ray with respect to obstacles and already placed
## vehicles (later-exit vehicles). Newly placed vehicles may occupy the ray of
## earlier placed ones, creating dependencies. The reverse of placement order
## is therefore a legal solution by construction, with no search required.

const Rules := preload("res://games/parking_jam/parking_jam_rules.gd")
const CONFIG_PATH := "res://data/parking_jam/difficulty.json"
const PALETTE_SIZE := 6
const MAX_LEVEL_ATTEMPTS := 80
const RANDOM_CANDIDATE_ATTEMPTS := 260

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid parking jam difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {
		"level": int(row["level"]),
		"rows": int(row["rows"]),
		"cols": int(row["cols"]),
		"vehicles": int(row["vehicles"]),
		"buses": int(row["buses"]),
		"obstacles": int(row["obstacles"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for _attempt in MAX_LEVEL_ATTEMPTS:
		var level := _try_build(rng, params)
		if not level.is_empty():
			level["seed"] = seed
			level["difficulty"] = int(params["level"])
			assert(Rules.replay(int(level["rows"]), int(level["cols"]), level["obstacles"], level["vehicles"], level["solution"]),
				"ParkingJamGenerator: constructed level failed replay")
			return level
	# Deterministic fallback: no obstacles, boundary-exit vehicles only.
	return _fallback(seed, params)


static func _try_build(rng: RandomNumberGenerator, params: Dictionary) -> Dictionary:
	var rows: int = int(params["rows"])
	var cols: int = int(params["cols"])
	var vehicle_count: int = int(params["vehicles"])
	var bus_count: int = mini(int(params["buses"]), vehicle_count)
	var obstacle_count: int = int(params["obstacles"])

	var occupied: Array = []
	occupied.resize(rows * cols)
	occupied.fill(false)

	var obstacles: Array = []
	var obstacle_attempts := 0
	while obstacles.size() < obstacle_count and obstacle_attempts < rows * cols * 4:
		obstacle_attempts += 1
		var idx := rng.randi_range(0, rows * cols - 1)
		if bool(occupied[idx]):
			continue
		occupied[idx] = true
		obstacles.append([idx / cols, idx % cols])

	var lengths: Array = []
	for _i in vehicle_count - bus_count:
		lengths.append(2)
	for _i in bus_count:
		lengths.append(3)
	for i in range(lengths.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = lengths[i]
		lengths[i] = lengths[j]
		lengths[j] = tmp

	var ray_mask: Array = []
	ray_mask.resize(rows * cols)
	ray_mask.fill(false)

	var placed: Array = []
	for i in lengths.size():
		var length: int = int(lengths[i])
		var prefer_block := not placed.is_empty()
		var cand := _pick_placement(rng, rows, cols, length, occupied, ray_mask, prefer_block)
		if cand.is_empty():
			return {}
		var vehicle := {
			"id": i,
			"row": int(cand["row"]),
			"col": int(cand["col"]),
			"dir": int(cand["dir"]),
			"length": length,
			"color": rng.randi_range(0, PALETTE_SIZE - 1),
		}
		placed.append(vehicle)
		for cell in Rules.vehicle_cells(vehicle):
			occupied[cell.y * cols + cell.x] = true
		for cell in Rules.vehicle_ray(vehicle, rows, cols):
			ray_mask[cell.y * cols + cell.x] = true

	var solution: Array = []
	for i in range(placed.size() - 1, -1, -1):
		solution.append(i)
	return {
		"version": 1,
		"game": "parking_jam",
		"rows": rows,
		"cols": cols,
		"obstacles": obstacles,
		"vehicles": placed,
		"solution": solution,
	}


static func _placement_valid(rows: int, cols: int, length: int, dir: int, row: int, col: int, occupied: Array) -> bool:
	var dr: int = Rules.DR[dir]
	var dc: int = Rules.DC[dir]
	for i in length:
		var r := row + dr * i
		var c := col + dc * i
		if not Rules.in_bounds(r, c, rows, cols):
			return false
		if bool(occupied[r * cols + c]):
			return false
	var head_r := row + dr * (length - 1)
	var head_c := col + dc * (length - 1)
	var nr := head_r + dr
	var nc := head_c + dc
	while Rules.in_bounds(nr, nc, rows, cols):
		if bool(occupied[nr * cols + nc]):
			return false
		nr += dr
		nc += dc
	return true


static func _placement_blocks(rows: int, cols: int, length: int, dir: int, row: int, col: int, ray_mask: Array) -> bool:
	var dr: int = Rules.DR[dir]
	var dc: int = Rules.DC[dir]
	for i in length:
		var r := row + dr * i
		var c := col + dc * i
		if bool(ray_mask[r * cols + c]):
			return true
	return false


static func _pick_placement(rng: RandomNumberGenerator, rows: int, cols: int, length: int, occupied: Array, ray_mask: Array, prefer_block: bool) -> Dictionary:
	var best: Dictionary = {}
	for _attempt in RANDOM_CANDIDATE_ATTEMPTS:
		var dir := rng.randi_range(0, Rules.DIR_COUNT - 1)
		var row := rng.randi_range(0, rows - 1)
		var col := rng.randi_range(0, cols - 1)
		if not _placement_valid(rows, cols, length, dir, row, col, occupied):
			continue
		var candidate := {"row": row, "col": col, "dir": dir}
		if prefer_block and _placement_blocks(rows, cols, length, dir, row, col, ray_mask):
			return candidate
		if best.is_empty():
			best = candidate
	if not best.is_empty():
		return best
	# Exhaustive deterministic fallback scan.
	var first_valid: Dictionary = {}
	for dir in Rules.DIR_COUNT:
		for row in rows:
			for col in cols:
				if not _placement_valid(rows, cols, length, dir, row, col, occupied):
					continue
				var candidate := {"row": row, "col": col, "dir": dir}
				if prefer_block and _placement_blocks(rows, cols, length, dir, row, col, ray_mask):
					return candidate
				if first_valid.is_empty():
					first_valid = candidate
	return first_valid


## Simple guaranteed layout used only if random construction exhausts attempts:
## two vehicles per row, each with its head on a border and an empty ray.
static func _fallback(seed: int, params: Dictionary) -> Dictionary:
	var rows: int = int(params["rows"])
	var cols: int = int(params["cols"])
	var vehicle_count: int = int(params["vehicles"])
	var bus_count: int = mini(int(params["buses"]), vehicle_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var vehicles: Array = []
	var solution: Array = []
	for i in vehicle_count:
		var length := 3 if i < bus_count else 2
		var row := i / 2
		var right_side := i % 2 == 0
		var dir := 1 if right_side else 3
		var col := (cols - length) if right_side else (length - 1)
		vehicles.append({
			"id": i,
			"row": row,
			"col": col,
			"dir": dir,
			"length": length,
			"color": rng.randi_range(0, PALETTE_SIZE - 1),
		})
		solution.push_front(i)
	return {
		"version": 1,
		"game": "parking_jam",
		"seed": seed,
		"difficulty": int(params["level"]),
		"rows": rows,
		"cols": cols,
		"obstacles": [],
		"vehicles": vehicles,
		"solution": solution,
	}
