class_name LongArrowsSurface
extends RefCounted
## Cube surface geometry for Long Arrows: 6 faces as a connected grid.
## Global cell index = face * size * size + local row-major index.
## Adjacent boundary cells on different faces are connected across cube edges.
## Face local axes U (right) and V (down) seen from outside: U x V = -normal.

const FACE_COUNT := 6
const FACE_NORMALS = [
	Vector3(0, 0, 1),   # 0 front
	Vector3(0, 0, -1),  # 1 back
	Vector3(1, 0, 0),   # 2 right
	Vector3(-1, 0, 0),  # 3 left
	Vector3(0, 1, 0),   # 4 top
	Vector3(0, -1, 0),  # 5 bottom
]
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
const DIR_ST = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
const STEP_ROW := [-1, 0, 1, 0]
const STEP_COL := [0, 1, 0, -1]


static func total_cells(size: int) -> int:
	return FACE_COUNT * size * size


static func per_face(size: int) -> int:
	return size * size


static func global_index(size: int, face: int, local: int) -> int:
	return face * size * size + local


static func face_of(size: int, gidx: int) -> int:
	return gidx / (size * size)


static func local_of(size: int, gidx: int) -> int:
	return gidx % (size * size)


static func local_center(size: int, local: int) -> Vector2:
	var row := local / size
	var col := local % size
	var n := float(size)
	return Vector2(-1.0 + 2.0 * (float(col) + 0.5) / n, -1.0 + 2.0 * (float(row) + 0.5) / n)


static func world_point(face: int, s: float, t: float, lift: float = 0.0) -> Vector3:
	var n: Vector3 = FACE_NORMALS[face]
	var u: Vector3 = FACE_U[face]
	var v: Vector3 = FACE_V[face]
	return n * (1.0 + lift) + u * s + v * t


static func world_center(size: int, gidx: int) -> Vector3:
	var face := face_of(size, gidx)
	var st := local_center(size, local_of(size, gidx))
	return world_point(face, st.x, st.y, 0.0)


static func world_direction(face: int, dir: int) -> Vector3:
	var st: Vector2 = DIR_ST[dir]
	var u: Vector3 = FACE_U[face]
	var v: Vector3 = FACE_V[face]
	return u * st.x + v * st.y


static func local_direction_between(size: int, from_local: int, to_local: int) -> int:
	var r0 := from_local / size
	var c0 := from_local % size
	var r1 := to_local / size
	var c1 := to_local % size
	for dir in 4:
		if r0 + int(STEP_ROW[dir]) == r1 and c0 + int(STEP_COL[dir]) == c1:
			return dir
	return -1


## Neighbour cell on the cube surface when stepping in local direction `dir`
## on the face of `gidx`; wraps across the edge onto the adjacent face.
static func neighbor(size: int, gidx: int, dir: int) -> int:
	var per := size * size
	var face := face_of(size, gidx)
	var local := local_of(size, gidx)
	var row := local / size
	var col := local % size
	var r := row + int(STEP_ROW[dir])
	var c := col + int(STEP_COL[dir])
	if r >= 0 and r < size and c >= 0 and c < size:
		return global_index(size, face, r * size + c)

	# Cross the edge onto the adjacent face whose normal matches the outward
	# tangent direction, preserving the along-edge coordinate.
	var st := local_center(size, local)
	var nf: Vector3 = FACE_NORMALS[face]
	var p := world_point(face, st.x, st.y, 0.0)
	var outward := world_direction(face, dir)
	var next_face := 0
	for candidate in FACE_COUNT:
		if (FACE_NORMALS[candidate] as Vector3).dot(outward) > 0.9:
			next_face = candidate
			break
	var inset := 1.0 - 1.0 / float(size)
	var dot_u := (FACE_U[next_face] as Vector3).dot(nf)
	var dot_v := (FACE_V[next_face] as Vector3).dot(nf)
	var sg: float
	var tg: float
	if absf(dot_u) > 0.5:
		sg = signf(dot_u) * inset
	else:
		sg = p.dot(FACE_U[next_face])
	if absf(dot_v) > 0.5:
		tg = signf(dot_v) * inset
	else:
		tg = p.dot(FACE_V[next_face])
	var col_g := clampi(int(round((sg + 1.0) * float(size) * 0.5 - 0.5)), 0, size - 1)
	var row_g := clampi(int(round((tg + 1.0) * float(size) * 0.5 - 0.5)), 0, size - 1)
	return global_index(size, next_face, row_g * size + col_g)


## Direction the path travels when stepping from `from_g` to `to_g`, expressed
## in the local grid of the target cell's face. Returns -1 if not adjacent.
static func surface_direction_between(size: int, from_g: int, to_g: int) -> int:
	if from_g < 0 or to_g < 0 or from_g >= total_cells(size) or to_g >= total_cells(size):
		return -1
	var fa := face_of(size, from_g)
	var fb := face_of(size, to_g)
	if fa == fb:
		return local_direction_between(size, local_of(size, from_g), local_of(size, to_g))
	if not are_adjacent(size, from_g, to_g):
		return -1
	var pa := world_center(size, from_g)
	var pb := world_center(size, to_g)
	var du := pb.dot(FACE_U[fb]) - pa.dot(FACE_U[fb])
	var dv := pb.dot(FACE_V[fb]) - pa.dot(FACE_V[fb])
	if absf(du) > absf(dv):
		return 1 if du > 0.0 else 3
	return 2 if dv > 0.0 else 0


static func are_adjacent(size: int, a: int, b: int) -> bool:
	if a < 0 or b < 0 or a >= total_cells(size) or b >= total_cells(size):
		return false
	for dir in 4:
		if neighbor(size, a, dir) == b:
			return true
	return false
