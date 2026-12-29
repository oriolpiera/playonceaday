class_name SushiIngredientView
extends Node2D
## Vector-drawn sushi piece. Six ingredient kinds with distinct colour and
## pattern: rice, salmon, tuna, egg, avocado, shrimp.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Palette := ["#fff3d9", "#ff8a4c", "#ef476f", "#ffd23f", "#52c96a", "#f78fb3"]

var kind := 0
var piece_size := 72.0
var color := Color("#fff3d9")
var next_hint := false
var served := false
var glow := false


func setup(p_kind: int, p_size: float) -> void:
	kind = p_kind
	piece_size = p_size
	color = Color(Palette[posmod(kind, Palette.size())])
	queue_redraw()


func set_next_hint(value: bool) -> void:
	if next_hint == value:
		return
	next_hint = value
	queue_redraw()


func set_served(value: bool) -> void:
	if served == value:
		return
	served = value
	modulate = Color(1.0, 1.0, 1.0, 0.24) if served else Color.WHITE
	queue_redraw()


func set_glow(value: bool) -> void:
	if glow == value:
		return
	glow = value
	queue_redraw()


func _draw() -> void:
	var s := piece_size
	var r := s * 0.44
	Style.fill_ellipse(self, Vector2(0.0, r * 0.86), Vector2(r * 0.82, r * 0.24), Color(0.02, 0.02, 0.10, 0.34))

	if next_hint or glow:
		var ring_color := Color("#ffd45e") if next_hint else Color(1.0, 1.0, 1.0, 0.55)
		draw_circle(Vector2.ZERO, r + s * 0.11, Color(ring_color.r, ring_color.g, ring_color.b, 0.22))
		draw_arc(Vector2.ZERO, r + s * 0.06, 0.0, TAU, 40, ring_color, maxf(2.5, s * 0.05), true)

	# Rice base roll.
	var base_rect := Rect2(-r, -r, r * 2.0, r * 2.0)
	Style.gradient_round_rect(self, Rect2(base_rect.position + Vector2(0.0, s * 0.05), base_rect.size), r, Color(0.02, 0.02, 0.10, 0.28), Color(0.02, 0.02, 0.10, 0.16), 8)
	Style.gradient_round_rect(self, base_rect, r, Color("#fffdf7"), Color("#e6d8bd"), 8)
	Style.outline_round_rect(self, base_rect, r, Color("#3a2c25"), maxf(2.5, s * 0.045), 8)

	_draw_topping(s, r)

	# Glossy highlight.
	Style.gradient_round_rect(
		self,
		Rect2(-r * 0.62, -r * 0.66, r * 0.86, r * 0.34),
		r * 0.17,
		Color(1.0, 1.0, 1.0, 0.55),
		Color(1.0, 1.0, 1.0, 0.02),
		6
	)


func _draw_topping(s: float, r: float) -> void:
	match kind:
		0:
			# Rice: dark nori band across the middle.
			Style.gradient_round_rect(self, Rect2(-r * 0.72, -r * 0.22, r * 1.44, r * 0.44), r * 0.08, Color("#2e5d45"), Color("#1b3c2c"), 6)
			Style.outline_round_rect(self, Rect2(-r * 0.72, -r * 0.22, r * 1.44, r * 0.44), r * 0.08, Color("#11261b"), maxf(1.5, s * 0.028), 6)
			for i in 3:
				var x := -r * 0.4 + float(i) * r * 0.4
				draw_circle(Vector2(x, -r * 0.46), maxf(1.5, s * 0.02), Color(0.85, 0.75, 0.58, 0.55))
		1:
			# Salmon: orange centre with white marbling stripes.
			Style.gradient_circle(self, Vector2.ZERO, r * 0.68, color.lightened(0.22), color.darkened(0.12))
			Style.outline_round_rect(self, Rect2(-r * 0.68, -r * 0.68, r * 1.36, r * 1.36), r * 0.68, color.darkened(0.28), maxf(1.5, s * 0.028), 8)
			for i in 3:
				var off := -r * 0.32 + float(i) * r * 0.30
				draw_line(Vector2(off - r * 0.22, -r * 0.42), Vector2(off + r * 0.22, r * 0.42), Color(1.0, 0.95, 0.86, 0.78), maxf(2.0, s * 0.032), true)
		2:
			# Tuna: deep red centre with lighter arcs.
			Style.gradient_circle(self, Vector2.ZERO, r * 0.68, color.lightened(0.10), color.darkened(0.22))
			Style.outline_round_rect(self, Rect2(-r * 0.68, -r * 0.68, r * 1.36, r * 1.36), r * 0.68, color.darkened(0.35), maxf(1.5, s * 0.028), 8)
			draw_arc(Vector2(-r * 0.08, r * 0.05), r * 0.36, -PI * 0.75, PI * 0.25, 16, Color(1.0, 0.72, 0.78, 0.72), maxf(2.0, s * 0.03), true)
			draw_arc(Vector2(r * 0.14, -r * 0.06), r * 0.32, PI * 0.25, PI * 1.15, 16, Color(1.0, 0.72, 0.78, 0.55), maxf(2.0, s * 0.028), true)
		3:
			# Egg: yellow tamago with a pale band and orange yolk dot.
			Style.gradient_round_rect(self, Rect2(-r * 0.62, -r * 0.52, r * 1.24, r * 1.04), r * 0.2, color.lightened(0.20), color.darkened(0.10), 8)
			Style.outline_round_rect(self, Rect2(-r * 0.62, -r * 0.52, r * 1.24, r * 1.04), r * 0.2, color.darkened(0.35), maxf(1.5, s * 0.028), 8)
			Style.gradient_round_rect(self, Rect2(-r * 0.58, -r * 0.10, r * 1.16, r * 0.24), r * 0.05, Color("#fff7e0"), Color("#eadfc4"), 5)
			draw_circle(Vector2.ZERO, r * 0.2, Color("#ff9f1c"))
		4:
			# Avocado: green centre, dark rim and brown pit.
			Style.gradient_circle(self, Vector2.ZERO, r * 0.68, color.lightened(0.25), color.darkened(0.18))
			Style.outline_round_rect(self, Rect2(-r * 0.68, -r * 0.68, r * 1.36, r * 1.36), r * 0.68, Color("#246b38"), maxf(2.5, s * 0.044), 8)
			draw_circle(Vector2.ZERO, r * 0.26, Color("#8a5a2b"))
			draw_circle(Vector2(-r * 0.06, -r * 0.06), r * 0.09, Color("#c18c56"))
		5:
			# Shrimp: pink centre, pale stripes and little tail.
			Style.gradient_circle(self, Vector2.ZERO, r * 0.68, color.lightened(0.26), color.darkened(0.10))
			Style.outline_round_rect(self, Rect2(-r * 0.68, -r * 0.68, r * 1.36, r * 1.36), r * 0.68, color.darkened(0.32), maxf(1.5, s * 0.028), 8)
			for i in 2:
				var y := -r * 0.18 + float(i) * r * 0.36
				draw_arc(Vector2(0.0, y), r * 0.42, PI * 0.15, PI * 0.85, 12, Color(1.0, 0.95, 0.90, 0.85), maxf(2.2, s * 0.036), true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(r * 0.36, -r * 0.18), Vector2(r * 0.78, -r * 0.42), Vector2(r * 0.62, r * 0.06),
			]), Color("#ff9f6e"))
