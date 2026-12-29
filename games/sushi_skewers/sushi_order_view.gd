class_name SushiOrderView
extends Node2D
## Active customer card: face avatar, order recipe grid and next-piece highlight.

const Style := preload("res://scripts/ui/arcade_style.gd")
const IngredientView := preload("res://games/sushi_skewers/sushi_ingredient_view.gd")

const HAIR_COLORS := ["#5b3a29", "#2e2a3a", "#c26a3a", "#d9b44a", "#7a4fa3", "#3a7d7c"]
const SKIN_COLORS := ["#f7c9a3", "#e8b18a", "#f2d3b3", "#c98d63", "#ffd9bd", "#a9714b"]
const SHIRTS := ["#3d9bff", "#22d39a", "#ff5d73", "#a56bff", "#ff9f1c", "#ff7ad9"]

var order_id := -1
var recipe: Array = []
var progress := 0
var card_size := Vector2(280.0, 348.0)
var icons: Array = []
var highlighted := false
var _shaking := false
var _active := false


func setup(p_order_id: int, p_recipe: Array, p_progress: int, p_size: Vector2) -> void:
	_clear_icons()
	order_id = p_order_id
	recipe = p_recipe.duplicate()
	progress = p_progress
	card_size = p_size
	_active = true
	visible = true
	_build_icons()
	_refresh_icons()
	queue_redraw()


func set_empty() -> void:
	_clear_icons()
	order_id = -1
	recipe = []
	progress = 0
	_active = false
	visible = false
	queue_redraw()


func has_order() -> bool:
	return _active and order_id >= 0


func update_progress(p_progress: int) -> void:
	progress = p_progress
	_refresh_icons()


func set_highlighted(value: bool) -> void:
	if highlighted == value:
		return
	highlighted = value
	queue_redraw()


func bounce() -> void:
	var base := scale
	var tw := create_tween()
	tw.tween_property(self, "scale", base * 1.035, 0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "scale", base, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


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


func cell_center_local(piece_index: int) -> Vector2:
	if piece_index >= 0 and piece_index < icons.size():
		return (icons[piece_index] as Node2D).position
	return card_size * 0.5


func _clear_icons() -> void:
	for icon in icons:
		if icon != null and is_instance_valid(icon):
			icon.queue_free()
	icons.clear()


func _build_icons() -> void:
	var count := recipe.size()
	if count <= 0:
		return
	var w := card_size.x
	var h := card_size.y
	var avatar_r := clampf(w * 0.155, 30.0, 42.0)
	var grid_top := avatar_r * 2.0 + 34.0
	var grid_rect := Rect2(12.0, grid_top, w - 24.0, h - grid_top - 14.0)
	var cols := mini(4, count)
	var rows := int(ceil(float(count) / float(cols)))
	var gap := 7.0
	var cell_w := (grid_rect.size.x - 10.0 - gap * float(cols - 1)) / float(cols)
	var cell_h := (grid_rect.size.y - 10.0 - gap * float(rows - 1)) / float(rows)
	var cell := clampf(minf(cell_w, cell_h), 28.0, 62.0)
	var icon_size := cell * 0.88
	var grid_w := cell * float(cols) + gap * float(cols - 1)
	var grid_h := cell * float(rows) + gap * float(rows - 1)
	var start_x := grid_rect.position.x + (grid_rect.size.x - grid_w) * 0.5 + cell * 0.5
	var start_y := grid_rect.position.y + (grid_rect.size.y - grid_h) * 0.5 + cell * 0.5
	for i in count:
		var col := i % cols
		var row := i / cols
		var icon = IngredientView.new()
		icon.setup(int(recipe[i]), icon_size)
		icon.position = Vector2(start_x + float(col) * (cell + gap), start_y + float(row) * (cell + gap))
		add_child(icon)
		icons.append(icon)


func _refresh_icons() -> void:
	for i in icons.size():
		var icon = icons[i]
		if icon == null:
			continue
		var served := i < progress
		icon.set_served(served)
		icon.set_next_hint(i == progress)
		icon.set_glow(false)
		icon.scale = Vector2(1.12, 1.12) if i == progress and not served else Vector2.ONE
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var w := card_size.x
	var h := card_size.y
	var r := 28.0

	Style.gradient_round_rect(self, Rect2(0.0, 6.0, w, h), r, Color(0.02, 0.02, 0.10, 0.36), Color(0.02, 0.02, 0.10, 0.22), 8)
	Style.gradient_round_rect(self, Rect2(0.0, 0.0, w, h), r, Color("#31468a"), Color("#182452"), 8)
	Style.outline_round_rect(self, Rect2(0.0, 0.0, w, h), r, Style.OUTLINE_DEEP, 4.5, 8)
	Style.outline_round_rect(self, Rect2(4.5, 4.5, w - 9.0, h - 9.0), r - 4.0, Color("#586eaf"), 2.0, 8)

	if highlighted:
		draw_circle(Vector2(w * 0.5, h * 0.5), w * 0.62, Color(1.0, 0.83, 0.25, 0.10))
		Style.outline_round_rect(self, Rect2(-8.0, -8.0, w + 16.0, h + 16.0), r + 8.0, Color(1.0, 0.83, 0.25, 0.35), 9.0, 8)
		Style.outline_round_rect(self, Rect2(-3.0, -3.0, w + 6.0, h + 6.0), r + 3.0, Color("#ffd45e"), 5.0, 8)

	# Customer avatar.
	var avatar_r := clampf(w * 0.155, 30.0, 42.0)
	var cx := w * 0.5
	var cy := avatar_r + 14.0
	var skin := Color(SKIN_COLORS[posmod(order_id, SKIN_COLORS.size())])
	var hair := Color(HAIR_COLORS[posmod(order_id * 3 + 1, HAIR_COLORS.size())])
	var shirt := Color(SHIRTS[posmod(order_id * 5 + 2, SHIRTS.size())])

	draw_circle(Vector2(cx, cy), avatar_r + 5.0, Color(0.07, 0.10, 0.27, 0.9))
	draw_circle(Vector2(cx, cy), avatar_r, Color("#f4f7ff"))
	# Shoulders.
	Style.fill_ellipse(self, Vector2(cx, cy + avatar_r * 0.80), Vector2(avatar_r * 0.72, avatar_r * 0.42), shirt)
	# Hair back and face.
	draw_circle(Vector2(cx, cy - avatar_r * 0.16), avatar_r * 0.62, hair)
	Style.fill_ellipse(self, Vector2(cx, cy + avatar_r * 0.08), Vector2(avatar_r * 0.48, avatar_r * 0.50), skin)
	# Hair cap and fringe.
	draw_arc(Vector2(cx, cy - avatar_r * 0.15), avatar_r * 0.50, PI * 1.08, PI * 1.92, 20, hair, avatar_r * 0.24, true)
	Style.fill_ellipse(self, Vector2(cx - avatar_r * 0.28, cy - avatar_r * 0.26), Vector2(avatar_r * 0.20, avatar_r * 0.14), hair)
	Style.fill_ellipse(self, Vector2(cx + avatar_r * 0.28, cy - avatar_r * 0.26), Vector2(avatar_r * 0.20, avatar_r * 0.14), hair)
	# Eyes and smile.
	draw_circle(Vector2(cx - avatar_r * 0.20, cy + avatar_r * 0.04), avatar_r * 0.075, Color("#1b1b2f"))
	draw_circle(Vector2(cx + avatar_r * 0.20, cy + avatar_r * 0.04), avatar_r * 0.075, Color("#1b1b2f"))
	draw_arc(Vector2(cx, cy + avatar_r * 0.22), avatar_r * 0.20, PI * 0.15, PI * 0.85, 12, Color("#7a3b32"), maxf(2.0, avatar_r * 0.07), true)
	# Blush.
	draw_circle(Vector2(cx - avatar_r * 0.36, cy + avatar_r * 0.16), avatar_r * 0.085, Color(1.0, 0.55, 0.55, 0.35))
	draw_circle(Vector2(cx + avatar_r * 0.36, cy + avatar_r * 0.16), avatar_r * 0.085, Color(1.0, 0.55, 0.55, 0.35))

	# Recipe tray.
	var grid_top := avatar_r * 2.0 + 34.0
	var tray := Rect2(10.0, grid_top, w - 20.0, h - grid_top - 12.0)
	Style.gradient_round_rect(self, tray, 18.0, Color(0.05, 0.07, 0.19, 0.55), Color(0.05, 0.07, 0.19, 0.32), 6)
	Style.outline_round_rect(self, tray, 18.0, Color(0.60, 0.70, 1.0, 0.14), 2.0, 6)

	# Order progress pill.
	var font := ThemeDB.fallback_font
	var total := recipe.size()
	var txt := "%d / %d" % [mini(progress, total), total]
	draw_string(font, Vector2(0.0, grid_top - 10.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w, 19, Color("#b9c8f0"))
