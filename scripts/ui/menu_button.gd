extends Button
## Small square hamburger button drawn with three bars (no font glyph dependency).

var bar_color := Color("#f2f5f9")


func setup_icon() -> void:
	text = ""
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(92, 76)
	size = Vector2(92, 76)
	var states := {
		"normal": Color("#1e2632"),
		"hover": Color("#28344a"),
		"pressed": Color("#16202c"),
	}
	for state in states:
		var sb := StyleBoxFlat.new()
		sb.bg_color = states[state]
		sb.border_color = Color("#2c3a4f")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(20)
		add_theme_stylebox_override(state, sb)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var bar_w := size.x * 0.46
	var x0 := (size.x - bar_w) * 0.5
	var thick := maxf(4.0, size.y * 0.075)
	for i in 3:
		var y := size.y * 0.30 + float(i) * size.y * 0.20
		draw_line(Vector2(x0, y), Vector2(x0 + bar_w, y), bar_color, thick, true)
