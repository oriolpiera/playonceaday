class_name WaterBottleView
extends Node2D
## Vector-drawn glass bottle with layered liquid, bubbles, selection lift/glow
## and a completed-bottle glow/check marker (purely visual).

const Style := preload("res://scripts/ui/arcade_style.gd")

var palette: Array = []
var capacity := 4
var bottle_w := 170.0
var bottle_h := 440.0
var layers: Array = []  # colour indices, bottom -> top

var removed_units := 0.0:
	set(value):
		removed_units = value
		queue_redraw()
var extra_color := -1
var extra_units := 0.0:
	set(value):
		extra_units = value
		queue_redraw()
var lift := 0.0:
	set(value):
		lift = value
		queue_redraw()
var glow_boost := 0.0:
	set(value):
		glow_boost = value
		queue_redraw()

var selected := false
var completed := false
var _shaking := false
var _lift_tween: Tween


func setup(p_palette: Array, p_capacity: int, w: float, h: float) -> void:
	palette = p_palette
	capacity = maxi(1, p_capacity)
	bottle_w = w
	bottle_h = h
	selected = false
	completed = false
	removed_units = 0.0
	extra_units = 0.0
	extra_color = -1
	lift = 0.0
	glow_boost = 0.0
	queue_redraw()


func set_layers(new_layers: Array) -> void:
	layers = []
	for c in new_layers:
		layers.append(int(c))
	queue_redraw()


func set_selected(v: bool) -> void:
	if selected == v:
		return
	selected = v
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()
	var target := -16.0 if selected else 0.0
	_lift_tween = create_tween()
	_lift_tween.tween_method(_set_lift, lift, target, 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _set_lift(v: float) -> void:
	lift = v


func set_completed(v: bool) -> void:
	if completed == v:
		return
	completed = v
	queue_redraw()


func pop() -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.13, 1.13), 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	var tw2 := create_tween()
	tw2.tween_property(self, "glow_boost", 1.0, 0.08)
	tw2.tween_property(self, "glow_boost", 0.0, 0.24)


func shake() -> void:
	if _shaking:
		return
	_shaking = true
	var base := position
	var tw := create_tween()
	for off in [Vector2(-10, 0), Vector2(10, 0), Vector2(-7, 0), Vector2(7, 0)]:
		tw.tween_property(self, "position", base + off, 0.035)
	tw.tween_property(self, "position", base, 0.035)
	tw.tween_callback(func() -> void: _shaking = false)


# --- geometry ----------------------------------------------------------------

func _top() -> float:
	return -bottle_h * 0.5


func _bottom() -> float:
	return bottle_h * 0.5


func _body_half() -> float:
	return bottle_w * 0.40


func _neck_half() -> float:
	return bottle_w * 0.19


func _neck_bottom() -> float:
	return _top() + bottle_h * 0.12


func _shoulder_y() -> float:
	return _top() + bottle_h * 0.27


func _bottom_r() -> float:
	return bottle_w * 0.15


func _margin() -> float:
	return maxf(4.0, bottle_w * 0.035)


func _half_width_at(y: float) -> float:
	var margin := _margin()
	var body_half := _body_half() - margin
	var neck_half := _neck_half() - margin
	var shoulder := _shoulder_y()
	var neck_bottom := _neck_bottom()
	var bottom := _bottom() - margin
	var br := _bottom_r() - margin
	var y_arc := bottom - br
	if y < shoulder:
		if y >= neck_bottom:
			var t := clampf((y - neck_bottom) / maxf(shoulder - neck_bottom, 0.001), 0.0, 1.0)
			return lerpf(neck_half, body_half, t)
		return neck_half
	if y <= y_arc:
		return body_half
	var dy := clampf(y - y_arc, 0.0, br)
	var x := sqrt(maxf(br * br - dy * dy, 0.0))
	return maxf(0.0, body_half - br + x)


func _outer_points() -> PackedVector2Array:
	var top := _top() + maxf(10.0, bottle_h * 0.012)
	var bottom := _bottom()
	var body_half := _body_half()
	var neck_half := _neck_half()
	var neck_bottom := _neck_bottom()
	var shoulder := _shoulder_y()
	var br := _bottom_r()
	var pts := PackedVector2Array()
	pts.append(Vector2(-neck_half, top))
	pts.append(Vector2(neck_half, top))
	pts.append(Vector2(neck_half, neck_bottom))
	pts.append(Vector2(body_half, shoulder))
	pts.append(Vector2(body_half, bottom - br))
	for i in range(1, 7):
		var ang := PI * 0.5 * float(i) / 6.0
		pts.append(Vector2(body_half - br + cos(ang) * br, bottom - br + sin(ang) * br))
	for i in range(1, 7):
		var ang := PI * 0.5 + PI * 0.5 * float(i) / 6.0
		pts.append(Vector2(-body_half + br + cos(ang) * br, bottom - br + sin(ang) * br))
	pts.append(Vector2(-body_half, shoulder))
	pts.append(Vector2(-neck_half, neck_bottom))
	return pts


func _color_for(color_idx: int) -> Color:
	if palette.is_empty():
		return Color("#3d9bff")
	return Color(str(palette[posmod(color_idx, palette.size())]))


func _segments() -> Array:
	var segs: Array = []
	for c in layers:
		_append_segment(segs, int(c), 1.0)
	if extra_color >= 0 and extra_units > 0.0:
		_append_segment(segs, extra_color, extra_units)
	var remove := removed_units
	while remove > 0.0001 and not segs.is_empty():
		var last: Array = segs[segs.size() - 1]
		var last_units := float(last[1])
		if last_units <= remove:
			remove -= last_units
			segs.pop_back()
		else:
			last[1] = last_units - remove
			remove = 0.0
	return segs


func _append_segment(segs: Array, color_idx: int, units: float) -> void:
	if units <= 0.0:
		return
	if not segs.is_empty() and int(segs[segs.size() - 1][0]) == color_idx:
		segs[segs.size() - 1][1] = float(segs[segs.size() - 1][1]) + units
	else:
		segs.append([color_idx, units])


# --- drawing -----------------------------------------------------------------

func _draw() -> void:
	draw_set_transform(Vector2(0.0, lift), 0.0, Vector2.ONE)
	var top := _top()
	var bottom := _bottom()
	var body_half := _body_half()
	var outer := _outer_points()
	var closed := outer.duplicate()
	closed.append(outer[0])

	# Selection / completion glow behind the glass.
	if completed:
		var glow_a := 0.35 + glow_boost * 0.35
		draw_polyline(closed, Color(1.0, 0.86, 0.38, glow_a * 0.28), 42.0 + glow_boost * 16.0, true)
		draw_polyline(closed, Color(1.0, 0.92, 0.58, glow_a * 0.55), 20.0 + glow_boost * 8.0, true)
	if selected:
		draw_polyline(closed, Color(0.35, 0.88, 1.0, 0.24), 40.0, true)
		draw_polyline(closed, Color(0.62, 0.95, 1.0, 0.62), 16.0, true)

	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, bottom + bottle_h * 0.014), Vector2(body_half * 0.95, bottle_h * 0.032), Color(0.02, 0.02, 0.10, 0.34))

	# Dark glass body.
	Style.gradient_polygon(self, outer, Style.GLASS_TOP.lightened(0.04), Style.GLASS_BOTTOM.darkened(0.12))
	# Subtle inner dark rim.
	draw_polyline(closed, Color(0.04, 0.05, 0.15, 0.72), maxf(6.0, bottle_w * 0.045), true)
	draw_polyline(closed, Color(1.0, 1.0, 1.0, 0.15), maxf(2.0, bottle_w * 0.014), true)

	# Liquid layers clipped by the inside profile.
	var margin := _margin()
	var in_bottom := bottom - margin
	var liquid_top := _shoulder_y() + margin * 0.2
	var unit_h := (in_bottom - liquid_top) / float(capacity)
	var segs := _segments()
	var cumulative := 0.0
	var top_color := Color.WHITE
	var top_y := in_bottom
	for seg in segs:
		var color_idx := int(seg[0])
		var units := float(seg[1])
		var y_bottom := in_bottom - cumulative * unit_h
		var y_top := y_bottom - units * unit_h
		var col := _color_for(color_idx)
		_draw_liquid_segment(col, y_top, y_bottom, unit_h)
		_draw_bubbles(col, color_idx, y_top, y_bottom, unit_h, int(floor(cumulative)) + int(color_idx))
		cumulative += units
		top_color = col
		top_y = y_top
	if not segs.is_empty():
		# Meniscus on the liquid surface.
		var top_hw := _half_width_at(top_y)
		if top_hw > 2.0:
			Style.fill_ellipse(self, Vector2(0.0, top_y), Vector2(top_hw * 0.94, maxf(2.0, unit_h * 0.05)), Color(top_color.lightened(0.55), 0.55))
			draw_line(Vector2(-top_hw * 0.80, top_y), Vector2(top_hw * 0.80, top_y), Color(1, 1, 1, 0.26), maxf(1.5, bottle_w * 0.012), true)

	# Glass gloss streaks and rim.
	var shoulder := _shoulder_y()
	draw_line(Vector2(-body_half * 0.58, shoulder + bottle_h * 0.08), Vector2(-body_half * 0.63, bottom - bottle_h * 0.12), Color(1, 1, 1, 0.18), maxf(3.0, bottle_w * 0.032), true)
	draw_line(Vector2(body_half * 0.66, shoulder + bottle_h * 0.14), Vector2(body_half * 0.69, bottom - bottle_h * 0.18), Color(1, 1, 1, 0.09), maxf(2.0, bottle_w * 0.022), true)
	draw_circle(Vector2(-body_half * 0.48, shoulder + bottle_h * 0.055), maxf(2.5, bottle_w * 0.023), Color(1, 1, 1, 0.28))
	var rim_h := maxf(12.0, bottle_h * 0.032)
	var rim_rect := Rect2(-_neck_half() - 6.0, top - rim_h * 0.15, _neck_half() * 2.0 + 12.0, rim_h)
	Style.gradient_round_rect(self, rim_rect, rim_h * 0.5, Style.OUTLINE, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, rim_rect.grow(-2.5), rim_h * 0.5 - 2.0, Color("#b9c8f2"), Color("#6573a8"), 6)
	Style.gradient_round_rect(self, Rect2(rim_rect.position.x + rim_rect.size.x * 0.16, rim_rect.position.y + 3.0, rim_rect.size.x * 0.68, rim_h * 0.26), rim_h * 0.13, Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.0), 4)

	if completed:
		# Small check badge (visual marker only; the bottle stays playable).
		var badge_c := Vector2(body_half * 0.92, shoulder - bottle_h * 0.015)
		var badge_r := maxf(15.0, bottle_w * 0.11)
		Style.gradient_circle(self, badge_c, badge_r + 3.0, Style.OUTLINE, Style.OUTLINE_DEEP, 20)
		Style.gradient_circle(self, badge_c, badge_r, Color("#ffe27a"), Color("#f0a52b"), 20)
		var check := PackedVector2Array([
			badge_c + Vector2(-badge_r * 0.42, badge_r * 0.05),
			badge_c + Vector2(-badge_r * 0.10, badge_r * 0.36),
			badge_c + Vector2(badge_r * 0.48, -badge_r * 0.32),
		])
		draw_polyline(check, Style.OUTLINE, maxf(4.0, badge_r * 0.26), true)
		draw_polyline(check, Color("#fffbe6"), maxf(2.0, badge_r * 0.13), true)
		# Tiny sparkle.
		var sp := Vector2(-body_half * 0.90, shoulder - bottle_h * 0.01)
		var sp_r := maxf(5.0, bottle_w * 0.038)
		draw_line(sp + Vector2(-sp_r, 0), sp + Vector2(sp_r, 0), Color(1, 0.96, 0.72, 0.85), maxf(1.8, sp_r * 0.35), true)
		draw_line(sp + Vector2(0, -sp_r), sp + Vector2(0, sp_r), Color(1, 0.96, 0.72, 0.85), maxf(1.8, sp_r * 0.35), true)


func _draw_liquid_segment(col: Color, y_top: float, y_bottom: float, unit_h: float) -> void:
	if y_bottom - y_top < 0.05:
		return
	var samples := 4
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in samples + 1:
		var t := float(i) / float(samples)
		var y := lerpf(y_top, y_bottom, t)
		var hw := _half_width_at(y)
		left.append(Vector2(-hw, y))
		right.append(Vector2(hw, y))
	var pts := PackedVector2Array()
	for p in left:
		pts.append(p)
	for i in range(right.size() - 1, -1, -1):
		pts.append(right[i])
	var top_col := col.lightened(0.30)
	var bot_col := col.darkened(0.12)
	Style.gradient_polygon(self, pts, top_col, bot_col)
	# Thin inner edge shade for layer separation.
	if unit_h > 12.0:
		draw_line(Vector2(-_half_width_at(y_bottom) * 0.96, y_bottom - 1.5), Vector2(_half_width_at(y_bottom) * 0.96, y_bottom - 1.5), Color(0.04, 0.05, 0.16, 0.16), maxf(1.2, unit_h * 0.025), true)


func _draw_bubbles(col: Color, color_idx: int, y_top: float, y_bottom: float, unit_h: float, seed_offset: int) -> void:
	if y_bottom - y_top < unit_h * 0.35:
		return
	var count := 2
	for k in count:
		var fy := 0.30 + 0.38 * float(k)
		var y := lerpf(y_top, y_bottom, fy)
		var hw := _half_width_at(y)
		if hw < 6.0:
			continue
		var fx := -0.55 + 0.42 * float((seed_offset * 7 + k * 5 + color_idx * 3) % 4)
		var bx := clampf(fx * hw, -hw * 0.72, hw * 0.72)
		var r := maxf(1.8, bottle_w * 0.018) * (0.85 + 0.25 * float((seed_offset + k) % 3))
		draw_circle(Vector2(bx, y), r, Color(1, 1, 1, 0.20))
		draw_circle(Vector2(bx - r * 0.25, y - r * 0.25), r * 0.45, Color(col.lightened(0.55), 0.45))
