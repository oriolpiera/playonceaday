class_name GoodsBackdrop
extends Node2D
## Bright supermarket backdrop: ComfyUI supermarket aisle art behind a fresh
## mint-tiled frame and glossy store-sign HUD pills.

const Style := preload("res://scripts/ui/arcade_style.gd")
const BG_PATH := "res://assets/goods_sort/supermarket_bg.png"

static var _bg_texture: Texture2D = null
static var _bg_checked := false

var screen_size := Vector2(1080.0, 1920.0)
var frame_rect := Rect2(28.0, 248.0, 1024.0, 1580.0)
var frame_radius := 58.0
var frame_grid := true
var title_pill_rect := Rect2(310.0, 20.0, 460.0, 78.0)
var mode_pill_rect := Rect2(40.0, 40.0, 200.0, 54.0)
var progress_pill_rect := Rect2()


static func _background_sprite() -> Texture2D:
	if not _bg_checked:
		_bg_checked = true
		if ResourceLoader.exists(BG_PATH):
			_bg_texture = load(BG_PATH) as Texture2D
	return _bg_texture


func _draw() -> void:
	_draw_background()
	_draw_frame()
	_draw_pills()


func _draw_background() -> void:
	var w := screen_size.x
	var h := screen_size.y
	var tex := _background_sprite()
	if tex != null:
		# Texture is authored at 9:16, matching the 1080x1920 canvas.
		draw_texture_rect(tex, Rect2(0.0, 0.0, w, h), false)
	else:
		Style.gradient_polygon(
			self,
			PackedVector2Array([Vector2.ZERO, Vector2(w, 0.0), Vector2(w, h), Vector2(0.0, h)]),
			Color("#e4f4ec"),
			Color("#b9ddce")
		)
		for side in 2:
			var sx := 24.0 if side == 0 else w - 164.0
			for row in 4:
				var sy := 250.0 + float(row) * 360.0
				Style.gradient_round_rect(self, Rect2(sx, sy, 140.0, 300.0), 24.0, Color("#fff8e8"), Color("#e2cfa9"), 6)
				for k in 3:
					draw_circle(Vector2(sx + 48.0 + float(k % 2) * 42.0, sy + 80.0 + float(k) * 70.0), 22.0, Color(0.9, 0.55, 0.4, 0.55))
	# Soft top/bottom veils keep HUD labels readable over the aisle photo.
	Style.gradient_polygon(
		self,
		PackedVector2Array([Vector2.ZERO, Vector2(w, 0.0), Vector2(w, 280.0), Vector2(0.0, 280.0)]),
		Color(0.05, 0.27, 0.22, 0.36),
		Color(0.05, 0.27, 0.22, 0.0)
	)
	Style.gradient_polygon(
		self,
		PackedVector2Array([Vector2(0.0, h - 230.0), Vector2(w, h - 230.0), Vector2(w, h), Vector2(0.0, h)]),
		Color(0.05, 0.27, 0.22, 0.0),
		Color(0.05, 0.27, 0.22, 0.40)
	)


func _draw_frame() -> void:
	var rect := frame_rect
	var rad := frame_radius
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 12.0), rect.size), rad + 2.0, Color(0.04, 0.18, 0.14, 0.36), Color(0.04, 0.18, 0.14, 0.24), 8)
	# Fresh teal outer rim with cream inlay.
	Style.gradient_round_rect(self, rect, rad, Color("#35b99b"), Color("#0c715f"), 8)
	Style.outline_round_rect(self, rect, rad, Color("#083f35"), 5.0, 8)
	Style.outline_round_rect(self, rect.grow(-7.0), maxf(rad - 7.0, 6.0), Color(1.0, 0.97, 0.87, 0.85), 2.5, 8)
	# Bright cream bevelled edge.
	var r2 := rect.grow(-13.0)
	Style.gradient_round_rect(self, r2, maxf(rad - 12.0, 6.0), Color("#fffdf7"), Color("#e7dabf"), 8)
	Style.outline_round_rect(self, r2, maxf(rad - 12.0, 6.0), Color("#8a6d4a"), 3.0, 8)
	# Pale mint tiled supermarket wall behind the shelves.
	var r3 := rect.grow(-23.0)
	var panel_rad := maxf(rad - 20.0, 6.0)
	Style.gradient_round_rect(self, r3, panel_rad, Color("#e4f4eb"), Color("#c6e1d4"), 8)
	Style.outline_round_rect(self, r3, panel_rad, Color("#4c7f6e"), 4.0, 8)
	var inner := r3.grow(-16.0)
	if inner.size.x > 40.0 and inner.size.y > 40.0:
		draw_rect(inner, Color(1.0, 1.0, 1.0, 0.10))
		var tile := 84.0
		var grid_col := Color(1.0, 1.0, 1.0, 0.34)
		var x := inner.position.x
		while x <= inner.end.x + 0.5:
			draw_line(Vector2(x, inner.position.y + 12.0), Vector2(x, inner.end.y - 12.0), grid_col, 2.0)
			x += tile
		var y := inner.position.y
		while y <= inner.end.y + 0.5:
			draw_line(Vector2(inner.position.x + 12.0, y), Vector2(inner.end.x - 12.0, y), grid_col, 2.0)
			y += tile
		# Soft ceiling-light wash from the top.
		Style.gradient_round_rect(self, Rect2(inner.position.x, inner.position.y, inner.size.x, 190.0), 10.0, Color(1.0, 1.0, 1.0, 0.24), Color(1.0, 1.0, 1.0, 0.0), 6)


func _draw_pills() -> void:
	if title_pill_rect.size.x > 0.0 and title_pill_rect.size.y > 0.0:
		Style.glossy_pill(self, title_pill_rect, title_pill_rect.size.y * 0.5, Color("#2ec29c"), Color("#0b7561"), Color("#c8f8e7"), 0.22)
	if mode_pill_rect.size.x > 0.0 and mode_pill_rect.size.y > 0.0:
		Style.glossy_pill(self, mode_pill_rect, mode_pill_rect.size.y * 0.5, Color("#fffaf0"), Color("#e8d9bd"), Color("#65b79f"), 0.12)
	if progress_pill_rect.size.x > 0.0 and progress_pill_rect.size.y > 0.0:
		Style.glossy_pill(self, progress_pill_rect, progress_pill_rect.size.y * 0.5, Color("#fffdf5"), Color("#e5d6ba"), Color("#4c9f87"), 0.12)
