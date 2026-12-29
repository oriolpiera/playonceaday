class_name FarmSceneView
extends Node2D
## Painted farm scene: barn/coop (grows with coop level), fenced grass yard with
## nest sockets for ground eggs, tray sockets, and HUD stat pills (coins, feed,
## coop level). Pure drawing + layout helpers; no game state besides layout.

const Style := preload("res://scripts/ui/arcade_style.gd")

var coop_level := 0
var slot_count := 4
var tray_slot_count := 6

# Layout constants (root coordinates, 1080x1920).
const YARD_RECT := Rect2(68.0, 648.0, 944.0, 524.0)
const TRAY_RECT := Rect2(64.0, 1202.0, 952.0, 152.0)
const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const FEED_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const COOP_PILL := Rect2(692.0, 288.0, 324.0, 84.0)
const FARMER_ANCHOR := Vector2(132.0, 1044.0)
const SELLER_ANCHOR := Vector2(948.0, 1044.0)


func configure(p_coop_level: int, p_slot_count: int, p_tray_slot_count: int) -> void:
	coop_level = p_coop_level
	slot_count = maxi(1, p_slot_count)
	tray_slot_count = maxi(1, p_tray_slot_count)
	queue_redraw()


func nest_center(slot: int) -> Vector2:
	var per_row := 5
	var row := slot / per_row
	var col := slot % per_row
	var in_row := mini(per_row, maxi(1, slot_count - row * per_row))
	var x := 540.0 + (float(col) - float(in_row - 1) * 0.5) * 150.0
	var y := 978.0 + float(row) * 108.0
	return Vector2(x, y)


func tray_center(i: int) -> Vector2:
	var n := maxi(1, tray_slot_count)
	var x := 590.0 + (float(i) - float(n - 1) * 0.5) * 74.0
	return Vector2(x, 1278.0)


func chicken_anchor(i: int, total: int) -> Vector2:
	var row0 := mini(7, total)
	var row := 0 if i < row0 else 1
	var cols := row0 if row == 0 else maxi(1, total - row0)
	var col := i if row == 0 else i - row0
	var x := 540.0 + (float(col) - float(cols - 1) * 0.5) * 118.0
	var y := 752.0 if row == 0 else 854.0
	return Vector2(x, y)


func worker_anchor(kind: String) -> Vector2:
	return FARMER_ANCHOR if kind == "farmer" else SELLER_ANCHOR


func barn_center() -> Vector2:
	return Vector2(237.0, 560.0)


func _outlined_ellipse(center: Vector2, radii: Vector2, fill: Color, line: float) -> void:
	Style.fill_ellipse(self, center, radii + Vector2(line, line), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, center, radii, fill)


func _draw() -> void:
	_draw_fence()
	_draw_barn()
	_draw_yard()
	_draw_nests()
	_draw_tray()
	_draw_stat_pills()


func _draw_fence() -> void:
	var rail := Color("#f4f8ff")
	var outline := Style.OUTLINE_DEEP
	for y in [636.0, 668.0]:
		draw_line(Vector2(608.0, y), Vector2(1004.0, y), outline, 16.0, true)
		draw_line(Vector2(608.0, y), Vector2(1004.0, y), rail, 8.0, true)
	for i in 8:
		var x := 620.0 + float(i) * 53.0
		var post := Rect2(x - 8.0, 624.0, 16.0, 62.0)
		Style.gradient_round_rect(self, Rect2(post.position - Vector2(3.0, 3.0), post.size + Vector2(6.0, 6.0)), 8.0, outline, outline, 4)
		Style.gradient_round_rect(self, post, 8.0, Color("#ffffff"), Color("#c9d6f0"), 4)


func _draw_barn() -> void:
	var outline := Style.OUTLINE_DEEP
	# Shadow.
	Style.fill_ellipse(self, Vector2(250.0, 648.0), Vector2(190.0, 22.0), Color(0.02, 0.02, 0.10, 0.30))

	# Coop wings added by each coop level (drawn first, behind the main barn).
	for k in range(1, coop_level + 1):
		var wx := 362.0 + float(k - 1) * 118.0
		var wing_body := Rect2(wx, 512.0, 104.0, 134.0)
		var wing_roof := PackedVector2Array([
			Vector2(wx - 12.0, 516.0), Vector2(wx + 52.0, 470.0), Vector2(wx + 116.0, 516.0),
		])
		var roof_out := PackedVector2Array()
		for p in wing_roof:
			roof_out.append(Vector2(wx + 52.0, 516.0) + (p - Vector2(wx + 52.0, 516.0)) * 1.12)
		draw_colored_polygon(roof_out, outline)
		Style.gradient_polygon(self, wing_roof, Color("#b8473c"), Color("#8c2e2a"))
		var body_out := wing_body.grow(4.0)
		Style.gradient_round_rect(self, body_out, 10.0, outline, outline, 4)
		Style.gradient_round_rect(self, wing_body, 10.0, Color("#e4674f") if k % 2 == 1 else Color("#d95a45"), Color("#b23d33"), 4)
		# Little lit window with cross panes.
		var win := Rect2(wx + 34.0, 548.0, 36.0, 36.0)
		Style.gradient_round_rect(self, win.grow(4.0), 7.0, outline, outline, 4)
		Style.gradient_round_rect(self, win, 7.0, Color("#ffe9a8"), Color("#e8b64a"), 4)
		draw_line(Vector2(wx + 52.0, 548.0), Vector2(wx + 52.0, 584.0), outline, 3.0, true)
		draw_line(Vector2(wx + 34.0, 566.0), Vector2(wx + 70.0, 566.0), outline, 3.0, true)

	# Main barn roof.
	var roof := PackedVector2Array([Vector2(88.0, 474.0), Vector2(237.0, 386.0), Vector2(386.0, 474.0)])
	var roof_out := PackedVector2Array()
	for p in roof:
		roof_out.append(Vector2(237.0, 474.0) + (p - Vector2(237.0, 474.0)) * 1.13)
	draw_colored_polygon(roof_out, outline)
	Style.gradient_polygon(self, roof, Color("#c2473c"), Color("#8e2b2a"))
	draw_line(Vector2(94.0, 470.0), Vector2(237.0, 398.0), Color(1, 1, 1, 0.18), 6.0, true)

	# Main barn body.
	var body := Rect2(112.0, 470.0, 250.0, 176.0)
	Style.gradient_round_rect(self, body.grow(4.0), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, body, 10.0, Color("#e2564a"), Color("#b23a32"), 4)
	# White trim band.
	Style.gradient_round_rect(self, Rect2(112.0, 470.0, 250.0, 16.0), 6.0, Color("#f4f8ff"), Color("#d5e0f5"), 4)
	draw_line(Vector2(116.0, 486.0), Vector2(358.0, 486.0), outline, 3.0, true)
	# Loft window.
	draw_circle(Vector2(237.0, 528.0), 27.0, outline)
	draw_circle(Vector2(237.0, 528.0), 21.0, Color("#ffe9a8"))
	draw_line(Vector2(216.0, 528.0), Vector2(258.0, 528.0), outline, 4.0, true)
	draw_line(Vector2(237.0, 507.0), Vector2(237.0, 549.0), outline, 4.0, true)
	# Big double door with white cross.
	var door := Rect2(195.0, 556.0, 84.0, 90.0)
	Style.gradient_round_rect(self, door.grow(4.0), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, door, 10.0, Color("#6b2c18"), Color("#4a1c0f"), 4)
	draw_line(Vector2(199.0, 560.0), Vector2(275.0, 642.0), Color("#f4f8ff"), 7.0, true)
	draw_line(Vector2(275.0, 560.0), Vector2(199.0, 642.0), Color("#f4f8ff"), 7.0, true)
	draw_line(Vector2(237.0, 560.0), Vector2(237.0, 642.0), outline, 4.0, true)


func _draw_yard() -> void:
	var rect := YARD_RECT
	var radius := 46.0
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 8.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.35), Color(0.02, 0.02, 0.10, 0.22), 8)
	Style.gradient_round_rect(self, rect, radius, Color("#57a962"), Color("#2f7547"), 8)
	Style.outline_round_rect(self, rect, radius, Style.OUTLINE_DEEP, 6.0, 8)
	Style.outline_round_rect(self, rect.grow(-8.0), radius - 7.0, Color(1, 1, 1, 0.14), 3.0, 8)
	# Deterministic grass tufts.
	var seeds := [0.06, 0.13, 0.24, 0.33, 0.44, 0.56, 0.64, 0.73, 0.82, 0.9]
	for i in seeds.size():
		var fx: float = rect.position.x + rect.size.x * float(seeds[i])
		var fy: float = rect.position.y + 34.0 + float((i * 37) % 90)
		draw_line(Vector2(fx, fy), Vector2(fx - 7.0, fy - 12.0), Color(0.15, 0.42, 0.22, 0.55), 4.0, true)
		draw_line(Vector2(fx, fy), Vector2(fx, fy - 15.0), Color(0.15, 0.42, 0.22, 0.55), 4.0, true)
		draw_line(Vector2(fx, fy), Vector2(fx + 7.0, fy - 12.0), Color(0.15, 0.42, 0.22, 0.55), 4.0, true)
		var fy2: float = rect.position.y + rect.size.y - 36.0 - float((i * 53) % 70)
		draw_line(Vector2(fx + 30.0, fy2), Vector2(fx + 24.0, fy2 - 11.0), Color(0.15, 0.42, 0.22, 0.45), 4.0, true)
		draw_line(Vector2(fx + 30.0, fy2), Vector2(fx + 36.0, fy2 - 11.0), Color(0.15, 0.42, 0.22, 0.45), 4.0, true)


func _draw_nests() -> void:
	for slot in slot_count:
		var c := nest_center(slot)
		_outlined_ellipse(c + Vector2(0.0, 4.0), Vector2(54.0, 32.0), Color("#b9853c"), 4.0)
		Style.fill_ellipse(self, c, Vector2(41.0, 22.0), Color("#6d4a1f"))
		Style.fill_ellipse(self, c + Vector2(0.0, -3.0), Vector2(38.0, 17.0), Color("#2a1c0c"))
		# Straw strands around the rim.
		for a in [0.35, 1.15, 2.0, 2.8]:
			var p0 := c + Vector2(cos(a) * 44.0, sin(a) * 26.0)
			var p1 := c + Vector2(cos(a + 0.35) * 56.0, sin(a + 0.35) * 33.0)
			draw_line(p0, p1, Color("#ffd98a"), 4.0, true)


func _draw_tray() -> void:
	Style.glossy_tray(self, TRAY_RECT, 40.0)
	for i in tray_slot_count:
		var c := tray_center(i)
		Style.recessed_socket(self, Rect2(c.x - 29.0, c.y - 35.0, 58.0, 70.0), 16.0)


func _draw_stat_pills() -> void:
	for pill in [MONEY_PILL, FEED_PILL, COOP_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Feed bag icon.
	var fc := Vector2(FEED_PILL.position.x + 48.0, FEED_PILL.position.y + 42.0)
	var bag := Rect2(fc.x - 21.0, fc.y - 17.0, 42.0, 40.0)
	Style.gradient_round_rect(self, bag.grow(4.0), 10.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bag, 10.0, Color("#e2b06a"), Color("#b47c3c"), 4)
	draw_colored_polygon(PackedVector2Array([
		Vector2(fc.x - 15.0, fc.y - 16.0), Vector2(fc.x - 8.0, fc.y - 27.0), Vector2(fc.x - 3.0, fc.y - 16.0),
	]), Style.OUTLINE_DEEP)
	draw_colored_polygon(PackedVector2Array([
		Vector2(fc.x + 15.0, fc.y - 16.0), Vector2(fc.x + 8.0, fc.y - 27.0), Vector2(fc.x + 3.0, fc.y - 16.0),
	]), Style.OUTLINE_DEEP)
	draw_line(Vector2(fc.x - 17.0, fc.y - 14.0), Vector2(fc.x + 17.0, fc.y - 14.0), Color("#8a5a26"), 5.0, true)
	for gp in [Vector2(-9.0, 2.0), Vector2(0.0, 6.0), Vector2(9.0, 2.0), Vector2(0.0, -4.0)]:
		draw_circle(fc + gp, 4.0, Color("#ffe9a8"))

	# Little coop icon.
	var bc := Vector2(COOP_PILL.position.x + 48.0, COOP_PILL.position.y + 44.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bc.x - 26.0, bc.y - 4.0), Vector2(bc.x, bc.y - 28.0), Vector2(bc.x + 26.0, bc.y - 4.0),
	]), Style.OUTLINE_DEEP)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bc.x - 20.0, bc.y - 5.0), Vector2(bc.x, bc.y - 22.0), Vector2(bc.x + 20.0, bc.y - 5.0),
	]), Color("#c2473c"))
	var bbody := Rect2(bc.x - 18.0, bc.y - 5.0, 36.0, 24.0)
	Style.gradient_round_rect(self, bbody.grow(3.5), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bbody, 5.0, Color("#e2564a"), Color("#b23a32"), 4)
	Style.gradient_round_rect(self, Rect2(bc.x - 6.0, bc.y + 3.0, 12.0, 16.0), 3.0, Color("#5c2413"), Color("#3d170b"), 4)
