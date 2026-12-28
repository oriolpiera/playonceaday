class_name PixelValidator
extends RefCounted
## Pure validator for Pixel Pop levels (schema, invariants, solution replay).

const Gen := preload("res://games/pixel_pop/pixel_generator.gd")
const Rules := preload("res://games/pixel_pop/pixel_rules.gd")


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []

	for key in ["version", "game", "seed", "difficulty", "size", "colors", "bench_capacity", "cells", "hp", "pigs", "par", "solution"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "pixel_pop":
		errors.append("wrong game id: %s" % str(level["game"]))
	var cfg := Gen.load_config()
	var max_ammo := int(cfg["max_ammo"])
	var n := int(level["size"])
	if n < 3 or n > 6:
		errors.append("size out of range (3..6): %d" % n)
		return {"ok": false, "errors": errors}
	var m := n * n
	var color_count := int(level["colors"])
	if color_count < 2 or color_count > Gen.PALETTE.size():
		errors.append("colors out of range: %d" % color_count)
		return {"ok": false, "errors": errors}
	var bench_cap := int(level["bench_capacity"])
	if bench_cap < 1 or bench_cap > 8:
		errors.append("bench_capacity out of range: %d" % bench_cap)

	var cells: Array = level["cells"]
	var hp_arr: Array = level["hp"]
	if cells.size() != m or hp_arr.size() != m:
		errors.append("cells/hp must have size^2 entries (%d)" % m)
		return {"ok": false, "errors": errors}

	var hp_total: Array[int] = []
	for c in color_count:
		hp_total.append(0)
	for i in m:
		var c := int(cells[i])
		if c < 0 or c >= color_count:
			errors.append("cell %d has invalid colour %d" % [i, c])
			continue
		var h := int(hp_arr[i])
		if h < 1 or h > 2:
			errors.append("cell %d has invalid hp %d" % [i, h])
			continue
		hp_total[c] += h

	var pigs: Array = level["pigs"]
	if pigs.is_empty():
		errors.append("no pigs")
	var ammo_total: Array[int] = []
	for c in color_count:
		ammo_total.append(0)
	for i in pigs.size():
		var p: Dictionary = pigs[i]
		var pc := int(p.get("color", -1))
		var pa := int(p.get("ammo", 0))
		if pc < 0 or pc >= color_count:
			errors.append("pig %d invalid colour %d" % [i, pc])
			continue
		if pa < 1 or pa > max_ammo:
			errors.append("pig %d invalid ammo %d" % [i, pa])
		ammo_total[pc] += pa
	for c in color_count:
		if ammo_total[c] != hp_total[c]:
			errors.append("colour %d ammo %d != hp %d" % [c, ammo_total[c], hp_total[c]])

	if int(level["par"]) != (level["solution"] as Array).size():
		errors.append("par %d != solution length %d" % [int(level["par"]), (level["solution"] as Array).size()])
	if (level["solution"] as Array).is_empty():
		errors.append("empty solution")

	if errors.is_empty():
		var replay := Rules.replay(level)
		if not replay["ok"]:
			for e in replay["errors"]:
				errors.append("replay: %s" % str(e))

	return {"ok": errors.is_empty(), "errors": errors}
