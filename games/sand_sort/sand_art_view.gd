class_name SandArtView
extends Node2D
## Renders the Sand Sort pixel-art matrix as a dense mosaic of sand grains.
## One logic pixel = one 6x6 grain patch; 30x30 pixels = 180x180 grains.
## The view keeps its own copy of the columns so blocks can drain progressively
## with a short settle-down motion as the sand falls into the bucket.

signal block_drained(event: Dictionary, origin: Vector2)
signal drain_finished

const PALETTE := ["#ff5d73", "#ffc531", "#22d39a", "#3d9bff", "#a56bff"]
const GRAINS := 6
const SETTLE_DURATION := 0.16

var columns: Array = []
var col_count := 0
var cell_size := 28.0
var art_x0 := 0.0
var baseline := 1170.0
var texture_seed := 0
var grain_size := 4.67
var _patterns: Array = []
var _display_columns: Array = []
var _removed_counts := PackedInt32Array()
var _col_offset := PackedFloat32Array()
var _drain_events: Array = []
var _drain_times := PackedFloat32Array()
var _drain_clock := 0.0
var _drain_cursor := 0
var _draining := false


func setup(columns_in: Array, p_col_count: int, p_cell: float, p_x0: float, p_baseline: float, p_seed: int) -> void:
	columns = columns_in
	col_count = p_col_count
	cell_size = p_cell
	art_x0 = p_x0
	baseline = p_baseline
	texture_seed = p_seed
	grain_size = cell_size / float(GRAINS)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_display_columns.clear()
	for col in columns_in:
		_display_columns.append((col as Array).duplicate())
	_removed_counts = PackedInt32Array()
	_removed_counts.resize(_display_columns.size())
	_col_offset = PackedFloat32Array()
	_col_offset.resize(_display_columns.size())
	for i in _display_columns.size():
		_removed_counts[i] = 0
		_col_offset[i] = 0.0
	_build_patterns()
	queue_redraw()


func update() -> void:
	queue_redraw()


func display_remaining() -> int:
	var total := 0
	for col in _display_columns:
		total += (col as Array).size()
	return total


func play_drain(events: Array, duration: float) -> void:
	_drain_events = events
	_drain_times.resize(events.size())
	var n := events.size()
	for i in n:
		_drain_times[i] = duration * (float(i) + 0.5) / float(maxi(n, 1))
	_drain_clock = 0.0
	_drain_cursor = 0
	_draining = n > 0
	if not _draining:
		drain_finished.emit()


func _process(delta: float) -> void:
	var needs_redraw := false
	for c in _col_offset.size():
		if _col_offset[c] < 0.0:
			_col_offset[c] = minf(0.0, _col_offset[c] + cell_size * delta / SETTLE_DURATION)
			needs_redraw = true
	if _draining:
		_drain_clock += delta
		while _drain_cursor < _drain_events.size() and _drain_clock >= _drain_times[_drain_cursor]:
			var ev: Dictionary = _drain_events[_drain_cursor]
			_drain_cursor += 1
			_remove_block(int(ev["column"]), ev)
			needs_redraw = true
		if _drain_cursor >= _drain_events.size():
			_draining = false
			drain_finished.emit()
	if needs_redraw:
		queue_redraw()


func _remove_block(col: int, ev: Dictionary) -> void:
	if col < 0 or col >= _display_columns.size():
		return
	var stack: Array = _display_columns[col]
	if stack.is_empty():
		return
	var origin := Vector2(
		art_x0 + (float(col) + 0.5) * cell_size,
		baseline - cell_size * 0.5 + _col_offset[col]
	)
	stack.remove_at(0)
	_removed_counts[col] += 1
	_col_offset[col] = maxf(-cell_size * 3.0, _col_offset[col] - cell_size)
	block_drained.emit(ev, origin)


func block_center(col: int, level_idx: int) -> Vector2:
	return Vector2(art_x0 + (float(col) + 0.5) * cell_size, baseline - (float(level_idx) + 0.5) * cell_size)


func _build_patterns() -> void:
	_patterns.clear()
	for c in PALETTE.size():
		var base := Color(PALETTE[c])
		var variants: Array = []
		for v in 2:
			var img := Image.create(GRAINS, GRAINS, false, Image.FORMAT_RGBA8)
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
					img.set_pixel(gx, gy, col)
			variants.append(ImageTexture.create_from_image(img))
		_patterns.append(variants)


func _hash(seed_value: int, gx: int, gy: int) -> int:
	var h := (seed_value * 73856093) ^ (gx * 19349663) ^ (gy * 83492791)
	h = h ^ (h >> 13)
	h = (h * 1274126177) & 0x7fffffff
	h = h ^ (h >> 16)
	return absi(h)


func _draw() -> void:
	var cell := cell_size
	var draw_size := cell + 0.55
	for w in _display_columns.size():
		var stack: Array = _display_columns[w]
		if stack.is_empty():
			continue
		var x0 := art_x0 + (float(w) + 0.5) * cell - cell * 0.5
		var offset := _col_offset[w]
		var removed_base := _removed_counts[w]
		for j in stack.size():
			var c := int(stack[j])
			var variants: Array = _patterns[c]
			var tex: Texture2D = variants[(w * 7 + (j + removed_base) * 13 + texture_seed) % variants.size()]
			var y0 := baseline - (float(j) + 1.0) * cell + offset
			draw_texture_rect(tex, Rect2(x0, y0, draw_size, draw_size), false)
