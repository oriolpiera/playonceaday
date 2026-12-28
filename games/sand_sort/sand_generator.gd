class_name SandGenerator
extends RefCounted
## Pure, deterministic generator for Sand Sort.
## No scene tree access: unit-testable headless.
##
## Steps:
##  1. Random block colour multiset (each colour: per_color buckets * capacity blocks),
##     shuffled into W columns with bounded random heights (bottom -> top stacks).
##  2. Random bucket colours (per_color per colour) on the grid_cols x grid_rows board,
##     with a fraction of buckets locked (face-down); at least one stays unlocked.
##  3. SandSolver DFS finds a full send order that never clogs the conveyor (stuck is when
##     conveyor reaches capacity while buckets remain on the board). The order becomes
##     `solution`; candidates without a solution are discarded and re-rolled.

const CONFIG_PATH := "res://data/sand_sort/difficulty.json"
const Solver := preload("res://games/sand_sort/sand_solver.gd")
const PALETTE := ["#ff5d73", "#ffc531", "#22d39a", "#3d9bff", "#a56bff"]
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
		"capacity": int(row["capacity"]),
		"per_color": int(row["per_color"]),
		"grid_cols": int(row["grid_cols"]),
		"grid_rows": int(row["grid_rows"]),
		"locked_fraction": float(row["locked_fraction"]),
		"columns": int(row["columns"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var conveyor_cap := int(load_config()["conveyor_capacity"])
	var color_count: int = params["colors"]
	var capacity: int = params["capacity"]
	var per_color: int = params["per_color"]
	var grid_cols: int = params["grid_cols"]
	var grid_rows: int = params["grid_rows"]
	var locked_fraction: float = params["locked_fraction"]
	var col_count: int = params["columns"]
	var total_buckets: int = color_count * per_color
	assert(total_buckets == grid_cols * grid_rows, "bucket grid must match colours * per_color")
	var total_blocks: int = total_buckets * capacity
	var max_height: int = ceili(float(total_blocks) / float(col_count)) + 3

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	# Try with locks first, then fall back to fewer locks if the solver struggles.
	for phase in 2:
		for _attempt in MAX_ATTEMPTS:
			var columns := _random_columns(rng, color_count, per_color * capacity, col_count, max_height, total_blocks)
			var bucket_colors := _random_bucket_colors(rng, color_count, per_color)
			var locked := _random_locks(rng, total_buckets, locked_fraction if phase == 0 else 0.0)
			var solver := Solver.new()
			var solution: Array = solver.solve(columns, bucket_colors, locked, capacity, conveyor_cap, grid_cols, grid_rows, SOLVER_NODE_LIMIT)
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
				"bucket_capacity": capacity,
				"conveyor_capacity": conveyor_cap,
				"columns": columns,
				"grid_cols": grid_cols,
				"grid_rows": grid_rows,
				"buckets": buckets,
				"solution": solution,
			}

	assert(false, "SandGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _random_columns(rng: RandomNumberGenerator, colors: int, blocks_per_color: int, col_count: int, max_height: int, total_blocks: int) -> Array:
	var pool: Array[int] = []
	for c in colors:
		for i in blocks_per_color:
			pool.append(c)
	_shuffle(pool, rng)
	var heights: Array[int] = []
	for w in col_count:
		heights.append(1)
	var remain: int = total_blocks - col_count
	while remain > 0:
		var col: int = rng.randi_range(0, col_count - 1)
		if heights[col] < max_height:
			heights[col] += 1
			remain -= 1
	var columns: Array = []
	var bi := 0
	for w in col_count:
		var stack: Array = []
		for _h in heights[w]:
			stack.append(pool[bi])
			bi += 1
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
