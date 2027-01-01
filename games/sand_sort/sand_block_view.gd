class_name SandBlockView
extends Node2D
## One logic block of sand artwork, rendered as a dense mosaic of tiny grains.
## Adjacent blocks and grains tile with no gap; the top/bottom grain rows carry a
## subtle shade bevel so the player can still count individual logic blocks.

var color_hex := "#ff5d73"
var color := Color("#ff5d73")
var block_size := 100.0
var texture_seed := 0
var grains := 12
var grain_size := 8.0
var grain_colors: PackedColorArray = PackedColorArray()


func setup(hex: String, size: float, p_seed: int = 0) -> void:
	color_hex = hex
	color = Color(hex)
	block_size = size
	texture_seed = p_seed
	grains = clampi(int(round(size / 7.0)), 6, 18)
	grain_size = size / float(grains)
	_build_grains()
	queue_redraw()


func _build_grains() -> void:
	grain_colors = PackedColorArray()
	grain_colors.resize(grains * grains)
	for gy in grains:
		for gx in grains:
			var h := _hash(gx, gy)
			var on_edge := gy == 0 or gy == grains - 1
			var shade := 0.0
			var jitter := (h % 7) * 0.012 - 0.036
			if gy == 0:
				shade = 0.26 + jitter
			elif gy == grains - 1:
				shade = -0.30 + jitter
			else:
				# Weighted tone ramp: mostly base colour with lighter/darker sand grains.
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
			if not on_edge:
				if gx == 0:
					shade += 0.05
				elif gx == grains - 1:
					shade -= 0.07
			var c := color
			if shade > 0.0:
				c = color.lightened(shade)
			elif shade < 0.0:
				c = color.darkened(-shade)
			# Occasional quartz glint or dark mineral fleck inside the block.
			var fleck := (h / 97) % 53
			if not on_edge and fleck == 0:
				c = color.lerp(Color(1, 1, 1), 0.62)
			elif not on_edge and fleck == 1:
				c = color.darkened(0.48)
			grain_colors[gy * grains + gx] = c


func _hash(gx: int, gy: int) -> int:
	var h := (texture_seed * 73856093) ^ (gx * 19349663) ^ (gy * 83492791)
	h = h ^ (h >> 13)
	h = (h * 1274126177) & 0x7fffffff
	h = h ^ (h >> 16)
	return absi(h)


func sample_grain_color(rng: RandomNumberGenerator) -> Color:
	if grain_colors.is_empty():
		return color
	return grain_colors[rng.randi_range(0, grain_colors.size() - 1)]


func _draw() -> void:
	var half := block_size * 0.5
	var cell := grain_size
	# Slight overlap hides anti-aliasing seams between tiles and columns.
	var draw_size := Vector2(cell + 0.45, cell + 0.45)
	for gy in grains:
		var y := -half + float(gy) * cell
		for gx in grains:
			var x := -half + float(gx) * cell
			draw_rect(Rect2(Vector2(x, y), draw_size), grain_colors[gy * grains + gx])
