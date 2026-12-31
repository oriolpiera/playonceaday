class_name PixelGenerator
extends RefCounted
## Pure, deterministic generator for Pixel Pop.
## No scene tree access: unit-testable headless.
##
## Construction: pick a simple pixel-art picture for the difficulty bucket
## (size + colour count), optionally mark 2-hit "hard" pixels, then play the
## picture forward using the real lap rules, inventing shooters as needed:
##  - if a waiting (bench) shooter can hit something exposed, send it;
##  - else create a new queue shooter: either a "finisher" (ammo <= hits available now,
##    never needs a bench slot) or an "extra" shooter (ammo > hits available now, so it
##    parks on the bench with leftover ammo until more of its colour is exposed).
## New shooters are appended round-robin to the parallel queues (q0, q1, ...).
## This guarantees a full playthrough exists inside the bench capacity; the recorded
## action list is stored as `solution` (also proves par is achievable).

const CONFIG_PATH := "res://data/pixel_pop/difficulty.json"
const Rules := preload("res://games/pixel_pop/pixel_rules.gd")
const Pictures := preload("res://games/pixel_pop/pixel_pictures.gd")
const PALETTE := [
	"#ff64b0", "#3d9bff", "#22d39a", "#ffc531", "#a56bff", "#ff8a3d", "#32d6e0",
	"#f4f1e8", "#2f3247", "#9c5b34", "#e6be7e", "#ef5350",
]

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid pixel difficulty table")
		_config = parsed
	return _config


static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	return {
		"level": int(row["level"]),
		"size": int(row["size"]),
		"colors": int(row["colors"]),
		"hard_fraction": float(row["hard_fraction"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var cfg := load_config()
	var n: int = params["size"]
	var color_count: int = params["colors"]
	var bench_cap: int = int(cfg["bench_capacity"])
	var max_ammo: int = int(cfg["max_ammo"])
	var max_extra: int = int(cfg["max_extra"])
	var extra_prob: float = float(cfg["bench_extra_chance"])
	var hard_fraction: float = float(params["hard_fraction"])
	var queue_count: int = maxi(1, int(cfg.get("queue_count", 3)))

	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m := n * n

	var picture := Pictures.pick(seed, n, color_count)
	var picture_cells := Pictures.cells_for(picture)
	var init_colors := PackedInt32Array()
	init_colors.resize(m)
	var init_hp := PackedInt32Array()
	init_hp.resize(m)
	for i in m:
		init_colors[i] = int(picture_cells[i])
		init_hp[i] = 2 if rng.randf() < hard_fraction else 1
	if hard_fraction > 0.0:
		# guarantee at least one hard pixel when the difficulty asks for them
		var any_hard := false
		for i in m:
			if init_hp[i] == 2:
				any_hard = true
				break
		if not any_hard:
			init_hp[rng.randi_range(0, m - 1)] = 2

	# working copies for the construction playthrough
	var colors := init_colors.duplicate()
	var hp := init_hp.duplicate()

	var remaining_hp: Array[int] = []
	for c in color_count:
		remaining_hp.append(0)
	for i in m:
		remaining_hp[colors[i]] += hp[i]
	var outstanding: Array[int] = []
	for c in color_count:
		outstanding.append(0)

	var queues_build: Array = []
	for q in queue_count:
		queues_build.append([])
	var pigs_created := 0
	var solution: Array[String] = []
	var bench: Array = []

	var guard := 0
	while _cells_alive(colors) > 0:
		guard += 1
		assert(guard <= 5000, "PixelPopup generator stuck")
		var exposed := Rules.compute_exposed(colors, n)

		# 1) send a bench shooter that can hit something exposed
		var bench_choice := -1
		for k in bench.size():
			if _has_exposed_color(colors, exposed, int(bench[k]["color"])):
				bench_choice = k
				break
		if bench_choice >= 0:
			var pig: Dictionary = bench[bench_choice]
			bench.remove_at(bench_choice)
			var pc: int = int(pig["color"])
			outstanding[pc] -= int(pig["ammo"])
			var res := Rules.simulate_lap(colors, hp, n, pc, int(pig["ammo"]))
			remaining_hp[pc] -= (res["hits"] as Array).size()
			solution.append("b%d" % bench_choice)
			var left := int(res["ammo_left"])
			if left > 0:
				bench.append({"color": pc, "ammo": left})
				outstanding[pc] += left
			continue

		# 2) create a new queue shooter for a colour that has exposed pixels
		var candidates: Array[int] = []
		for i in m:
			if colors[i] >= 0 and exposed[i] == 1 and not candidates.has(colors[i]):
				candidates.append(colors[i])
		candidates.sort()
		var c: int = candidates[rng.randi_range(0, candidates.size() - 1)]

		# how many hits a full lap of colour c would produce right now
		var dry_c := colors.duplicate()
		var dry_h := hp.duplicate()
		var full_res := Rules.simulate_lap(dry_c, dry_h, n, c, 999)
		var h_now: int = (full_res["hits"] as Array).size()
		var slack: int = remaining_hp[c] - outstanding[c]

		var made_extra := false
		if bench.size() < bench_cap and rng.randf() < extra_prob \
				and h_now < max_ammo and slack - h_now >= 1:
			var extra_cap: int = mini(mini(slack - h_now, max_extra), max_ammo - h_now)
			if extra_cap >= 1:
				var extra: int = rng.randi_range(1, extra_cap)
				var ammo: int = h_now + extra
				var res2 := Rules.simulate_lap(colors, hp, n, c, ammo)
				var qi2: int = pigs_created % queue_count
				(queues_build[qi2] as Array).append({"color": c, "ammo": ammo})
				pigs_created += 1
				solution.append("q%d" % qi2)
				remaining_hp[c] -= (res2["hits"] as Array).size()
				var left2 := int(res2["ammo_left"])
				assert(left2 > 0, "extra shooter should park on the bench")
				bench.append({"color": c, "ammo": left2})
				outstanding[c] += left2
				made_extra = true

		if not made_extra:
			var upper: int = maxi(1, mini(h_now, max_ammo))
			var ammo3: int = rng.randi_range(1, upper)
			var res3 := Rules.simulate_lap(colors, hp, n, c, ammo3)
			var qi3: int = pigs_created % queue_count
			(queues_build[qi3] as Array).append({"color": c, "ammo": ammo3})
			pigs_created += 1
			solution.append("q%d" % qi3)
			remaining_hp[c] -= (res3["hits"] as Array).size()
			var left3 := int(res3["ammo_left"])
			if left3 > 0:
				bench.append({"color": c, "ammo": left3})
				outstanding[c] += left3

	assert(_cells_alive(colors) == 0, "construction must clear the board")

	var init_cells: Array = []
	var init_hp_arr: Array = []
	for i in m:
		init_cells.append(init_colors[i])
		init_hp_arr.append(init_hp[i])
	var queues_out: Array = []
	for qarr in queues_build:
		var qout: Array = []
		for p in qarr:
			qout.append({"color": int(p["color"]), "ammo": int(p["ammo"])})
		queues_out.append(qout)

	return {
		"version": 1,
		"game": "pixel_pop",
		"seed": seed,
		"difficulty": int(params["level"]),
		"size": n,
		"colors": color_count,
		"picture": str(picture["name"]),
		"bench_capacity": bench_cap,
		"cells": init_cells,
		"hp": init_hp_arr,
		"queues": queues_out,
		"par": solution.size(),
		"solution": solution,
	}


static func _cells_alive(colors: PackedInt32Array) -> int:
	var c := 0
	for v in colors:
		if v != -1:
			c += 1
	return c


static func _has_exposed_color(colors: PackedInt32Array, exposed: PackedByteArray, color: int) -> bool:
	for i in colors.size():
		if colors[i] == color and exposed[i] == 1:
			return true
	return false
