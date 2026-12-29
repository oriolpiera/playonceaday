class_name NonogramBoardView
extends Node2D
## Painted tray + grid backing behind the Nonogram cells and clue chips.

const Style := preload("res://scripts/ui/arcade_style.gd")

var tray_rect := Rect2()
var grid_rect := Rect2()


func setup(p_tray_rect: Rect2, p_grid_rect: Rect2) -> void:
	tray_rect = p_tray_rect
	grid_rect = p_grid_rect
	queue_redraw()


func _draw() -> void:
	if tray_rect.size.x > 0.0 and tray_rect.size.y > 0.0:
		Style.glossy_tray(self, tray_rect, 44.0)
	if grid_rect.size.x > 0.0 and grid_rect.size.y > 0.0:
		Style.gradient_round_rect(self, grid_rect.grow(4.0), 24.0, Color("#0d1234"), Color("#171f4a"), 8)
		Style.outline_round_rect(self, grid_rect.grow(4.0), 24.0, Color("#3c4d8c"), 3.0, 8)
