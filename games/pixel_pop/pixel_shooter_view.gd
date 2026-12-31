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
	# Ground shadow: two soft ellipses offset down-right for a 3D sphere read.
	Draw.fill_ellipse(self, Vector2(r * 0.10, r * 1.00), Vector2(r * 1.02, r * 0.34), Color(0.02, 0.02, 0.10, 0.20), 28)
	Draw.fill_ellipse(self, Vector2(r * 0.08, r * 0.94), Vector2(r * 0.86, r * 0.27), Color(0.02, 0.02, 0.10, 0.38), 28)
	# Ears peeking behind the orb, with inner shading.
	var ear_r := r * 0.30
	for sx in [-1.0, 1.0]:
		var ear_c := Vector2(sx * r * 0.52, -r * 0.78)
		Draw.gradient_circle(self, ear_c, ear_r + outline_w, OUTLINE, OUTLINE.darkened(0.15), 24)
		Draw.gradient_circle(self, ear_c, ear_r, color.lightened(0.20), color.darkened(0.24), 24)
		Draw.fill_ellipse(self, ear_c + Vector2(0.0, -ear_r * 0.04), Vector2(ear_r * 0.50, ear_r * 0.58), Color(color.darkened(0.34), 0.55), 20)
		draw_circle(ear_c + Vector2(-ear_r * 0.32, -ear_r * 0.36), ear_r * 0.20, Color(1, 1, 1, 0.42))
	# Dark outline + sphere body gradient.
	Draw.gradient_circle(self, Vector2.ZERO, r + outline_w, OUTLINE, OUTLINE.darkened(0.15))
	Draw.gradient_circle(self, Vector2.ZERO, r, color.lightened(0.24), color.darkened(0.38))
	# Core shadow crescent at the bottom and warm bounce light on the lower right.
	draw_arc(Vector2.ZERO, r * 0.80, deg_to_rad(24.0), deg_to_rad(156.0), 28, Color(color.darkened(0.50), 0.46), r * 0.18, true)
	draw_arc(Vector2.ZERO, r * 0.84, deg_to_rad(4.0), deg_to_rad(96.0), 24, Color(color.lightened(0.42), 0.36), r * 0.09, true)
	# Top-left rim light.
	draw_arc(Vector2.ZERO, r * 0.92, deg_to_rad(198.0), deg_to_rad(266.0), 20, Color(1, 1, 1, 0.32), maxf(1.5, r * 0.055), true)
	# Broad top-left gloss, specular highlight and secondary glint.
	Draw.fill_ellipse(self, Vector2(-r * 0.30, -r * 0.40), Vector2(r * 0.36, r * 0.22), Color(1, 1, 1, 0.26), 26)
	draw_circle(Vector2(-r * 0.42, -r * 0.50), r * 0.11, Color(1, 1, 1, 0.82))
	draw_circle(Vector2(-r * 0.25, -r * 0.58), r * 0.055, Color(1, 1, 1, 0.52))
	# Ammo number.
	var font := ThemeDB.fallback_font
	var fs := int(clampf(r * 1.06, 16.0, 58.0))
	var text := str(ammo)
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var baseline := Vector2(-ts.x * 0.5, ts.y * 0.32)
	var ow := maxf(4.0, r * 0.14)
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(ow), OUTLINE)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffffff"))
