class_name PixelBlockView
extends Node2D
## One pixel cube of the picture. Exposed cubes are bright, inner ones dimmed.

const DIM_MIX := Color("#18202c")

var color_hex := "#e74c3c"
var color := Color("#e74c3c")
var cell_size := 140.0
var hp := 1
var exposed := true
var alive := true
var _flash := 0.0


func setup(hex: String, hp_value: int, size: float) -> void:
	color_hex = hex
	color = Color(hex)
	hp = hp_value
	cell_size = size
	queue_redraw()


func set_exposed(v: bool) -> void:
	if exposed == v:
		return
	exposed = v
	queue_redraw()


func apply_hit(new_hp: int, destroyed: bool) -> void:
	if destroyed:
		alive = false
		hp = 0
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.16, 1.16), 0.05)
		tw.tween_property(self, "scale", Vector2.ZERO, 0.12).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: visible = false)
		queue_redraw()
	else:
		hp = new_hp
		_flash = 1.0
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(0.9, 0.9), 0.04)
		tw.tween_property(self, "scale", Vector2.ONE, 0.08)
		tw.tween_method(_set_flash, 1.0, 0.0, 0.15)
		queue_redraw()


func _set_flash(v: float) -> void:
	_flash = v
	queue_redraw()


func _draw() -> void:
	var half := cell_size * 0.5 - 4.0
	var body := color if exposed else color.lerp(DIM_MIX, 0.55)
	body = body.lerp(Color.WHITE, _flash * 0.6)
	var border := body.lightened(0.28) if exposed else body.lightened(0.12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = body
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(cell_size * 0.14))
	draw_style_box(sb, Rect2(-half, -half, half * 2.0, half * 2.0))
	draw_circle(Vector2(-half * 0.45, -half * 0.48), cell_size * 0.07, Color(1, 1, 1, 0.22 if exposed else 0.08))
	if hp > 1:
		var font := ThemeDB.fallback_font
		var fs := int(cell_size * 0.34)
		var text := str(hp)
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var pos := Vector2(-ts.x * 0.5, ts.y * 0.30)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.5))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.92))
