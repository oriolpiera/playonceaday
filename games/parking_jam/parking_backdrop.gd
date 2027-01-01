class_name ParkingBackdrop
extends ArcadeBackdrop
## Dim top-down street backdrop for Parking Jam: night-time city block with
## sidewalks, road lanes, crosswalks, rooftops, trees and street lamps around
## the lot. Kept low-contrast so the board and vehicles stay dominant.

const ROAD_COLOR := Color("#161e45")
const SIDEWALK_COLOR := Color(0.16, 0.20, 0.38, 0.58)
const CURB_COLOR := Color(0.55, 0.65, 0.95, 0.14)
const LANE_MARK := Color(0.82, 0.89, 1.0, 0.11)
const CROSSWALK_MARK := Color(0.86, 0.92, 1.0, 0.075)
const ROOF_FILL := Color("#1f2854")
const ROOF_OUTLINE := Color(0.38, 0.48, 0.82, 0.30)
const ROOF_DETAIL := Color(0.46, 0.57, 0.92, 0.14)
const TREE_FILL := Color("#2b6354")
const TREE_RIM := Color(0.52, 0.85, 0.72, 0.20)
const LAMP_GLOW := Color(1.0, 0.84, 0.54, 0.14)
const LAMP_CORE := Color(1.0, 0.90, 0.68, 0.42)


func _draw() -> void:
	_draw_outer_street()
	if draw_frame:
		_draw_street_frame()
	if progress_pill_rect.size.x > 0.0 and progress_pill_rect.size.y > 0.0:
		Style.glossy_pill(self, progress_pill_rect, progress_pill_rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)
	Style.glossy_pill(self, title_pill_rect, title_pill_rect.size.y * 0.5, Style.TITLE_TOP, Style.TITLE_BOTTOM, Style.TITLE_RIM, 0.24)
	Style.glossy_pill(self, mode_pill_rect, mode_pill_rect.size.y * 0.5, Style.GLASS_TOP, Style.GLASS_BOTTOM, Style.GLASS_RIM, 0.10)


func _draw_outer_street() -> void:
	var w := screen_size.x
	var h := screen_size.y
	Style.gradient_polygon(
		self,
		PackedVector2Array([Vector2.ZERO, Vector2(w, 0.0), Vector2(w, h), Vector2(0.0, h)]),
		Color("#1b234e"),
		Color("#11163a")
	)
	# Quiet top-down pavement tiles behind the HUD and footer hint.
	var tile := 64.0
	var y := 0.0
	var row := 0
	while y < h:
		if y < 250.0 or y > frame_rect.end.y + 8.0:
			var x := -tile * 0.5 if row % 2 == 1 else 0.0
			while x < w:
				draw_rect(Rect2(x + 2.0, y + 2.0, tile - 4.0, tile - 4.0), Color(1, 1, 1, 0.018))
				draw_rect(Rect2(x + 2.0, y + 2.0, tile - 4.0, tile - 4.0), Color(0, 0, 0, 0.0))
				x += tile
			draw_line(Vector2(0.0, y), Vector2(w, y), Color(1, 1, 1, 0.025), 2.0)
		y += tile
		row += 1
	# Faint crosswalk bars peeking at the screen edges.
	for i in 7:
		var bar_x := 64.0 + float(i) * 54.0
		draw_rect(Rect2(bar_x, 204.0, 26.0, 12.0), Color(0.85, 0.92, 1.0, 0.035))
		draw_rect(Rect2(bar_x, frame_rect.end.y + 28.0, 26.0, 12.0), Color(0.85, 0.92, 1.0, 0.035))
	draw_line(Vector2(0.0, 226.0), Vector2(w, 226.0), Color(0.82, 0.89, 1.0, 0.055), 4.0)
	draw_line(Vector2(0.0, frame_rect.end.y + 58.0), Vector2(w, frame_rect.end.y + 58.0), Color(0.82, 0.89, 1.0, 0.055), 4.0)


func _draw_street_frame() -> void:
	var rect := frame_rect
	var rad := frame_radius
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 14.0), rect.size), rad + 2.0,
		Color(0.02, 0.02, 0.10, 0.42), Color(0.02, 0.02, 0.10, 0.30), 8)
	Style.gradient_round_rect(self, rect, rad, Style.FRAME_TOP, Style.FRAME_BOTTOM, 8)
	Style.outline_round_rect(self, rect, rad, Color("#141a45"), 5.0, 8)
	var r2 := rect.grow(-12.0)
	Style.gradient_round_rect(self, r2, maxf(rad - 11.0, 6.0), Style.BEVEL_TOP, Style.BEVEL_BOTTOM, 8)
	Style.outline_round_rect(self, r2, maxf(rad - 11.0, 6.0), Color(0.07, 0.09, 0.26, 0.65), 3.0, 8)
	var r3 := rect.grow(-22.0)
	Style.gradient_round_rect(self, r3, maxf(rad - 19.0, 6.0), Style.PANEL_TOP, Style.PANEL_BOTTOM, 8)
	Style.outline_round_rect(self, r3, maxf(rad - 19.0, 6.0), Style.OUTLINE_DEEP, 4.0, 8)
	_draw_neighborhood(r3)
	# Soft edge shade to dampen the street toward the frame rim.
	Style.fill_ellipse(self, Vector2(screen_size.x * 0.5, 1018.0), Vector2(520.0, 760.0), Color(0.07, 0.09, 0.24, 0.10), 40)


func _draw_neighborhood(area: Rect2) -> void:
	_draw_top_street()
	_draw_bottom_street()
	_draw_side_walk(area)


func _draw_top_street() -> void:
	# Rooftops along the upper edge.
	_draw_rooftop(Rect2(78.0, 286.0, 214.0, 82.0), 2)
	_draw_rooftop(Rect2(326.0, 294.0, 158.0, 74.0), 1)
	_draw_rooftop(Rect2(620.0, 286.0, 178.0, 82.0), 2)
	_draw_rooftop(Rect2(838.0, 296.0, 164.0, 72.0), 1)
	_draw_sidewalk(Rect2(62.0, 372.0, 956.0, 20.0))
	_draw_road(Rect2(62.0, 392.0, 956.0, 100.0))
	_draw_sidewalk(Rect2(62.0, 492.0, 956.0, 18.0))
	_draw_crosswalk(Vector2(144.0, 398.0), 8, false)
	_draw_crosswalk(Vector2(792.0, 398.0), 8, false)
	for x in [296.0, 598.0, 812.0]:
		_draw_tree(Vector2(x, 382.0), 13.0)
	for x in [218.0, 486.0, 720.0, 944.0]:
		_draw_lamp(Vector2(x, 502.0))
	# Subtle parking-lot apron between sidewalk and lot curb.
	draw_rect(Rect2(98.0, 516.0, 884.0, 64.0), Color(0.06, 0.09, 0.22, 0.22))
	draw_line(Vector2(104.0, 520.0), Vector2(976.0, 520.0), Color(0.85, 0.92, 1.0, 0.055), 2.0)


func _draw_bottom_street() -> void:
	draw_rect(Rect2(98.0, 1456.0, 884.0, 56.0), Color(0.06, 0.09, 0.22, 0.22))
	_draw_sidewalk(Rect2(62.0, 1512.0, 956.0, 18.0))
	_draw_road(Rect2(62.0, 1530.0, 956.0, 100.0))
	_draw_sidewalk(Rect2(62.0, 1630.0, 956.0, 20.0))
	_draw_crosswalk(Vector2(148.0, 1536.0), 8, false)
	_draw_crosswalk(Vector2(790.0, 1536.0), 8, false)
	for x in [304.0, 610.0, 820.0]:
		_draw_tree(Vector2(x, 1640.0), 13.0)
	for x in [220.0, 490.0, 724.0, 942.0]:
		_draw_lamp(Vector2(x, 1510.0))
	_draw_rooftop(Rect2(84.0, 1668.0, 226.0, 74.0), 2)
	_draw_rooftop(Rect2(338.0, 1674.0, 172.0, 68.0), 1)
	_draw_rooftop(Rect2(590.0, 1668.0, 190.0, 74.0), 2)
	_draw_rooftop(Rect2(806.0, 1676.0, 186.0, 66.0), 1)


func _draw_side_walk(area: Rect2) -> void:
	# Narrow pavement strips beside the lot, very low contrast.
	var left := Rect2(area.position.x + 12.0, 548.0, 34.0, 884.0)
	var right := Rect2(area.end.x - 46.0, 548.0, 34.0, 884.0)
	for strip in [left, right]:
		var strip_rect: Rect2 = strip
		draw_rect(strip_rect, Color(0.14, 0.18, 0.35, 0.28))
		var step := 74.0
		var sy: float = strip_rect.position.y + step
		while sy < strip_rect.end.y:
			draw_line(Vector2(strip_rect.position.x, sy), Vector2(strip_rect.end.x, sy), Color(1, 1, 1, 0.035), 2.0)
			sy += step
		draw_line(Vector2(strip_rect.position.x, strip_rect.position.y), Vector2(strip_rect.position.x, strip_rect.end.y), CURB_COLOR, 2.0)
	_draw_tree(Vector2(left.position.x + 17.0, 1050.0), 11.0)
	_draw_tree(Vector2(right.position.x + 17.0, 1050.0), 11.0)


func _draw_rooftop(rect: Rect2, detail_count: int) -> void:
	Style.gradient_round_rect(self, rect, 12.0, ROOF_FILL, Color("#18204a"), 6)
	Style.outline_round_rect(self, rect, 12.0, ROOF_OUTLINE, 2.5, 6)
	var inset := rect.grow(-8.0)
	Style.outline_round_rect(self, inset, 8.0, ROOF_DETAIL, 2.0, 6)
	for i in detail_count:
		var cx := rect.position.x + rect.size.x * (0.28 + 0.38 * float(i))
		var cy := rect.position.y + rect.size.y * 0.46
		var box := Rect2(cx - 17.0, cy - 11.0, 34.0, 22.0)
		draw_rect(box, Color(0.55, 0.65, 0.95, 0.075))
		Style.outline_round_rect(self, box, 4.0, ROOF_DETAIL, 1.5, 4)
		draw_line(Vector2(cx - 10.0, cy), Vector2(cx + 10.0, cy), ROOF_DETAIL, 1.5)
		draw_line(Vector2(cx, cy - 6.0), Vector2(cx, cy + 6.0), ROOF_DETAIL, 1.5)


func _draw_sidewalk(rect: Rect2) -> void:
	draw_rect(rect, SIDEWALK_COLOR)
	draw_line(Vector2(rect.position.x, rect.position.y), Vector2(rect.end.x, rect.position.y), CURB_COLOR, 2.0)
	draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.end.y), Color(0.03, 0.05, 0.14, 0.35), 3.0)
	var x := rect.position.x + 36.0
	while x < rect.end.x:
		draw_line(Vector2(x, rect.position.y + 3.0), Vector2(x, rect.end.y - 3.0), Color(1, 1, 1, 0.05), 1.5)
		x += 56.0


func _draw_road(rect: Rect2) -> void:
	Style.gradient_round_rect(self, rect, 6.0, Color("#171f47"), ROAD_COLOR, 4)
	var center_y := rect.position.y + rect.size.y * 0.5
	var x := rect.position.x + 18.0
	var dash_w := 46.0
	var gap := 38.0
	while x + dash_w < rect.end.x - 12.0:
		draw_rect(Rect2(x, center_y - 3.0, dash_w, 6.0), LANE_MARK)
		x += dash_w + gap
	draw_line(Vector2(rect.position.x + 6.0, rect.position.y + 5.0), Vector2(rect.end.x - 6.0, rect.position.y + 5.0), Color(1, 1, 1, 0.045), 2.0)


func _draw_crosswalk(origin: Vector2, bars: int, vertical: bool) -> void:
	for i in bars:
		if vertical:
			draw_rect(Rect2(origin.x + float(i) * 16.0, origin.y, 8.0, 76.0), CROSSWALK_MARK)
		else:
			draw_rect(Rect2(origin.x + float(i) * 17.0, origin.y, 9.0, 88.0), CROSSWALK_MARK)


func _draw_tree(center: Vector2, radius: float) -> void:
	Style.fill_ellipse(self, center + Vector2(2.0, 4.0), Vector2(radius * 1.05, radius * 0.72), Color(0.02, 0.03, 0.12, 0.28))
	Style.fill_ellipse(self, center, Vector2(radius, radius * 0.92), TREE_FILL, 18)
	Style.fill_ellipse(self, center + Vector2(-radius * 0.22, -radius * 0.24), Vector2(radius * 0.52, radius * 0.46), Color(0.40, 0.74, 0.60, 0.26), 14)
	var rim := Style.circle_points(center, radius, 18)
	rim.append(rim[0])
	draw_polyline(rim, TREE_RIM, 1.8, true)
	draw_circle(center, radius * 0.16, Color(0.30, 0.19, 0.12, 0.55))


func _draw_lamp(center: Vector2) -> void:
	Style.fill_ellipse(self, center, Vector2(13.0, 9.0), LAMP_GLOW, 14)
	draw_circle(center, 3.6, LAMP_CORE)
	draw_circle(center, 1.8, Color("#fff2ce"))
