class_name PipeValidator
extends RefCounted
## Pure validator for Pipe Rotate levels.

const Gen := preload("res://games/pipe_rotate/pipe_generator.gd")


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []

	for key in ["version", "game", "seed", "difficulty", "size", "source", "par", "tiles"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "pipe_rotate":
		errors.append("wrong game id: %s" % str(level["game"]))
	var size := int(level["size"])
	if size < 2 or size > 12:
		errors.append("size out of range: %d" % size)
	var cells := size * size
	var tiles: Array = level["tiles"]
	if tiles.size() != cells:
		errors.append("tiles count %d != size^2 %d" % [tiles.size(), cells])
		return {"ok": false, "errors": errors}

	var source := int(level["source"])
	if source < 0 or source >= cells:
		errors.append("source out of range: %d" % source)
	else:
		var sx := source % size
		var sy := source / size
		if sx != 0 and sy != 0 and sx != size - 1 and sy != size - 1:
			errors.append("source is not on the border")

	var par := 0
	var solved_masks := PackedInt32Array()
	solved_masks.resize(cells)
	for i in cells:
		var t: Dictionary = tiles[i]
		var mask := int(t.get("mask", 0))
		var rot := int(t.get("rot", 0))
		if mask < 1 or mask > 15:
			errors.append("tile %d invalid mask %d" % [i, mask])
		if rot < 0 or rot > 3:
			errors.append("tile %d invalid rot %d" % [i, rot])
		var need := posmod(4 - rot, 4)
		if need < 1:
			errors.append("tile %d starts solved" % i)
		par += need
		solved_masks[i] = mask
	if par != int(level["par"]):
		errors.append("par mismatch: tiles need %d, level says %d" % [par, int(level["par"])])

	if errors.is_empty():
		# Applying `need` clockwise taps per tile brings every tile to rot 0.
		# The solved state must connect every cell to the source.
		if not Gen._all_connected(solved_masks, size, source):
			errors.append("solved state does not connect every tile to the source")
		# Initial state must not already be solved.
		var initial := PackedInt32Array()
		initial.resize(cells)
		for i in cells:
			initial[i] = Gen.rotate_mask(int(tiles[i]["mask"]), int(tiles[i]["rot"]))
		if Gen._all_connected(initial, size, source):
			errors.append("board is already solved at start")

	return {"ok": errors.is_empty(), "errors": errors}
