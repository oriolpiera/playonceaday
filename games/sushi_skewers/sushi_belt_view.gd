class_name SushiBeltView
extends Node2D
## Decorative conveyor belt track with animated moving slats.

const Style := preload("res://scripts/ui/arcade_style.gd")

var belt_size := Vector2(952.0, 132.0)
var _phase := 0.0


func setup(p_size: Vector2) -> void:
	belt_size = p_size
	queue_redraw()


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * 90.0, 64.0)
	queue_redraw()


func _draw() -> void:
	var w := belt_size.x
	var h := belt_size.y
	var inset := 12.0
	var rect := Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0)
	Style.gradient_round_rect(self, rect, 34.0, Color("#2d3554"), Color("#171d38"), 8)
	Style.outline_round_rect(self, rect, 34.0, Style.OUTLINE_DEEP, 4.0, 8)
	Style.outline_round_rect(self, rect.grow(-5.0), 30.0, Color("#53649c"), 2.0, 8)

	# Moving belt slats (kept inside the track bounds).
	var y0 := inset + 18.0
	var y1 := h - inset - 18.0
	var x := inset + 22.0 + _phase
	while x < w - inset - 22.0:
		if x > inset + 16.0:
			draw_line(Vector2(x, y0), Vector2(x, y1), Color(0.62, 0.70, 0.98, 0.20), 4.0, true)
		x += 64.0

	# Rollers at both ends.
	for cx in [inset + 26.0, w - inset - 26.0]:
		draw_circle(Vector2(cx, h * 0.5), 21.0, Color("#0e142c"))
		draw_circle(Vector2(cx, h * 0.5), 15.0, Color("#7f92cc"))
		draw_circle(Vector2(cx, h * 0.5), 6.0, Color("#333f6b"))
