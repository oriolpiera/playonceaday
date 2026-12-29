class_name CubeView
extends Node2D
## Pseudo-3D orthographic cube renderer: 6 faces, each a grid of arrow tiles.
## Handles rotation, hit-testing and drawing; logic lives in the controller.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Rules := preload("res://games/cube_arrows/cube_rules.gd")

const FACE_COUNT := 6
const FACE_NORMALS = [
	Vector3(0, 0, 1),   # 0 front
	Vector3(0, 0, -1),  # 1 back
	Vector3(1, 0, 0),   # 2 right
	Vector3(-1, 0, 0),  # 3 left
	Vector3(0, 1, 0),   # 4 top
	Vector3(0, -1, 0),  # 5 bottom
]
# Face local axis U (right) and V (down) as seen from outside the cube.
# U x V = -normal.
const FACE_U = [
	Vector3(1, 0, 0),
	Vector3(-1, 0, 0),
	Vector3(0, 0, -1),
	Vector3(0, 0, 1),
	Vector3(1, 0, 0),
	Vector3(1, 0, 0),
]
const FACE_V = [
	Vector3(0, -1, 0),
	Vector3(0, -1, 0),
	Vector3(0, -1, 0),
	Vector3(0, -1, 0),
	Vector3(0, 0, 1),
	Vector3(0, 0, -1),
]
const DIR_COLORS := ["#ff5d73", "#ffc531", "#22d39a", "#3d9bff"]
const DIR_ST = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
const ARROW_SHAPE = [
	Vector2(0.0, -0.78), Vector2(0.72, 0.02), Vector2(0.30, 0.02),
	Vector2(0.30, 0.70), Vector2(-0.30, 0.70), Vector2(-0.30, 0.02),
	Vector2(-0.72, 0.02),
]
const LIGHT_DIR = Vector3(-0.35, 0.78, 0.52)

var face_size := 3
var faces: Array = []
var yaw := -0.58
var pitch := 0.42
var cube_scale := 252.0
var center := Vector2(540.0, 1010.0)
var shake_offset := Vector2.ZERO
var blocking_flash_face := -1
var blocking_flash_row := -1
var blocking_flash_col := -1
var blocking_flash_alpha := 0.0
var _shake_tween: Tween
var _flash_tween: Tween


func setup(p_faces: Array, p_size: int, p_center: Vector2, p_scale: float) -> void:
	faces = p_faces
	face_size = p_size
	center = p_center
	cube_scale = p_scale
	yaw = -0.58
	pitch = 0.42
	shake_offset = Vector2.ZERO
	blocking_flash_alpha = 0.0
	queue_redraw()


func begin_frame() -> void:
	queue_redraw()


func rotate_by(delta: Vector2) -> void:
	yaw += delta.x * 0.0085
	pitch = clampf(pitch + delta.y * 0.0085, -1.35, 1.35)
	queue_redraw()


func visible_faces() -> Array[int]:
	var out: Array[int] = []
	for face in FACE_COUNT:
		if _rot(FACE_NORMALS[face]).z > 0.01:
			out.append(face)
	return out


func shake() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = create_tween()
	var prev := Vector2.ZERO
	for off in [Vector2(-10, 4), Vector2(9, -5), Vector2(-7, 4), Vector2(5, -3), Vector2.ZERO]:
		_shake_tween.tween_method(_set_shake_offset, prev, off, 0.035)
		prev = off


func flash_blocked(face: int, row: int, col: int) -> void:
	blocking_flash_face = face
	blocking_flash_row = row
	blocking_flash_col = col
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_set_flash_alpha(1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash_alpha, 1.0, 0.0, 0.36).set_ease(Tween.EASE_OUT)


func _set_shake_offset(v: Vector2) -> void:
	shake_offset = v
	queue_redraw()


func _set_flash_alpha(v: float) -> void:
	blocking_flash_alpha = v
	queue_redraw()


# --- geometry / projection ---------------------------------------------------

func _rot(p: Vector3) -> Vector3:
	var cy := cos(yaw)
	var sy := sin(yaw)
	var x1 := p.x * cy + p.z * sy
	var z1 := -p.x * sy + p.z * cy
	var cp := cos(pitch)
	var sp := sin(pitch)
	var y2 := p.y * cp - z1 * sp
	var z2 := p.y * sp + z1 * cp
	return Vector3(x1, y2, z2)


func _project_world(p: Vector3) -> Vector2:
	var q := _rot(p)
	return center + shake_offset + Vector2(q.x, -q.y) * cube_scale


func face_world_point(face: int, s: float, t: float, lift: float = 0.0) -> Vector3:
	var n: Vector3 = FACE_NORMALS[face]
	var u: Vector3 = FACE_U[face]
	var v: Vector3 = FACE_V[face]
	return n * (1.0 + lift) + u * s + v * t


func face_point(face: int, s: float, t: float, lift: float = 0.0) -> Vector2:
	return _project_world(face_world_point(face, s, t, lift))


func face_world_direction(face: int, dir: int) -> Vector3:
	var st: Vector2 = DIR_ST[dir]
	var u: Vector3 = FACE_U[face]
	var v: Vector3 = FACE_V[face]
	return u * st.x + v * st.y


func cell_screen_center(face: int, row: int, col: int) -> Vector2:
	var n := float(face_size)
	var s := -1.0 + 2.0 * (float(col) + 0.5) / n
	var t := -1.0 + 2.0 * (float(row) + 0.5) / n
	return face_point(face, s, t, 0.0)


func _rotate2(p: Vector2, dir: int) -> Vector2:
	match dir:
		1:
			return Vector2(-p.y, p.x)
		2:
			return Vector2(-p.x, -p.y)
		3:
			return Vector2(p.y, -p.x)
	return p


## Screen-space polygon of an arrow. `offset_world` shifts it in 3D (used by
## the flying arrow animation).
func arrow_polygon(face: int, row: int, col: int, dir: int, offset_world: Vector3 = Vector3.ZERO, lift: float = 0.018) -> PackedVector2Array:
	var n := float(face_size)
	var h := 1.0 / n
	var cs := -1.0 + 2.0 * (float(col) + 0.5) / n
	var ct := -1.0 + 2.0 * (float(row) + 0.5) / n
	var pts := PackedVector2Array()
	var scl := h * 0.86
	for base in ARROW_SHAPE:
		var rp := _rotate2(base, dir)
		var s := cs + rp.x * scl
		var t := ct + rp.y * scl
		var w := face_world_point(face, s, t, lift) + offset_world
		pts.append(_project_world(w))
	return pts


## Returns {"face", "row", "col", "idx"} for the visible face cell under the
## screen point, or {} if the point misses the cube.
func pick_cell(screen_pos: Vector2) -> Dictionary:
	var best := {}
	var best_depth := -INF
	for face in FACE_COUNT:
		var rn := _rot(FACE_NORMALS[face])
		if rn.z <= 0.01:
			continue
		var tl := face_point(face, -1.0, -1.0)
		var tr := face_point(face, 1.0, -1.0)
		var bl := face_point(face, -1.0, 1.0)
		var e1 := tr - tl
		var e2 := bl - tl
		var det := e1.x * e2.y - e1.y * e2.x
		if absf(det) < 0.0001:
			continue
		var d := screen_pos - tl
		var a := (d.x * e2.y - d.y * e2.x) / det
		var b := (e1.x * d.y - e1.y * d.x) / det
		if a >= 0.0 and a < 1.0 and b >= 0.0 and b < 1.0:
			if rn.z > best_depth:
				var n := face_size
				var col := clampi(int(floor(a * float(n))), 0, n - 1)
				var row := clampi(int(floor(b * float(n))), 0, n - 1)
				best_depth = rn.z
				best = {"face": face, "row": row, "col": col, "idx": row * n + col}
	return best


# --- drawing -----------------------------------------------------------------

func _draw() -> void:
	# Soft ground shadow behind the cube.
	Style.fill_ellipse(self, center + Vector2(0.0, cube_scale * 1.18), Vector2(cube_scale * 0.92, cube_scale * 0.17), Color(0.01, 0.01, 0.08, 0.28))
	var vis := visible_faces()
	vis.sort_custom(func(a: int, b: int) -> bool:
		return _rot(FACE_NORMALS[a]).z < _rot(FACE_NORMALS[b]).z
	)
	for face in vis:
		_draw_face(face, _rot(FACE_NORMALS[face]))


func _draw_face(face: int, rotated_normal: Vector3) -> void:
	var light := LIGHT_DIR.normalized()
	var shade := clampf(rotated_normal.dot(light) * 0.5 + 0.5, 0.0, 1.0)
	var top := Color("#38488a").lerp(Color("#586fb8"), shade)
	var bot := Color("#1a234f").lerp(Color("#2c3a73"), shade)

	var quad := PackedVector2Array([
		face_point(face, -1.0, -1.0),
		face_point(face, 1.0, -1.0),
		face_point(face, 1.0, 1.0),
		face_point(face, -1.0, 1.0),
	])
	Style.gradient_polygon(self, quad, top, bot)
	_draw_closed_polyline(quad, Color("#11173c"), 5.0)

	var n := face_size
	var cell_w := 2.0 / float(n)
	var margin := (1.0 / float(n)) * 0.10
	var cells: Array = faces[face]
	for row in n:
		for col in n:
			var idx := row * n + col
			var dir := int(cells[idx])
			var s0 := -1.0 + float(col) * cell_w + margin
			var s1 := -1.0 + float(col + 1) * cell_w - margin
			var t0 := -1.0 + float(row) * cell_w + margin
			var t1 := -1.0 + float(row + 1) * cell_w - margin
			var tile := PackedVector2Array([
				face_point(face, s0, t0, 0.008),
				face_point(face, s1, t0, 0.008),
				face_point(face, s1, t1, 0.008),
				face_point(face, s0, t1, 0.008),
			])
			if dir < 0:
				draw_colored_polygon(tile, Color("#10173d"))
				_draw_closed_polyline(tile, Color(0.25, 0.31, 0.57, 0.55), 2.0)
			else:
				Style.gradient_polygon(self, tile, top.lightened(0.17), bot.darkened(0.04))
				_draw_closed_polyline(tile, Color("#0d1338"), 3.5)
				var arrow := arrow_polygon(face, row, col, dir)
				_draw_closed_polyline(arrow, Color("#0c1236"), 8.0)
				draw_colored_polygon(arrow, Color(DIR_COLORS[dir]))
				# Subtle top highlight on the arrow head.
				_draw_closed_polyline(arrow, Color(1, 1, 1, 0.18), 1.5)
			if blocking_flash_alpha > 0.0 and blocking_flash_face == face and blocking_flash_row == row and blocking_flash_col == col:
				_draw_closed_polyline(tile, Color(1.0, 0.42, 0.53, blocking_flash_alpha), 7.0)


func _draw_closed_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)
