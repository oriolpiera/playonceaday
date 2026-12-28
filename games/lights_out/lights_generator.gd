class_name LightsGenerator
extends RefCounted
## Pure, deterministic generator for Lights Out.
## No scene tree access: unit-testable headless.
##
## Contract:
##  - same (seed, difficulty) -> identical level dictionary
##  - `state` is reachable from 0 by pressing distinct random cells (always solvable)
##  - `state` is never 0 (board never starts solved)
##  - `par` = exact minimal number of presses (computed by LightSolver over GF(2))

const CONFIG_PATH := "res://data/lights_out/difficulty.json"
const Solver := preload("res://games/lights_out/light_solver.gd")

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid lights difficulty table")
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
		"scramble_min": int(row["scramble_min"]),
		"scramble_max": int(row["scramble_max"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var size: int = params["size"]
	var m := size * size
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pmasks := Solver.press_masks(size)

	var state := 0
	var par := 0
	for _attempt in 32:
		var k := rng.randi_range(mini(int(params["scramble_min"]), m), mini(int(params["scramble_max"]), m))
		var cells: Array[int] = []
		for i in m:
			cells.append(i)
		_shuffle(cells, rng)
		var trial := 0
		for i in k:
			trial ^= int(pmasks[cells[i]])
		if trial == 0:
			continue
		var trial_par := Solver.solve_min(trial, size)
		if trial_par <= 0:
			continue
		state = trial
		par = trial_par
		break

	if state == 0 or par <= 0:
		# Extremely unlikely; fall back to a deterministic single press.
		state = int(pmasks[0])
		par = 1

	return {
		"version": 1,
		"game": "lights_out",
		"seed": seed,
		"difficulty": int(params["level"]),
		"size": size,
		"state": state,
		"par": par,
	}


static func _shuffle(arr: Array[int], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		if i != j:
			var tmp: int = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
