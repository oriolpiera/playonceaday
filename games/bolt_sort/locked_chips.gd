class_name BoltLockedChips
extends Node2D
## Row of small locked-colour chips above the tray, showing the unlock queue.

const Style := preload("res://scripts/ui/arcade_style.gd")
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
		var col := Color(colors[i])
		var dim := col.darkened(0.12)
		Style.fill_ellipse(self, c + Vector2(0.0, RADIUS * 0.68), Vector2(RADIUS * 0.9, RADIUS * 0.30), Color(0.02, 0.02, 0.10, 0.28))
		Style.gradient_circle(self, c, RADIUS + 2.5, Style.OUTLINE, Style.OUTLINE_DEEP, 24)
		Style.gradient_circle(self, c, RADIUS, dim.lightened(0.22), dim.darkened(0.24), 24)
		draw_arc(c, RADIUS - 3.5, 0.0, TAU, 24, Color(dim.lightened(0.35), 0.65), 3.0, true)
		draw_circle(c + Vector2(-RADIUS * 0.32, -RADIUS * 0.36), RADIUS * 0.16, Color(1, 1, 1, 0.42))
		if colors[i] == _pulse_color and _pulse > 0.001:
			draw_arc(c, RADIUS + 6.0 * _pulse, 0.0, TAU, 24, Color(1, 1, 1, 0.6 * _pulse), 4.0, true)
