class_name SandBlockView
extends Node2D
## One sand block in the layered artwork.

var color_hex := "#e05a4f"
var color := Color("#e05a4f")
var block_size := 100.0


func setup(hex: String, size: float) -> void:
	color_hex = hex
	color = Color(hex)
	block_size = size
	queue_redraw()


func _draw() -> void:
	var half := block_size * 0.5 - 3.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = color.lightened(0.22)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(block_size * 0.12))
	draw_style_box(sb, Rect2(-half, -half, half * 2.0, half * 2.0))
	# sandy texture specks
	draw_circle(Vector2(-half * 0.42, -half * 0.34), block_size * 0.035, Color(1, 1, 1, 0.25))
	draw_circle(Vector2(half * 0.30, -half * 0.12), block_size * 0.028, Color(0, 0, 0, 0.12))
	draw_circle(Vector2(-half * 0.12, half * 0.32), block_size * 0.03, Color(1, 1, 1, 0.16))
