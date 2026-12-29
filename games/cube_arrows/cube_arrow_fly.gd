class_name CubeArrowFly
extends Node2D
## One arrow sliding out along its face direction after being freed.

const CubeViewScript := preload("res://games/cube_arrows/cube_view.gd")

var cube_view: Node2D
var face := 0
var row := 0
var col := 0
var dir := 0
var travel := 3.6
var progress := 0.0:
	set(v):
		progress = v
		modulate.a = clampf(1.0 - smoothstep(0.68, 1.0, progress), 0.0, 1.0)
		queue_redraw()


func setup(p_cube_view: Node2D, p_face: int, p_row: int, p_col: int, p_dir: int) -> void:
	cube_view = p_cube_view
	face = p_face
	row = p_row
	col = p_col
	dir = p_dir
	progress = 0.0


func _draw() -> void:
	if cube_view == null:
		return
	var dir_world: Vector3 = cube_view.face_world_direction(face, dir)
	var offset: Vector3 = dir_world * (progress * travel)
	var arrow: PackedVector2Array = cube_view.arrow_polygon(face, row, col, dir, offset, 0.03)
	var closed := arrow.duplicate()
	closed.append(arrow[0])
	draw_polyline(closed, Color("#0c1236"), 8.0, true)
	draw_colored_polygon(arrow, Color(CubeViewScript.DIR_COLORS[dir]))
	draw_polyline(closed, Color(1, 1, 1, 0.18), 1.5, true)
