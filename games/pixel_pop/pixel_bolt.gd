class_name PixelBolt
extends Node2D
## Tiny glossy projectile drawn while a shooter fires at a pixel.

const Draw := preload("res://scripts/ui/arcade_style.gd")

var color := Color.WHITE


func setup(hex: String) -> void:
	color = Color(hex)


func _draw() -> void:
	Draw.gradient_circle(self, Vector2(0.0, 2.0), 12.0, Color(0.02, 0.02, 0.10, 0.35), Color(0.02, 0.02, 0.10, 0.25), 24)
	Draw.gradient_circle(self, Vector2.ZERO, 10.5, Color("#12173c"), Color("#0d1232"), 24)
	Draw.gradient_circle(self, Vector2.ZERO, 8.0, color.lightened(0.28), color.darkened(0.22), 24)
	draw_circle(Vector2(-2.6, -3.0), 2.4, Color(1, 1, 1, 0.60))
