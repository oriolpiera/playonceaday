class_name BlockJamBoardView
extends Node2D
## Vector-drawn Block Jam board: recessed cell sockets and chunky fixed walls.

const Style := preload("res://scripts/ui/arcade_style.gd")

var width := 6
var height := 6
var cell_size := 100.0
var origin := Vector2.ZERO
var walls: Array = []


func setup(level: Dictionary, p_cell_size: float, p_origin: Vector2) -> void:
	width = int(level["width"])
	height = int(level["height"])
	cell_size = p_cell_size
	origin = p_origin
	walls = level["walls"]
	queue_redraw()


func cell_rect(x: int, y: int) -> Rect2:
	return Rect2(origin + Vector2(float(x), float(y)) * cell_size, Vector2(cell_size, cell_size))


func _draw() -> void:
	var board_rect := Rect2(origin, Vector2(float(width), float(height)) * cell_size)
	# Outer plate shadow and bevel.
	Style.gradient_round_rect(self, Rect2(board_rect.position + Vector2(0.0, 12.0), board_rect.size + Vector2(16.0, 16.0)), 38.0, Color(0.02, 0.02, 0.10, 0.44), Color(0.02, 0.02, 0.10, 0.26), 8)
	Style.gradient_round_rect(self, board_rect.grow(8.0), 36.0, Color("#3a4884"), Color("#1d2554"), 8)
	Style.outline_round_rect(self, board_rect.grow(8.0), 36.0, Color("#747fbe"), 4.0, 8)
	Style.gradient_round_rect(self, board_rect.grow(2.0), 28.0, Color("#141b42"), Color("#0d1334"), 8)
	Style.outline_round_rect(self, board_rect.grow(2.0), 28.0, Color("#070b24"), 3.0, 8)

	for y in height:
		for x in width:
			var r := cell_rect(x, y).grow(-3.0)
			var shade := Color("#222c60") if (x + y) % 2 == 0 else Color("#1e2757")
			var rad := maxf(cell_size * 0.17, 9.0)
			Style.gradient_round_rect(self, r, rad, shade.lightened(0.04), shade.darkened(0.20), 5)
			Style.outline_round_rect(self, r, rad, Color(1, 1, 1, 0.055), 1.5, 5)
			Style.gradient_round_rect(self, Rect2(r.position.x + r.size.x * 0.14, r.position.y + r.size.y * 0.08, r.size.x * 0.72, r.size.y * 0.12), 4.0, Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.0), 4)

	for w in walls:
		_draw_wall(cell_rect(int(w[0]), int(w[1])))


func _draw_wall(rect: Rect2) -> void:
	var r := rect.grow(-4.0)
	var rad := maxf(cell_size * 0.16, 8.0)
	Style.gradient_round_rect(self, Rect2(r.position + Vector2(0.0, cell_size * 0.05), r.size), rad, Color(0.02, 0.02, 0.10, 0.45), Color(0.02, 0.02, 0.10, 0.25), 6)
	Style.gradient_round_rect(self, r, rad, Style.OUTLINE, Style.OUTLINE_DEEP, 6)
	var inset := maxf(2.5, cell_size * 0.04)
	var inner := r.grow(-inset)
	var inner_rad := maxf(rad - inset, 4.0)
	Style.gradient_round_rect(self, inner, inner_rad, Color("#98a7d2"), Color("#4a5786"), 6)
	Style.outline_round_rect(self, inner, inner_rad, Color(1, 1, 1, 0.22), maxf(1.5, cell_size * 0.018), 6)
	Style.gradient_round_rect(self, Rect2(inner.position.x + inner.size.x * 0.14, inner.position.y + inner.size.y * 0.09, inner.size.x * 0.72, inner.size.y * 0.16), 4.0, Color(1, 1, 1, 0.20), Color(1, 1, 1, 0.0), 4)
	# Rivets in the corners.
	var off := inner.size * 0.20
	var rivet_r := maxf(2.5, cell_size * 0.045)
	for corner in [inner.position + off, Vector2(inner.end.x - off.x, inner.position.y + off.y), inner.end - off, Vector2(inner.position.x + off.x, inner.end.y - off.y)]:
		draw_circle(corner, rivet_r, Color(0.08, 0.11, 0.25, 0.72))
		draw_circle(corner + Vector2(-rivet_r * 0.25, -rivet_r * 0.25), rivet_r * 0.42, Color(1, 1, 1, 0.35))
	# Diagonal strut.
	draw_line(inner.position + inner.size * 0.30, inner.position + inner.size * 0.70, Color(0.07, 0.10, 0.22, 0.35), maxf(2.0, cell_size * 0.03), true)
