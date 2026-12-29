class_name ParkingLotView
extends Node2D
## Vector-drawn top-down parking lot: asphalt board, bay lines, curb/gate marks,
## fixed cone obstacles, persistent tire marks and blocker flash. Geometry lives
## here; vehicle nodes are added as children and drawn above the lot.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Rules := preload("res://games/parking_jam/parking_jam_rules.gd")

const ASPHALT_TOP := Color("#2d365e")
const ASPHALT_BOTTOM := Color("#1a2142")
const BAY_LINE := Color(1.0, 1.0, 1.0, 0.10)
const CURB_TOP := Color("#c7d4f2")
const CURB_BOTTOM := Color("#7d8fbd")
const GATE_COLOR := Color("#ffc531")

var rows := 6
var cols := 6
var cell_size := 100.0
var board_rect := Rect2()
var obstacles: Array = []
var tire_marks: Array = []
var flash_cell := Vector2i(-1, -1)
var flash_alpha := 0.0
var _flash_tween: Tween


func setup(p_rows: int, p_cols: int, p_obstacles: Array, center: Vector2, max_side: float) -> void:
	rows = p_rows
	cols = p_cols
	obstacles = p_obstacles
	cell_size = floor(minf(max_side / float(cols), max_side / float(rows)))
	var board_size := Vector2(cell_size * float(cols), cell_size * float(rows))
	board_rect = Rect2(center - board_size * 0.5, board_size)
	tire_marks.clear()
	flash_cell = Vector2i(-1, -1)
	flash_alpha = 0.0
	queue_redraw()


func cell_center(row: int, col: int) -> Vector2:
	return board_rect.position + Vector2((float(col) + 0.5) * cell_size, (float(row) + 0.5) * cell_size)


func cell_screen(cell: Vector2i) -> Vector2:
	return cell_center(cell.y, cell.x)


## Returns Vector2i(col, row), or Vector2i(-1, -1) when the point misses the lot.
func cell_at(pos: Vector2) -> Vector2i:
	if not board_rect.has_point(pos):
		return Vector2i(-1, -1)
	var col := clampi(int((pos.x - board_rect.position.x) / cell_size), 0, cols - 1)
	var row := clampi(int((pos.y - board_rect.position.y) / cell_size), 0, rows - 1)
	return Vector2i(col, row)


func vehicle_center(vehicle: Dictionary) -> Vector2:
	var cells := Rules.vehicle_cells(vehicle)
	var sum := Vector2.ZERO
	for cell in cells:
		sum += cell_screen(cell)
	return sum / float(maxi(cells.size(), 1))


func distance_to_exit(pos: Vector2, dir: Vector2) -> float:
	var best := INF
	if dir.x > 0.5:
		best = minf(best, (board_rect.end.x - pos.x) / dir.x)
	elif dir.x < -0.5:
		best = minf(best, (board_rect.position.x - pos.x) / dir.x)
	if dir.y > 0.5:
		best = minf(best, (board_rect.end.y - pos.y) / dir.y)
	elif dir.y < -0.5:
		best = minf(best, (board_rect.position.y - pos.y) / dir.y)
	if best == INF:
		return 0.0
	return maxf(best, 0.0)


func add_tire_marks(vehicle: Dictionary) -> void:
	var dir_i := int(vehicle["dir"])
	var dirv := Vector2(Rules.DC[dir_i], Rules.DR[dir_i])
	var perp := Vector2(-dirv.y, dirv.x)
	var center := vehicle_center(vehicle)
	var length_px := cell_size * float(int(vehicle["length"]))
	var rear := center - dirv * length_px * 0.5
	var end := center + dirv * distance_to_exit(center, dirv)
	var lateral := cell_size * 0.26
	for side in [-1.0, 1.0]:
		var offset := perp * lateral * float(side)
		tire_marks.append({"a": rear + offset, "b": end + offset})
	queue_redraw()


func flash_blocker(cell: Vector2i) -> void:
	flash_cell = cell
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_set_flash_alpha(1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash_alpha, 1.0, 0.0, 0.36).set_ease(Tween.EASE_OUT)


func _set_flash_alpha(v: float) -> void:
	flash_alpha = v
	queue_redraw()


func _draw() -> void:
	var board_size := board_rect.size
	var curb_rect := board_rect.grow(10.0)

	# Drop shadow, curb frame and asphalt slab.
	Style.gradient_round_rect(self, Rect2(board_rect.position + Vector2(0.0, 12.0), board_size), 34.0,
		Color(0.02, 0.02, 0.10, 0.40), Color(0.02, 0.02, 0.10, 0.26), 8)
	Style.gradient_round_rect(self, curb_rect, 38.0, CURB_TOP, CURB_BOTTOM, 8)
	Style.outline_round_rect(self, curb_rect, 38.0, Color("#141a45"), 5.0, 8)
	Style.gradient_round_rect(self, board_rect, 28.0, ASPHALT_TOP, ASPHALT_BOTTOM, 8)
	Style.outline_round_rect(self, board_rect, 28.0, Color("#101636"), 4.0, 8)

	# Subtle checker tint + parking bay lines.
	for row in rows:
		for col in cols:
			if (row + col) % 2 == 0:
				var cell_rect := Rect2(board_rect.position + Vector2(float(col) * cell_size, float(row) * cell_size),
					Vector2(cell_size, cell_size))
				draw_rect(cell_rect, Color(1, 1, 1, 0.018))
	for c in range(1, cols):
		var x := board_rect.position.x + float(c) * cell_size
		draw_line(Vector2(x, board_rect.position.y + 10.0), Vector2(x, board_rect.end.y - 10.0), BAY_LINE, 3.0, true)
	for r in range(1, rows):
		var y := board_rect.position.y + float(r) * cell_size
		draw_line(Vector2(board_rect.position.x + 10.0, y), Vector2(board_rect.end.x - 10.0, y), BAY_LINE, 3.0, true)

	# Tire marks left by vehicles that already drove out.
	for mark in tire_marks:
		var a: Vector2 = mark["a"]
		var b: Vector2 = mark["b"]
		draw_line(a, b, Color(0.02, 0.02, 0.05, 0.38), cell_size * 0.10, true)
		draw_line(a, b, Color(0.36, 0.40, 0.54, 0.16), cell_size * 0.035, true)

	# Exit gate chevrons on the curb.
	var mid_x := board_rect.position.x + board_size.x * 0.5
	var mid_y := board_rect.position.y + board_size.y * 0.5
	_draw_gate_chevron(Vector2(mid_x, board_rect.position.y - 4.0), Vector2(0, -1))
	_draw_gate_chevron(Vector2(mid_x, board_rect.end.y + 4.0), Vector2(0, 1))
	_draw_gate_chevron(Vector2(board_rect.position.x - 4.0, mid_y), Vector2(-1, 0))
	_draw_gate_chevron(Vector2(board_rect.end.x + 4.0, mid_y), Vector2(1, 0))

	# Fixed cone obstacles.
	for entry in obstacles:
		var pos := cell_center(int(entry[0]), int(entry[1]))
		_draw_cone(pos)

	# Blocker flash.
	if flash_alpha > 0.0 and flash_cell.x >= 0 and flash_cell.y >= 0:
		var rect := Rect2(
			board_rect.position + Vector2(float(flash_cell.x) * cell_size, float(flash_cell.y) * cell_size),
			Vector2(cell_size, cell_size)
		).grow(-4.0)
		Style.gradient_round_rect(self, rect, 14.0, Color(1.0, 0.28, 0.40, 0.26 * flash_alpha), Color(1.0, 0.28, 0.40, 0.12 * flash_alpha), 6)
		Style.outline_round_rect(self, rect, 14.0, Color(1.0, 0.38, 0.48, flash_alpha), 5.0, 6)


func _draw_gate_chevron(center: Vector2, dir: Vector2) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var tip := center + dir * 9.0
	var back := center - dir * 3.0
	draw_line(tip, back + perp * 10.0, GATE_COLOR, 5.0, true)
	draw_line(tip, back - perp * 10.0, GATE_COLOR, 5.0, true)


func _draw_cone(pos: Vector2) -> void:
	var radius := cell_size * 0.30
	Style.fill_ellipse(self, pos + Vector2(2.0, 5.0), Vector2(radius * 0.95, radius * 0.72), Color(0.01, 0.01, 0.06, 0.34))
	var base := Rect2(pos - Vector2(radius, radius) * 0.86, Vector2(radius, radius) * 1.72)
	Style.gradient_round_rect(self, base, radius * 0.36, Color("#ee7f22"), Color("#a64a0c"), 4)
	Style.outline_round_rect(self, base, radius * 0.36, Color("#3a1c08"), 2.5, 4)
	Style.gradient_circle(self, pos, radius * 0.76, Color("#ffa94d"), Color("#f06412"))
	var ring := Style.circle_points(pos, radius * 0.76)
	ring.append(ring[0])
	draw_polyline(ring, Color("#4a2208"), 2.5, true)
	var stripe := Style.circle_points(pos, radius * 0.50)
	stripe.append(stripe[0])
	draw_polyline(stripe, Color("#fff1dd"), radius * 0.22, true)
	Style.gradient_circle(self, pos, radius * 0.24, Color("#ffe0b8"), Color("#ffab55"))
