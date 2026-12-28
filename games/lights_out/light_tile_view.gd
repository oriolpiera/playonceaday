class_name LightTileView
extends Node2D
## Visual for one Lights Out cell: a rounded tile with a glowing bulb.

const BULB_RATIO := 0.26
const COL_OFF_BULB := Color("#243244")
const COL_ON_BULB := Color("#ffd45e")
const COL_OFF_BORDER := Color("#2c3a4f")
const COL_ON_BORDER := Color("#f0c24b")

var cell_size := 140.0
var lit := false
var glow := 0.0
var _tween: Tween
var _pulse_tween: Tween


func setup(size: float, on: bool) -> void:
	cell_size = size
	lit = on
	glow = 1.0 if on else 0.0
	queue_redraw()


func set_lit(on: bool) -> void:
	if lit == on:
		return
	lit = on
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_glow, glow, 1.0 if on else 0.0, 0.13)
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(self, "scale", Vector2(1.06, 1.06), 0.06)
	_pulse_tween.tween_property(self, "scale", Vector2.ONE, 0.10)


func _set_glow(v: float) -> void:
	glow = v
	queue_redraw()


func _draw() -> void:
	var half := cell_size * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#182331").lerp(Color("#3a3320"), glow)
	sb.border_color = COL_OFF_BORDER.lerp(COL_ON_BORDER, glow)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(20)
	draw_style_box(sb, Rect2(-half + 5.0, -half + 5.0, cell_size - 10.0, cell_size - 10.0))

	var r := cell_size * BULB_RATIO
	if glow > 0.01:
		draw_circle(Vector2.ZERO, r * (1.75 + 0.45 * glow), Color(1.0, 0.80, 0.30, 0.13 * glow))
		draw_circle(Vector2.ZERO, r * 1.28, Color(1.0, 0.80, 0.30, 0.18 * glow))
	draw_circle(Vector2.ZERO, r, COL_OFF_BULB.lerp(COL_ON_BULB, glow))
	if glow > 0.05:
		draw_circle(Vector2(-r * 0.30, -r * 0.32), r * 0.28, Color(1, 1, 1, 0.45 * glow))
	else:
		draw_circle(Vector2(-r * 0.30, -r * 0.32), r * 0.28, Color(1, 1, 1, 0.08))
