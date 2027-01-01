class_name SandBucketView
extends Node2D
## Glossy bucket: ComfyUI sand sprite per palette colour (vector fallback), count gauge or padlock.

const Style := preload("res://scripts/ui/arcade_style.gd")

const SPRITE_PATHS := {
	"#ff5d73": "res://assets/sand_sort/bucket_red.png",
	"#ffc531": "res://assets/sand_sort/bucket_yellow.png",
	"#22d39a": "res://assets/sand_sort/bucket_green.png",
	"#3d9bff": "res://assets/sand_sort/bucket_blue.png",
	"#a56bff": "res://assets/sand_sort/bucket_violet.png",
}

static var _sprite_cache: Dictionary = {}

var color_hex := "#ff5d73"
var color := Color("#ff5d73")
var capacity := 3
var collected := 0
var locked := false
var bucket_size := 120.0
var _sprite: Texture2D
var _shaking := false
var _fill_display := 0.0
var _fill_tween: Tween


func setup(hex: String, cap: int, size: float, is_locked: bool) -> void:
	color_hex = hex
	color = Color(hex)
	capacity = cap
	collected = 0
	_fill_display = 0.0
	locked = is_locked
	bucket_size = size
	_sprite = _sprite_for(color_hex)
	queue_redraw()


static func _sprite_for(hex: String) -> Texture2D:
	if _sprite_cache.has(hex):
		return _sprite_cache[hex]
	var path: String = SPRITE_PATHS.get(hex, "")
	var tex: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_sprite_cache[hex] = tex
	return tex


func set_collected(v: int) -> void:
	collected = clampi(v, 0, capacity)
	_fill_display = float(collected)
	queue_redraw()


func animate_collected(target: int, duration: float, delay: float = 0.0) -> void:
	target = clampi(target, 0, capacity)
	if _fill_tween != null and _fill_tween.is_valid():
		_fill_tween.kill()
	if duration <= 0.0 or target == collected:
		set_collected(target)
		return
	_fill_tween = create_tween()
	if delay > 0.0:
		_fill_tween.tween_interval(delay)
	_fill_tween.tween_method(_set_fill_display, float(collected), float(target), duration)


func _set_fill_display(v: float) -> void:
	_fill_display = v
	collected = clampi(int(round(v)), 0, capacity)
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
	if _sprite != null:
		_draw_sprite()
	else:
		_draw_vector()
	_draw_overlay()


func _draw_sprite() -> void:
	var w := bucket_size
	var h := bucket_size
	var draw_size := w * 1.42
	var rect := Rect2(-draw_size * 0.5, -draw_size * 0.5, draw_size, draw_size)
	var tint := Color(1, 1, 1, 1)
	if locked:
		tint = Color(0.52, 0.58, 0.78, 0.92)
	else:
		var frac := clampf(_fill_display / float(maxi(capacity, 1)), 0.0, 1.0)
		tint = Color(0.78, 0.80, 0.88, 1.0).lerp(Color(1, 1, 1, 1), 0.35 + 0.65 * frac)
	draw_texture_rect(_sprite, rect, false, tint)


func _draw_vector() -> void:
	var w := bucket_size
	var h := bucket_size
	var top_w := w * 0.86
	var bot_w := w * 0.62
	var top := -h * 0.42
	var bot := h * 0.46
	var edge := maxf(3.0, w * 0.032)
	var rim_h := maxf(11.0, h * 0.105)

	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, bot + h * 0.015), Vector2(top_w * 0.42, h * 0.075), Color(0.02, 0.02, 0.10, 0.30))

	# Dark outline body + glossy inner body.
	var outer := PackedVector2Array([
		Vector2(-top_w * 0.5, top), Vector2(top_w * 0.5, top),
		Vector2(bot_w * 0.5, bot), Vector2(-bot_w * 0.5, bot),
	])
	Style.gradient_polygon(self, outer, Style.OUTLINE, Style.OUTLINE_DEEP)
	var inner_top_w := top_w - edge * 2.0
	var inner_bot_w := bot_w - edge * 2.0
	var inner_top := top + edge
	var inner_bot := bot - edge
	var inner := PackedVector2Array([
		Vector2(-inner_top_w * 0.5, inner_top), Vector2(inner_top_w * 0.5, inner_top),
		Vector2(inner_bot_w * 0.5, inner_bot), Vector2(-inner_bot_w * 0.5, inner_bot),
	])
	var body_top := Color("#2a366d").lerp(color, 0.10) if not locked else Color("#222b58").lerp(color.darkened(0.4), 0.12)
	var body_bottom := Color("#111737") if not locked else Color("#0e1433")
	Style.gradient_polygon(self, inner, body_top, body_bottom)

	# Sand fill gauge inside the bucket.
	if not locked and _fill_display > 0.0:
		var frac := clampf(_fill_display / float(capacity), 0.0, 1.0)
		var yfill := inner_bot - frac * (inner_bot - inner_top)
		var half_at_fill := lerpf(inner_bot_w * 0.5, inner_top_w * 0.5, (yfill - inner_top) / (inner_bot - inner_top))
		var fill_poly := PackedVector2Array([
			Vector2(-inner_bot_w * 0.5, inner_bot), Vector2(inner_bot_w * 0.5, inner_bot),
			Vector2(half_at_fill, yfill), Vector2(-half_at_fill, yfill),
		])
		Style.gradient_polygon(self, fill_poly, color.lightened(0.26), color.darkened(0.16))
		_draw_sand_surface(inner_top, inner_bot, inner_top_w, inner_bot_w, yfill, h, w)
		draw_line(Vector2(-half_at_fill, yfill), Vector2(half_at_fill, yfill), Color(1, 1, 1, 0.28), maxf(1.5, h * 0.012), true)

	# Inner gloss streak.
	var gx_top := -inner_top_w * 0.34
	var gx_bot := -inner_bot_w * 0.34
	draw_line(Vector2(gx_top, inner_top + h * 0.06), Vector2(gx_bot, inner_bot - h * 0.05), Color(1, 1, 1, 0.16), maxf(2.0, w * 0.022), true)

	# Thick glossy top rim.
	var rim_rect := Rect2(-top_w * 0.5 - 2.0, top - rim_h * 0.5, top_w + 4.0, rim_h)
	var rim_top := color.lightened(0.32) if not locked else Color("#6d7cab")
	var rim_bot := color.darkened(0.05) if not locked else Color("#394577")
	Style.gradient_round_rect(self, rim_rect, rim_h * 0.5, Style.OUTLINE, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, rim_rect.grow(-2.5), rim_h * 0.5 - 2.0, rim_top, rim_bot, 6)
	Style.gradient_round_rect(self, Rect2(rim_rect.position.x + rim_rect.size.x * 0.16, rim_rect.position.y + 3.0, rim_rect.size.x * 0.68, rim_h * 0.28), rim_h * 0.14, Color(1, 1, 1, 0.36), Color(1, 1, 1, 0.0), 4)


func _draw_overlay() -> void:
	var w := bucket_size
	var h := bucket_size
	if locked:
		# Padlock icon.
		var lock_c := Vector2(0.0, h * 0.05)
		var shackle_col := Color("#c2d0f2")
		draw_arc(lock_c + Vector2(0.0, -h * 0.09), w * 0.135, PI, TAU, 16, Style.OUTLINE, maxf(7.0, w * 0.09), true)
		draw_arc(lock_c + Vector2(0.0, -h * 0.09), w * 0.135, PI, TAU, 16, shackle_col, maxf(4.0, w * 0.055), true)
		var body_rect := Rect2(lock_c.x - w * 0.17, lock_c.y - h * 0.07, w * 0.34, h * 0.25)
		Style.gradient_round_rect(self, body_rect, w * 0.055, Style.OUTLINE, Style.OUTLINE_DEEP, 6)
		Style.gradient_round_rect(self, body_rect.grow(-2.5), w * 0.045, Color("#c8d5f5"), Color("#8493c2"), 6)
		draw_circle(Vector2(lock_c.x, lock_c.y + h * 0.035), w * 0.034, Color("#10173a"))
		draw_rect(Rect2(lock_c.x - w * 0.016, lock_c.y + h * 0.035, w * 0.032, h * 0.065), Color("#10173a"))
		return
	var font := ThemeDB.fallback_font
	var text := "%d/%d" % [collected, capacity]
	var fs := int(maxf(15.0, w * (0.25 if text.length() <= 3 else 0.19)))
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := Vector2(-ts.x * 0.5, ts.y * 0.32 + h * (0.16 if _sprite != null else -0.01))
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Style.HUD_OUTLINE)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffffff"))


func _draw_sand_surface(inner_top: float, inner_bot: float, top_w: float, bot_w: float, yfill: float, h: float, w: float) -> void:
	# Pixel-dithered sand top inside the bucket fill so the gauge reads as grains.
	var px := maxf(3.0, w * 0.06)
	var span_rows := maxi(1, int(minf((inner_bot - yfill) / px, 3.0)))
	for row in span_rows:
		var y := yfill + float(row) * px
		var t := clampf((y - inner_top) / maxf(inner_bot - inner_top, 1.0), 0.0, 1.0)
		var half_w := lerpf(top_w * 0.5, bot_w * 0.5, t) - px
		var cols_n := int(maxf(0.0, (half_w * 2.0) / px))
		for c in cols_n:
			var checker := (c + row * 2) % 3
			if checker == 1:
				continue
			var x := -half_w + float(c) * px + float(row % 2) * px * 0.5
			if x + px > half_w:
				continue
			var shade := color.lightened(0.38 - float(row) * 0.10) if (c + row) % 2 == 0 else color.darkened(0.12 + float(row) * 0.08)
			draw_rect(Rect2(x, y, px + 0.4, px + 0.4), shade)
