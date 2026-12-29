class_name BlockJamGateView
extends Node2D
## Vector-drawn coloured exit gate mounted on a board border edge.
## Local outward direction is -Y; the node is rotated for each border side.

const Style := preload("res://scripts/ui/arcade_style.gd")

var side := "top"
var index := 0
var span := 1
var color_hex := "#ff5d73"
var color := Color("#ff5d73")
var cell_size := 100.0
var depth := 34.0
var glow := 0.0
var _pulse_tw: Tween


func setup(gate: Dictionary, hex: String, p_cell_size: float, board_origin: Vector2, width: int, height: int) -> void:
	side = str(gate["side"])
	index = int(gate["index"])
	span = int(gate.get("span", 1))
	color_hex = hex
	color = Color(hex)
	cell_size = p_cell_size
	depth = p_cell_size * 0.36
	match side:
		"top":
			position = board_origin + Vector2((float(index) + float(span) * 0.5) * cell_size, 0.0)
			rotation = 0.0
		"right":
			position = board_origin + Vector2(float(width) * cell_size, (float(index) + float(span) * 0.5) * cell_size)
			rotation = PI * 0.5
		"bottom":
			position = board_origin + Vector2((float(index) + float(span) * 0.5) * cell_size, float(height) * cell_size)
			rotation = PI
		"left":
			position = board_origin + Vector2(0.0, (float(index) + float(span) * 0.5) * cell_size)
			rotation = -PI * 0.5
	set_process(false)
	queue_redraw()


func pulse() -> void:
	glow = 1.0
	if _pulse_tw != null and _pulse_tw.is_valid():
		_pulse_tw.kill()
	scale = Vector2.ONE
	_pulse_tw = create_tween()
	_pulse_tw.tween_property(self, "scale", Vector2(1.14, 1.14), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulse_tw.tween_property(self, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if glow > 0.0:
		glow = maxf(0.0, glow - delta * 2.8)
		queue_redraw()
		if glow <= 0.0:
			set_process(false)


func hit_test(screen_pos: Vector2) -> bool:
	var p := to_local(screen_pos)
	var half_w := float(span) * cell_size * 0.5 + 6.0
	return absf(p.x) <= half_w and p.y <= 10.0 and p.y >= -depth - 12.0


func _draw() -> void:
	var lw := float(span) * cell_size - 8.0
	var rad := depth * 0.46
	var rect := Rect2(-lw * 0.5, -depth, lw, depth + 4.0)

	if glow > 0.0:
		var glow_col := Color(color.r, color.g, color.b, 0.42 * glow)
		Style.gradient_round_rect(self, rect.grow(10.0 * glow), rad + 10.0, glow_col, Color(color.r, color.g, color.b, 0.06 * glow), 8)
		Style.outline_round_rect(self, rect.grow(8.0 * glow), rad + 8.0, Color(1, 1, 1, 0.65 * glow), 3.0, 8)

	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 5.0), rect.size), rad, Color(0.02, 0.02, 0.10, 0.40), Color(0.02, 0.02, 0.10, 0.22), 6)
	Style.gradient_round_rect(self, rect, rad, Style.OUTLINE, Style.OUTLINE_DEEP, 6)
	var inner := rect.grow(-3.0)
	var inner_rad := maxf(rad - 3.0, 4.0)
	Style.gradient_round_rect(self, inner, inner_rad, color.lightened(0.28), color.darkened(0.22), 6)
	Style.outline_round_rect(self, inner, inner_rad, Color(1, 1, 1, 0.30), maxf(2.0, cell_size * 0.018), 6)
	Style.gradient_round_rect(self, Rect2(inner.position.x + inner.size.x * 0.12, inner.position.y + inner.size.y * 0.12, inner.size.x * 0.76, inner.size.y * 0.26), 6.0, Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.0), 4)

	# Outward chevron + short stem.
	var cx := 0.0
	var cy := -depth * 0.52
	var arrow_w := cell_size * 0.15
	var arrow_h := cell_size * 0.10
	var arrow_col := Color(1, 1, 1, 0.94)
	var chevron := PackedVector2Array([
		Vector2(cx - arrow_w, cy + arrow_h),
		Vector2(cx, cy - arrow_h),
		Vector2(cx + arrow_w, cy + arrow_h),
	])
	draw_polyline(chevron, Style.OUTLINE, maxf(5.0, cell_size * 0.05), true)
	draw_polyline(chevron, arrow_col, maxf(3.0, cell_size * 0.028), true)
	draw_line(Vector2(cx, cy + arrow_h * 0.2), Vector2(cx, cy + arrow_h * 1.25), arrow_col, maxf(3.0, cell_size * 0.028), true)
