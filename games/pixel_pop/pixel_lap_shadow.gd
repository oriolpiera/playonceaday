extends Node2D
## Soft moving ground shadow for the lap shooter orb.

const Draw := preload("res://scripts/ui/arcade_style.gd")

var radius := 46.0


func setup(r: float) -> void:
	radius = r


func _draw() -> void:
	Draw.fill_ellipse(self, Vector2.ZERO, Vector2(radius * 1.02, radius * 0.34), Color(0.02, 0.02, 0.10, 0.18))
	Draw.fill_ellipse(self, Vector2.ZERO, Vector2(radius * 0.80, radius * 0.23), Color(0.02, 0.02, 0.10, 0.32))
