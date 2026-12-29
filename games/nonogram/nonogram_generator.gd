class_name NonogramGenerator
extends RefCounted
## Pure, deterministic generator for Nonogram.
## No scene-tree access: unit-testable headless.
##
## Picks a picture for the difficulty's grid size from the monochrome picture
## library, computes row/column clues, and proves the solution is unique with
## the line-solver + backtracking solver. Non-unique candidates are rejected
## and the deterministic RNG stream reseeds to another picture. A guaranteed
## unique single-row fallback covers a completely degenerate library.

const CONFIG_PATH := "res://data/nonogram/difficulty.json"
const Rules := preload("res://games/nonogram/nonogram_rules.gd")
const Solver := preload("res://games/nonogram/nonogram_solver.gd")
const Pictures := preload("res://games/nonogram/nonogram_pictures.gd")

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid nonogram difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx := clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {
		"level": int(row["level"]),
		"size": int(row["size"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var n: int = int(params["size"])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pool := Pictures.for_size(n)
	assert(not pool.is_empty(), "No Nonogram pictures for %dx%d" % [n, n])
	var start_idx := rng.randi_range(0, pool.size() - 1)

	var picture: Dictionary = {}
	var solution := PackedByteArray()
	var clues: Dictionary = {}
	var attempts := pool.size() + 8
	for attempt in attempts:
		if attempt < pool.size():
			picture = pool[(start_idx + attempt) % pool.size()]
		elif attempt == pool.size():
			picture = _fallback_picture(n)
		else:
			# Re-roll the synthetic pattern deterministically if needed.
			picture = _fallback_picture(n, rng, attempt)
		solution = Pictures.mask_for(picture)
		clues = Rules.compute_clues(solution, n, n)
		if Solver.count_solutions(clues, n, n, 2) == 1:
			break
		picture = {}

	assert(not picture.is_empty(), "Nonogram generator could not find a unique picture")
	var sol_arr: Array = []
	for v in solution:
		sol_arr.append(int(v))
	return {
		"version": 1,
		"game": "nonogram",
		"seed": seed,
		"difficulty": int(params["level"]),
		"size": n,
		"picture": str(picture["name"]),
		"row_clues": clues["rows"],
		"col_clues": clues["cols"],
		"solution": sol_arr,
	}


static func _fallback_picture(n: int, rng: RandomNumberGenerator = null, variant: int = 0) -> Dictionary:
	var rows: Array = []
	var bar_y := n / 2
	if rng != null:
		bar_y = rng.randi_range(0, n - 1)
	elif variant > 0:
		bar_y = variant % n
	for y in n:
		if y == bar_y:
			rows.append("#".repeat(n))
		else:
			rows.append(".".repeat(n))
	var name := "seed_bar_%d" % n
	if rng != null:
		name += "_%d" % bar_y
	return {"name": name, "size": n, "rows": rows}
