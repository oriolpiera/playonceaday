class_name NonogramClueView
extends Node2D
## Row or column clue chips with strike-through when satisfied and red warning
## state when the current fill makes the clue impossible.

const Draw := preload("res://scripts/ui/arcade_style.gd")

var clues: Array = []
var vertical := false
var view_size := Vector2(200.0, 100.0)
var font_size := 24
var chip_size := Vector2(44.0, 40.0)
var chip_gap := 4.0
var satisfied := false
var wrong := false
var _flash := 0.0


func setup(p_clues: Array, p_vertical: bool, p_size: Vector2, p_font_size: int, p_chip_size: Vector2, p_gap: float) -> void:
	clues = []
	for v in p_clues:
		clues.append(int(v))
	if clues.is_empty():
		clues.append(0)
	vertical = p_vertical
	view_size = p_size
	font_size = p_font_size
	chip_size = p_chip_size
	chip_gap = p_gap
	queue_redraw()


func set_satisfied(value: bool, animate: bool = true) -> void:
	if satisfied == value:
		return
	satisfied = value
	if satisfied and animate:
		_flash = 1.0
		var tw := create_tween()
		tw.tween_method(_set_flash, 1.0, 0.0, 0.32)
	queue_redraw()


func set_wrong(value: bool) -> void:
	if wrong == value:
		return
	wrong = value
	queue_redraw()


func _set_flash(v: float) -> void:
	_flash = v
	queue_redraw()


func _chip_rects() -> Array:
	var rects: Array = []
	var count := clues.size()
	if vertical:
		var total_h := float(count) * chip_size.y + float(maxi(count - 1, 0)) * chip_gap
		var start_y := view_size.y - total_h - 2.0
		var cx := (view_size.x - chip_size.x) * 0.5
		for i in count:
			rects.append(Rect2(cx, start_y + float(i) * (chip_size.y + chip_gap), chip_size.x, chip_size.y))
	else:
		var total_w := float(count) * chip_size.x + float(maxi(count - 1, 0)) * chip_gap
		var start_x := view_size.x - total_w - 2.0
		var cy := (view_size.y - chip_size.y) * 0.5
		for i in count:
			rects.append(Rect2(start_x + float(i) * (chip_size.x + chip_gap), cy, chip_size.x, chip_size.y))
	return rects


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var rects := _chip_rects()
	var top := Color("#2b376e")
	var bottom := Color("#1a2350")
	var rim := Color("#4d5f9f")
	var text_col := Color("#e8f1ff")
	if wrong:
		top = Color("#5a2438")
		bottom = Color("#3a1426")
		rim = Color("#ff6b81")
		text_col = Color("#ffc4cf")
	elif satisfied:
		top = Color("#1f4f57")
		bottom = Color("#153a41")
		rim = Color("#4fd1b0")
		text_col = Color("#b8f5e0")
	if _flash > 0.01:
		var f := clampf(_flash, 0.0, 1.0)
		top = top.lerp(Color("#fff2b0"), f * 0.55)
		bottom = bottom.lerp(Color("#ffe28a"), f * 0.45)
		rim = rim.lerp(Color("#fff7cc"), f * 0.65)
		text_col = text_col.lerp(Color("#ffffff"), f * 0.70)

	var radius := chip_size.y * 0.42
	var ascent := font.get_ascent(font_size)
	var descent := font.get_descent(font_size)
	for i in clues.size():
		var chip: Rect2 = rects[i]
		Draw.gradient_round_rect(self, Rect2(chip.position + Vector2(0.0, 3.0), chip.size), radius, Color(0.02, 0.02, 0.10, 0.34), Color(0.02, 0.02, 0.10, 0.22), 6)
		Draw.gradient_round_rect(self, chip, radius, top, bottom, 6)
		Draw.outline_round_rect(self, chip, radius, rim, 2.5, 6)
		var gloss := Rect2(chip.position.x + chip.size.x * 0.14, chip.position.y + chip.size.y * 0.10, chip.size.x * 0.72, chip.size.y * 0.26)
		Draw.gradient_round_rect(self, gloss, gloss.size.y * 0.5, Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.0), 4)
		var text := str(int(clues[i]))
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pos := Vector2(chip.position.x + (chip.size.x - ts.x) * 0.5, chip.position.y + chip.size.y * 0.5 + (ascent - descent) * 0.5)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.05, 0.07, 0.20, 0.75))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_col)
		if satisfied:
			var y := chip.position.y + chip.size.y * 0.5
			var x0 := chip.position.x + 3.0
			var x1 := chip.end.x - 3.0
			var w := maxf(2.0, float(font_size) * 0.10)
			draw_line(Vector2(x0, y + 1.5), Vector2(x1, y + 1.5), Color(0.04, 0.10, 0.12, 0.55), w, true)
			draw_line(Vector2(x0, y), Vector2(x1, y), Color("#b8f5e0"), w, true)
		elif wrong:
			var y2 := chip.position.y + chip.size.y * 0.5
			draw_line(Vector2(chip.position.x + 5.0, y2), Vector2(chip.end.x - 5.0, y2), Color(1.0, 0.42, 0.52, 0.85), 2.5, true)
