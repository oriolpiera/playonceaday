class_name LongArrowsFly
extends Node2D
## Snake-like release animation: the whole arrow slides along its own drawn
## path (tail follows the bends, across cube edges) and then out along the
## head's exit ray.

const ViewScript := preload("res://games/long_arrows/long_arrows_view.gd")

var cube_view: Node2D
var dir := 0
var cells: Array = []
var track: Dictionary = {}
var path_len := 0.0
var advance_total := 0.0
var hidden_layer := false
var progress := 0.0:
	set(v):
		progress = v
		modulate.a = clampf(1.0 - smoothstep(0.72, 1.0, progress), 0.0, 1.0)
		queue_redraw()


func setup(p_cube_view: Node2D, p_dir: int, p_cells: Array, p_hidden_layer: bool = false) -> void:
	cube_view = p_cube_view
	dir = p_dir
	cells = p_cells
	hidden_layer = p_hidden_layer
	track = cube_view.build_arrow_track(cells, dir)
	path_len = float(track["path_len"])
	advance_total = float(track["advance_total"])
	progress = 0.0


## Front-layer flies draw runs on visible faces; back-layer flies draw runs on
## hidden faces (behind the cube) so they appear only once clear of the cube.
func should_draw_face(face: int) -> bool:
	if cube_view == null:
		return false
	var is_visible: bool = cube_view.visible_faces().has(face)
	return is_visible != hidden_layer


func _draw() -> void:
	if cube_view == null or track.is_empty():
		return
	var advance := progress * advance_total
	var body_runs: Array = cube_view.track_window_runs(track, advance, advance + path_len)
	var color: Color = ViewScript.ARROW_COLOR
	var width: float = cube_view.arrow_line_width_local()
	for run in body_runs:
		var face := int(run["face"])
		if not should_draw_face(face):
			continue
		draw_set_transform_matrix(cube_view.face_transform(face, 0.035))
		var pts: PackedVector2Array = run["points"]
		if pts.size() >= 2:
			draw_polyline(pts, color, width, true)
		for p in pts:
			draw_circle(p, width * 0.5, color)
	var head_face := int(track["head_face"])
	if should_draw_face(head_face):
		draw_set_transform_matrix(cube_view.face_transform(head_face, 0.04))
		var head_local: Vector2 = track["head_local"]
		var dir_vec: Vector2 = track["dir_vec"]
		var head_poly: PackedVector2Array = cube_view.arrow_head_polygon_at(head_local + dir_vec * advance, dir)
		draw_colored_polygon(head_poly, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)
