class_name SandGrain
extends Node2D
## Little sand clump flying from the artwork into a bucket.

var color := Color.WHITE


func setup(hex: String) -> void:
	color = Color(hex)


func _draw() -> void:
	draw_circle(Vector2.ZERO, 11.0, Color(0, 0, 0, 0.25))
	draw_circle(Vector2.ZERO, 8.0, color)
