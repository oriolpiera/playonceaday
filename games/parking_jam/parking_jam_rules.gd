class_name ParkingJamRules
extends RefCounted
## Pure rules for Parking Jam.
## A grid parking lot holds fixed obstacles and vehicles that occupy 1x2 (car)
## or 1x3 (bus) cells along a fixed cardinal facing:
##   0 = north (up), 1 = east (right), 2 = south (down), 3 = west (left).
## A vehicle can drive off the board when every cell strictly ahead of its head
## up to and including the lot border is free of vehicles and obstacles.
## Cells are Vector2i(col, row); flattened grids are indexed row * cols + col.
## Tapping a vehicle only clears its cells, so availability is monotone: a
## solvable board can never be made unsolvable by a legal exit.

const DIR_COUNT := 4
const DR := [-1, 0, 1, 0]
const DC := [0, 1, 0, -1]
const EMPTY := -1
const OBSTACLE := -2


static func in_bounds(row: int, col: int, rows: int, cols: int) -> bool:
	return row >= 0 and row < rows and col >= 0 and col < cols


static func cell_index(cell: Vector2i, cols: int) -> int:
	return cell.y * cols + cell.x


static func dir_screen(dir: int) -> Vector2i:
	return Vector2i(DC[dir], DR[dir])


## Cells occupied by a vehicle: from its rear anchor along dir for length cells.
static func vehicle_cells(vehicle: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dir := int(vehicle["dir"])
	var dr: int = DR[dir]
	var dc: int = DC[dir]
	var row := int(vehicle["row"])
	var col := int(vehicle["col"])
	for i in int(vehicle["length"]):
		out.append(Vector2i(col + dc * i, row + dr * i))
	return out


static func head_cell(vehicle: Dictionary) -> Vector2i:
	var dir := int(vehicle["dir"])
	var step := int(vehicle["length"]) - 1
	return Vector2i(int(vehicle["col"]) + DC[dir] * step, int(vehicle["row"]) + DR[dir] * step)


## Cells strictly ahead of the head up to (and including) the lot border.
static func vehicle_ray(vehicle: Dictionary, rows: int, cols: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dir := int(vehicle["dir"])
	var dr: int = DR[dir]
	var dc: int = DC[dir]
	var head := head_cell(vehicle)
	var row: int = head.y + dr
	var col: int = head.x + dc
	while in_bounds(row, col, rows, cols):
		out.append(Vector2i(col, row))
		row += dr
		col += dc
	return out


## Builds a flattened occupancy grid: EMPTY, OBSTACLE (-2), or present vehicle id.
## alive may be empty (all vehicles present) or a per-vehicle bool array.
static func build_grid(rows: int, cols: int, obstacles: Array, vehicles: Array, alive: Array = []) -> Array:
	var grid: Array = []
	grid.resize(rows * cols)
	grid.fill(EMPTY)
	for entry in obstacles:
		var r := int(entry[0])
		var c := int(entry[1])
		if in_bounds(r, c, rows, cols):
			grid[r * cols + c] = OBSTACLE
	for id in vehicles.size():
		if not alive.is_empty() and (id >= alive.size() or not bool(alive[id])):
			continue
		for cell in vehicle_cells(vehicles[id]):
			if in_bounds(cell.y, cell.x, rows, cols):
				grid[cell.y * cols + cell.x] = id
	return grid


static func ray_clear(vehicle: Dictionary, rows: int, cols: int, grid: Array) -> bool:
	for cell in vehicle_ray(vehicle, rows, cols):
		if int(grid[cell.y * cols + cell.x]) != EMPTY:
			return false
	return true


static func vehicle_blocker(vehicle: Dictionary, rows: int, cols: int, grid: Array) -> Vector2i:
	for cell in vehicle_ray(vehicle, rows, cols):
		if int(grid[cell.y * cols + cell.x]) != EMPTY:
			return cell
	return Vector2i(-1, -1)


static func is_vehicle_removable(id: int, vehicles: Array, alive: Array, rows: int, cols: int, grid: Array) -> bool:
	if id < 0 or id >= vehicles.size():
		return false
	if id >= alive.size() or not bool(alive[id]):
		return false
	return ray_clear(vehicles[id], rows, cols, grid)


static func clear_vehicle(vehicle: Dictionary, rows: int, cols: int, grid: Array) -> void:
	for cell in vehicle_cells(vehicle):
		if in_bounds(cell.y, cell.x, rows, cols):
			grid[cell.y * cols + cell.x] = EMPTY


static func has_any_move(vehicles: Array, alive: Array, rows: int, cols: int, grid: Array) -> bool:
	for id in vehicles.size():
		if is_vehicle_removable(id, vehicles, alive, rows, cols, grid):
			return true
	return false


## Greedy removability check. Because removals only free cells, greedy clears
## every vehicle iff the board is solvable. Returns the removal order, or []
## when no solution exists (or there are no vehicles).
static func solve(rows: int, cols: int, obstacles: Array, vehicles: Array) -> Array:
	var alive: Array = []
	alive.resize(vehicles.size())
	alive.fill(true)
	var grid := build_grid(rows, cols, obstacles, vehicles, alive)
	var order: Array = []
	var remaining := vehicles.size()
	while remaining > 0:
		var found := -1
		for id in vehicles.size():
			if is_vehicle_removable(id, vehicles, alive, rows, cols, grid):
				found = id
				break
		if found < 0:
			return []
		alive[found] = false
		clear_vehicle(vehicles[found], rows, cols, grid)
		order.append(found)
		remaining -= 1
	return order


## Replays an exit order and verifies every step is legal and clears the lot.
static func replay(rows: int, cols: int, obstacles: Array, vehicles: Array, order: Array) -> bool:
	if order.size() != vehicles.size():
		return false
	var alive: Array = []
	alive.resize(vehicles.size())
	alive.fill(true)
	var grid := build_grid(rows, cols, obstacles, vehicles, alive)
	var seen := {}
	for raw_id in order:
		var id := int(raw_id)
		if id < 0 or id >= vehicles.size() or seen.has(id):
			return false
		seen[id] = true
		if not is_vehicle_removable(id, vehicles, alive, rows, cols, grid):
			return false
		alive[id] = false
		clear_vehicle(vehicles[id], rows, cols, grid)
	for id in vehicles.size():
		if bool(alive[id]):
			return false
	return true
