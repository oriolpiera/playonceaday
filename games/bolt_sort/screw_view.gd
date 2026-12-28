class_name BoltScrewView
extends Node2D
## Visual for one screw. Tap detection lives in the game controller.

const DEFAULT_RADIUS := 24.0

var screw_id := ""
var plate_id := ""
var plate_z := 0
var color_hex := ""
var screw_color := Color("#e74c3c")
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
	draw_circle(Vector2(2, 4), radius + 2.0, Color(0, 0, 0, 0.30))
	draw_circle(Vector2.ZERO, radius + 2.0, Color("#1b222c"))
	draw_circle(Vector2.ZERO, radius, screw_color)
	draw_circle(Vector2(-radius * 0.28, -radius * 0.32), radius * 0.32, Color(1, 1, 1, 0.38))
	var slot_col := screw_color.darkened(0.55)
	var a := Vector2(radius * 0.55, 0).rotated(deg_to_rad(28))
	var b := Vector2(radius * 0.55, 0).rotated(deg_to_rad(118))
	draw_line(-a, a, slot_col, 5.0, true)
	draw_line(-b, b, slot_col, 5.0, true)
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
