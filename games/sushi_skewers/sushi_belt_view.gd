class_name SushiBeltView
extends Node2D
## Circular conveyor table: glossy rim, rotating slats on a ring track,
## recessed plate pads (one per belt slot) and a cute chef centerpiece.

const Style := preload("res://scripts/ui/arcade_style.gd")
const CHEF_SPRITE_PATH := "res://assets/sushi_skewers/chef.png"
const ROTATION_SPEED := 0.18  # rad/s: a slow, calm conveyor

static var _chef_texture: Texture2D = null
static var _chef_checked := false

var outer_r := 218.0
var inner_r := 132.0
var ring_r := 175.0
var capacity := 5
var piece_size := 76.0
var _phase := 0.0


static func _chef_sprite() -> Texture2D:
	if not _chef_checked:
		_chef_checked = true
		if ResourceLoader.exists(CHEF_SPRITE_PATH):
			_chef_texture = load(CHEF_SPRITE_PATH) as Texture2D
	return _chef_texture


func setup(p_outer: float, p_inner: float, p_ring: float, p_capacity: int, p_piece_size: float) -> void:
	outer_r = p_outer
	inner_r = p_inner
	ring_r = p_ring
	capacity = maxi(1, p_capacity)
	piece_size = p_piece_size
	queue_redraw()


func slot_angle(slot: int) -> float:
	return -PI * 0.5 + _phase + TAU * float(posmod(slot, capacity)) / float(capacity)


func slot_local_center(slot: int) -> Vector2:
	var a := slot_angle(slot)
	return Vector2(cos(a), sin(a)) * ring_r


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * ROTATION_SPEED, TAU)
	queue_redraw()


func _draw() -> void:
	# Shadow under the round table.
	Style.fill_ellipse(self, Vector2(0.0, outer_r * 0.86), Vector2(outer_r * 1.02, outer_r * 0.30), Color(0.18, 0.08, 0.03, 0.36))

	# Lacquered wood outer rim with bronze inlay.
	Style.gradient_circle(self, Vector2.ZERO, outer_r + 7.0, Color("#87552f"), Color("#3e2313"))
	draw_circle(Vector2.ZERO, outer_r + 1.0, Color("#2a140b"))
	draw_arc(Vector2.ZERO, outer_r + 2.0, 0.0, TAU, 96, Color("#1c0c07"), 5.0, true)
	draw_arc(Vector2.ZERO, outer_r - 5.0, 0.0, TAU, 96, Color(0.91, 0.74, 0.42, 0.65), 3.0, true)

	# Conveyor track band.
	Style.gradient_circle(self, Vector2.ZERO, outer_r - 10.0, Color("#4a2e1e"), Color("#23140c"))
	draw_arc(Vector2.ZERO, outer_r - 10.0, 0.0, TAU, 96, Color("#140a06"), 4.0, true)

	# Rotating belt slats around the ring.
	var slats := 28
	for k in slats:
		var a := _phase + TAU * float(k) / float(slats)
		var dir := Vector2(cos(a), sin(a))
		var p1 := dir * (inner_r + 10.0)
		var p2 := dir * (outer_r - 20.0)
		draw_line(p1, p2, Color(0.96, 0.80, 0.55, 0.22), 4.0, true)
		draw_line(p1 + Vector2(0.0, 2.0), p2 + Vector2(0.0, 2.0), Color(0.10, 0.05, 0.02, 0.35), 2.0, true)

	# Rotating charcoal-lacquer sushi plates with bronze rims and red motif.
	var pad_r := piece_size * 0.5 + 3.0
	for i in capacity:
		var a := slot_angle(i)
		var c := slot_local_center(i)
		draw_circle(c, pad_r, Color(0.09, 0.07, 0.06, 0.78))
		draw_circle(c, pad_r * 0.86, Color("#3b3431"))
		draw_arc(c, pad_r * 0.86, 0.0, TAU, 36, Color("#d9a85d"), 2.5, true)
		draw_circle(c, pad_r * 0.68, Color("#231d1b"))
		# Glossy highlight and red dot rotate with the plate so motion reads.
		draw_arc(c, pad_r * 0.62, a - PI * 0.78, a - PI * 0.28, 14, Color(1.0, 0.94, 0.80, 0.32), 3.0, true)
		draw_circle(c + Vector2(cos(a + 2.35), sin(a + 2.35)) * pad_r * 0.38, pad_r * 0.12, Color(1.0, 0.93, 0.78, 0.20))
		draw_circle(c + Vector2(cos(a + 0.75), sin(a + 0.75)) * pad_r * 0.70, pad_r * 0.10, Color("#c34a32"))

	# Inner sushi-bar counter with glossy gold trim.
	var inner_glow_r := inner_r - 3.0
	Style.gradient_circle(self, Vector2.ZERO, inner_glow_r + 6.0, Color("#f6d68a"), Color("#9c6b2a"))
	draw_circle(Vector2.ZERO, inner_glow_r, Color("#2c120e"))
	Style.gradient_circle(self, Vector2.ZERO, inner_glow_r - 5.0, Color("#b13e33"), Color("#5a1915"))
	draw_arc(Vector2.ZERO, inner_glow_r - 5.0, 0.0, TAU, 80, Color("#2a0907"), 4.0, true)
	draw_arc(Vector2.ZERO, inner_glow_r - 13.0, 0.0, TAU, 80, Color(1.0, 0.85, 0.55, 0.16), 2.5, true)

	# Small decorative maki dots around the platter.
	for k in 8:
		var a := TAU * float(k) / 8.0 + 0.35
		var p := Vector2(cos(a), sin(a)) * (inner_glow_r - 27.0)
		draw_circle(p, 7.5, Color("#fff3d9"))
		draw_circle(p, 4.2, Color("#ff8a4c") if k % 2 == 0 else Color("#52c96a"))

	_draw_chef()

	# Glossy highlight on the rim (top-left arc).
	draw_arc(Vector2.ZERO, outer_r - 18.0, -PI * 0.78, -PI * 0.34, 32, Color(1.0, 1.0, 1.0, 0.28), 6.0, true)
	Style.fill_ellipse(self, Vector2(-outer_r * 0.30, -outer_r * 0.72), Vector2(outer_r * 0.34, outer_r * 0.10), Color(1.0, 1.0, 1.0, 0.18))


func _draw_chef() -> void:
	var chef_tex := _chef_sprite()
	if chef_tex != null:
		var draw_size := inner_r * 1.58
		draw_texture_rect(chef_tex, Rect2(-draw_size * 0.5, -draw_size * 0.5 + 9.0, draw_size, draw_size), false)
		return
	# Shoulders / chef jacket.
	Style.fill_ellipse(self, Vector2(0.0, 46.0), Vector2(48.0, 34.0), Color("#f4f7ff"))
	Style.fill_ellipse(self, Vector2(0.0, 58.0), Vector2(36.0, 22.0), Color("#3b58a6"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14.0, 34.0), Vector2(14.0, 34.0), Vector2(0.0, 62.0),
	]), Color("#263a78"))
	# Neck and head.
	Style.fill_ellipse(self, Vector2(0.0, 18.0), Vector2(30.0, 31.0), Color("#f2bf94"))
	draw_circle(Vector2(-29.0, 20.0), 6.0, Color("#f2bf94"))
	draw_circle(Vector2(29.0, 20.0), 6.0, Color("#f2bf94"))
	# Cheek blush, eyes, smile.
	draw_circle(Vector2(-18.0, 28.0), 6.0, Color(1.0, 0.55, 0.55, 0.38))
	draw_circle(Vector2(18.0, 28.0), 6.0, Color(1.0, 0.55, 0.55, 0.38))
	draw_circle(Vector2(-11.0, 20.0), 4.2, Color("#1b1b2f"))
	draw_circle(Vector2(11.0, 20.0), 4.2, Color("#1b1b2f"))
	draw_arc(Vector2(0.0, 28.0), 9.0, PI * 0.15, PI * 0.85, 12, Color("#7a3b32"), 3.0, true)
	# Blue headband.
	Style.gradient_round_rect(self, Rect2(-32.0, 0.0, 64.0, 11.0), 5.5, Color("#5da2ff"), Color("#2f6bd0"), 6)
	draw_circle(Vector2(30.0, 5.0), 8.0, Color("#3d82e6"))
	# Chef hat.
	Style.gradient_round_rect(self, Rect2(-26.0, -26.0, 52.0, 22.0), 8.0, Color("#ffffff"), Color("#dbe4f5"), 6)
	draw_circle(Vector2(-22.0, -30.0), 15.0, Color("#ffffff"))
	draw_circle(Vector2(0.0, -38.0), 18.0, Color("#ffffff"))
	draw_circle(Vector2(22.0, -30.0), 15.0, Color("#ffffff"))
	draw_arc(Vector2.ZERO, 29.0, PI * 1.19, PI * 1.81, 20, Color("#cfdaef"), 3.0, true)
	# Tiny moustache.
	Style.fill_ellipse(self, Vector2(-7.0, 31.0), Vector2(8.0, 3.5), Color("#5b3a29"))
	Style.fill_ellipse(self, Vector2(7.0, 31.0), Vector2(8.0, 3.5), Color("#5b3a29"))
