class_name PipeGenerator
extends RefCounted
## Pure, deterministic generator for Pipe Rotate.
## No scene tree access: unit-testable headless.
##
## Contract:
##  - same (seed, difficulty) -> identical level dictionary
##  - grid `size x size`; connectors form a spanning tree grown from `source`
##    (a border cell), so every tile has >= 1 pipe and the solved board connects everything
##  - each tile starts rotated `rot` clockwise quarter-turns away from solved, needing
##    `need = (4 - rot) % 4` taps in 1..scramble_max; `par` = sum of those needs
##  - the initial board is never already fully connected

const CONFIG_PATH := "res://data/pipe_rotate/difficulty.json"
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]  # N,E,S,W

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid pipe difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {"level": int(row["level"]), "size": int(row["size"]), "scramble_max": int(row["scramble_max"])}


## Rotate a 4-bit connector mask (bit0=N, bit1=E, bit2=S, bit3=W) clockwise.
static func rotate_mask(mask: int, steps: int) -> int:
	var s := posmod(steps, 4)
	if s == 0:
		return mask & 0xF
	return ((mask << s) | (mask >> (4 - s))) & 0xF


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var size: int = params["size"]
	var scramble_max: int = params["scramble_max"]
	var cells: int = size * size
	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var border: Array[int] = []
	for i in cells:
		var x := i % size
		var y := i / size
		if x == 0 or y == 0 or x == size - 1 or y == size - 1:
			border.append(i)
	var source: int = border[rng.randi_range(0, border.size() - 1)]

	var masks := _grow_tree(rng, size, source)

	var tiles: Array = []
	var par := 0
	for _attempt in 32:
		tiles.clear()
		par = 0
		var current := PackedInt32Array()
		current.resize(cells)
		for i in cells:
			var need := rng.randi_range(1, scramble_max)
			var rot := posmod(4 - need, 4)
			par += need
			tiles.append({"mask": masks[i], "rot": rot})
			current[i] = rotate_mask(masks[i], rot)
		if not _all_connected(current, size, source):
			break

	return {
		"version": 1,
		"game": "pipe_rotate",
		"seed": seed,
		"difficulty": int(params["level"]),
		"size": size,
		"source": source,
		"par": par,
		"tiles": tiles,
	}


static func _grow_tree(rng: RandomNumberGenerator, size: int, source: int) -> PackedInt32Array:
	var cells := size * size
	var visited := PackedByteArray()
	visited.resize(cells)
	var masks := PackedInt32Array()
	masks.resize(cells)
	var stack: Array[int] = [source]
	visited[source] = 1
	while not stack.is_empty():
		var cur: int = stack[stack.size() - 1]
		var cx := cur % size
		var cy := cur / size
		var order := [0, 1, 2, 3]
		_shuffle(order, rng)
		var moved := false
		for d in order:
			var dirv: Vector2i = DIRS[d]
			var nx: int = cx + dirv.x
			var ny: int = cy + dirv.y
			if nx < 0 or ny < 0 or nx >= size or ny >= size:
				continue
			var n: int = ny * size + nx
			if visited[n] == 1:
				continue
			visited[n] = 1
			masks[cur] = masks[cur] | (1 << d)
			masks[n] = masks[n] | (1 << ((d + 2) % 4))
			stack.append(n)
			moved = true
			break
		if not moved:
			stack.pop_back()
	return masks


static func _all_connected(masks: PackedInt32Array, size: int, source: int) -> bool:
	var cells := size * size
	var wet := PackedByteArray()
	wet.resize(cells)
	var queue: Array[int] = [source]
	wet[source] = 1
	var count := 1
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cx := cur % size
		var cy := cur / size
		for d in 4:
			if (masks[cur] & (1 << d)) == 0:
				continue
			var dirv: Vector2i = DIRS[d]
			var nx: int = cx + dirv.x
			var ny: int = cy + dirv.y
			if nx < 0 or ny < 0 or nx >= size or ny >= size:
				continue
			var nb: int = ny * size + nx
			if wet[nb] == 1:
				continue
			if (masks[nb] & (1 << ((d + 2) % 4))) == 0:
				continue
			wet[nb] = 1
			count += 1
			queue.append(nb)
	return count == cells


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		if i != j:
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
