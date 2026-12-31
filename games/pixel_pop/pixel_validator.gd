class_name PixelValidator
extends RefCounted
## Pure validator for Pixel Pop levels (schema, invariants, solution replay).

const Gen := preload("res://games/pixel_pop/pixel_generator.gd")
const Rules := preload("res://games/pixel_pop/pixel_rules.gd")
const Pictures := preload("res://games/pixel_pop/pixel_pictures.gd")


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []

	for key in ["version", "game", "seed", "difficulty", "size", "colors", "picture", "bench_capacity", "cells", "hp", "queues", "par", "solution"]:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "pixel_pop":
		errors.append("wrong game id: %s" % str(level["game"]))
	var cfg := Gen.load_config()
	var max_ammo := int(cfg["max_ammo"])
	var expected_queues := maxi(1, int(cfg.get("queue_count", 3)))
	var n := int(level["size"])
	if n < 3 or n > 25:
		errors.append("size out of range (3..25): %d" % n)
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

	var picture := Pictures.by_name(str(level["picture"]))
	if picture.is_empty():
		errors.append("unknown picture: %s" % str(level["picture"]))
	else:
		if Pictures.size_of(picture) != n:
			errors.append("picture %s is not %dx%d" % [str(level["picture"]), n, n])
		if Pictures.color_count_of(picture) != color_count:
			errors.append("picture %s colour count %d != %d" % [str(level["picture"]), Pictures.color_count_of(picture), color_count])
		var expected_cells := Pictures.cells_for(picture)
		if expected_cells.size() == cells.size():
			for i in m:
				if int(cells[i]) != int(expected_cells[i]):
					errors.append("cell %d does not match picture %s" % [i, str(level["picture"])])
					break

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

	var queues: Array = level["queues"]
	if queues.size() != expected_queues:
		errors.append("expected %d parallel queues, got %d" % [expected_queues, queues.size()])
	var total_pigs := 0
	var ammo_total: Array[int] = []
	for c in color_count:
		ammo_total.append(0)
	for qi in queues.size():
		var qarr: Variant = queues[qi]
		if not (qarr is Array):
			errors.append("queue %d is not an array" % qi)
			continue
		if (qarr as Array).is_empty():
			errors.append("queue %d is empty" % qi)
			continue
		for i in (qarr as Array).size():
			total_pigs += 1
			var p: Dictionary = (qarr as Array)[i]
			var pc := int(p.get("color", -1))
			var pa := int(p.get("ammo", 0))
			if pc < 0 or pc >= color_count:
				errors.append("queue %d pig %d invalid colour %d" % [qi, i, pc])
				continue
			if pa < 1 or pa > max_ammo:
				errors.append("queue %d pig %d invalid ammo %d" % [qi, i, pa])
			ammo_total[pc] += pa
	if total_pigs == 0:
		errors.append("no pigs")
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
