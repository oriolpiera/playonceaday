class_name BoltPlateView
extends Node2D
## Visual for one plate. Drawn with StyleBoxFlat (rounded rect) + shadow.

const RADIUS := 22
const SHADOW_OFFSET := Vector2(6, 10)
const TINTS := [Color("#3a4a60"), Color("#3f4f68"), Color("#37475c"), Color("#44536b")]

var plate_size := Vector2.ZERO
var tint := Color("#3a4a60")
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
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0, 0, 0, 0.30)
	shadow.set_corner_radius_all(RADIUS)
	draw_style_box(shadow, Rect2(origin + SHADOW_OFFSET, plate_size))

	var body := StyleBoxFlat.new()
	body.bg_color = tint
	body.border_color = tint.lightened(0.28)
	body.set_border_width_all(3)
	body.set_corner_radius_all(RADIUS)
	draw_style_box(body, Rect2(origin, plate_size))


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
