class_name WaterStreamView
extends Node2D
## Glossy liquid stream arc drawn between two bottle mouths during a pour.

const Style := preload("res://scripts/ui/arcade_style.gd")

var color := Color("#3d9bff")
var from_pos := Vector2.ZERO
var to_pos := Vector2.ZERO
var thickness := 20.0
var progress := 1.0:
	set(value):
		progress = value
		queue_redraw()


func setup(hex: String, p_from: Vector2, p_to: Vector2, p_thickness: float = 20.0) -> void:
	color = Color(hex)
	from_pos = p_from
	to_pos = p_to
	thickness = p_thickness
	progress = 1.0
	queue_redraw()


func _draw() -> void:
	var t_end := clampf(progress, 0.0, 1.0)
	if t_end <= 0.001:
		return
	var mid := (from_pos + to_pos) * 0.5
	var arc_lift := 110.0 + absf(from_pos.x - to_pos.x) * 0.10
	var ctrl := Vector2(mid.x, minf(from_pos.y, to_pos.y) - arc_lift)
	var steps := 22
	var pts := PackedVector2Array()
	for i in steps + 1:
		var t := t_end * float(i) / float(steps)
		var inv := 1.0 - t
		var p := from_pos * (inv * inv) + ctrl * (2.0 * inv * t) + to_pos * (t * t)
		pts.append(p)
	if pts.size() < 2:
		return
	draw_polyline(pts, Style.OUTLINE, thickness + 9.0, true)
	draw_polyline(pts, color, thickness, true)
	draw_polyline(pts, color.lightened(0.38), thickness * 0.40, true)
	if t_end < 0.995:
		var tip := pts[pts.size() - 1]
		draw_circle(tip, thickness * 0.56, color.lightened(0.28))
		draw_circle(tip - Vector2(thickness * 0.18, thickness * 0.18), thickness * 0.22, Color(1, 1, 1, 0.45))
	# Small splash droplets near the target mouth.
	if t_end > 0.75:
		var alpha := (t_end - 0.75) / 0.25
		for i in 3:
			var ang := -PI * 0.5 + (float(i) - 1.0) * 0.6
			var off := Vector2(cos(ang), sin(ang)) * (thickness * 1.5 + float(i) * 4.0)
			draw_circle(to_pos + off, thickness * 0.20, Color(color.lightened(0.35), 0.55 * alpha))
