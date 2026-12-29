class_name GoodsShelfView
extends Node2D
## Vector-drawn shelf board: glossy back panel, recessed capacity sockets and a
## bright shelf plank. Selection glow, shake and bounce helpers for juice.

const Style := preload("res://scripts/ui/arcade_style.gd")

var shelf_width := 948.0
var shelf_height := 200.0
var capacity := 4
var item_size := 120.0
var slot_centers_local: Array[Vector2] = []
var lip_height := 30.0
var lip_bottom_margin := 8.0
var index := 0
var selected := false
var _shaking := false


func setup(p_width: float, p_height: float, p_capacity: int, p_item_size: float, p_slot_centers: Array[Vector2], p_index: int) -> void:
	shelf_width = p_width
	shelf_height = p_height
	capacity = p_capacity
	item_size = p_item_size
	slot_centers_local = p_slot_centers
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
	for off in [Vector2(-8, 0), Vector2(8, 0), Vector2(-5, 0), Vector2(5, 0)]:
		tw.tween_property(self, "position", base + off, 0.03)
	tw.tween_property(self, "position", base, 0.03)
	tw.tween_callback(func() -> void: _shaking = false)


func bounce() -> void:
	var base := scale
	var tw := create_tween()
	tw.tween_property(self, "scale", base * 1.025, 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "scale", base, 0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _draw() -> void:
	var w := shelf_width
	var h := shelf_height
	var r := minf(34.0, h * 0.26)

	# Shadow under the board.
	Style.gradient_round_rect(self, Rect2(0.0, 8.0, w, h), r, Color(0.02, 0.02, 0.10, 0.34), Color(0.02, 0.02, 0.10, 0.20), 8)

	# Glossy back panel.
	Style.gradient_round_rect(self, Rect2(0.0, 0.0, w, h), r, Color("#27336b"), Color("#141b44"), 8)
	Style.outline_round_rect(self, Rect2(0.0, 0.0, w, h), r, Style.OUTLINE_DEEP, 5.0, 8)
	Style.outline_round_rect(self, Rect2(5.0, 5.0, w - 10.0, h - 10.0), maxf(r - 5.0, 8.0), Color("#4b5fa4"), 2.0, 8)

	# Recessed slot sockets show the shelf capacity.
	var socket_size := item_size * 0.98
	for c in slot_centers_local:
		var socket_rect := Rect2(c - Vector2(socket_size, socket_size) * 0.5, Vector2(socket_size, socket_size))
		Style.gradient_round_rect(self, socket_rect, socket_size * 0.24, Color(0.04, 0.05, 0.16, 0.55), Color(0.04, 0.05, 0.16, 0.32), 6)
		Style.outline_round_rect(self, socket_rect, socket_size * 0.24, Color(0.55, 0.65, 1.0, 0.11), 2.0, 6)
		Style.gradient_round_rect(
			self,
			Rect2(socket_rect.position.x + socket_size * 0.14, socket_rect.position.y + 4.0, socket_size * 0.72, 6.0),
			3.0,
			Color(0.55, 0.65, 1.0, 0.10),
			Color(0.55, 0.65, 1.0, 0.0),
			4
		)

	# Bright shelf plank / front lip.
	var lip_rect := Rect2(8.0, h - lip_height - lip_bottom_margin, w - 16.0, lip_height)
	Style.gradient_round_rect(self, Rect2(lip_rect.position + Vector2(0.0, 5.0), lip_rect.size), lip_height * 0.5, Color(0.02, 0.02, 0.10, 0.36), Color(0.02, 0.02, 0.10, 0.24), 8)
	Style.gradient_round_rect(self, lip_rect, lip_height * 0.5, Color("#f4f8ff"), Color("#9db2df"), 8)
	Style.outline_round_rect(self, lip_rect, lip_height * 0.5, Color("#161d47"), 3.5, 8)
	Style.gradient_round_rect(
		self,
		Rect2(lip_rect.position.x + lip_rect.size.x * 0.08, lip_rect.position.y + 4.0, lip_rect.size.x * 0.84, lip_height * 0.32),
		lip_height * 0.16,
		Color(1.0, 1.0, 1.0, 0.75),
		Color(1.0, 1.0, 1.0, 0.05),
		6
	)

	if selected:
		Style.outline_round_rect(self, Rect2(-9.0, -9.0, w + 18.0, h + 18.0), r + 9.0, Color(1.0, 0.83, 0.25, 0.32), 10.0, 8)
		Style.outline_round_rect(self, Rect2(-4.0, -4.0, w + 8.0, h + 8.0), r + 4.0, Color("#ffd45e"), 6.0, 8)
