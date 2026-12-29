class_name LongArrowsFly
extends Node2D
## One whole long arrow sliding off the cube along its exit direction.

const ViewScript := preload("res://games/long_arrows/long_arrows_view.gd")

var cube_view: Node2D
var face := 0
var dir := 0
var cells: Array = []
var travel := 4.6
var progress := 0.0:
	set(v):
		progress = v
		modulate.a = clampf(1.0 - smoothstep(0.68, 1.0, progress), 0.0, 1.0)
		queue_redraw()


func setup(p_cube_view: Node2D, p_face: int, p_dir: int, p_cells: Array) -> void:
	cube_view = p_cube_view
	face = p_face
	dir = p_dir
	cells = p_cells
	progress = 0.0


func _draw() -> void:
	if cube_view == null or cells.is_empty():
		return
	var st: Vector2 = ViewScript.DIR_ST[dir]
	var local_offset := st * (progress * travel)
	draw_set_transform_matrix(cube_view.face_transform(face, 0.035, local_offset))
	var color: Color = ViewScript.ARROW_COLOR
	var width: float = cube_view.arrow_line_width_local()
	var pts: PackedVector2Array = cube_view.arrow_shaft_points_local(cells)
	if pts.size() >= 2:
		draw_polyline(pts, color, width, true)
	for p in pts:
		draw_circle(p, width * 0.5, color)
	var head_cell: int = int(cells[cells.size() - 1])
	var head: PackedVector2Array = cube_view.arrow_head_local_polygon(head_cell, dir)
	draw_colored_polygon(head, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)
