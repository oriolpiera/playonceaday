class_name SandArtView
extends Node2D
## Renders the Sand Sort pixel-art matrix as a dense mosaic of sand grains.
## One logic pixel = one 6x6 grain patch; 30x30 pixels = 180x180 grains.

const PALETTE := ["#ff5d73", "#ffc531", "#22d39a", "#3d9bff", "#a56bff"]
const GRAINS := 6

var columns: Array = []
var col_count := 0
var cell_size := 28.0
var art_x0 := 0.0
var baseline := 1170.0
var texture_seed := 0
var grain_size := 4.67
var _patterns: Array = []


func setup(columns_in: Array, p_col_count: int, p_cell: float, p_x0: float, p_baseline: float, p_seed: int) -> void:
	columns = columns_in
	col_count = p_col_count
	cell_size = p_cell
	art_x0 = p_x0
	baseline = p_baseline
	texture_seed = p_seed
	grain_size = cell_size / float(GRAINS)
	_build_patterns()
	queue_redraw()


func update() -> void:
	queue_redraw()


func block_center(col: int, level_idx: int) -> Vector2:
	return Vector2(art_x0 + (float(col) + 0.5) * cell_size, baseline - (float(level_idx) + 0.5) * cell_size)


func _build_patterns() -> void:
	_patterns.clear()
	for c in PALETTE.size():
		var base := Color(PALETTE[c])
		var variants: Array = []
		for v in 2:
			var pat := PackedColorArray()
			pat.resize(GRAINS * GRAINS)
			for gy in GRAINS:
				for gx in GRAINS:
					var h := _hash(texture_seed + c * 131 + v * 977, gx, gy)
					var shade := 0.0
					var pick := h % 100
					if pick < 7:
						shade = 0.34
					elif pick < 27:
						shade = 0.16
					elif pick < 68:
						shade = 0.0
					elif pick < 91:
						shade = -0.17
					else:
						shade = -0.34
					if gy == 0:
						shade = 0.24 + float(h % 5) * 0.012
					elif gy == GRAINS - 1:
						shade = -0.30 + float(h % 5) * 0.012
					if gx == 0 and gy > 0 and gy < GRAINS - 1:
						shade += 0.05
					elif gx == GRAINS - 1 and gy > 0 and gy < GRAINS - 1:
						shade -= 0.07
					var col := base
					if shade > 0.0:
						col = base.lightened(shade)
					elif shade < 0.0:
						col = base.darkened(-shade)
					var fleck := (h / 97) % 53
					if gy > 0 and gy < GRAINS - 1 and fleck == 0:
						col = base.lerp(Color(1, 1, 1), 0.62)
					elif gy > 0 and gy < GRAINS - 1 and fleck == 1:
						col = base.darkened(0.48)
					pat[gy * GRAINS + gx] = col
			variants.append(pat)
		_patterns.append(variants)


func _hash(seed_value: int, gx: int, gy: int) -> int:
	var h := (seed_value * 73856093) ^ (gx * 19349663) ^ (gy * 83492791)
	h = h ^ (h >> 13)
	h = (h * 1274126177) & 0x7fffffff
	h = h ^ (h >> 16)
	return absi(h)


func _draw() -> void:
	var cell := cell_size
	var gs := grain_size
	var draw_gs := gs + 0.45
	for w in col_count:
		var stack: Array = columns[w]
		if stack.is_empty():
			continue
		var x_center := art_x0 + (float(w) + 0.5) * cell
		for j in stack.size():
			var c := int(stack[j])
			var variants: Array = _patterns[c]
			var pat: PackedColorArray = variants[(w * 7 + j * 13 + texture_seed) % variants.size()]
			var x0 := x_center - cell * 0.5
			var y0 := baseline - (float(j) + 1.0) * cell
			var k := 0
			for gy in GRAINS:
				var y := y0 + float(gy) * gs
				for gx in GRAINS:
					var x := x0 + float(gx) * gs
					draw_rect(Rect2(x, y, draw_gs, draw_gs), pat[k])
					k += 1
