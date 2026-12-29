class_name NonogramValidator
extends RefCounted
## Pure validator for Nonogram levels: schema, picture match, clue correctness
## and unique-solution proof via the line-solver + backtracking solver.

const Rules := preload("res://games/nonogram/nonogram_rules.gd")
const Solver := preload("res://games/nonogram/nonogram_solver.gd")
const Pictures := preload("res://games/nonogram/nonogram_pictures.gd")
const Gen := preload("res://games/nonogram/nonogram_generator.gd")

const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "size", "picture",
	"row_clues", "col_clues", "solution",
]


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	for key in REQUIRED_KEYS:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "nonogram":
		errors.append("wrong game id: %s" % str(level["game"]))
	var n := int(level["size"])
	if n < 5 or n > 12:
		errors.append("size out of range (5..12): %d" % n)
		return {"ok": false, "errors": errors}
	var difficulty := int(level["difficulty"])
	if difficulty < 1 or difficulty > int(Gen.load_config()["max_difficulty"]):
		errors.append("difficulty out of range: %d" % difficulty)
	else:
		var params := Gen.difficulty_params(difficulty)
		if n != int(params["size"]):
			errors.append("size %d does not match difficulty %d (expected %d)" % [n, difficulty, int(params["size"])])

	var solution := PackedByteArray()
	solution.resize(n * n)
	var sol_v: Variant = level["solution"]
	if not (sol_v is Array) or (sol_v as Array).size() != n * n:
		errors.append("solution must have %d entries" % (n * n))
		return {"ok": false, "errors": errors}
	for i in n * n:
		var v := int((sol_v as Array)[i])
		if v != 0 and v != 1:
			errors.append("solution cell %d invalid: %d" % [i, v])
			return {"ok": false, "errors": errors}
		solution[i] = v

	var rows_v: Variant = level["row_clues"]
	var cols_v: Variant = level["col_clues"]
	if not (rows_v is Array) or (rows_v as Array).size() != n:
		errors.append("row_clues must have %d entries" % n)
	if not (cols_v is Array) or (cols_v as Array).size() != n:
		errors.append("col_clues must have %d entries" % n)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}
	for y in n:
		if not ((rows_v as Array)[y] is Array):
			errors.append("row clue %d is not an array" % y)
		elif not _clue_values_valid((rows_v as Array)[y], n):
			errors.append("row clue %d has invalid values" % y)
	for x in n:
		if not ((cols_v as Array)[x] is Array):
			errors.append("col clue %d is not an array" % x)
		elif not _clue_values_valid((cols_v as Array)[x], n):
			errors.append("col clue %d has invalid values" % x)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	var expected := Rules.compute_clues(solution, n, n)
	var exp_rows: Array = expected["rows"]
	var exp_cols: Array = expected["cols"]
	for y in n:
		if not Rules.clues_equal(rows_v[y], exp_rows[y]):
			errors.append("row clue %d does not match solution" % y)
	for x in n:
		if not Rules.clues_equal(cols_v[x], exp_cols[x]):
			errors.append("col clue %d does not match solution" % x)

	var pic_name := str(level["picture"])
	var picture := Pictures.by_name(pic_name)
	if picture.is_empty():
		if pic_name.begins_with("seed_bar_"):
			var fallback_mask := Pictures.fallback_mask(n, pic_name)
			if fallback_mask.is_empty():
				errors.append("unknown picture: %s" % pic_name)
			elif fallback_mask != solution:
				errors.append("solution does not match picture %s" % pic_name)
		else:
			errors.append("unknown picture: %s" % pic_name)
	else:
		if Pictures.size_of(picture) != n:
			errors.append("picture %s is not %dx%d" % [pic_name, n, n])
		else:
			var mask := Pictures.mask_for(picture)
			if mask != solution:
				errors.append("solution does not match picture %s" % pic_name)

	var clues := {"rows": rows_v, "cols": cols_v}
	if Solver.count_solutions(clues, n, n, 2) != 1:
		errors.append("solution is not unique")

	return {"ok": errors.is_empty(), "errors": errors}


static func _clue_values_valid(clue: Variant, n: int) -> bool:
	if not (clue is Array):
		return false
	for v in (clue as Array):
		var num := int(v)
		if num < 1 or num > n:
			return false
	return true
