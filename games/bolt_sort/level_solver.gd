class_name BoltLevelSolver
extends RefCounted
## Solvability check for Bolt Sort levels with locked colour boxes.
## Rules: only the first `open_boxes` colours of `boxes` are open; completing a
## colour (all `capacity` screws boxed) unlocks the next colour in queue.
## A screw can only be removed if it is visible (not covered by a remaining plate
## above its own plate) and its colour is currently unlocked.
## DFS over remaining-screw bitmask with memoisation (levels have <= 24 screws).

var _s_count := 0
var _p_count := 0
var _c_count := 0
var _open_boxes := 0
var _plate_of: PackedInt32Array = PackedInt32Array()
var _color_of: PackedInt32Array = PackedInt32Array()
var _pos_of: Array[Vector2] = []
var _plate_masks: PackedInt64Array = PackedInt64Array()
var _plate_rects: Array[Rect2] = []
var _color_masks: PackedInt64Array = PackedInt64Array()
var _memo: Dictionary = {}


func can_solve(level: Dictionary) -> bool:
	_setup(level)
	if _s_count < 0:
		return false
	if _s_count == 0:
		return true
	var full := (1 << _s_count) - 1
	return _dfs(full)


func _setup(level: Dictionary) -> void:
	_memo.clear()
	var plates: Array = level["plates"]
	var screws: Array = level["screws"]
	var box_list: Array = level["boxes"]
	_s_count = screws.size()
	_p_count = plates.size()
	_c_count = box_list.size()
	_open_boxes = int(level["open_boxes"])

	var color_index := {}
	for i in _c_count:
		color_index[str(box_list[i]["color"])] = i
	var rect_by_z: Array[Rect2] = []
	rect_by_z.resize(_p_count)
	for p in plates:
		rect_by_z[int(p["z"])] = _rect_from(p["rect"])
	_plate_rects = rect_by_z
	_plate_masks = PackedInt64Array()
	_plate_masks.resize(_p_count)
	_color_masks = PackedInt64Array()
	_color_masks.resize(_c_count)
	_plate_of = PackedInt32Array()
	_plate_of.resize(_s_count)
	_color_of = PackedInt32Array()
	_color_of.resize(_s_count)
	_pos_of = []
	_pos_of.resize(_s_count)
	for i in _s_count:
		var s: Dictionary = screws[i]
		var z := _screw_plate_z(s, plates)
		_plate_of[i] = z
		var ci: int = int(color_index.get(str(s["color"]), -1))
		_color_of[i] = ci
		_pos_of[i] = _vec_from(s["pos"])
		_plate_masks[z] = _plate_masks[z] | (1 << i)
		if ci >= 0:
			_color_masks[ci] = _color_masks[ci] | (1 << i)


func _screw_plate_z(s: Dictionary, plates: Array) -> int:
	var pid := str(s["plate"])
	for p in plates:
		if str(p["id"]) == pid:
			return int(p["z"])
	return -1


func _dfs(mask: int) -> bool:
	if mask == 0:
		return true
	if _memo.has(mask):
		return _memo[mask]

	# remaining screws per colour -> completed count -> unlocked colours
	var completed := 0
	for c in _c_count:
		if (mask & _color_masks[c]) == 0:
			completed += 1
	var unlocked: int = mini(_c_count, completed + _open_boxes)

	for i in _s_count:
		var bit := 1 << i
		if (mask & bit) == 0:
			continue
		var c := _color_of[i]
		if c < 0 or c >= unlocked:
			continue
		var pz := _plate_of[i]
		var pos := _pos_of[i]
		var visible := true
		for q in range(pz + 1, _p_count):
			if (mask & _plate_masks[q]) != 0 and _plate_rects[q].has_point(pos):
				visible = false
				break
		if not visible:
			continue
		if _dfs(mask & ~bit):
			_memo[mask] = true
			return true
	_memo[mask] = false
	return false


static func _rect_from(arr: Variant) -> Rect2:
	if not (arr is Array) or arr.size() != 4:
		return Rect2(0, 0, 0, 0)
	return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


static func _vec_from(arr: Variant) -> Vector2:
	if not (arr is Array) or arr.size() != 2:
		return Vector2.ZERO
	return Vector2(float(arr[0]), float(arr[1]))
