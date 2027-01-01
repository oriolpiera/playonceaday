class_name ParkingVehicleView
extends Node2D
## Top-down car/bus sprite, rendered with ComfyUI (Flux.2 Klein) when an asset
## exists for the colour/direction, with a vector-drawn fallback. Front points
## along the vehicle's facing direction (headlights + windshield mark the exit
## side). Logic lives in the controller and rules; this node only draws and
## plays bump/idle feedback.

const Style := preload("res://scripts/ui/arcade_style.gd")

const SPRITE_COLORS := ["red", "blue", "green", "yellow", "purple", "cyan"]
const SPRITE_DIR := "res://assets/parking_jam/"

static var _sprite_cache: Dictionary = {}

const BODY_COLORS := [
	[Color("#ff7085"), Color("#c9334b")],
	[Color("#4aa8ff"), Color("#1f60c4")],
	[Color("#36e0a4"), Color("#12906a")],
	[Color("#ffd04a"), Color("#cc9318")],
	[Color("#a982ff"), Color("#6338c9")],
	[Color("#45d9ec"), Color("#168b9e")],
]
const GLASS_TOP := Color("#c4e8ff")
const GLASS_BOTTOM := Color("#4d7fb8")
const GLASS_OUTLINE := Color("#15203f")
const HEADLIGHT_TOP := Color("#fff7c9")
const HEADLIGHT_BOTTOM := Color("#f0b43c")
const TAILLIGHT_TOP := Color("#ff8f9b")
const TAILLIGHT_BOTTOM := Color("#d63246")
const BODY_OUTLINE := Color("#12173c")

var vehicle_id := 0
var dir := 0
var length := 2
var is_bus := false
var cell_size := 100.0
var color_idx := 0
var home_pos := Vector2.ZERO
var texture: Texture2D = null
var _bump_tween: Tween


static func sprite_for(p_color: int, p_kind: String) -> Texture2D:
	var color_name: String = SPRITE_COLORS[posmod(p_color, SPRITE_COLORS.size())]
	var key := "%s_%d" % [p_kind, posmod(p_color, SPRITE_COLORS.size())]
	if _sprite_cache.has(key):
		return _sprite_cache[key]
	var tex: Texture2D = null
	for kind in [p_kind, "bus" if p_kind == "truck" else "car"]:
		var path := "%s%s_%s.png" % [SPRITE_DIR, kind, color_name]
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
			break
	_sprite_cache[key] = tex
	return tex


static func sprite_kind_for(p_vehicle: Dictionary) -> String:
	var vid := int(p_vehicle.get("id", 0))
	if int(p_vehicle.get("length", 2)) >= 3:
		return "truck" if vid % 3 == 1 else "bus"
	return "family" if vid % 3 == 2 else "car"


func setup(vehicle: Dictionary, p_cell_size: float, p_pos: Vector2) -> void:
	vehicle_id = int(vehicle["id"])
	dir = int(vehicle["dir"])
	length = int(vehicle["length"])
	is_bus = length >= 3
	cell_size = p_cell_size
	color_idx = int(vehicle.get("color", 0)) % BODY_COLORS.size()
	home_pos = p_pos
	position = p_pos
	texture = sprite_for(color_idx, sprite_kind_for(vehicle))
	queue_redraw()


func dir_vector() -> Vector2:
	match dir:
		0:
			return Vector2(0, -1)
		1:
			return Vector2(1, 0)
		2:
			return Vector2(0, 1)
	return Vector2(-1, 0)


func bump() -> void:
	if _bump_tween != null and _bump_tween.is_valid():
		_bump_tween.kill()
	position = home_pos
	scale = Vector2.ONE
	_bump_tween = create_tween()
	var forward := dir_vector() * 14.0
	_bump_tween.tween_property(self, "position", home_pos + forward, 0.06).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_bump_tween.parallel().tween_property(self, "scale", Vector2(0.95, 0.95), 0.06)
	_bump_tween.tween_property(self, "position", home_pos, 0.13).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	_bump_tween.parallel().tween_property(self, "scale", Vector2.ONE, 0.13)


func begin_exit() -> void:
	if _bump_tween != null and _bump_tween.is_valid():
		_bump_tween.kill()
	position = home_pos
	scale = Vector2.ONE


func _draw() -> void:
	if texture != null:
		_draw_sprite()
		return
	var angle := float(dir) * PI * 0.5
	draw_set_transform(Vector2.ZERO, angle, Vector2.ONE)

	var palette: Array = BODY_COLORS[color_idx]
	var top_color: Color = palette[0]
	var bottom_color: Color = palette[1]
	var w := cell_size * (0.68 if is_bus else 0.72)
	var body_h := cell_size * float(length) * (0.86 if is_bus else 0.82)
	var radius := w * (0.23 if is_bus else 0.30)

	# Soft ground shadow.
	Style.fill_ellipse(self, Vector2(3.0, 7.0), Vector2(w * 0.58, body_h * 0.52), Color(0.02, 0.02, 0.10, 0.32))

	# Wheels.
	var wheel_size := Vector2(w * 0.16, body_h * (0.12 if is_bus else 0.16))
	var axles: Array = [-body_h * 0.26, body_h * 0.26]
	if is_bus:
		axles = [-body_h * 0.34, 0.0, body_h * 0.34]
	for ay in axles:
		for side in [-1.0, 1.0]:
			var wheel_rect := Rect2(
				float(side) * w * 0.48 - wheel_size.x * 0.5,
				float(ay) - wheel_size.y * 0.5,
				wheel_size.x,
				wheel_size.y
			)
			Style.gradient_round_rect(self, wheel_rect, wheel_size.x * 0.4, Color("#232949"), Color("#080b1a"), 4)
			Style.outline_round_rect(self, wheel_rect, wheel_size.x * 0.4, Color("#05070f"), 2.0, 4)

	# Side mirrors.
	var mirror_y := -body_h * 0.5 + cell_size * (0.26 if not is_bus else 0.18)
	var mirror_size := Vector2(cell_size * 0.10, cell_size * 0.07)
	for side in [-1.0, 1.0]:
		var mirror_rect := Rect2(
			float(side) * (w * 0.5 + mirror_size.x * 0.35) - mirror_size.x * 0.5,
			mirror_y,
			mirror_size.x,
			mirror_size.y
		)
		Style.gradient_round_rect(self, mirror_rect, mirror_size.y * 0.45, top_color, bottom_color, 4)
		Style.outline_round_rect(self, mirror_rect, mirror_size.y * 0.45, BODY_OUTLINE, 2.0, 4)

	# Body shell.
	var body_rect := Rect2(-w * 0.5, -body_h * 0.5, w, body_h)
	Style.gradient_round_rect(self, body_rect, radius, top_color, bottom_color, 8)
	Style.outline_round_rect(self, body_rect, radius, BODY_OUTLINE, 4.0, 8)
	Style.outline_round_rect(self, body_rect.grow(-5.0), maxf(radius - 4.0, 4.0), Color(1, 1, 1, 0.16), 2.0, 8)

	if is_bus:
		var stripe := Rect2(-w * 0.5 + 5.0, -cell_size * 0.06, w - 10.0, cell_size * 0.12)
		Style.gradient_round_rect(self, stripe, cell_size * 0.06, Color(1, 1, 1, 0.26), Color(1, 1, 1, 0.08), 4)

	# Roof / cabin.
	var front_y := -body_h * 0.5
	var back_y := body_h * 0.5
	var roof_top := front_y + cell_size * (0.28 if not is_bus else 0.22)
	var roof_bottom := back_y - cell_size * (0.22 if not is_bus else 0.18)
	var roof_w := w * (0.70 if not is_bus else 0.64)
	var roof_rect := Rect2(-roof_w * 0.5, roof_top, roof_w, roof_bottom - roof_top)
	Style.gradient_round_rect(self, roof_rect, roof_w * 0.16, top_color.lightened(0.14), top_color.darkened(0.20), 6)
	Style.outline_round_rect(self, roof_rect, roof_w * 0.16, Color(0.06, 0.08, 0.18, 0.45), 2.0, 6)

	if is_bus:
		var roof_h := roof_bottom - roof_top
		for frac in [0.32, 0.68]:
			var vent := Rect2(-roof_w * 0.22, roof_top + roof_h * float(frac) - cell_size * 0.07, roof_w * 0.44, cell_size * 0.14)
			Style.gradient_round_rect(self, vent, cell_size * 0.05, Color(1, 1, 1, 0.20), Color(1, 1, 1, 0.06), 4)
			Style.outline_round_rect(self, vent, cell_size * 0.05, Color(0.06, 0.08, 0.18, 0.30), 1.5, 4)

	# Windshield / rear window.
	var windshield_h := cell_size * (0.17 if not is_bus else 0.11)
	var windshieldW := w * (0.68 if not is_bus else 0.64)
	var windshield := Rect2(-windshieldW * 0.5, front_y + cell_size * (0.10 if not is_bus else 0.09), windshieldW, windshield_h)
	Style.gradient_round_rect(self, windshield, windshield_h * 0.45, GLASS_TOP, GLASS_BOTTOM, 6)
	Style.outline_round_rect(self, windshield, windshield_h * 0.45, GLASS_OUTLINE, 2.0, 6)
	var rear_h := cell_size * (0.12 if not is_bus else 0.09)
	var rearW := w * (0.60 if not is_bus else 0.56)
	var rear_window := Rect2(-rearW * 0.5, back_y - cell_size * (0.09 if not is_bus else 0.08) - rear_h, rearW, rear_h)
	Style.gradient_round_rect(self, rear_window, rear_h * 0.45, GLASS_TOP, GLASS_BOTTOM, 6)
	Style.outline_round_rect(self, rear_window, rear_h * 0.45, GLASS_OUTLINE, 2.0, 6)

	# Headlights (front = -y) and taillights (rear = +y).
	var light_w := w * 0.20
	var light_h := cell_size * 0.085
	var light_y := front_y + cell_size * 0.025
	var tail_y := back_y - cell_size * 0.095
	for side in [-1.0, 1.0]:
		var hl := Rect2(float(side) * w * 0.28 - light_w * 0.5, light_y, light_w, light_h)
		Style.gradient_round_rect(self, hl, light_h * 0.45, HEADLIGHT_TOP, HEADLIGHT_BOTTOM, 4)
		Style.outline_round_rect(self, hl, light_h * 0.45, Color("#4d3c12"), 1.5, 4)
		var tl := Rect2(float(side) * w * 0.28 - light_w * 0.45, tail_y, light_w * 0.9, light_h * 0.85)
		Style.gradient_round_rect(self, tl, light_h * 0.4, TAILLIGHT_TOP, TAILLIGHT_BOTTOM, 4)
		Style.outline_round_rect(self, tl, light_h * 0.4, Color("#4d121b"), 1.5, 4)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sprite() -> void:
	# Sprites are top-down orthographic and point north, so rotating them to
	# the vehicle's direction is geometrically valid.
	draw_set_transform(Vector2.ZERO, float(dir) * PI * 0.5, Vector2.ONE)
	var cell_len := cell_size * float(length)
	var draw_w := cell_size * (0.80 if is_bus else 0.86)
	var draw_size := Vector2(draw_w, cell_len * 0.88)
	var body_rect := Rect2(-draw_size * 0.5, draw_size)
	# Ground shadow and contact shade.
	Style.fill_ellipse(self, Vector2(2.0, 6.0), Vector2(draw_size.x * 0.54, draw_size.y * 0.46), Color(0.02, 0.02, 0.10, 0.34))
	draw_texture_rect(texture, body_rect, false)
	_draw_direction_arrow()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_direction_arrow() -> void:
	# The sprite transform already points -y along the vehicle's heading.
	var center := Vector2(0.0, cell_size * (0.10 if is_bus else 0.32))
	var s := cell_size * (0.38 if is_bus else 0.34)
	var points := PackedVector2Array([
		center + Vector2(0.0, -s * 0.95),
		center + Vector2(s * 0.66, -s * 0.06),
		center + Vector2(s * 0.27, -s * 0.06),
		center + Vector2(s * 0.27, s * 0.78),
		center + Vector2(-s * 0.27, s * 0.78),
		center + Vector2(-s * 0.27, -s * 0.06),
		center + Vector2(-s * 0.66, -s * 0.06),
	])
	var outline := PackedVector2Array(points)
	outline.append(points[0])
	draw_colored_polygon(points, Color("#ffffff"))
	draw_polyline(outline, Color(0.08, 0.10, 0.27, 0.88), maxf(2.0, cell_size * 0.040), true)
