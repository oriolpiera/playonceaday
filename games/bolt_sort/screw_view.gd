class_name BoltScrewView
extends Node2D
## Glossy dome screw. Tap detection lives in the game controller.

const Style := preload("res://scripts/ui/arcade_style.gd")
const DEFAULT_RADIUS := 24.0

var screw_id := ""
var plate_id := ""
var plate_z := 0
var color_hex := ""
var screw_color := Color("#ff5d73")
var radius := DEFAULT_RADIUS
var locked := false
var _shine := 0.0
var _shine_tween: Tween
var _shaking := false


func setup(s: Dictionary, z: int) -> void:
	screw_id = str(s["id"])
	plate_id = str(s["plate"])
	plate_z = z
	color_hex = str(s["color"])
	screw_color = Color(color_hex)
	var pos: Array = s["pos"]
	position = Vector2(float(pos[0]), float(pos[1]))
	z_index = z * 2 + 1


func _draw() -> void:
	# Ground shadow.
	Style.fill_ellipse(self, Vector2(2.0, radius * 0.42), Vector2(radius * 1.02, radius * 0.36), Color(0.02, 0.02, 0.10, 0.32))
	# Dark outline + glossy dome.
	Style.gradient_circle(self, Vector2.ZERO, radius + 3.0, Style.OUTLINE, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, Vector2.ZERO, radius, screw_color.lightened(0.28), screw_color.darkened(0.26))
	# Bottom shade rim.
	draw_arc(Vector2.ZERO, radius * 0.80, deg_to_rad(28.0), deg_to_rad(152.0), 20, Color(screw_color.darkened(0.45), 0.50), radius * 0.14, true)
	# Gloss + glint.
	Style.fill_ellipse(self, Vector2(-radius * 0.26, -radius * 0.42), Vector2(radius * 0.38, radius * 0.20), Color(1, 1, 1, 0.34))
	draw_circle(Vector2(-radius * 0.44, -radius * 0.48), radius * 0.10, Color(1, 1, 1, 0.65))
	# Recessed cross slot.
	var slot_col := screw_color.darkened(0.62)
	var slot_w := maxf(4.0, radius * 0.22)
	var a := Vector2(radius * 0.55, 0).rotated(deg_to_rad(28))
	var b := Vector2(radius * 0.55, 0).rotated(deg_to_rad(118))
	draw_line(-a, a, slot_col, slot_w, true)
	draw_line(-b, b, slot_col, slot_w, true)
	draw_line(-a + Vector2(1.0, 1.0), a + Vector2(1.0, 1.0), Color(1, 1, 1, 0.16), maxf(1.5, slot_w * 0.32), true)
	draw_line(-b + Vector2(1.0, 1.0), b + Vector2(1.0, 1.0), Color(1, 1, 1, 0.16), maxf(1.5, slot_w * 0.32), true)
	if _shine > 0.001:
		draw_arc(Vector2.ZERO, radius + 8.0, 0.0, TAU, 32, Color(1, 1, 1, 0.55 * _shine), 4.0, true)


func play_shine() -> void:
	if _shine_tween != null and _shine_tween.is_valid():
		_shine_tween.kill()
	_shine_tween = create_tween()
	_shine_tween.tween_method(_set_shine, 0.0, 1.0, 0.30)
	_shine_tween.tween_method(_set_shine, 1.0, 0.0, 0.60)


func _set_shine(v: float) -> void:
	_shine = v
	queue_redraw()


func shake() -> void:
	if locked or _shaking:
		return
	_shaking = true
	var base := position
	var tw := create_tween()
	for off in [Vector2(-7, 0), Vector2(7, 0), Vector2(-5, 0), Vector2(5, 0)]:
		tw.tween_property(self, "position", base + off, 0.035)
	tw.tween_property(self, "position", base, 0.035)
	tw.tween_callback(func() -> void: _shaking = false)
