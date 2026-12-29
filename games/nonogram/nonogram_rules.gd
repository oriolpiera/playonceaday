class_name NonogramRules
extends RefCounted
## Pure rules for Nonogram: clue computation, line matching, state helpers.
## Cell state in the player board: 0 = empty/unknown, 1 = filled, 2 = marked X.
## Solution cells are 0 (empty) / 1 (filled), row-major.

const STATE_EMPTY := 0
const STATE_FILLED := 1
const STATE_MARKED := 2


static func clues_for_line(values: Array) -> Array:
	var out: Array = []
	var run := 0
	for v in values:
		if int(v) == 1:
			run += 1
		elif run > 0:
			out.append(run)
			run = 0
	if run > 0:
		out.append(run)
	return out


static func clues_for_packed(values: PackedByteArray) -> Array:
	var out: Array = []
	var run := 0
	for v in values:
		if int(v) == 1:
			run += 1
		elif run > 0:
			out.append(run)
			run = 0
	if run > 0:
		out.append(run)
	return out


static func compute_clues(solution: PackedByteArray, width: int, height: int) -> Dictionary:
	var rows: Array = []
	for y in height:
		var line := PackedByteArray()
		line.resize(width)
		for x in width:
			line[x] = solution[y * width + x]
		rows.append(clues_for_packed(line))
	var cols: Array = []
	for x in width:
		var line := PackedByteArray()
		line.resize(height)
		for y in height:
			line[y] = solution[y * width + x]
		cols.append(clues_for_packed(line))
	return {"rows": rows, "cols": cols}


static func clues_equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if int(a[i]) != int(b[i]):
			return false
	return true


static func solution_line_matches_clue(values: PackedByteArray, clue: Array) -> bool:
	return clues_equal(clues_for_packed(values), clue)


static func states_line_matches_clue(states: PackedInt32Array, clue: Array) -> bool:
	var out: Array = []
	var run := 0
	for v in states:
		if int(v) == STATE_FILLED:
			run += 1
		elif run > 0:
			out.append(run)
			run = 0
	if run > 0:
		out.append(run)
	return clues_equal(out, clue)


## Converts player states (0/1/2) to solver states (-1 unknown, 0 empty, 1 filled).
static func fixed_states_from_player(states: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(states.size())
	for i in states.size():
		var s: int = int(states[i])
		if s == STATE_EMPTY:
			out[i] = -1
		elif s == STATE_FILLED:
			out[i] = 1
		else:
			out[i] = 0
	return out
