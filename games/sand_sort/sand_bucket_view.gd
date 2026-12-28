class_name SandBucketView
extends Node2D
## Bucket drawn as a trapezoid with a sand fill gauge, or a padlock when locked.

var color_hex := "#e05a4f"
var color := Color("#e05a4f")
var capacity := 3
var collected := 0
var locked := false
var bucket_size := 120.0
var _shaking := false


func setup(hex: String, cap: int, size: float, is_locked: bool) -> void:
	color_hex = hex
	color = Color(hex)
	capacity = cap
	collected = 0
	locked = is_locked
	bucket_size = size
	queue_redraw()


func set_collected(v: int) -> void:
	collected = v
	queue_redraw()


func set_locked(v: bool) -> void:
	locked = v
	queue_redraw()


func shake() -> void:
	if _shaking:
		return
	_shaking = true
	var base := position
	var tw := create_tween()
	for off in [Vector2(-8, 0), Vector2(8, 0), Vector2(-6, 0), Vector2(6, 0)]:
		tw.tween_property(self, "position", base + off, 0.035)
	tw.tween_property(self, "position", base, 0.035)
	tw.tween_callback(func() -> void: _shaking = false)


func _draw() -> void:
	var w := bucket_size
	var h := bucket_size
	var top_w := w * 0.86
	var bot_w := w * 0.62
	var top := -h * 0.46
	var bot := h * 0.46
	var outer := PackedVector2Array([
		Vector2(-top_w * 0.5, top), Vector2(top_w * 0.5, top),
		Vector2(bot_w * 0.5, bot), Vector2(-bot_w * 0.5, bot),
	])
	var body_bg := Color("#101821")
	if locked:
		body_bg = body_bg.lerp(color.darkened(0.2), 0.16)
	draw_colored_polygon(outer, body_bg)

	if not locked and collected > 0:
		var frac := clampf(float(collected) / float(capacity), 0.0, 1.0)
		var yfill := bot - frac * (bot - top)
		var half_at_fill := lerpf(bot_w * 0.5, top_w * 0.5, (yfill - top) / (bot - top))
		var fill_poly := PackedVector2Array([
			Vector2(-bot_w * 0.5, bot), Vector2(bot_w * 0.5, bot),
			Vector2(half_at_fill, yfill), Vector2(-half_at_fill, yfill),
		])
		draw_colored_polygon(fill_poly, color)

	var rim_col := color.lightened(0.25) if not locked else Color("#4a5668")
	# thick top rim (bucket opening) + body outline
	draw_polyline(PackedVector2Array([Vector2(-top_w * 0.5, top), Vector2(top_w * 0.5, top)]), rim_col, maxf(6.0, w * 0.07), true)
	draw_polyline(PackedVector2Array([
		Vector2(-top_w * 0.5, top), Vector2(-bot_w * 0.5, bot),
		Vector2(bot_w * 0.5, bot), Vector2(top_w * 0.5, top),
	]), rim_col, 3.0, true)

	if locked:
		var lock_col := Color("#8b98ab")
		draw_arc(Vector2(0.0, -h * 0.08), w * 0.13, PI, TAU, 16, lock_col, maxf(4.0, w * 0.055), true)
		draw_rect(Rect2(-w * 0.17, -h * 0.05, w * 0.34, h * 0.26), lock_col)
		draw_circle(Vector2(0.0, h * 0.06), w * 0.035, Color("#101821"))
	else:
		var font := ThemeDB.fallback_font
		var fs := int(maxf(18.0, w * 0.27))
		var text := "%d/%d" % [collected, capacity]
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var pos := Vector2(-ts.x * 0.5, ts.y * 0.32 - h * 0.02)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color("#0c1219"))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffffff"))
