class_name CubeGenerator
extends RefCounted
## Pure, deterministic generator for Cube Arrows.
## No scene tree access: unit-testable headless.
##
## Each of the 6 faces is filled randomly (size x size cells, density fraction
## occupied, each arrow a random direction) and kept only if greedy removal
## clears it. Because removal is monotone, a face that greedy can clear is
## solvable in any legal order, and a face that greedy cannot clear has no
## solution at all.

const Rules := preload("res://games/cube_arrows/cube_rules.gd")
const CONFIG_PATH := "res://data/cube_arrows/difficulty.json"
const FACE_COUNT := 6
const MAX_FACE_ATTEMPTS := 300

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid cube arrows difficulty table")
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
		"density": float(row["density"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var size: int = params["size"]
	var density: float = params["density"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var faces: Array = []
	for _f in FACE_COUNT:
		faces.append(_random_solvable_face(rng, size, density))

	var solution := Rules.solve_level(faces, size)
	assert(not solution.is_empty(), "CubeGenerator: generated an unsolvable cube")
	return {
		"version": 1,
		"game": "cube_arrows",
		"seed": seed,
		"difficulty": int(params["level"]),
		"size": size,
		"density": density,
		"faces": faces,
		"solution": solution,
	}


static func _random_face(rng: RandomNumberGenerator, size: int, density: float) -> Array:
	var cells: Array = []
	var occupied := 0
	for _i in size * size:
		if rng.randf() < density:
			cells.append(rng.randi_range(0, 3))
			occupied += 1
		else:
			cells.append(-1)
	if occupied == 0:
		var idx := rng.randi_range(0, size * size - 1)
		cells[idx] = rng.randi_range(0, 3)
	return cells


static func _random_solvable_face(rng: RandomNumberGenerator, size: int, density: float) -> Array:
	for _attempt in MAX_FACE_ATTEMPTS:
		var cells := _random_face(rng, size, density)
		if not Rules.solve_face(cells, size).is_empty():
			return cells
	# Deterministic fallback: every arrow points up -> rows clear top to bottom.
	var fallback: Array = []
	for _i in size * size:
		fallback.append(0)
	return fallback
