class_name NonogramGridLines
extends Node2D
## Vector grid lines drawn over the cells, with thicker 5-cell group dividers.

const Style := preload("res://scripts/ui/arcade_style.gd")

var origin := Vector2.ZERO
var cell_size := 100.0
var size_n := 5


func setup(p_origin: Vector2, p_cell_size: float, p_size: int) -> void:
	origin = p_origin
	cell_size = p_cell_size
	size_n = p_size
	queue_redraw()


func _draw() -> void:
	var total := cell_size * float(size_n)
	for i in size_n + 1:
		var thick := 3.0 if (i % 5 == 0 or i == size_n) else 1.5
		var col := Color(0.75, 0.83, 1.0, 0.30 if thick > 2.0 else 0.14)
		draw_line(origin + Vector2(float(i) * cell_size, 0.0), origin + Vector2(float(i) * cell_size, total), col, thick, true)
		draw_line(origin + Vector2(0.0, float(i) * cell_size), origin + Vector2(total, float(i) * cell_size), col, thick, true)
	var grid_rect := Rect2(origin, Vector2(total, total))
	Style.outline_round_rect(self, grid_rect.grow(2.0), 18.0, Color(0.58, 0.70, 1.0, 0.55), 4.0, 8)
