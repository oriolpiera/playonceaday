class_name PixelRules
extends RefCounted
## Pure rules for Pixel Pop: exposure (peeling layers) and shooter laps.
## Board state: colors[i] = palette index (or -1 if destroyed), hp[i] = remaining hits.
## Mutating functions take Packed arrays (passed by reference in Godot 4).

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## A pixel is exposed when the ball can see it from one of the four board edges
## along a straight row or column ray: no other pixel of any colour may sit in
## front of it on that ray. This means "visible from the edge" (topmost/bottommost
## of each column, leftmost/rightmost of each row), not connectivity through
## winding empty corridors.
static func compute_exposed(colors: PackedInt32Array, size: int) -> PackedByteArray:
	var n := size
	var m := n * n
	var exposed := PackedByteArray()
	exposed.resize(m)
	for x in n:
		for y in n:
			var idx := y * n + x
			if colors[idx] != -1:
				exposed[idx] = 1
				break
		for y in range(n - 1, -1, -1):
			var idx := y * n + x
			if colors[idx] != -1:
				exposed[idx] = 1
				break
	for y in n:
		var row := y * n
		for x in n:
			if colors[row + x] != -1:
				exposed[row + x] = 1
				break
		for x in range(n - 1, -1, -1):
			if colors[row + x] != -1:
				exposed[row + x] = 1
				break
	return exposed


## After destroying one pixel, only the topmost/bottommost of its column and the
## leftmost/rightmost of its row can become newly visible.
static func _refresh_visible(target: int, colors: PackedInt32Array, exposed: PackedByteArray, n: int) -> void:
	var tx := target % n
	var ty := target / n
	for y in n:
		var idx := y * n + tx
		if colors[idx] != -1:
			exposed[idx] = 1
			break
	for y in range(n - 1, -1, -1):
		var idx := y * n + tx
		if colors[idx] != -1:
			exposed[idx] = 1
			break
	var row := ty * n
	for x in range(n):
		var idx := row + x
		if colors[idx] != -1:
			exposed[idx] = 1
			break
	for x in range(n - 1, -1, -1):
		var idx := row + x
		if colors[idx] != -1:
			exposed[idx] = 1
			break


## One shooter lap: shoot matching visible pixels in scan order until ammo is gone
## or no exposed pixel of that colour remains. Mutates colors/hp arrays.
## Exposure is maintained incrementally as pixels are destroyed.
## Returns { hits: [{cell, hp_after, destroyed}], ammo_left }.
static func simulate_lap(colors: PackedInt32Array, hp: PackedInt32Array, size: int, color: int, ammo: int) -> Dictionary:
	var n := size
	var m := n * n
	var hits: Array = []
	var left := ammo
	if left <= 0:
		return {"hits": hits, "ammo_left": left}
	var exposed := compute_exposed(colors, n)
	while left > 0:
		var target := -1
		for i in m:
			if colors[i] == color and exposed[i] == 1:
				target = i
				break
		if target < 0:
			break
		left -= 1
		hp[target] = hp[target] - 1
		var destroyed := false
		if hp[target] <= 0:
			hp[target] = 0
			colors[target] = -1
			exposed[target] = 0
			destroyed = true
			_refresh_visible(target, colors, exposed, n)
		hits.append({"cell": target, "hp_after": hp[target], "destroyed": destroyed})
	return {"hits": hits, "ammo_left": left}


## Replay a solution record: "qN" = send front of parallel queue N,
## "bN" = send bench index N.
## Returns { ok, errors, cells_colors, cells_hp, queues, bench }.
static func replay(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var n := int(level["size"])
	var colors := PackedInt32Array()
	var hp := PackedInt32Array()
	for v in level["cells"]:
		colors.append(int(v))
	for v in level["hp"]:
		hp.append(int(v))
	var queues: Array = []
	for qarr in level["queues"]:
		var copy: Array = []
		for pig in qarr:
			copy.append(pig)
		queues.append(copy)
	var bench_cap := int(level["bench_capacity"])
	var bench: Array = []
	var solution: Array = level.get("solution", [])
	for step in solution.size():
		var action := str(solution[step])
		var pig: Dictionary = {}
		if action.begins_with("q"):
			var qi := _parse_index(action.substr(1))
			if qi < 0:
				errors.append("step %d: malformed action %s" % [step, action])
				break
			if qi >= queues.size():
				errors.append("step %d: invalid queue index %d" % [step, qi])
				break
			var qarr: Array = queues[qi]
			if qarr.is_empty():
				errors.append("step %d: queue %d exhausted" % [step, qi])
				break
			pig = qarr.pop_front()
		elif action.begins_with("b"):
			var idx := _parse_index(action.substr(1))
			if idx < 0:
				errors.append("step %d: malformed action %s" % [step, action])
				break
			if idx >= bench.size():
				errors.append("step %d: invalid bench index %d" % [step, idx])
				break
			pig = bench[idx]
			bench.remove_at(idx)
		else:
			errors.append("step %d: unknown action %s" % [step, action])
			break
		var res := simulate_lap(colors, hp, n, int(pig["color"]), int(pig["ammo"]))
		if (res["hits"] as Array).is_empty():
			errors.append("step %d: action hits nothing" % step)
			break
		var left := int(res["ammo_left"])
		if left > 0:
			bench.append({"color": int(pig["color"]), "ammo": left})
			if bench.size() > bench_cap:
				errors.append("step %d: bench overflow" % step)
				break
	for i in colors.size():
		if colors[i] != -1:
			errors.append("board not cleared: %d pixels remain" % _alive_count(colors))
			break
	if not bench.is_empty():
		errors.append("bench not empty at end")
	for qi in queues.size():
		var remaining := (queues[qi] as Array).size()
		if remaining > 0:
			errors.append("queue %d not empty at end (%d pigs left)" % [qi, remaining])
	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"cells_colors": colors,
		"cells_hp": hp,
		"queues": queues,
		"bench": bench,
	}


static func _parse_index(text: String) -> int:
	if text.is_empty():
		return -1
	for i in text.length():
		var code := text.unicode_at(i)
		if code < 48 or code > 57:
			return -1
	return int(text)


static func _alive_count(colors: PackedInt32Array) -> int:
	var c := 0
	for v in colors:
		if v != -1:
			c += 1
	return c
