class_name LightTileView
extends Node2D
## Glossy Lights Out tile with a glowing bulb.

const Style := preload("res://scripts/ui/arcade_style.gd")
const BULB_RATIO := 0.26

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
	var rect := Rect2(-half + 5.0, -half + 5.0, cell_size - 10.0, cell_size - 10.0)
	var radius := 22.0
	var g := clampf(glow, 0.0, 1.0)
	# Drop shadow.
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 4.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.20), 6)
	# Warm halo when lit.
	if g > 0.01:
		Style.outline_round_rect(self, rect.grow(2.0), radius + 2.0, Color(1.0, 0.76, 0.26, 0.30 * g), 8.0, 8)
	# Dark rim + glossy tile face.
	Style.gradient_round_rect(self, rect, radius, Style.OUTLINE, Style.OUTLINE_DEEP, 8)
	var inner := rect.grow(-3.5)
	var top := Color("#2c376c").lerp(Color("#8a5c12"), g)
	var bottom := Color("#141a44").lerp(Color("#43290a"), g)
	Style.gradient_round_rect(self, inner, radius - 3.5, top, bottom, 8)
	var bevel := inner.grow(-5.0)
	if bevel.size.x > 8.0:
		Style.outline_round_rect(self, bevel, maxf(radius - 8.0, 4.0), Color(1, 1, 1, 0.10 + 0.14 * g), 2.0, 6)
	var rim_col := Color("#4a5c9a").lerp(Color("#ffd45e"), g)
	Style.outline_round_rect(self, inner, radius - 3.5, rim_col, 3.0, 8)
	var gw := inner.size.x * 0.46
	var gh := maxf(5.0, inner.size.y * 0.07)
	Style.gradient_round_rect(self, Rect2(inner.position.x + (inner.size.x - gw) * 0.5, inner.position.y + inner.size.y * 0.075, gw, gh), gh * 0.5, Color(1, 1, 1, 0.10 + 0.16 * g), Color(1, 1, 1, 0.0), 4)

	# Bulb.
	var r := cell_size * BULB_RATIO
	if g > 0.01:
		draw_circle(Vector2.ZERO, r * (1.75 + 0.45 * g), Color(1.0, 0.80, 0.30, 0.13 * g))
		draw_circle(Vector2.ZERO, r * 1.28, Color(1.0, 0.80, 0.30, 0.18 * g))
	Style.gradient_circle(self, Vector2.ZERO, r + 3.0, Style.OUTLINE, Style.OUTLINE_DEEP, 32)
	var bulb_top := Color("#465899").lerp(Color("#fff5b0"), g)
	var bulb_bottom := Color("#1c2552").lerp(Color("#ffb629"), g)
	Style.gradient_circle(self, Vector2.ZERO, r, bulb_top, bulb_bottom, 32)
	Style.fill_ellipse(self, Vector2(-r * 0.26, -r * 0.38), Vector2(r * 0.42, r * 0.24), Color(1, 1, 1, 0.16 + 0.36 * g))
	draw_circle(Vector2(-r * 0.40, -r * 0.46), r * 0.13, Color(1, 1, 1, 0.20 + 0.48 * g))
