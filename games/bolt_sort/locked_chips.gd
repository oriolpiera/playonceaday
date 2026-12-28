class_name BoltLockedChips
extends Node2D
## Row of small locked-colour chips above the tray, showing the unlock queue.

const RADIUS := 20.0
const SPACING := 56.0

var colors: Array[String] = []
var _pulse_color := ""
var _pulse := 0.0


func set_colors(list: Array) -> void:
	colors.clear()
	for c in list:
		colors.append(str(c))
	queue_redraw()


func pulse(hex: String) -> void:
	_pulse_color = hex
	var tw := create_tween()
	tw.tween_method(_set_pulse, 0.0, 1.0, 0.12)
	tw.tween_method(_set_pulse, 1.0, 0.0, 0.45)


func _set_pulse(v: float) -> void:
	_pulse = v
	queue_redraw()


func _draw() -> void:
	if colors.is_empty():
		return
	var total := SPACING * float(colors.size() - 1)
	for i in colors.size():
		var c := Vector2(-total * 0.5 + float(i) * SPACING, 0.0)
		var dim := Color(colors[i]).darkened(0.30)
		draw_circle(c, RADIUS, Color("#0f141c"))
		draw_arc(c, RADIUS - 2.0, 0.0, TAU, 24, dim, 5.0, true)
		draw_circle(c, 4.0, dim)
		if colors[i] == _pulse_color and _pulse > 0.001:
			draw_arc(c, RADIUS + 6.0 * _pulse, 0.0, TAU, 24, Color(1, 1, 1, 0.6 * _pulse), 4.0, true)
