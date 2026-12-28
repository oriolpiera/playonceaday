class_name SandBlockView
extends Node2D
## Glossy sand gem block in the layered artwork.

const Style := preload("res://scripts/ui/arcade_style.gd")

var color_hex := "#ff5d73"
var color := Color("#ff5d73")
var block_size := 100.0


func setup(hex: String, size: float) -> void:
	color_hex = hex
	color = Color(hex)
	block_size = size
	queue_redraw()


func _draw() -> void:
	var half := block_size * 0.5 - 3.0
	var radius := block_size * 0.18
	var rect := Rect2(-half, -half, half * 2.0, half * 2.0)
	# Drop shadow.
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, block_size * 0.055), rect.size), radius, Color(0.02, 0.03, 0.12, 0.42), Color(0.02, 0.03, 0.12, 0.28), 6)
	# Dark outline + glossy gradient face.
	Style.gradient_round_rect(self, rect, radius, Style.OUTLINE, Style.OUTLINE_DEEP, 6)
	var inset := maxf(2.0, block_size * 0.045)
	var inner := rect.grow(-inset)
	var r_inner := maxf(radius - inset, 4.0)
	Style.gradient_round_rect(self, inner, r_inner, color.lightened(0.20), color.darkened(0.20), 6)
	# Inner bevel rim.
	var bevel_inset := maxf(2.0, block_size * 0.055)
	var bevel := inner.grow(-bevel_inset)
	if bevel.size.x > 4.0:
		Style.outline_round_rect(self, bevel, maxf(r_inner - bevel_inset, 3.0), Color(1, 1, 1, 0.20), maxf(1.5, block_size * 0.018), 6)
	if block_size > 40.0:
		# Top gloss capsule + specular dot.
		var gw := inner.size.x * 0.56
		var gh := inner.size.y * 0.16
		Style.gradient_round_rect(self, Rect2(inner.position.x + (inner.size.x - gw) * 0.5, inner.position.y + inner.size.y * 0.10, gw, gh), gh * 0.5, Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.08), 4)
		draw_circle(Vector2(inner.position.x + inner.size.x * 0.18, inner.position.y + inner.size.y * 0.18), block_size * 0.05, Color(1, 1, 1, 0.56))
	# Sandy texture specks.
	draw_circle(Vector2(-half * 0.38, half * 0.22), block_size * 0.028, Color(1, 1, 1, 0.18))
	draw_circle(Vector2(half * 0.30, -half * 0.10), block_size * 0.024, Color(0, 0, 0, 0.12))
	draw_circle(Vector2(-half * 0.10, half * 0.34), block_size * 0.026, Color(1, 1, 1, 0.14))
