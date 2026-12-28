class_name BoltBoxView
extends Node2D
## Visual for one colour box in the tray (slots stacked vertically).

var color_hex := ""
var box_color := Color("#e74c3c")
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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1e2632")
	sb.set_corner_radius_all(20)
	sb.border_color = box_color if is_full else box_color.lerp(Color("#1e2632"), 0.45)
	sb.set_border_width_all(6 if is_full else 3)
	draw_style_box(sb, Rect2(Vector2.ZERO, box_size))
	for i in capacity:
		var c := slot_center(i)
		if i < filled:
			draw_circle(c, slot_r, box_color.darkened(0.55))
			draw_circle(c, slot_r - 4.0, box_color)
			draw_circle(c + Vector2(-slot_r * 0.30, -slot_r * 0.32), slot_r * 0.28, Color(1, 1, 1, 0.35))
		elif i == filled:
			draw_circle(c, slot_r, Color("#0f141c"))
			draw_circle(c, slot_r - 5.0, Color("#151c26"))
		else:
			draw_circle(c, slot_r, Color("#0f141c"))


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
