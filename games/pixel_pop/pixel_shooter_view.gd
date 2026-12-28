class_name PixelShooterView
extends Node2D
## Glossy blob shooter ("pig") with a colour and an ammo number.

const Draw := preload("res://scripts/ui/arcade_style.gd")
const OUTLINE := Color("#12173c")

var color_hex := "#ff4fa3"
var color := Color("#ff4fa3")
var ammo := 1
var radius := 44.0


func setup(hex: String, ammo_value: int, r: float) -> void:
	color_hex = hex
	color = Color(hex)
	ammo = ammo_value
	radius = r
	queue_redraw()


func set_ammo(v: int) -> void:
	ammo = v
	queue_redraw()


func _draw() -> void:
	var r := radius
	var outline_w := maxf(2.5, r * 0.075)
	# Ground shadow.
	Draw.fill_ellipse(self, Vector2(0.0, r * 0.94), Vector2(r * 0.94, r * 0.26), Color(0.02, 0.02, 0.10, 0.36))
	# Ears peeking behind the body.
	var ear_r := r * 0.30
	for sx in [-1.0, 1.0]:
		var ear_c := Vector2(sx * r * 0.52, -r * 0.78)
		Draw.gradient_circle(self, ear_c, ear_r + outline_w, OUTLINE, OUTLINE.darkened(0.15), 24)
		Draw.gradient_circle(self, ear_c, ear_r, color.lightened(0.16), color.darkened(0.16), 24)
	# Dark outline + body gradient.
	Draw.gradient_circle(self, Vector2.ZERO, r + outline_w, OUTLINE, OUTLINE.darkened(0.15))
	Draw.gradient_circle(self, Vector2.ZERO, r, color.lightened(0.26), color.darkened(0.24))
	# Bottom shade rim.
	draw_arc(Vector2.ZERO, r * 0.80, deg_to_rad(34.0), deg_to_rad(146.0), 24, Color(color.darkened(0.42), 0.55), r * 0.14, true)
	# Top-left gloss + glint.
	Draw.fill_ellipse(self, Vector2(-r * 0.28, -r * 0.42), Vector2(r * 0.36, r * 0.22), Color(1, 1, 1, 0.34))
	draw_circle(Vector2(-r * 0.44, -r * 0.50), maxf(1.5, r * 0.10), Color(1, 1, 1, 0.68))
	# Ammo number.
	var font := ThemeDB.fallback_font
	var fs := int(clampf(r * 1.06, 16.0, 58.0))
	var text := str(ammo)
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var baseline := Vector2(-ts.x * 0.5, ts.y * 0.32)
	var ow := maxf(4.0, r * 0.14)
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(ow), OUTLINE)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffffff"))
