class_name BoltPlateView
extends Node2D
## Glossy beveled metal plate. Node origin is the plate centre.

const Style := preload("res://scripts/ui/arcade_style.gd")
const RADIUS := 24.0
const SHADOW_OFFSET := Vector2(6, 10)
const TINTS := [Color("#34467f"), Color("#3a4e8a"), Color("#2e3f72"), Color("#425691")]

var plate_size := Vector2.ZERO
var tint := Color("#34467f")
var plate_id := ""
var plate_z := 0
var dropped := false
var _wobbling := false


func setup(pid: String, rect: Rect2, z: int, index: int) -> void:
	plate_id = pid
	plate_z = z
	plate_size = rect.size
	# Node origin is the plate centre so rotation/fall pivots naturally.
	position = rect.position + rect.size * 0.5
	z_index = z * 2
	tint = TINTS[index % TINTS.size()]


func _draw() -> void:
	var origin := -plate_size * 0.5
	var rect := Rect2(origin, plate_size)
	# Drop shadow.
	Style.gradient_round_rect(self, Rect2(origin + SHADOW_OFFSET, plate_size), RADIUS, Color(0.02, 0.02, 0.12, 0.42), Color(0.02, 0.02, 0.12, 0.26), 8)
	# Dark rim + glossy gradient face.
	Style.gradient_round_rect(self, rect, RADIUS, Style.OUTLINE, Style.OUTLINE_DEEP, 8)
	var inset := 4.0
	var inner := rect.grow(-inset)
	Style.gradient_round_rect(self, inner, RADIUS - inset, tint.lightened(0.20), tint.darkened(0.20), 8)
	# Inner bevel rim.
	var bevel := inner.grow(-7.0)
	if bevel.size.x > 10.0 and bevel.size.y > 10.0:
		Style.outline_round_rect(self, bevel, maxf(RADIUS - 11.0, 4.0), Color(1, 1, 1, 0.14), 2.0, 8)
	# Top gloss capsule.
	if inner.size.x > 60.0 and inner.size.y > 80.0:
		var gw := inner.size.x * 0.48
		var gh := maxf(10.0, inner.size.y * 0.055)
		Style.gradient_round_rect(self, Rect2(inner.position.x + (inner.size.x - gw) * 0.5, inner.position.y + inner.size.y * 0.07, gw, gh), gh * 0.5, Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.0), 4)


func wobble() -> void:
	if _wobbling or dropped:
		return
	_wobbling = true
	AudioManager.play("invalid")
	var tw := create_tween()
	tw.tween_property(self, "rotation", 0.045, 0.05)
	tw.tween_property(self, "rotation", -0.045, 0.08)
	tw.tween_property(self, "rotation", 0.0, 0.05)
	tw.tween_callback(func() -> void: _wobbling = false)


func fall_away() -> Tween:
	dropped = true
	var tw := create_tween()
	tw.tween_interval(0.15)
	tw.tween_property(self, "position:y", position.y + 480.0, 0.36) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(self, "rotation", randf_range(-0.22, 0.22), 0.36)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.36)
	tw.tween_callback(queue_free)
	return tw
