class_name PixelShooterView
extends Node2D
## Round shooter ("pig") with a colour and an ammo number.

var color_hex := "#e74c3c"
var color := Color("#e74c3c")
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
	draw_circle(Vector2(2, 4), radius + 2.0, Color(0, 0, 0, 0.30))
	draw_circle(Vector2.ZERO, radius, Color("#0e141c"))
	draw_circle(Vector2.ZERO, radius - 4.0, color)
	draw_circle(Vector2(-radius * 0.32, -radius * 0.36), radius * 0.28, Color(1, 1, 1, 0.32))
	var font := ThemeDB.fallback_font
	var fs := int(clampf(radius * 1.05, 18.0, 50.0))
	var text := str(ammo)
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var baseline := Vector2(-ts.x * 0.5, ts.y * 0.32)
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color("#0e141c"))
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffffff"))
