class_name GoodsItemView
extends Node2D
## Vector-drawn goods item: glossy coloured tile with a distinct product icon.

const Style := preload("res://scripts/ui/arcade_style.gd")
const SPRITE_DIR := "res://assets/goods_sort/"
const SPRITE_NAMES := ["apple", "lemon", "pear", "bottle", "grapes", "candy"]

static var _sprite_cache: Dictionary = {}

var kind := 0
var color_hex := "#ff5d73"
var color := Color("#ff5d73")
var item_size := 120.0
var selected := false
var texture: Texture2D = null


static func sprite_for(p_kind: int) -> Texture2D:
	var idx := posmod(p_kind, SPRITE_NAMES.size())
	if _sprite_cache.has(idx):
		return _sprite_cache[idx]
	var tex: Texture2D = null
	var path: String = SPRITE_DIR + SPRITE_NAMES[idx] + ".png"
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_sprite_cache[idx] = tex
	return tex


func setup(p_kind: int, p_hex: String, p_size: float) -> void:
	kind = p_kind
	color_hex = p_hex
	color = Color(p_hex)
	item_size = p_size
	texture = sprite_for(kind)
	queue_redraw()


func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	queue_redraw()


func _draw() -> void:
	var s := item_size
	var half := s * 0.5

	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, half * 0.88), Vector2(half * 0.68, half * 0.16), Color(0.05, 0.18, 0.14, 0.26))

	if texture != null:
		var draw_size := s * 1.08
		draw_texture_rect(texture, Rect2(-draw_size * 0.5, -draw_size * 0.5, draw_size, draw_size), false)
		if selected:
			_draw_selection(s, half)
		return

	var rect := Rect2(-half, -half, s, s)
	# Glossy coloured tile.
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, s * 0.055), rect.size), s * 0.25, Color(0.02, 0.02, 0.10, 0.36), Color(0.02, 0.02, 0.10, 0.24), 8)
	Style.gradient_round_rect(self, rect, s * 0.25, color.lightened(0.30), color.darkened(0.22), 8)
	Style.outline_round_rect(self, rect, s * 0.25, Style.OUTLINE_DEEP, maxf(3.0, s * 0.052), 8)
	Style.outline_round_rect(self, rect.grow(-s * 0.055), s * 0.20, Color(1.0, 1.0, 1.0, 0.22), maxf(2.0, s * 0.026), 6)
	Style.gradient_round_rect(
		self,
		Rect2(rect.position.x + s * 0.14, rect.position.y + s * 0.08, s * 0.72, s * 0.26),
		s * 0.12,
		Color(1.0, 1.0, 1.0, 0.40),
		Color(1.0, 1.0, 1.0, 0.02),
		6
	)

	_draw_icon(s)
	if selected:
		_draw_selection(s, half)


func _draw_selection(s: float, half: float) -> void:
	Style.outline_round_rect(self, Rect2(-half - 9.0, -half - 9.0, s + 18.0, s + 18.0), s * 0.33, Color(1.0, 0.83, 0.25, 0.30), 10.0)
	Style.outline_round_rect(self, Rect2(-half - 2.0, -half - 2.0, s + 4.0, s + 4.0), s * 0.31, Color("#ffd45e"), 5.0)


func _draw_icon(s: float) -> void:
	var w := Color("#fff8ec")
	var stem := Color("#5d3318")
	var leaf := Color("#a8f0bd")
	match kind:
		0:
			_draw_apple(s, w, stem, leaf)
		1:
			_draw_lemon(s, w, stem, leaf)
		2:
			_draw_pear(s, w, stem, leaf)
		3:
			_draw_bottle(s, w)
		4:
			_draw_grapes(s, w, stem, leaf)
		_:
			_draw_candy(s, w)


func _draw_apple(s: float, w: Color, stem: Color, leaf: Color) -> void:
	var r := s * 0.15
	draw_circle(Vector2(-r * 0.58, s * 0.05), r, w)
	draw_circle(Vector2(r * 0.58, s * 0.05), r, w)
	draw_circle(Vector2(0.0, s * 0.11), r * 1.04, w)
	draw_circle(Vector2(0.0, s * 0.01), r * 0.92, w)
	draw_line(Vector2(0.0, -s * 0.16), Vector2(s * 0.025, -s * 0.26), stem, maxf(3.0, s * 0.036), true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(s * 0.02, -s * 0.21), Vector2(s * 0.15, -s * 0.27),
		Vector2(s * 0.10, -s * 0.17), Vector2(s * 0.02, -s * 0.16),
	]), leaf)


func _draw_lemon(s: float, w: Color, _stem: Color, leaf: Color) -> void:
	Style.fill_ellipse(self, Vector2(0.0, s * 0.05), Vector2(s * 0.20, s * 0.15), w)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-s * 0.18, -s * 0.02), Vector2(-s * 0.31, s * 0.05), Vector2(-s * 0.18, s * 0.12),
	]), w)
	draw_colored_polygon(PackedVector2Array([
		Vector2(s * 0.18, -s * 0.02), Vector2(s * 0.31, s * 0.05), Vector2(s * 0.18, s * 0.12),
	]), w)
	# Subtle segment highlight.
	draw_line(Vector2(-s * 0.10, s * 0.02), Vector2(s * 0.10, s * 0.02), Color(0.85, 0.75, 0.35, 0.55), maxf(2.0, s * 0.022), true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-s * 0.02, -s * 0.15), Vector2(s * 0.12, -s * 0.24),
		Vector2(s * 0.07, -s * 0.12),
	]), leaf)


func _draw_pear(s: float, w: Color, stem: Color, leaf: Color) -> void:
	draw_circle(Vector2(0.0, s * 0.12), s * 0.18, w)
	draw_circle(Vector2(0.0, -s * 0.06), s * 0.115, w)
	draw_rect(Rect2(-s * 0.08, -s * 0.05, s * 0.16, s * 0.12), w)
	draw_line(Vector2(0.0, -s * 0.16), Vector2(s * 0.025, -s * 0.26), stem, maxf(3.0, s * 0.036), true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(s * 0.02, -s * 0.21), Vector2(s * 0.14, -s * 0.27),
		Vector2(s * 0.09, -s * 0.17),
	]), leaf)


func _draw_bottle(s: float, w: Color) -> void:
	Style.gradient_round_rect(self, Rect2(-s * 0.13, -s * 0.03, s * 0.26, s * 0.30), s * 0.07, w, w.darkened(0.10), 6)
	Style.gradient_round_rect(self, Rect2(-s * 0.075, -s * 0.21, s * 0.15, s * 0.20), s * 0.04, w, w.darkened(0.08), 6)
	Style.gradient_round_rect(self, Rect2(-s * 0.105, -s * 0.27, s * 0.21, s * 0.085), s * 0.035, w, w.darkened(0.12), 6)
	# Colored label band.
	Style.gradient_round_rect(self, Rect2(-s * 0.13, s * 0.06, s * 0.26, s * 0.11), s * 0.015, color.lightened(0.10), color.darkened(0.05), 4)


func _draw_grapes(s: float, w: Color, stem: Color, leaf: Color) -> void:
	var r := s * 0.083
	var centers := [
		Vector2(0.0, -s * 0.13),
		Vector2(-s * 0.105, -s * 0.02), Vector2(s * 0.105, -s * 0.02),
		Vector2(-s * 0.052, s * 0.10), Vector2(s * 0.052, s * 0.10),
		Vector2(0.0, s * 0.20),
	]
	for c in centers:
		draw_circle(c, r, w)
	draw_line(Vector2(0.0, -s * 0.19), Vector2(0.0, -s * 0.29), stem, maxf(3.0, s * 0.036), true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.01, -s * 0.24), Vector2(s * 0.14, -s * 0.29),
		Vector2(s * 0.09, -s * 0.19),
	]), leaf)


func _draw_candy(s: float, w: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(-s * 0.14, s * 0.04), Vector2(-s * 0.31, -s * 0.06), Vector2(-s * 0.29, s * 0.14),
	]), w)
	draw_colored_polygon(PackedVector2Array([
		Vector2(s * 0.14, s * 0.04), Vector2(s * 0.31, -s * 0.06), Vector2(s * 0.29, s * 0.14),
	]), w)
	draw_circle(Vector2(0.0, s * 0.04), s * 0.16, w)
	# Coloured swirl accent on the candy.
	draw_arc(Vector2(0.0, s * 0.04), s * 0.075, -PI * 0.85, PI * 0.75, 16, color.lightened(0.15), maxf(3.0, s * 0.032), true)
