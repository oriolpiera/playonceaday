class_name SushiSkewerView
extends Node2D
## Vector-drawn bamboo skewer column: wooden stick, base handle, selection glow.

const Style := preload("res://scripts/ui/arcade_style.gd")

var col_width := 170.0
var col_height := 900.0
var stick_top := 0.0
var stick_bottom := 0.0
var index := 0
var selected := false
var _shaking := false


func setup(p_width: float, p_height: float, p_stick_top: float, p_stick_bottom: float, p_index: int) -> void:
	col_width = p_width
	col_height = p_height
	stick_top = p_stick_top
	stick_bottom = p_stick_bottom
	index = p_index
	queue_redraw()


func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	queue_redraw()


func shake() -> void:
	if _shaking:
		return
	_shaking = true
	var base := position
	var tw := create_tween()
	for off in [Vector2(-7, 0), Vector2(7, 0), Vector2(-4, 0), Vector2(4, 0)]:
		tw.tween_property(self, "position", base + off, 0.03)
	tw.tween_property(self, "position", base, 0.03)
	tw.tween_callback(func() -> void: _shaking = false)


func bounce() -> void:
	var base := scale
	var tw := create_tween()
	tw.tween_property(self, "scale", base * 1.02, 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "scale", base, 0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _draw() -> void:
	var cx := col_width * 0.5
	if selected:
		Style.outline_round_rect(self, Rect2(4.0, 2.0, col_width - 8.0, col_height - 4.0), 32.0, Color(1.0, 0.83, 0.25, 0.28), 10.0, 8)
		Style.outline_round_rect(self, Rect2(9.0, 7.0, col_width - 18.0, col_height - 14.0), 27.0, Color("#ffd45e"), 5.0, 8)

	# Bamboo stick with a pointed top.
	var top := stick_top
	var bottom := stick_bottom
	if not selected:
		draw_line(Vector2(cx, bottom), Vector2(cx, top), Color(0.10, 0.08, 0.06, 0.75), 15.0, true)
		draw_line(Vector2(cx, bottom), Vector2(cx, top), Color("#d9a05b"), 9.0, true)
		draw_line(Vector2(cx - 2.0, bottom), Vector2(cx - 2.0, top + 6.0), Color("#ffdfae"), 2.5, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, top - 22.0), Vector2(cx + 8.0, top + 4.0), Vector2(cx - 8.0, top + 4.0),
		]), Color("#e8b26a"))
		# Wooden handle ring at the bottom.
		Style.gradient_round_rect(self, Rect2(cx - 34.0, bottom - 4.0, 68.0, 22.0), 11.0, Color("#c98c4a"), Color("#8f5b2a"), 6)
		Style.outline_round_rect(self, Rect2(cx - 34.0, bottom - 4.0, 68.0, 22.0), 11.0, Color("#4a2c14"), 3.0, 6)
		Style.gradient_round_rect(self, Rect2(cx - 26.0, bottom + 1.0, 52.0, 6.0), 3.0, Color(1.0, 1.0, 1.0, 0.35), Color(1.0, 1.0, 1.0, 0.02), 4)
