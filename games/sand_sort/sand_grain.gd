class_name SandGrain
extends Node2D
## A single falling sand pixel grain.

var color := Color.WHITE
var size_px := 6.0


func setup(grain_color: Color, grain_size: float = 6.0) -> void:
	color = grain_color
	size_px = grain_size
	queue_redraw()


func _draw() -> void:
	var half := size_px * 0.5
	draw_rect(Rect2(-half, -half, size_px, size_px), color)
	# Tiny top-left highlight pixel for a granular sparkle.
	draw_rect(Rect2(-half, -half, maxf(1.0, size_px * 0.42), maxf(1.0, size_px * 0.34)), color.lightened(0.40))
