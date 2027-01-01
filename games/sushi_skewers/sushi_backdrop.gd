class_name SushiBackdrop
extends Node2D
## Warm sushi-bar backdrop: hinoki wood planks, lacquer-red and gold frame,
## cream paper panels, wooden skewer wells and sushi-themed HUD pills.

const Style := preload("res://scripts/ui/arcade_style.gd")

var screen_size := Vector2(1080.0, 1920.0)
var draw_frame := true
var frame_rect := Rect2(28.0, 248.0, 1024.0, 1132.0)
var frame_radius := 58.0
var frame_grid := true
var bench_rects: Array[Rect2] = []
var bench_radius := 24.0
var tray_rect := Rect2()
var tray_radius := 46.0
var track_rect := Rect2()
var track_radius := 90.0
var title_pill_rect := Rect2(310.0, 20.0, 460.0, 78.0)
var mode_pill_rect := Rect2(40.0, 40.0, 200.0, 54.0)
var progress_pill_rect := Rect2()


func _draw() -> void:
	_draw_wood_field()
	_draw_motifs()
	if draw_frame:
		_draw_sushi_frame()
	if tray_rect.size.x > 0.0 and tray_rect.size.y > 0.0:
		Style.glossy_tray(self, tray_rect, tray_radius)
	for rect in bench_rects:
		_draw_bench(rect)
	if track_rect.size.x > 0.0 and track_rect.size.y > 0.0:
		Style.board_track(self, track_rect, track_radius)
	_draw_pills()


func _draw_wood_field() -> void:
	var w := screen_size.x
	var h := screen_size.y
	Style.gradient_polygon(
		self,
		PackedVector2Array([Vector2.ZERO, Vector2(w, 0.0), Vector2(w, h), Vector2(0.0, h)]),
		Color("#f6ddb0"),
		Color("#e7b87b")
	)
	var plank_h := 104.0
	var idx := 0
	var y := 0.0
	while y < h:
		if idx % 2 == 0:
			draw_rect(Rect2(0.0, y, w, plank_h), Color(1.0, 0.94, 0.78, 0.045))
		else:
			draw_rect(Rect2(0.0, y, w, plank_h), Color(0.45, 0.25, 0.10, 0.045))
		draw_line(Vector2(0.0, y), Vector2(w, y), Color(0.42, 0.24, 0.10, 0.22), 3.0)
		for g in 3:
			var base_y := y + 22.0 + float(g) * 26.0 + float((idx * 17 + g * 11) % 13)
			var pts := PackedVector2Array()
			var x := -20.0
			var phase := float(idx * 19 + g * 37)
			while x <= w + 20.0:
				var wobble := sin(x * 0.014 + phase) * 2.3 + sin(x * 0.005 + phase * 1.7) * 1.4
				pts.append(Vector2(x, base_y + wobble))
				x += 40.0
			draw_polyline(pts, Color(0.52, 0.31, 0.13, 0.09), 2.0, true)
		y += plank_h
		idx += 1
	# Soft vignette at the edges for depth.
	Style.fill_ellipse(self, Vector2(w * 0.5, h * 0.43), Vector2(w * 0.62, h * 0.52), Color(1.0, 0.93, 0.78, 0.10), 48)


func _draw_motifs() -> void:
	var w := screen_size.x
	var h := screen_size.y
	# Faint rising-sun disc behind the header.
	draw_circle(Vector2(w * 0.5, 86.0), 126.0, Color(0.80, 0.27, 0.16, 0.085))
	draw_arc(Vector2(w * 0.5, 86.0), 126.0, 0.0, TAU, 64, Color(0.72, 0.23, 0.13, 0.16), 3.0, true)
	# Seigaiha wave arcs along the footer.
	var wave := Color(0.56, 0.33, 0.15, 0.13)
	var spacing := 56.0
	for row in 2:
		var cy := h + 10.0 - float(row) * 24.0
		var offset := spacing * 0.5 if row % 2 == 1 else 0.0
		var cx := 6.0 + offset
		while cx <= w + spacing:
			for k in 3:
				var rr := 26.0 - float(k) * 8.0
				draw_arc(Vector2(cx, cy), rr, PI, TAU, 16, wave, 2.0, true)
			cx += spacing
	# Scattered sakura petals near the outer margins.
	var petals := [
		[Vector2(62.0, 188.0), 15.0, Color(1.0, 0.64, 0.72, 0.55)],
		[Vector2(1012.0, 186.0), 13.0, Color(1.0, 0.66, 0.74, 0.50)],
		[Vector2(74.0, 1842.0), 14.0, Color(1.0, 0.68, 0.76, 0.52)],
		[Vector2(1004.0, 1816.0), 16.0, Color(1.0, 0.64, 0.72, 0.48)],
		[Vector2(190.0, 1902.0), 11.0, Color(1.0, 0.72, 0.79, 0.42)],
		[Vector2(900.0, 1900.0), 12.0, Color(1.0, 0.70, 0.78, 0.42)],
	]
	for p in petals:
		_draw_blossom(p[0], p[1], p[2])


func _draw_blossom(center: Vector2, r: float, color: Color) -> void:
	for i in 5:
		var a := TAU * float(i) / 5.0 - PI * 0.5
		var petal := center + Vector2(cos(a), sin(a)) * r * 0.62
		Style.fill_ellipse(self, petal, Vector2(r * 0.48, r * 0.36), color, 12)
	draw_circle(center, r * 0.22, Color(1.0, 0.86, 0.44, minf(color.a + 0.18, 0.9)))


func _draw_sushi_frame() -> void:
	var rect := frame_rect
	var rad := frame_radius
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 14.0), rect.size), rad + 2.0, Color(0.18, 0.08, 0.03, 0.36), Color(0.18, 0.08, 0.03, 0.24), 8)
	# Lacquer-red outer rim with a gold inlay.
	Style.gradient_round_rect(self, rect, rad, Color("#963624"), Color("#5c1c12"), 8)
	Style.outline_round_rect(self, rect, rad, Color("#2a0d08"), 5.0, 8)
	Style.outline_round_rect(self, rect.grow(-7.0), maxf(rad - 7.0, 6.0), Color("#e8b95f"), 2.5, 8)
	# Light hinoki bevel.
	var r2 := rect.grow(-13.0)
	Style.gradient_round_rect(self, r2, maxf(rad - 12.0, 6.0), Color("#f6d8a2"), Color("#d9aa66"), 8)
	Style.outline_round_rect(self, r2, maxf(rad - 12.0, 6.0), Color("#6c3e1c"), 3.0, 8)
	# Warm wooden play surface.
	var r3 := rect.grow(-23.0)
	var panel_rad := maxf(rad - 20.0, 6.0)
	Style.gradient_round_rect(self, r3, panel_rad, Color("#d8b07a"), Color("#c08f5a"), 8)
	Style.outline_round_rect(self, r3, panel_rad, Color("#5a3318"), 4.0, 8)
	var inner := r3.grow(-18.0)
	if inner.size.x > 20.0 and inner.size.y > 20.0:
		draw_rect(inner, Color(1.0, 0.94, 0.80, 0.05))
		var y := inner.position.y + 36.0
		while y < inner.end.y:
			draw_line(Vector2(inner.position.x + 10.0, y), Vector2(inner.end.x - 10.0, y), Color(0.42, 0.24, 0.10, 0.075), 2.0)
			y += 64.0
		var x := inner.position.x + 180.0
		var col_i := 0
		while x < inner.end.x - 20.0:
			var off := 32.0 if col_i % 2 == 0 else -32.0
			draw_line(Vector2(x, inner.position.y + 8.0 + maxf(off, 0.0)), Vector2(x, inner.position.y + 40.0 + maxf(off, 0.0)), Color(0.42, 0.24, 0.10, 0.06), 2.0)
			x += 180.0
			col_i += 1


func _draw_bench(rect: Rect2) -> void:
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 5.0), rect.size), bench_radius, Color(0.14, 0.07, 0.03, 0.34), Color(0.14, 0.07, 0.03, 0.22), 6)
	Style.gradient_round_rect(self, rect, bench_radius, Color("#97653c"), Color("#744828"), 6)
	Style.outline_round_rect(self, rect, bench_radius, Color("#3d2110"), 3.0, 6)
	var inner := rect.grow(-5.0)
	Style.outline_round_rect(self, inner, maxf(bench_radius - 4.0, 4.0), Color(0.10, 0.05, 0.02, 0.36), 2.0, 6)
	Style.gradient_round_rect(self, Rect2(rect.position.x + 10.0, rect.position.y + 3.0, rect.size.x - 20.0, 7.0), 4.0, Color(1.0, 0.90, 0.70, 0.18), Color(1.0, 0.90, 0.70, 0.0), 4)


func _draw_pills() -> void:
	if title_pill_rect.size.x > 0.0 and title_pill_rect.size.y > 0.0:
		Style.glossy_pill(self, title_pill_rect, title_pill_rect.size.y * 0.5, Color("#d5533a"), Color("#952719"), Color("#ffd98a"), 0.22)
	if mode_pill_rect.size.x > 0.0 and mode_pill_rect.size.y > 0.0:
		Style.glossy_pill(self, mode_pill_rect, mode_pill_rect.size.y * 0.5, Color("#65402a"), Color("#3d2314"), Color("#e0b166"), 0.10)
	if progress_pill_rect.size.x > 0.0 and progress_pill_rect.size.y > 0.0:
		Style.glossy_pill(self, progress_pill_rect, progress_pill_rect.size.y * 0.5, Color("#5c2f22"), Color("#351711"), Color("#e0b166"), 0.08)
