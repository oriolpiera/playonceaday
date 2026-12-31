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
	# Face-on 2.5D relief tile: the glossy top face stays aligned to the grid,
	# while an extruded side wall below gives it thickness without skewing
	# the pixel picture.
	var gap := clampf(cell_size * 0.03, 1.6, 3.2)
	var face_size := cell_size - gap
	var half := face_size * 0.5
	var extrude := minf(cell_size * 0.05, gap * 0.85)
	var radius := face_size * 0.11
	var rect := Rect2(-half, -half, face_size, face_size)
	var body := color
	if not exposed:
		body = color.darkened(0.14).lerp(DIM_TINT, 0.10)
	body = body.lerp(Color.WHITE, clampf(_flash, 0.0, 1.0) * 0.65)

	# Subtle ground shadow below the tile.
	Draw.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, extrude + cell_size * 0.022), rect.size), radius, Color(0.02, 0.02, 0.12, 0.30), Color(0.02, 0.02, 0.12, 0.12), 8)
	# Extruded side wall: dark silhouette with a tinted body wall inside.
	var wall := Rect2(rect.position + Vector2(0.0, extrude), rect.size)
	Draw.gradient_round_rect(self, wall, radius, Draw.OUTLINE, Draw.OUTLINE_DEEP, 8)
	var wall_inset := maxf(1.0, cell_size * 0.010)
	var wall_inner := wall.grow(-wall_inset)
	Draw.gradient_round_rect(self, wall_inner, maxf(radius - wall_inset, 4.0), body.darkened(0.16), body.darkened(0.48), 8)
	# Dark outline + glossy top face.
	Draw.gradient_round_rect(self, rect, radius, Draw.OUTLINE, Draw.OUTLINE_DEEP, 8)
	var inset := maxf(1.2, cell_size * 0.015)
	var inner := rect.grow(-inset)
	var r_inner := maxf(radius - inset, 4.0)
	Draw.gradient_round_rect(self, inner, r_inner, body.lightened(0.20), body.darkened(0.16), 8)
	# Inner bevel rim.
	var bevel_inset := maxf(1.0, cell_size * 0.020)
	var bevel := inner.grow(-bevel_inset)
	if bevel.size.x > 4.0:
		var alpha := 0.20 if exposed else 0.06
		Draw.outline_round_rect(self, bevel, maxf(r_inner - bevel_inset, 3.0), Color(1, 1, 1, alpha), maxf(1.0, cell_size * 0.012))
	if exposed:
		# Top gloss capsule + specular dot + edge glint.
		var gw := inner.size.x * 0.54
		var gh := inner.size.y * 0.13
		var gx := inner.position.x + (inner.size.x - gw) * 0.5
		var gy := inner.position.y + inner.size.y * 0.10
		Draw.gradient_round_rect(self, Rect2(gx, gy, gw, gh), gh * 0.5, Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.05))
		draw_circle(Vector2(inner.position.x + inner.size.x * 0.18, inner.position.y + inner.size.y * 0.18), cell_size * 0.04, Color(1, 1, 1, 0.48))
		draw_line(
			Vector2(inner.position.x + inner.size.x * 0.30, inner.position.y + inner.size.y * 0.055),
			Vector2(inner.position.x + inner.size.x * 0.70, inner.position.y + inner.size.y * 0.055),
			Color(1, 1, 1, 0.28), maxf(1.0, cell_size * 0.010), true
		)
	else:
		draw_circle(Vector2(inner.position.x + inner.size.x * 0.20, inner.position.y + inner.size.y * 0.20), cell_size * 0.035, Color(1, 1, 1, 0.08))

	if hp > 1:
		var font := ThemeDB.fallback_font
		var fs := int(clampf(cell_size * 0.34, 9.0, 56.0))
		var text := str(hp)
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var pos := Vector2(-ts.x * 0.5, ts.y * 0.30)
		var outline := int(clampf(cell_size * 0.06, 2.0, 8.0))
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, Color(0.05, 0.07, 0.20, 0.85))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.96))
