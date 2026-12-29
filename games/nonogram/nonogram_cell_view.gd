class_name NonogramCellView
extends Node2D
## One glossy Nonogram cell: empty recess, filled gem or marked X.
## Supports fill pop, line-complete glow and picture-reveal colour sweep.

const Draw := preload("res://scripts/ui/arcade_style.gd")
const FILL_COLOR := Color("#4aa6ff")

var cell_size := 100.0
var state := 0
var _glow := 0.0
var _picture_color := Color("#ff4fa3")
var _reveal := 0.0


func setup(size: float) -> void:
	cell_size = size
	queue_redraw()


func apply_state(new_state: int, animate: bool = true) -> void:
	if state == new_state:
		return
	state = new_state
	if animate:
		if state == 1:
			var tw := create_tween()
			tw.tween_property(self, "scale", Vector2(1.14, 1.14), 0.06).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(self, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		elif state == 2:
			var tw2 := create_tween()
			tw2.tween_property(self, "scale", Vector2(0.92, 0.92), 0.04)
			tw2.tween_property(self, "scale", Vector2.ONE, 0.08)
	queue_redraw()


func pulse_glow() -> void:
	_glow = 1.0
	var tw := create_tween()
	tw.tween_method(_set_glow, 1.0, 0.0, 0.30)


func reveal_to(color: Color, duration: float = 0.18, delay: float = 0.0) -> void:
	_picture_color = color
	_reveal = 0.0
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(_set_reveal, 0.0, 1.0, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	queue_redraw()


func _set_glow(v: float) -> void:
	_glow = v
	queue_redraw()


func _set_reveal(v: float) -> void:
	_reveal = clampf(v, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var half := cell_size * 0.5
	var inset := clampf(cell_size * 0.035, 1.5, 4.0)
	var rect := Rect2(-half + inset, -half + inset, cell_size - inset * 2.0, cell_size - inset * 2.0)
	var radius := maxf(cell_size * 0.14, 6.0)

	# Recessed socket behind every state.
	Draw.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, maxf(1.5, cell_size * 0.02)), rect.size), radius, Color(0.02, 0.02, 0.10, 0.34), Color(0.02, 0.02, 0.10, 0.22), 5)
	if state == 1:
		var body := FILL_COLOR.lerp(_picture_color, _reveal)
		Draw.gradient_round_rect(self, rect, radius, body.darkened(0.58), body.darkened(0.68), 5)
		var inner := rect.grow(-maxf(1.5, cell_size * 0.035))
		var r_inner := maxf(radius - 2.0, 4.0)
		Draw.gradient_round_rect(self, inner, r_inner, body.lightened(0.26), body.darkened(0.18), 5)
		var bevel := inner.grow(-maxf(1.5, cell_size * 0.04))
		if bevel.size.x > 4.0:
			Draw.outline_round_rect(self, bevel, maxf(r_inner - 2.0, 3.0), Color(1, 1, 1, 0.22), maxf(1.2, cell_size * 0.016), 5)
		var gw := inner.size.x * 0.56
		var gh := maxf(3.0, inner.size.y * 0.16)
		var gx := inner.position.x + (inner.size.x - gw) * 0.5
		var gy := inner.position.y + inner.size.y * 0.10
		Draw.gradient_round_rect(self, Rect2(gx, gy, gw, gh), gh * 0.5, Color(1, 1, 1, 0.36), Color(1, 1, 1, 0.06), 4)
		draw_circle(Vector2(inner.position.x + inner.size.x * 0.18, inner.position.y + inner.size.y * 0.18), maxf(1.2, cell_size * 0.045), Color(1, 1, 1, 0.52))
	else:
		Draw.gradient_round_rect(self, rect, radius, Color("#1c2755"), Color("#11183c"), 5)
		Draw.outline_round_rect(self, rect, radius, Color("#35457f"), maxf(1.5, cell_size * 0.022), 5)
		if state == 2:
			var xrect := rect.grow(-cell_size * 0.22)
			var a := xrect.position
			var b := Vector2(xrect.end.x, xrect.position.y)
			var c := Vector2(xrect.position.x, xrect.end.y)
			var d := xrect.end
			var w := maxf(2.5, cell_size * 0.085)
			for seg in [[a, d], [b, c]]:
				draw_line(seg[0] + Vector2(0.0, maxf(1.0, cell_size * 0.02)), seg[1] + Vector2(0.0, maxf(1.0, cell_size * 0.02)), Color(0.02, 0.03, 0.12, 0.65), w, true)
				draw_line(seg[0], seg[1], Color("#a7c2ff"), w, true)

	if _glow > 0.01:
		var g := clampf(_glow, 0.0, 1.0)
		Draw.gradient_round_rect(self, rect, radius, Color(1.0, 0.90, 0.42, 0.14 * g), Color(1.0, 0.90, 0.42, 0.05 * g), 5)
		Draw.outline_round_rect(self, rect.grow(1.0), radius + 1.0, Color(1.0, 0.90, 0.42, 0.75 * g), maxf(3.0, cell_size * 0.045), 5)
