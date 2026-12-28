class_name LightsValidator
extends RefCounted
## Pure validator for Lights Out levels.

const Solver := preload("res://games/lights_out/light_solver.gd")


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []

	for key in ["version", "game", "seed", "difficulty", "size", "state", "par"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "lights_out":
		errors.append("wrong game id: %s" % str(level["game"]))
	var size := int(level["size"])
	if size < 2 or size > 6:
		errors.append("size out of range (2..6): %d" % size)
		return {"ok": false, "errors": errors}
	var m := size * size
	var state := int(level["state"])
	if state < 0 or state >= (1 << m):
		errors.append("state out of range for %dx%d grid" % [size, size])
		return {"ok": false, "errors": errors}
	if state == 0:
		errors.append("board starts solved (state 0)")

	var par := int(level["par"])
	var solved_min := Solver.solve_min(state, size)
	if solved_min < 0:
		errors.append("state is unsolvable")
	elif solved_min != par:
		errors.append("par mismatch: solver says %d, level says %d" % [solved_min, par])

	if errors.is_empty():
		# sanity: the optimal press set actually clears the board
		var bits := Solver.solve_bits(state, size)
		if bits < 0 or Solver.apply_presses(state, bits, size) != 0:
			errors.append("optimal press set does not clear the board")
		elif Solver.lit_count(bits) != par:
			errors.append("optimal press set size != par")

	return {"ok": errors.is_empty(), "errors": errors}
