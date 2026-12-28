class_name BoltBoxView
extends Node2D
## Glossy colour box in the tray (slots stacked vertically).

const Style := preload("res://scripts/ui/arcade_style.gd")

var color_hex := ""
var box_color := Color("#ff5d73")
var capacity := 3
var filled := 0
var box_size := Vector2(150, 330)
var slot_r := 40.0
var _slot_step := 90.0
var _slots_top := 60.0
var _slots_x := 75.0
var _pulse_tween: Tween


func setup(hex: String, cap: int, size: Vector2) -> void:
	color_hex = hex
	box_color = Color(hex)
	capacity = cap
	box_size = size
	_compute_slots()


func _compute_slots() -> void:
	var pad_y := 16.0
	var gap := 10.0
	var avail := box_size.y - pad_y * 2.0 - gap * float(capacity - 1)
	slot_r = minf((box_size.x - 28.0) * 0.5, avail / (2.0 * capacity))
	slot_r = minf(slot_r, 44.0)
	_slot_step = 2.0 * slot_r + gap
	var total := capacity * 2.0 * slot_r + (capacity - 1) * gap
	_slots_top = (box_size.y - total) * 0.5 + slot_r
	_slots_x = box_size.x * 0.5


func _draw() -> void:
	var is_full := filled >= capacity
	var rect := Rect2(Vector2.ZERO, box_size)
	# Drop shadow + dark rim.
	Style.gradient_round_rect(self, Rect2(Vector2(0.0, 7.0), box_size), 24.0, Color(0.02, 0.02, 0.12, 0.40), Color(0.02, 0.02, 0.12, 0.24), 8)
	Style.gradient_round_rect(self, rect, 24.0, Style.OUTLINE, Style.OUTLINE_DEEP, 8)
	# Glossy tray body.
	var inner := rect.grow(-4.0)
	Style.gradient_round_rect(self, inner, 21.0, Color("#2a366d"), Color("#141a44"), 8)
	# Colour ring: bright and thick when the box is ready/full.
	var ring_col := box_color.lightened(0.10) if is_full else box_color.darkened(0.05)
	if is_full:
		Style.outline_round_rect(self, rect.grow(3.0), 26.0, Color(box_color.lightened(0.2), 0.32), 8.0, 8)
	Style.outline_round_rect(self, inner, 21.0, ring_col, 6.0 if is_full else 3.2, 8)
	# Inner bevel + top gloss.
	var bevel := inner.grow(-9.0)
	if bevel.size.x > 10.0 and bevel.size.y > 10.0:
		Style.outline_round_rect(self, bevel, 14.0, Color(1, 1, 1, 0.08), 2.0, 8)
	Style.gradient_round_rect(self, Rect2(inner.position.x + 14.0, inner.position.y + 6.0, inner.size.x - 28.0, 12.0), 6.0, Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0), 4)

	for i in capacity:
		var c := slot_center(i)
		if i < filled:
			Style.gradient_circle(self, c + Vector2(0.0, 3.0), slot_r + 2.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.20), 28)
			Style.gradient_circle(self, c, slot_r + 2.5, Style.OUTLINE, Style.OUTLINE_DEEP, 28)
			Style.gradient_circle(self, c, slot_r, box_color.lightened(0.30), box_color.darkened(0.28), 28)
			draw_circle(c + Vector2(-slot_r * 0.30, -slot_r * 0.34), slot_r * 0.18, Color(1, 1, 1, 0.58))
		else:
			Style.gradient_circle(self, c, slot_r, Color("#0d1334"), Color("#19224e"), 28)
			var rim := Color(0.34, 0.42, 0.78, 0.62) if i == filled else Color(0.20, 0.26, 0.55, 0.50)
			draw_arc(c, slot_r - 1.5, 0.0, TAU, 28, rim, 3.0, true)


func slot_center(i: int) -> Vector2:
	return Vector2(_slots_x, _slots_top + float(i) * _slot_step)


func get_slot_global(i: int) -> Vector2:
	return to_global(slot_center(i))


func set_filled(n: int) -> void:
	filled = clampi(n, 0, capacity)
	queue_redraw()
	_pop()


func _pop() -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(self, "scale", Vector2(1.06, 1.06), 0.07)
	_pulse_tween.tween_property(self, "scale", Vector2.ONE, 0.12)


func play_full() -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(self, "scale", Vector2(1.10, 1.10), 0.12)
	_pulse_tween.tween_property(self, "scale", Vector2.ONE, 0.22)
