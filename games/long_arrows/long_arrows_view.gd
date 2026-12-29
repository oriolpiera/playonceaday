class_name LongArrowsView
extends Node2D
## Pseudo-3D orthographic white cube covered in long black arrow paths.
## Rotation, cell hit-testing, per-face drawing and snake-path geometry.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Surface := preload("res://games/long_arrows/long_arrows_surface.gd")

const ARROW_COLOR := Color("#121622")
const ARROW_BLOCKED := Color("#e53950")
const LIGHT_DIR := Vector3(-0.35, 0.78, 0.52)
const SNAKE_EXIT_EXTRA := 2.8
const SNAKE_TRACK_MARGIN := 0.6

var face_size := 3
var arrows: Array = []
var alive: Array = []
var yaw := -0.58
var pitch := 0.42
var cube_scale := 250.0
var center := Vector2(540.0, 1015.0)
var shake_offset := Vector2.ZERO
var blocking_arrow_id := -1
var blocking_arrow_alpha := 0.0
var _shake_tween: Tween
var _flash_tween: Tween
var _face_entries: Array = []  # per face: [{arrow_id, points, head}]


func setup(p_arrows: Array, p_alive: Array, p_size: int, p_center: Vector2, p_scale: float) -> void:
	arrows = p_arrows
	alive = p_alive
	face_size = p_size
	center = p_center
	cube_scale = p_scale
	yaw = -0.58
	pitch = 0.42
	shake_offset = Vector2.ZERO
	blocking_arrow_id = -1
	blocking_arrow_alpha = 0.0
	_rebuild_face_entries()
	queue_redraw()


func begin_frame() -> void:
	queue_redraw()


func rotate_by(delta: Vector2) -> void:
	yaw += delta.x * 0.0085
	pitch = clampf(pitch + delta.y * 0.0085, -1.35, 1.35)
	queue_redraw()


func visible_faces() -> Array[int]:
	var out: Array[int] = []
	for face in Surface.FACE_COUNT:
		if _rot(Surface.FACE_NORMALS[face]).z > 0.01:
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


func flash_blocked(arrow_id: int) -> void:
	blocking_arrow_id = arrow_id
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_set_blocked_alpha(1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_blocked_alpha, 1.0, 0.0, 0.45).set_ease(Tween.EASE_OUT)


func _set_shake_offset(v: Vector2) -> void:
	shake_offset = v
	queue_redraw()


func _set_blocked_alpha(v: float) -> void:
	blocking_arrow_alpha = v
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
	return Surface.world_point(face, s, t, lift)


func face_point(face: int, s: float, t: float, lift: float = 0.0) -> Vector2:
	return _project_world(face_world_point(face, s, t, lift))


func face_world_direction(face: int, dir: int) -> Vector3:
	return Surface.world_direction(face, dir)


func cell_local(face_size_value: int, cell: int) -> Vector2:
	return Surface.local_center(face_size_value, cell)


func cell_screen_center(face: int, cell: int, lift: float = 0.0) -> Vector2:
	var st := cell_local(face_size, cell)
	return face_point(face, st.x, st.y, lift)


## 2D affine transform mapping face-local (s, t) coordinates to the screen.
## Drawing shafts, caps and heads in face coordinates lets the perspective
## squash them together with the cell hit targets at grazing angles.
func face_transform(face: int, lift: float = 0.0, local_offset: Vector2 = Vector2.ZERO) -> Transform2D:
	var center_world := face_world_point(face, local_offset.x, local_offset.y, lift)
	var origin := _project_world(center_world)
	var x_axis := _project_world(center_world + Surface.FACE_U[face]) - origin
	var y_axis := _project_world(center_world + Surface.FACE_V[face]) - origin
	return Transform2D(x_axis, y_axis, origin)


func arrow_line_width_local() -> float:
	var cell_w := 2.0 / float(face_size)
	return cell_w * 0.32


func arrow_head_polygon_at(center_local: Vector2, dir: int) -> PackedVector2Array:
	var cell_w := 2.0 / float(face_size)
	var dvec: Vector2 = Surface.DIR_ST[dir]
	var perp := Vector2(-dvec.y, dvec.x)
	var tip := center_local + dvec * cell_w * 0.36
	var base_c := center_local - dvec * cell_w * 0.18
	var half := cell_w * 0.32
	return PackedVector2Array([
		tip,
		base_c + perp * half,
		base_c - perp * half,
	])


func arrow_head_local_polygon(head_cell: int, dir: int) -> PackedVector2Array:
	return arrow_head_polygon_at(cell_local(face_size, head_cell), dir)


func _project_center_onto_face(global_cell: int, face: int) -> Vector2:
	var p := Surface.world_center(face_size, global_cell)
	return Vector2(p.dot(Surface.FACE_U[face]), p.dot(Surface.FACE_V[face]))


## Splits an arrow's global cell path into contiguous local polylines, one per
## face, adding the cube-edge point at every face transition.
func _arrow_surface_runs(arrow: Dictionary) -> Array:
	var cells: Array = arrow["cells"]
	var runs: Array = []
	var cur_face := -1
	var cur_pts := PackedVector2Array()
	for i in cells.size():
		var g := int(cells[i])
		var f := Surface.face_of(face_size, g)
		var p := Surface.local_center(face_size, Surface.local_of(face_size, g))
		if i == 0:
			cur_face = f
			cur_pts = PackedVector2Array([p])
			continue
		var pg := int(cells[i - 1])
		var pf := Surface.face_of(face_size, pg)
		if pf == f:
			cur_pts.append(p)
		else:
			cur_pts.append(_project_center_onto_face(g, pf))
			runs.append({"face": cur_face, "points": cur_pts, "head": false})
			var e_curr := _project_center_onto_face(pg, f)
			cur_face = f
			cur_pts = PackedVector2Array([e_curr, p])
	if cur_pts.size() > 0:
		runs.append({"face": cur_face, "points": cur_pts, "head": true})
	return runs


func _rebuild_face_entries() -> void:
	_face_entries.clear()
	for _f in Surface.FACE_COUNT:
		_face_entries.append([])
	for arrow_id in arrows.size():
		var arrow: Dictionary = arrows[arrow_id]
		for run in _arrow_surface_runs(arrow):
			var f := int(run["face"])
			(_face_entries[f] as Array).append({
				"arrow_id": arrow_id,
				"points": run["points"],
				"head": bool(run["head"]),
			})


## Builds the 3D surface track of an arrow (path tail -> head, then straight
## exit ray) as local-space segments with cumulative distances. Used by the
## snake-like release animation.
func build_arrow_track(cells: Array, dir: int) -> Dictionary:
	var runs := _arrow_surface_runs({"cells": cells, "dir": dir})
	var segments: Array = []
	var cumulative := 0.0
	for run in runs:
		var f := int(run["face"])
		var pts: PackedVector2Array = run["points"]
		for i in range(pts.size() - 1):
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var length := p0.distance_to(p1)
			if length <= 0.00001:
				continue
			segments.append({"face": f, "p0": p0, "p1": p1, "start": cumulative, "length": length})
			cumulative += length
	var path_len := cumulative
	var head_g := int(cells[cells.size() - 1])
	var head_face := Surface.face_of(face_size, head_g)
	var head_local := Surface.local_center(face_size, Surface.local_of(face_size, head_g))
	var advance_total := path_len + SNAKE_EXIT_EXTRA
	var exit_len := advance_total + SNAKE_TRACK_MARGIN
	var dir_vec: Vector2 = Surface.DIR_ST[dir]
	segments.append({
		"face": head_face,
		"p0": head_local,
		"p1": head_local + dir_vec * exit_len,
		"start": path_len,
		"length": exit_len,
	})
	return {
		"segments": segments,
		"path_len": path_len,
		"advance_total": advance_total,
		"total": path_len + exit_len,
		"head_face": head_face,
		"head_local": head_local,
		"dir_vec": dir_vec,
	}


## Extracts the part of a track between distances `from_s` and `to_s` as
## local-space polylines, one per face run.
func track_window_runs(track: Dictionary, from_s: float, to_s: float) -> Array:
	var runs: Array = []
	var segments: Array = track["segments"]
	var cur_face := -1
	var cur_pts := PackedVector2Array()
	for seg in segments:
		var s0 := float(seg["start"])
		var seg_len := float(seg["length"])
		var s1 := s0 + seg_len
		var a := maxf(from_s, s0)
		var b := minf(to_s, s1)
		if b <= a + 0.000001:
			continue
		var p0: Vector2 = seg["p0"]
		var p1: Vector2 = seg["p1"]
		var start_pt := p0.lerp(p1, (a - s0) / seg_len)
		var end_pt := p0.lerp(p1, (b - s0) / seg_len)
		var f := int(seg["face"])
		var continuous := cur_pts.size() > 0 and cur_pts[cur_pts.size() - 1].distance_to(start_pt) < 0.001
		if f == cur_face and continuous:
			cur_pts.append(end_pt)
		else:
			if cur_pts.size() > 0:
				runs.append({"face": cur_face, "points": cur_pts})
			cur_face = f
			cur_pts = PackedVector2Array([start_pt, end_pt])
	if cur_pts.size() > 0:
		runs.append({"face": cur_face, "points": cur_pts})
	return runs


func arrow_color(arrow_id: int) -> Color:
	if arrow_id == blocking_arrow_id and blocking_arrow_alpha > 0.0:
		return ARROW_COLOR.lerp(ARROW_BLOCKED, clampf(blocking_arrow_alpha, 0.0, 1.0))
	return ARROW_COLOR


## Returns {"face", "row", "col", "cell"} for the visible face cell under the
## screen point, or {} if the point misses the cube.
func pick_cell(screen_pos: Vector2) -> Dictionary:
	var best := {}
	var best_depth := -INF
	for face in Surface.FACE_COUNT:
		var rn := _rot(Surface.FACE_NORMALS[face])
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
				best = {"face": face, "row": row, "col": col, "cell": row * n + col}
	return best


# --- drawing -----------------------------------------------------------------

func _draw() -> void:
	Style.fill_ellipse(self, center + Vector2(0.0, cube_scale * 1.18), Vector2(cube_scale * 0.92, cube_scale * 0.17), Color(0.01, 0.01, 0.08, 0.30))
	var vis := visible_faces()
	vis.sort_custom(func(a: int, b: int) -> bool:
		return _rot(Surface.FACE_NORMALS[a]).z < _rot(Surface.FACE_NORMALS[b]).z
	)
	for face in vis:
		_draw_face(face, _rot(Surface.FACE_NORMALS[face]))


func _draw_face(face: int, rotated_normal: Vector3) -> void:
	var light := LIGHT_DIR.normalized()
	var shade := clampf(rotated_normal.dot(light) * 0.5 + 0.5, 0.0, 1.0)
	var top := Color("#d6dfef").lerp(Color("#ffffff"), shade)
	var bot := Color("#b6c3dc").lerp(Color("#e4ecf8"), shade)

	var quad := PackedVector2Array([
		face_point(face, -1.0, -1.0),
		face_point(face, 1.0, -1.0),
		face_point(face, 1.0, 1.0),
		face_point(face, -1.0, 1.0),
	])
	Style.gradient_polygon(self, quad, top, bot)
	_draw_closed_polyline(quad, Color("#66749a"), 4.5)

	var n := face_size
	var cell_w := 2.0 / float(n)
	var margin := cell_w * 0.055
	for row in n:
		for col in n:
			var s0 := -1.0 + float(col) * cell_w + margin
			var s1 := -1.0 + float(col + 1) * cell_w - margin
			var t0 := -1.0 + float(row) * cell_w + margin
			var t1 := -1.0 + float(row + 1) * cell_w - margin
			var tile := PackedVector2Array([
				face_point(face, s0, t0, 0.006),
				face_point(face, s1, t0, 0.006),
				face_point(face, s1, t1, 0.006),
				face_point(face, s0, t1, 0.006),
			])
			draw_colored_polygon(tile, Color(1, 1, 1, 0.42))
			_draw_closed_polyline(tile, Color(0.66, 0.73, 0.87, 0.72), 1.6)

	draw_set_transform_matrix(face_transform(face, 0.035))
	var width := arrow_line_width_local()
	for entry in _face_entries[face]:
		var arrow_id := int(entry["arrow_id"])
		if not bool(alive[arrow_id]):
			continue
		var color := arrow_color(arrow_id)
		var pts: PackedVector2Array = entry["points"]
		if pts.size() >= 2:
			draw_polyline(pts, color, width, true)
		for p in pts:
			draw_circle(p, width * 0.5, color)
		if bool(entry["head"]):
			var arrow: Dictionary = arrows[arrow_id]
			var head := arrow_head_polygon_at(pts[pts.size() - 1], int(arrow["dir"]))
			draw_colored_polygon(head, color)
			_draw_closed_polyline(head, Color(1, 1, 1, 0.10), width * 0.04)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_closed_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)
