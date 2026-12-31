class_name PixelBoardTray
extends Node2D
## Face-on 2.5D recessed tray that sits behind the pixel grid.

const Style := preload("res://scripts/ui/arcade_style.gd")

var panel_rect := Rect2()
var radius := 40.0
var depth := 14.0


func setup(rect: Rect2, p_radius: float) -> void:
	panel_rect = rect
	radius = p_radius
	queue_redraw()


func _draw() -> void:
	var r := panel_rect
	# Soft drop shadow under the whole slab.
	Style.gradient_round_rect(self, Rect2(r.position + Vector2(0.0, depth + 10.0), r.size), radius, Color(0.02, 0.02, 0.10, 0.38), Color(0.02, 0.02, 0.10, 0.16), 10)
	# Extruded slab side.
	var side := Rect2(r.position + Vector2(0.0, depth), r.size)
	Style.gradient_round_rect(self, side, radius, Style.OUTLINE, Style.OUTLINE_DEEP, 10)
	# Top plate with bevel rim.
	Style.gradient_round_rect(self, r, radius, Color("#222e63"), Color("#111837"), 10)
	Style.outline_round_rect(self, r, radius, Color("#5266a8"), 3.0, 10)
	var lip := r.grow(-5.0)
	Style.outline_round_rect(self, lip, maxf(radius - 5.0, 8.0), Color(1.0, 1.0, 1.0, 0.10), 2.0, 10)
	# Recessed inner well for the pixel tiles.
	var well := r.grow(-12.0)
	Style.gradient_round_rect(self, well, maxf(radius - 10.0, 8.0), Color("#0b1130"), Color("#18214d"), 10)
	Style.outline_round_rect(self, well, maxf(radius - 10.0, 8.0), Color(0.03, 0.04, 0.12, 0.55), 3.0, 10)
	# Inner bottom lip catches a little light for depth.
	Style.outline_round_rect(self, well.grow(2.0), maxf(radius - 8.0, 8.0), Color(0.45, 0.56, 0.95, 0.16), 2.0, 10)
