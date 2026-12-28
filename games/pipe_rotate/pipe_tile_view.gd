class_name PipeTileView
extends Node2D
## Visual for one Pipe Rotate tile. Rotation, wet state and source marker.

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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#172331") if wet else Color("#1a222e")
	sb.border_color = Color("#2f6f8f") if wet else Color("#2c3a4f")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	draw_style_box(sb, Rect2(-half + 5.0, -half + 5.0, cell_size - 10.0, cell_size - 10.0))

	draw_set_transform(Vector2.ZERO, _angle, Vector2.ONE)
	var reach := half + 0.5
	var pipe_dark := Color("#0c1219")
	var pipe_body := Color("#3c4f66")
	var pipe_wet := Color("#39bdf5")
	var inner := pipe_wet if wet else pipe_body
	for d in 4:
		if (base_mask & (1 << d)) == 0:
			continue
		var edge := Vector2(float(DX[d]), float(DY[d])) * reach
		draw_line(Vector2.ZERO, edge, pipe_dark, 36.0, true)
		draw_line(Vector2.ZERO, edge, inner, 22.0, true)
	draw_circle(Vector2.ZERO, 18.0, pipe_dark)
	draw_circle(Vector2.ZERO, 12.0, inner)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if is_source:
		draw_circle(Vector2.ZERO, 15.0, Color("#0a1018"))
		draw_circle(Vector2(0.0, 3.0), 6.5, Color("#8fe4ff"))
		draw_colored_polygon(
			PackedVector2Array([Vector2(-7.5, 0.0), Vector2(7.5, 0.0), Vector2(0.0, -10.0)]),
			Color("#8fe4ff")
		)
