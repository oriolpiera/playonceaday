extends SceneTree
## Headless tests for Parking Jam rules, generator and validator.
## Run: godot --headless --path . -s tests/test_parking_jam_generator.gd

const Gen := preload("res://games/parking_jam/parking_jam_generator.gd")
const Validator := preload("res://games/parking_jam/parking_jam_validator.gd")
const Rules := preload("res://games/parking_jam/parking_jam_rules.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const PALETTE_SIZE := 6
const EXPECTED := {
	1: {"rows": 6, "cols": 6, "vehicles": 4, "buses": 0, "obstacles": 2},
	2: {"rows": 6, "cols": 6, "vehicles": 6, "buses": 1, "obstacles": 3},
	3: {"rows": 7, "cols": 7, "vehicles": 9, "buses": 2, "obstacles": 4},
	4: {"rows": 8, "cols": 8, "vehicles": 12, "buses": 3, "obstacles": 5},
	5: {"rows": 8, "cols": 8, "vehicles": 14, "buses": 4, "obstacles": 6},
	6: {"rows": 9, "cols": 9, "vehicles": 17, "buses": 5, "obstacles": 8},
}
const DENSITY_BOUNDS := {
	1: [0.20, 0.35],
	2: [0.35, 0.50],
	3: [0.40, 0.55],
	4: [0.40, 0.56],
	5: [0.50, 0.66],
	6: [0.50, 0.66],
}

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_rules()
	test_determinism()
	test_invariants()
	test_rejects_bad_levels()
	test_sweep()
	test_daily()
	print("\n%d checks, %d failures, %d ms" % [_checks, _failures, Time.get_ticks_msec() - t0])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func test_rules() -> void:
	print("== parking jam rules ==")
	var v := {"id": 0, "row": 1, "col": 1, "dir": 1, "length": 2, "color": 0}
	var cells := Rules.vehicle_cells(v)
	check(cells.size() == 2, "car occupies 2 cells")
	check(cells[0] == Vector2i(1, 1) and cells[1] == Vector2i(2, 1), "east car cells")
	check(Rules.head_cell(v) == Vector2i(2, 1), "east car head cell")
	var ray := Rules.vehicle_ray(v, 4, 4)
	check(ray.size() == 1 and ray[0] == Vector2i(3, 1), "east car ray to border")
	var bus := {"id": 0, "row": 0, "col": 2, "dir": 2, "length": 3, "color": 0}
	var bus_cells := Rules.vehicle_cells(bus)
	check(bus_cells.size() == 3 and bus_cells[0] == Vector2i(2, 0) and bus_cells[1] == Vector2i(2, 1) and bus_cells[2] == Vector2i(2, 2), "south bus cells")
	check(Rules.head_cell(bus) == Vector2i(2, 2), "south bus head")
	var bus_ray := Rules.vehicle_ray(bus, 4, 4)
	check(bus_ray.size() == 1 and bus_ray[0] == Vector2i(2, 3), "south bus ray")
	check(Rules.vehicle_ray({"row": 0, "col": 0, "dir": 0, "length": 2}, 4, 4).is_empty(), "north edge head has empty ray")

	# 3x3 dependency: vehicle 0 (east) is blocked by vehicle 1 (north).
	var v0 := {"id": 0, "row": 1, "col": 0, "dir": 1, "length": 2, "color": 0}
	var v1 := {"id": 1, "row": 2, "col": 2, "dir": 0, "length": 2, "color": 1}
	var vehicles := [v0, v1]
	var grid := Rules.build_grid(3, 3, [], vehicles)
	check(not Rules.ray_clear(v0, 3, 3, grid), "vehicle blocked by vehicle ahead")
	check(Rules.ray_clear(v1, 3, 3, grid), "vehicle with clear ray to border is free")
	check(Rules.vehicle_blocker(v0, 3, 3, grid) == Vector2i(2, 1), "blocker cell reported")
	check(Rules.solve(3, 3, [], vehicles) == [1, 0], "greedy solution order")
	check(Rules.replay(3, 3, [], vehicles, [1, 0]), "replay valid order")
	check(not Rules.replay(3, 3, [], vehicles, [0, 1]), "replay rejects blocked first move")
	Rules.clear_vehicle(v1, 3, 3, grid)
	check(Rules.ray_clear(v0, 3, 3, grid), "removing blocker frees the lane")

	# Obstacles permanently block a lane.
	var obstacle_grid := Rules.build_grid(3, 3, [[0, 2]], [{"id": 0, "row": 0, "col": 0, "dir": 1, "length": 2, "color": 0}])
	var solo := [{"id": 0, "row": 0, "col": 0, "dir": 1, "length": 2, "color": 0}]
	check(not Rules.ray_clear(solo[0], 3, 3, obstacle_grid), "obstacle blocks ray")
	check(not Rules.has_any_move(solo, [true], 3, 3, obstacle_grid), "no move with blocked solo vehicle")
	check(Rules.solve(3, 3, [[0, 2]], solo).is_empty(), "unsolvable board returns empty order")
	check(not Rules.replay(3, 3, [[0, 2]], solo, [0]), "replay rejects obstacle-blocked vehicle")
	check(not Rules.has_any_move(vehicles, [false, false], 3, 3, Rules.build_grid(3, 3, [], vehicles, [false, false])), "empty lot has no moves")

	# Constructed level: removing any legal move cannot break solvability (monotone).
	var lvl := Gen.generate(4242, 4)
	var level_order := Rules.solve(int(lvl["rows"]), int(lvl["cols"]), lvl["obstacles"], lvl["vehicles"])
	check(not level_order.is_empty() and level_order.size() == (lvl["vehicles"] as Array).size(), "greedy solve clears generated level")


func test_determinism() -> void:
	print("== parking jam determinism ==")
	for d in range(1, 7):
		for s in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(s, d)
			var b := Gen.generate(s, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [s, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== parking jam invariants ==")
	for d in range(1, 7):
		var lvl := Gen.generate(4242, d)
		var dp := Gen.difficulty_params(d)
		var exp: Dictionary = EXPECTED[d]
		check(str(lvl["game"]) == "parking_jam", "d=%d game id" % d)
		check(int(lvl["difficulty"]) == d and int(lvl["seed"]) == 4242, "d=%d seed/difficulty stored" % d)
		check(int(lvl["rows"]) == int(exp["rows"]) and int(lvl["cols"]) == int(exp["cols"]), "d=%d grid size matches config" % d)
		check(int(dp["vehicles"]) == int(exp["vehicles"]) and int(exp["vehicles"]) == (lvl["vehicles"] as Array).size(), "d=%d vehicle count" % d)
		check(int(dp["obstacles"]) == int(exp["obstacles"]) and int(exp["obstacles"]) == (lvl["obstacles"] as Array).size(), "d=%d obstacle count" % d)
		var vehicles: Array = lvl["vehicles"]
		var bus_count := 0
		var occupied_cells := 0
		for v in vehicles:
			check(int(v["length"]) == 2 or int(v["length"]) == 3, "d=%d length 2 or 3" % d)
			if int(v["length"]) == 3:
				bus_count += 1
			check(int(v["dir"]) >= 0 and int(v["dir"]) <= 3, "d=%d dir in range" % d)
			check(int(v["color"]) >= 0 and int(v["color"]) < PALETTE_SIZE, "d=%d color in palette" % d)
			occupied_cells += int(v["length"])
		occupied_cells += (lvl["obstacles"] as Array).size()
		check(bus_count == int(exp["buses"]), "d=%d bus count" % d)
		check(occupied_cells == int(exp["vehicles"]) * 2 + bus_count + int(exp["obstacles"]), "d=%d occupied cell count" % d)
		var res := Validator.validate(lvl)
		check(res["ok"], "d=%d valid: %s" % [d, str(res["errors"])])
		var parsed: Variant = JSON.parse_string(JSON.stringify(lvl))
		check(parsed is Dictionary and Validator.validate(parsed)["ok"], "d=%d valid after JSON roundtrip" % d)


func test_rejects_bad_levels() -> void:
	print("== parking jam validator rejects bad levels ==")
	var blocked_tiny := {
		"version": 1, "game": "parking_jam", "seed": 1, "difficulty": 1,
		"rows": 4, "cols": 4, "obstacles": [[3, 0]],
		"vehicles": [
			{"id": 0, "row": 1, "col": 0, "dir": 1, "length": 2, "color": 0},
			{"id": 1, "row": 0, "col": 2, "dir": 2, "length": 2, "color": 1},
		],
		"solution": [1, 0],
	}
	check(Validator.validate(blocked_tiny)["ok"], "hand-written tiny level valid")

	var reversed: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	reversed["solution"] = [0, 1]
	check(not Validator.validate(reversed)["ok"], "blocked first step rejected")

	var wrong_game: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	wrong_game["game"] = "sand_sort"
	check(not Validator.validate(wrong_game)["ok"], "wrong game id rejected")

	var missing_key: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	missing_key.erase("obstacles")
	check(not Validator.validate(missing_key)["ok"], "missing obstacles key rejected")

	var obstacles_not_array: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	obstacles_not_array["obstacles"] = "nope"
	check(not Validator.validate(obstacles_not_array)["ok"], "obstacles not an array rejected")

	var bad_obstacle_shape: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	bad_obstacle_shape["obstacles"] = [[1]]
	check(not Validator.validate(bad_obstacle_shape)["ok"], "malformed obstacle rejected")

	var obstacle_oob: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	obstacle_oob["obstacles"] = [[9, 0]]
	check(not Validator.validate(obstacle_oob)["ok"], "out-of-bounds obstacle rejected")

	var duplicate_obstacle: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	duplicate_obstacle["obstacles"] = [[3, 0], [3, 0]]
	check(not Validator.validate(duplicate_obstacle)["ok"], "duplicate obstacle rejected")

	var obstacle_overlap: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	obstacle_overlap["obstacles"] = [[1, 0]]
	check(not Validator.validate(obstacle_overlap)["ok"], "vehicle overlapping obstacle rejected")

	var vehicles_not_array: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	vehicles_not_array["vehicles"] = {}
	check(not Validator.validate(vehicles_not_array)["ok"], "vehicles not an array rejected")

	var empty_vehicles: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	empty_vehicles["vehicles"] = []
	empty_vehicles["solution"] = []
	check(not Validator.validate(empty_vehicles)["ok"], "empty board rejected")

	var vehicle_missing_key: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	(vehicle_missing_key["vehicles"] as Array)[0].erase("dir")
	check(not Validator.validate(vehicle_missing_key)["ok"], "vehicle missing dir rejected")

	var non_numeric: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	(non_numeric["vehicles"] as Array)[0]["dir"] = "east"
	check(not Validator.validate(non_numeric)["ok"], "non-numeric vehicle field rejected")

	var bad_dir: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	(bad_dir["vehicles"] as Array)[0]["dir"] = 7
	check(not Validator.validate(bad_dir)["ok"], "invalid direction rejected")

	var bad_length: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	(bad_length["vehicles"] as Array)[0]["length"] = 1
	check(not Validator.validate(bad_length)["ok"], "invalid vehicle length rejected")

	var vehicle_oob: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	(vehicle_oob["vehicles"] as Array)[0]["col"] = 3
	check(not Validator.validate(vehicle_oob)["ok"], "vehicle out of bounds rejected")

	var vehicle_overlap: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	var overlap_v1 = (vehicle_overlap["vehicles"] as Array)[1]
	overlap_v1["row"] = 1
	overlap_v1["col"] = 1
	overlap_v1["dir"] = 1
	check(not Validator.validate(vehicle_overlap)["ok"], "overlapping vehicles rejected")

	var duplicate_id: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	(duplicate_id["vehicles"] as Array)[1]["id"] = 0
	check(not Validator.validate(duplicate_id)["ok"], "duplicate vehicle id rejected")

	var bad_id: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	(bad_id["vehicles"] as Array)[1]["id"] = 5
	check(not Validator.validate(bad_id)["ok"], "out-of-range vehicle id rejected")

	var solution_not_array: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	solution_not_array["solution"] = "nope"
	check(not Validator.validate(solution_not_array)["ok"], "solution not an array rejected")

	var solution_non_numeric: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	(solution_non_numeric["solution"] as Array)[0] = [1]
	check(not Validator.validate(solution_non_numeric)["ok"], "non-numeric solution id rejected")

	var short_solution: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	(short_solution["solution"] as Array).pop_back()
	check(not Validator.validate(short_solution)["ok"], "short solution rejected")

	var duplicate_solution: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	duplicate_solution["solution"] = [1, 1]
	check(not Validator.validate(duplicate_solution)["ok"], "duplicate solution id rejected")

	var unknown_solution: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	unknown_solution["solution"] = [1, 9]
	check(not Validator.validate(unknown_solution)["ok"], "unknown solution id rejected")

	var blocked_by_obstacle: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	blocked_by_obstacle["obstacles"] = [[3, 0], [3, 2]]
	check(not Validator.validate(blocked_by_obstacle)["ok"], "obstacle-blocked solution rejected")

	var fractional_rows: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	fractional_rows["rows"] = 4.5
	check(not Validator.validate(fractional_rows)["ok"], "fractional rows rejected")

	var fractional_cols: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	fractional_cols["cols"] = 4.5
	check(not Validator.validate(fractional_cols)["ok"], "fractional cols rejected")

	var fractional_obstacle: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	fractional_obstacle["obstacles"] = [[3.5, 0]]
	check(not Validator.validate(fractional_obstacle)["ok"], "fractional obstacle coordinate rejected")

	var fractional_vehicle_fields := {
		"id": 0.5, "row": 1.5, "col": 0.5, "dir": 1.5, "length": 2.5, "color": 0.5,
	}
	for field in fractional_vehicle_fields:
		var fractional_vehicle: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
		(fractional_vehicle["vehicles"] as Array)[0][field] = fractional_vehicle_fields[field]
		check(not Validator.validate(fractional_vehicle)["ok"], "fractional vehicle %s rejected" % field)

	var fractional_solution: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	fractional_solution["solution"] = [1.5, 0]
	check(not Validator.validate(fractional_solution)["ok"], "fractional solution id rejected")

	var whole_floats: Dictionary = JSON.parse_string(JSON.stringify(blocked_tiny))
	whole_floats["rows"] = 4.0
	whole_floats["cols"] = 4.0
	whole_floats["obstacles"] = [[3.0, 0.0]]
	for field in fractional_vehicle_fields:
		(whole_floats["vehicles"] as Array)[0][field] = float((blocked_tiny["vehicles"] as Array)[0][field])
	whole_floats["solution"] = [1.0, 0.0]
	check(Validator.validate(whole_floats)["ok"], "whole-valued floats accepted")


func test_sweep() -> void:
	print("== parking jam sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var min_occ := 999.0
		var max_occ := 0.0
		var min_vehicles := 999
		var max_vehicles := 0
		var min_buses := 999
		var max_buses := 0
		var min_obstacles := 999
		var max_obstacles := 0
		var min_moves := 999
		var max_moves := 0
		var exp: Dictionary = EXPECTED[d]
		var bounds: Array = DENSITY_BOUNDS[d]
		for i in SEEDS_PER_DIFFICULTY:
			var seed_value: int = i * 7919 + d * 104729 + 1
			var lvl: Dictionary = Gen.generate(seed_value, d)
			var res := Validator.validate(lvl)
			if not res["ok"]:
				bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d errors=%s" % [seed_value, d, str(res["errors"])])
			var rows := int(lvl["rows"])
			var cols := int(lvl["cols"])
			var vehicles: Array = lvl["vehicles"]
			var obstacles: Array = lvl["obstacles"]
			min_vehicles = mini(min_vehicles, vehicles.size())
			max_vehicles = maxi(max_vehicles, vehicles.size())
			min_obstacles = mini(min_obstacles, obstacles.size())
			max_obstacles = maxi(max_obstacles, obstacles.size())
			var buses := 0
			var occupied := obstacles.size()
			for v in vehicles:
				var length := int(v["length"])
				occupied += length
				if length == 3:
					buses += 1
			min_buses = mini(min_buses, buses)
			max_buses = maxi(max_buses, buses)
			var density := float(occupied) / float(rows * cols)
			min_occ = minf(min_occ, density)
			max_occ = maxf(max_occ, density)
			var grid := Rules.build_grid(rows, cols, obstacles, vehicles)
			var alive: Array = []
			alive.resize(vehicles.size())
			alive.fill(true)
			var initial_moves := 0
			for id in vehicles.size():
				if Rules.is_vehicle_removable(id, vehicles, alive, rows, cols, grid):
					initial_moves += 1
			if initial_moves < 1:
				bad += 1
				printerr("  seed=%d d=%d has no initial move" % [seed_value, d])
			min_moves = mini(min_moves, initial_moves)
			max_moves = maxi(max_moves, initial_moves)
		check(bad == 0, "d=%d all %d seeds valid and movable (bad=%d)" % [d, SEEDS_PER_DIFFICULTY, bad])
		check(min_vehicles == int(exp["vehicles"]) and max_vehicles == int(exp["vehicles"]), "d=%d vehicle count fixed" % d)
		check(min_buses == int(exp["buses"]) and max_buses == int(exp["buses"]), "d=%d bus count fixed" % d)
		check(min_obstacles == int(exp["obstacles"]) and max_obstacles == int(exp["obstacles"]), "d=%d obstacle count fixed" % d)
		check(min_occ >= float(bounds[0]) and max_occ <= float(bounds[1]), "d=%d density %.3f..%.3f within bounds" % [d, min_occ, max_occ])
		check(min_moves >= 1 and max_moves <= int(exp["vehicles"]), "d=%d initial moves within range" % d)
		print("  d=%d  grid=%dx%d  vehicles=%d  buses=%d  obstacles=%d  density=%.3f..%.3f  moves=%d..%d  total=%d ms  invalid=%d" % [
			d, int(exp["rows"]), int(exp["cols"]), min_vehicles, min_buses, min_obstacles, min_occ, max_occ,
			min_moves, max_moves, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var cfg := Gen.load_config()
	var daily_d := int(cfg["daily_difficulty"])
	check(daily_d == 4, "daily difficulty is 4")
	var dp := Gen.difficulty_params(daily_d)
	print("== parking jam daily (50 dates, difficulty %d, grid %dx%d) ==" % [daily_d, int(dp["cols"]), int(dp["rows"])])
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value: int = Daily.for_date("parking_jam", dt)
		var lvl: Dictionary = Gen.generate(seed_value, daily_d)
		check(int(lvl["rows"]) == int(dp["rows"]) and int(lvl["cols"]) == int(dp["cols"]), "daily grid size (%s)" % dt)
		check((lvl["vehicles"] as Array).size() == int(dp["vehicles"]), "daily vehicle count (%s)" % dt)
		check(Validator.validate(lvl)["ok"], "daily parking jam level valid (%s)" % dt)
	print("  parking_jam seed 2026-12-28 = %d" % Daily.for_date("parking_jam", "2026-12-28"))
