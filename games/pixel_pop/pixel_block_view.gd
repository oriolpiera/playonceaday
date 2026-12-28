class_name PixelBlockView
extends Node2D
## One pixel cube of the picture, drawn as a glossy beveled gem.
## Exposed cubes are bright and shiny, shielded inner ones are dimmed.

const Draw := preload("res://scripts/ui/arcade_style.gd")
const DIM_TINT := Color("#283064")

var color_hex := "#ff4fa3"
var color := Color("#ff4fa3")
var cell_size := 140.0
var hp := 1
var exposed := true
var alive := true
var _flash := 0.0


func setup(hex: String, hp_value: int, size: float) -> void:
	color_hex = hex
	color = Color(hex)
	hp = hp_value
	cell_size = size
	queue_redraw()


func set_exposed(v: bool) -> void:
	if exposed == v:
		return
	exposed = v
	queue_redraw()


func apply_hit(new_hp: int, destroyed: bool) -> void:
	if destroyed:
		alive = false
		hp = 0
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.16, 1.16), 0.05)
		tw.tween_property(self, "scale", Vector2.ZERO, 0.12).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: visible = false)
		queue_redraw()
	else:
		hp = new_hp
		_flash = 1.0
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(0.9, 0.9), 0.04)
		tw.tween_property(self, "scale", Vector2.ONE, 0.08)
		tw.tween_method(_set_flash, 1.0, 0.0, 0.15)
		queue_redraw()


func _set_flash(v: float) -> void:
	_flash = v
	queue_redraw()


func _draw() -> void:
	var half := cell_size * 0.5 - 3.0
	var radius := cell_size * 0.20
	var rect := Rect2(-half, -half, half * 2.0, half * 2.0)
	var body := color
	if not exposed:
		body = color.darkened(0.46).lerp(DIM_TINT, 0.15)
	body = body.lerp(Color.WHITE, clampf(_flash, 0.0, 1.0) * 0.65)

	# Drop shadow.
	Draw.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, cell_size * 0.055), rect.size), radius, Color(0.02, 0.03, 0.12, 0.42), Color(0.02, 0.03, 0.12, 0.28))
	# Dark outline.
	Draw.gradient_round_rect(self, rect, radius, body.darkened(0.64), body.darkened(0.64))
	# Glossy gradient face.
	var inset := maxf(2.0, cell_size * 0.045)
	var inner := rect.grow(-inset)
	var r_inner := maxf(radius - inset, 4.0)
	Draw.gradient_round_rect(self, inner, r_inner, body.lightened(0.20), body.darkened(0.20))
	# Inner bevel rim.
	var bevel_inset := maxf(2.0, cell_size * 0.055)
	var bevel := inner.grow(-bevel_inset)
	if bevel.size.x > 4.0:
		var alpha := 0.22 if exposed else 0.07
		Draw.outline_round_rect(self, bevel, maxf(r_inner - bevel_inset, 3.0), Color(1, 1, 1, alpha), maxf(1.5, cell_size * 0.018))
	if exposed:
		# Top gloss capsule + specular dot.
		var gw := inner.size.x * 0.56
		var gh := inner.size.y * 0.16
		var gx := inner.position.x + (inner.size.x - gw) * 0.5
		var gy := inner.position.y + inner.size.y * 0.10
		Draw.gradient_round_rect(self, Rect2(gx, gy, gw, gh), gh * 0.5, Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.08))
		draw_circle(Vector2(inner.position.x + inner.size.x * 0.18, inner.position.y + inner.size.y * 0.18), cell_size * 0.05, Color(1, 1, 1, 0.56))
	else:
		draw_circle(Vector2(inner.position.x + inner.size.x * 0.20, inner.position.y + inner.size.y * 0.20), cell_size * 0.045, Color(1, 1, 1, 0.10))

	if hp > 1:
		var font := ThemeDB.fallback_font
		var fs := int(cell_size * 0.36)
		var text := str(hp)
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var pos := Vector2(-ts.x * 0.5, ts.y * 0.30)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.05, 0.07, 0.20, 0.85))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.96))
