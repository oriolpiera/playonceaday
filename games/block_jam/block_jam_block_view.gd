class_name BlockJamBlockView
extends Node2D
## Vector-drawn glossy coloured block. Local origin is the block's top-left cell.

const Style := preload("res://scripts/ui/arcade_style.gd")

var color_hex := "#ff5d73"
var color := Color("#ff5d73")
var block_w := 1
var block_h := 1
var cell_size := 100.0
var selected := false
var wobble_offset := Vector2.ZERO:
	set(v):
		wobble_offset = v
		queue_redraw()
var _wobble_tw: Tween


func setup(hex: String, w: int, h: int, p_cell_size: float) -> void:
	color_hex = hex
	color = Color(hex)
	block_w = w
	block_h = h
	cell_size = p_cell_size
	queue_redraw()


func set_selected(v: bool) -> void:
	if selected == v:
		return
	selected = v
	queue_redraw()


func wobble() -> void:
	if _wobble_tw != null and _wobble_tw.is_valid():
		_wobble_tw.kill()
	wobble_offset = Vector2.ZERO
	_wobble_tw = create_tween()
	for off in [Vector2(-8.0, 0.0), Vector2(8.0, 0.0), Vector2(-6.0, 0.0), Vector2(6.0, 0.0)]:
		_wobble_tw.tween_property(self, "wobble_offset", off, 0.035)
	_wobble_tw.tween_property(self, "wobble_offset", Vector2.ZERO, 0.035)


func stop_wobble() -> void:
	if _wobble_tw != null and _wobble_tw.is_valid():
		_wobble_tw.kill()
	_wobble_tw = null
	wobble_offset = Vector2.ZERO


func _draw() -> void:
	draw_set_transform(wobble_offset, 0.0, Vector2.ONE)
	var w := float(block_w) * cell_size
	var h := float(block_h) * cell_size
	var margin := maxf(3.0, cell_size * 0.045)
	var rect := Rect2(margin, margin, w - margin * 2.0, h - margin * 2.0)
	var radius := minf(cell_size * 0.22, minf(rect.size.x, rect.size.y) * 0.28)

	if selected:
		Style.gradient_round_rect(self, rect.grow(8.0), radius + 8.0, Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.10), 8)
		Style.outline_round_rect(self, rect.grow(4.0), radius + 4.0, Color(1, 1, 1, 0.92), 4.0, 8)

	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, cell_size * 0.06), rect.size), radius, Color(0.02, 0.03, 0.12, 0.44), Color(0.02, 0.03, 0.12, 0.26), 6)
	Style.gradient_round_rect(self, rect, radius, Style.OUTLINE, Style.OUTLINE_DEEP, 6)
	var inset := maxf(2.0, cell_size * 0.04)
	var inner := rect.grow(-inset)
	var inner_rad := maxf(radius - inset, 4.0)
	Style.gradient_round_rect(self, inner, inner_rad, color.lightened(0.24), color.darkened(0.22), 6)
	Style.outline_round_rect(self, inner, inner_rad, Color(1, 1, 1, 0.22), maxf(1.5, cell_size * 0.016), 6)

	var gloss_h := inner.size.y * (0.22 if block_h == 1 else 0.27)
	var gw := inner.size.x * 0.78
	var gloss := Rect2(inner.position.x + (inner.size.x - gw) * 0.5, inner.position.y + inner.size.y * 0.07, gw, gloss_h)
	Style.gradient_round_rect(self, gloss, minf(gloss.size.y * 0.45, inner_rad * 0.75), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.02), 4)
	draw_circle(inner.position + Vector2(inner.size.x * 0.16, inner.size.y * 0.15), maxf(2.5, cell_size * 0.035), Color(1, 1, 1, 0.55))
	draw_circle(inner.position + Vector2(inner.size.x * 0.86, inner.size.y * 0.86), maxf(2.0, cell_size * 0.028), Color(0, 0, 0, 0.14))
