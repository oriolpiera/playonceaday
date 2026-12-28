class_name PixelBolt
extends Node2D
## Tiny projectile drawn while a shooter fires at a pixel.

var color := Color.WHITE


func setup(hex: String) -> void:
	color = Color(hex)


func _draw() -> void:
	draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.35))
	draw_circle(Vector2.ZERO, 7.0, color)
