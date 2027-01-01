class_name SandGenerator
extends RefCounted
## Pure, deterministic generator for Sand Sort.
## No scene tree access: unit-testable headless.
##
## Steps:
##  1. Pick a curated 30x30 pixel-art picture for the difficulty colour count.
##     Each picture's pixel colour counts are multiples of 6, so they split cleanly
##     into `per_color` buckets per colour (each bucket capacity = colour pixels / per_color).
##  2. Derive `columns` (30 columns, bottom -> top) from the picture matrix.
##  3. Shuffle bucket colours onto the grid and lock a fraction of buckets.
##  4. SandSolver DFS finds a full send order that only picks top-row buckets and
##     never clogs the conveyor; candidates without a solution are re-rolled.

const CONFIG_PATH := "res://data/sand_sort/difficulty.json"
const Solver := preload("res://games/sand_sort/sand_solver.gd")
const Pictures := preload("res://games/sand_sort/sand_pictures.gd")
const PALETTE := ["#ff5d73", "#ffc531", "#22d39a", "#3d9bff", "#a56bff"]
const PICTURE_SIZE := 30
const MAX_ATTEMPTS := 300
const SOLVER_NODE_LIMIT := 30000

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid sand difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {
		"level": int(row["level"]),
		"colors": int(row["colors"]),
		"per_color": int(row["per_color"]),
		"grid_cols": int(row["grid_cols"]),
		"grid_rows": int(row["grid_rows"]),
		"locked_fraction": float(row["locked_fraction"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var conveyor_cap := int(load_config()["conveyor_capacity"])
	var color_count: int = params["colors"]
	var per_color: int = params["per_color"]
	var grid_cols: int = params["grid_cols"]
	var grid_rows: int = params["grid_rows"]
	var locked_fraction: float = params["locked_fraction"]
	var total_buckets: int = color_count * per_color
	assert(total_buckets == grid_cols * grid_rows, "bucket grid must match colours * per_color")

	var picture := Pictures.pick(seed, color_count)
	var cells := Pictures.cells_for(picture)
	var columns := _columns_from_cells(cells)
	var counts: Array[int] = []
	for c in color_count:
		counts.append(0)
	for col in columns:
		for c in (col as Array):
			counts[int(c)] += 1
	var capacities: Array[int] = []
	for c in color_count:
		assert(counts[c] % per_color == 0, "picture %s colour %d pixels %d not divisible by %d" % [str(picture["name"]), c, counts[c], per_color])
		capacities.append(counts[c] / per_color)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	# Try with locks first, then fall back to fewer locks if the solver struggles.
	for phase in 2:
		for _attempt in MAX_ATTEMPTS:
			var bucket_colors := _random_bucket_colors(rng, color_count, per_color)
			var locked := _random_locks(rng, total_buckets, locked_fraction if phase == 0 else 0.0)
			var solver := Solver.new()
			var solution: Array = solver.solve(columns, bucket_colors, locked, capacities, conveyor_cap, grid_cols, grid_rows, SOLVER_NODE_LIMIT)
			if solution.is_empty():
				continue
			var buckets: Array = []
			for i in total_buckets:
				buckets.append({"color": bucket_colors[i], "locked": locked[i]})
			return {
				"version": 1,
				"game": "sand_sort",
				"seed": seed,
				"difficulty": int(params["level"]),
				"colors": color_count,
				"per_color": per_color,
				"color_capacities": capacities,
				"conveyor_capacity": conveyor_cap,
				"picture": str(picture["name"]),
				"columns": columns,
				"grid_cols": grid_cols,
				"grid_rows": grid_rows,
				"buckets": buckets,
				"solution": solution,
			}

	assert(false, "SandGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _columns_from_cells(cells: Array) -> Array:
	var columns: Array = []
	for w in PICTURE_SIZE:
		var stack: Array = []
		for y in range(PICTURE_SIZE - 1, -1, -1):
			stack.append(int(cells[y * PICTURE_SIZE + w]))
		columns.append(stack)
	return columns


static func _random_bucket_colors(rng: RandomNumberGenerator, colors: int, per_color: int) -> Array[int]:
	var out: Array[int] = []
	for c in colors:
		for i in per_color:
			out.append(c)
	_shuffle(out, rng)
	return out


static func _random_locks(rng: RandomNumberGenerator, total_buckets: int, locked_fraction: float) -> Array[bool]:
	var locked: Array[bool] = []
	for i in total_buckets:
		locked.append(false)
	var locked_count: int = clamp(int(round(float(total_buckets) * locked_fraction)), 0, total_buckets - 1)
	var idxs: Array[int] = []
	for i in total_buckets:
		idxs.append(i)
	_shuffle(idxs, rng)
	for i in locked_count:
		locked[idxs[i]] = true
	return locked


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		if i != j:
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
