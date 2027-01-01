class_name UiStyle
extends RefCounted
## Shared UI colors and flat-ish glossy button/label helpers.

const BG := Color("#191c46")
const PANEL := Color("#1d285b")
const TEXT := Color("#f2f5ff")
const MUTED := Color("#a9b8e2")
const ACCENT := Color("#ffc531")
const SECONDARY := Color("#2b356b")
const OUTLINE := Color("#12173c")
const BORDER := Color("#5a6dae")


static func button(text: String, bg: Color, text_color: Color = Color("#0e131b"), font_size: int = 40) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(560, 112)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, text_color)
	var rim := bg.lightened(0.35)
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		if state == "hover":
			sb.bg_color = bg.lightened(0.10)
		elif state == "pressed":
			sb.bg_color = bg.darkened(0.12)
		sb.border_color = rim
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(32)
		sb.shadow_color = Color(0.02, 0.02, 0.12, 0.32)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 5)
		sb.content_margin_left = 28
		sb.content_margin_right = 28
		sb.content_margin_top = 14
		sb.content_margin_bottom = 16
		b.add_theme_stylebox_override(state, sb)
	var focus := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("focus", focus)
	return b


static func game_button(text: String, image: Texture2D, bg: Color, text_color: Color, font_size: int = 40, art_size: int = 84, min_height: int = 112) -> Button:
	var b := button("", bg, text_color, font_size)
	b.custom_minimum_size.y = float(min_height)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 22.0
	row.offset_right = -22.0
	row.offset_top = 10.0
	row.offset_bottom = -10.0
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 24)
	var art := TextureRect.new()
	art.texture = image
	art.custom_minimum_size = Vector2(art_size, art_size)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	var lbl := label(text, font_size, text_color)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	b.add_child(row)
	return b


static func game_tile(text: String, subtitle: String, image: Texture2D, bg: Color, text_color: Color, font_size: int = 34, art_size: int = 126, min_size: Vector2 = Vector2(375, 236)) -> Button:
	var b := button("", bg, text_color, font_size)
	b.custom_minimum_size = min_size
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 18.0
	col.offset_right = -18.0
	col.offset_top = 14.0
	col.offset_bottom = -14.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if image != null and art_size > 0:
		var art := TextureRect.new()
		art.texture = image
		art.custom_minimum_size = Vector2(art_size, art_size)
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(art)
	var lbl := label(text, font_size, text_color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(lbl)
	if subtitle != "":
		var sub := label(subtitle, 22, Color(text_color, 0.78))
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(sub)
	b.add_child(col)
	return b


static func label(text: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func format_time(ms: int) -> String:
	var total_s := int(ms / 1000.0)
	var m := total_s / 60
	var s := total_s % 60
	return "%02d:%02d" % [m, s]
