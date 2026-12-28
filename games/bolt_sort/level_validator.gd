class_name BoltLevelValidator
extends RefCounted
## Pure validator for Bolt Sort level dictionaries (works on parsed JSON too).
## Checks schema, invariants and simulates a greedy solve to prove solvability.

const Gen := preload("res://games/bolt_sort/level_generator.gd")
const Solver := preload("res://games/bolt_sort/level_solver.gd")


static func validate(level: Dictionary, check_solvable: bool = true) -> Dictionary:
	var errors: Array[String] = []

	for key in ["version", "seed", "difficulty", "capacity", "board", "playfield", "open_boxes", "boxes", "plates", "screws"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if int(level["version"]) != 2:
		errors.append("unsupported level version: %s" % str(level["version"]))

	var capacity := int(level["capacity"])
	if capacity < 1:
		errors.append("capacity must be >= 1")

	var boxes_count: int = (level["boxes"] as Array).size()
	var open_boxes := int(level["open_boxes"])
	if open_boxes < 1 or open_boxes > boxes_count:
		errors.append("open_boxes %d out of range 1..%d" % [open_boxes, boxes_count])

	# --- boxes
	var boxes: Array = level["boxes"]
	if boxes.is_empty():
		errors.append("boxes is empty")
	var box_colors := {}
	for b in boxes:
		var c: String = str(b.get("color", ""))
		if c.is_empty():
			errors.append("box with empty color")
		if box_colors.has(c):
			errors.append("duplicate box color: %s" % c)
		box_colors[c] = true
		if int(b.get("capacity", -1)) != capacity:
			errors.append("box %s capacity mismatch" % c)

	# --- plates
	var plates: Array = level["plates"]
	if plates.is_empty():
		errors.append("plates is empty")
	var pf := _rect_from(level["playfield"])
	var plate_by_id := {}
	var zs := {}
	for p in plates:
		var id: String = str(p.get("id", ""))
		if id.is_empty() or plate_by_id.has(id):
			errors.append("invalid or duplicate plate id: %s" % id)
			continue
		plate_by_id[id] = p
		var z := int(p.get("z", -1))
		if zs.has(z):
			errors.append("duplicate plate z: %d" % z)
		zs[z] = true
		var r := _rect_from(p.get("rect", []))
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			errors.append("plate %s has invalid rect" % id)
		elif not pf.encloses(r):
			errors.append("plate %s rect outside playfield" % id)
	for i in plates.size():
		if not zs.has(i):
			errors.append("plate z values are not contiguous 0..%d" % (plates.size() - 1))

	# --- screws
	var screws: Array = level["screws"]
	var screw_ids := {}
	var per_plate := {}
	var per_color := {}
	var positions: Array[Vector2] = []
	for s in screws:
		var sid: String = str(s.get("id", ""))
		if sid.is_empty() or screw_ids.has(sid):
			errors.append("invalid or duplicate screw id: %s" % sid)
		screw_ids[sid] = true
		var pid: String = str(s.get("plate", ""))
		if not plate_by_id.has(pid):
			errors.append("screw %s references unknown plate %s" % [sid, pid])
		else:
			per_plate[pid] = int(per_plate.get(pid, 0)) + 1
			var pr := _rect_from(plate_by_id[pid]["rect"])
			var pos := _vec_from(s.get("pos", []))
			if not pr.has_point(pos):
				errors.append("screw %s outside its plate" % sid)
		var color: String = str(s.get("color", ""))
		if not box_colors.has(color):
			errors.append("screw %s color %s has no box" % [sid, color])
		per_color[color] = int(per_color.get(color, 0)) + 1
		positions.append(_vec_from(s.get("pos", [])))

	for id in plate_by_id:
		if int(per_plate.get(id, 0)) < 1:
			errors.append("plate %s has no screws" % id)
	for c in box_colors:
		if int(per_color.get(c, 0)) != capacity:
			errors.append("color %s count %d != capacity %d" % [c, int(per_color.get(c, 0)), capacity])
	if screws.size() != boxes.size() * capacity:
		errors.append("screw count %d != boxes*capacity %d" % [screws.size(), boxes.size() * capacity])

	for i in positions.size():
		for j in range(i + 1, positions.size()):
			if positions[i].distance_to(positions[j]) < Gen.SCREW_SPACING - 0.01:
				errors.append("screws %d and %d are closer than spacing" % [i, j])

	# --- solvability under the box-unlock rules (existence of a winning order)
	if errors.is_empty() and check_solvable:
		var solver := Solver.new()
		if not solver.can_solve(level):
			errors.append("unsolvable: no sequence clears the board under box-unlock rules")

	return {"ok": errors.is_empty(), "errors": errors}


static func _rect_from(arr: Variant) -> Rect2:
	if not (arr is Array) or arr.size() != 4:
		return Rect2(0, 0, 0, 0)
	return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


static func _vec_from(arr: Variant) -> Vector2:
	if not (arr is Array) or arr.size() != 2:
		return Vector2.ZERO
	return Vector2(float(arr[0]), float(arr[1]))
