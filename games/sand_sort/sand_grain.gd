class_name SandGrain
extends Node2D
## Glossy sand clump flying from the artwork into a bucket.

const Style := preload("res://scripts/ui/arcade_style.gd")

var color := Color.WHITE


func setup(hex: String) -> void:
	color = Color(hex)


func _draw() -> void:
	Style.fill_ellipse(self, Vector2(0.0, 3.0), Vector2(11.0, 8.0), Color(0.02, 0.02, 0.10, 0.28))
	Style.gradient_circle(self, Vector2.ZERO, 11.5, Style.OUTLINE, Style.OUTLINE_DEEP, 20)
	Style.gradient_circle(self, Vector2.ZERO, 8.5, color.lightened(0.30), color.darkened(0.25), 20)
	draw_circle(Vector2(-2.6, -3.0), 2.4, Color(1, 1, 1, 0.62))
