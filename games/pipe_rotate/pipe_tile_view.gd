class_name PipeTileView
extends Node2D
## Glossy pipe tile. Rotation, wet state and source marker.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Gen := preload("res://games/pipe_rotate/pipe_generator.gd")
const DX := [0, 1, 0, -1]
const DY := [-1, 0, 1, 0]

var cell_size := 120.0
var base_mask := 0
var steps := 0
var wet := false
var is_source := false
var _angle := 0.0
var _tween: Tween


func setup(mask: int, rot: int, size: float, source: bool) -> void:
	cell_size = size
	base_mask = mask
	steps = rot
	_angle = float(rot) * PI * 0.5
	is_source = source
	queue_redraw()


func current_mask() -> int:
	return Gen.rotate_mask(base_mask, steps)


func rotate_cw() -> void:
	steps = (steps + 1) % 4
	var target := _angle + PI * 0.5
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_angle, _angle, target, 0.12) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _set_angle(v: float) -> void:
	_angle = v
	queue_redraw()


func set_wet(v: bool) -> void:
	if wet == v:
		return
	wet = v
	queue_redraw()


func _draw() -> void:
	var half := cell_size * 0.5
	var rect := Rect2(-half + 5.0, -half + 5.0, cell_size - 10.0, cell_size - 10.0)
	var radius := 20.0
	# Drop shadow.
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 4.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.20), 6)
	# Wet tiles glow around the rim.
	if wet:
		Style.outline_round_rect(self, rect.grow(2.0), radius + 2.0, Color(0.42, 0.85, 1.0, 0.26), 8.0, 8)
	# Dark rim + glossy tile face.
	Style.gradient_round_rect(self, rect, radius, Style.OUTLINE, Style.OUTLINE_DEEP, 8)
	var inner := rect.grow(-3.5)
	var top := Color("#2f6ea8") if wet else Color("#34447f")
	var bottom := Color("#163a6d") if wet else Color("#171f4b")
	Style.gradient_round_rect(self, inner, radius - 3.5, top, bottom, 8)
	var bevel := inner.grow(-5.0)
	if bevel.size.x > 8.0:
		Style.outline_round_rect(self, bevel, maxf(radius - 8.0, 4.0), Color(1, 1, 1, 0.16 if wet else 0.10), 2.0, 6)
	var gw := inner.size.x * 0.46
	var gh := maxf(5.0, inner.size.y * 0.07)
	Style.gradient_round_rect(self, Rect2(inner.position.x + (inner.size.x - gw) * 0.5, inner.position.y + inner.size.y * 0.075, gw, gh), gh * 0.5, Color(1, 1, 1, 0.20 if wet else 0.12), Color(1, 1, 1, 0.0), 4)

	draw_set_transform(Vector2.ZERO, _angle, Vector2.ONE)
	var reach := half + 0.5
	var pipe_outline := Color("#082a4c") if wet else Style.OUTLINE
	var pipe_body := Color("#39bdf5") if wet else Color("#647ec0")
	var pipe_hi := Color("#c4f6ff") if wet else Color("#a5bbf0")
	for d in 4:
		if (base_mask & (1 << d)) == 0:
			continue
		var edge := Vector2(float(DX[d]), float(DY[d])) * reach
		if wet:
			draw_line(Vector2.ZERO, edge, Color(0.35, 0.85, 1.0, 0.20), 46.0, true)
		draw_line(Vector2.ZERO, edge, pipe_outline, 36.0, true)
		draw_line(Vector2.ZERO, edge, pipe_body, 24.0, true)
		draw_line(Vector2.ZERO, edge, pipe_hi, 7.0, true)
	# Glossy joint.
	if wet:
		draw_circle(Vector2.ZERO, 27.0, Color(0.35, 0.85, 1.0, 0.18))
	draw_circle(Vector2.ZERO, 20.0, pipe_outline)
	draw_circle(Vector2.ZERO, 15.0, pipe_body)
	draw_circle(Vector2(-4.0, -5.0), 5.0, Color(pipe_hi, 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if is_source:
		draw_circle(Vector2.ZERO, 24.0, Color(0.42, 0.85, 1.0, 0.22))
		Style.gradient_circle(self, Vector2.ZERO, 17.5, Style.OUTLINE, Style.OUTLINE_DEEP, 28)
		Style.gradient_circle(self, Vector2.ZERO, 13.5, Color("#c4f6ff"), Color("#2b9de0"), 28)
		draw_circle(Vector2(0.0, 4.5), 4.2, Color("#0b2f55"))
		draw_colored_polygon(
			PackedVector2Array([Vector2(-6.5, 1.0), Vector2(6.5, 1.0), Vector2(0.0, -9.0)]),
			Color("#f2fdff")
		)
