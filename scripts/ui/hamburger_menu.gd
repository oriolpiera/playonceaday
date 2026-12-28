extends CanvasLayer
## Global hamburger menu: right-side drawer with the difficulty selector.
## setup(game_id, mode, on_changed): game_id "" = hub/global context; on_changed(level)
## receives the chosen override (0 = Default) after it has been saved.

const Ui := preload("res://scripts/ui/ui_style.gd")
const Registry := preload("res://core/game_registry.gd")
const MenuBtn := preload("res://scripts/ui/menu_button.gd")

const SCREEN := Vector2(1080.0, 1920.0)
const PANEL_W := 560.0
const OPTION_W := 488.0

var game_id := ""
var mode := ""
var _on_changed: Callable = Callable()
var _open := false
var _overlay: Control
var _panel: PanelContainer
var _options_box: VBoxContainer
var _context_label: Label
var _anim: Tween


func setup(p_game_id: String, p_mode: String, on_changed: Callable = Callable()) -> void:
	game_id = p_game_id
	mode = p_mode
	_on_changed = on_changed


func _ready() -> void:
	layer = 50
	if get_child_count() == 0:
		_build()


func _build() -> void:
	var btn: Button = MenuBtn.new()
	btn.setup_icon()
	btn.position = Vector2(SCREEN.x - 28.0 - 92.0, 36.0)
	btn.pressed.connect(open_drawer)
	add_child(btn)

	_overlay = Control.new()
	_overlay.position = Vector2.ZERO
	_overlay.size = SCREEN
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	_overlay.gui_input.connect(_on_overlay_input)
	add_child(_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.55)
	dim.position = Vector2.ZERO
	dim.size = SCREEN
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)

	_panel = PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("#18202c")
	psb.border_color = Color("#2c3a4f")
	psb.border_width_left = 3
	psb.set_corner_radius_all(0)
	psb.content_margin_left = 36.0
	psb.content_margin_right = 36.0
	psb.content_margin_top = 64.0
	psb.content_margin_bottom = 40.0
	_panel.add_theme_stylebox_override("panel", psb)
	_panel.position = Vector2(SCREEN.x, 0.0)
	_panel.size = Vector2(PANEL_W, SCREEN.y)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	_panel.add_child(v)

	var header := HBoxContainer.new()
	v.add_child(header)
	var title := Ui.label("MENU", 44, Ui.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := _make_small_button("CLOSE")
	close_btn.pressed.connect(close_drawer)
	header.add_child(close_btn)

	_context_label = _make_text_label("", 28, Ui.MUTED)
	v.add_child(_context_label)

	v.add_child(_make_text_label("DIFFICULTY", 32, Ui.TEXT))
	v.add_child(_make_text_label("Applies to daily and practice games. Each game clamps to its own max level.", 24, Ui.MUTED))

	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 12)
	v.add_child(_options_box)

	if game_id != "":
		v.add_child(_make_text_label("Changing the difficulty restarts the current game.", 24, Ui.MUTED))


func _make_text_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(OPTION_W, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(140, 64)
	b.add_theme_font_size_override("font_size", 26)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, Ui.TEXT)
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Ui.SECONDARY
		if state == "hover":
			sb.bg_color = Ui.SECONDARY.lightened(0.08)
		elif state == "pressed":
			sb.bg_color = Ui.SECONDARY.darkened(0.10)
		sb.set_corner_radius_all(18)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _make_option(text: String, selected: bool, level: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(OPTION_W, 92)
	b.add_theme_font_size_override("font_size", 30)
	var bg: Color = Ui.ACCENT if selected else Ui.SECONDARY
	var fg: Color = Color("#0e131b") if selected else Ui.TEXT
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, fg)
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		if state == "hover":
			sb.bg_color = bg.lightened(0.08)
		elif state == "pressed":
			sb.bg_color = bg.darkened(0.10)
		sb.set_corner_radius_all(22)
		sb.border_color = Color("#f1c40f") if selected else Color("#3a4a60")
		sb.set_border_width_all(2)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(_select.bind(level))
	return b


func _max_level() -> int:
	if game_id != "" and Registry.has_game(game_id):
		return Registry.max_difficulty(game_id)
	return Registry.global_max_difficulty()


func _refresh_options() -> void:
	for child in _options_box.get_children():
		_options_box.remove_child(child)
		child.queue_free()
	var current := SaveManager.get_difficulty_override()
	if game_id != "" and Registry.has_game(game_id):
		_context_label.text = "%s  -  daily Lv %d, practice Lv %d, max Lv %d" % [
			Registry.title(game_id),
			Registry.daily_difficulty(game_id),
			Registry.practice_difficulty(game_id),
			Registry.max_difficulty(game_id),
		]
	else:
		_context_label.text = "Hub  -  pick a default level for every game"
	var default_text := "Default  (per-game levels)"
	if game_id != "" and Registry.has_game(game_id):
		default_text = "Default  (daily %d, practice %d)" % [
			Registry.daily_difficulty(game_id), Registry.practice_difficulty(game_id)]
	_options_box.add_child(_make_option(default_text, current == 0, 0))
	for level in range(1, _max_level() + 1):
		var suffix := ""
		if game_id != "" and Registry.has_game(game_id) and level == Registry.daily_difficulty(game_id):
			suffix = "  (daily default)"
		_options_box.add_child(_make_option("Level %d%s" % [level, suffix], current == level, level))


func open_drawer() -> void:
	if _open:
		return
	_open = true
	_refresh_options()
	if _anim != null and _anim.is_valid():
		_anim.kill()
	_overlay.visible = true
	_overlay.modulate.a = 0.0
	_panel.position = Vector2(SCREEN.x, 0.0)
	_anim = create_tween()
	_anim.set_parallel(true)
	_anim.tween_property(_overlay, "modulate:a", 1.0, 0.12)
	_anim.tween_property(_panel, "position", Vector2(SCREEN.x - PANEL_W, 0.0), 0.18) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func close_drawer() -> void:
	if not _open:
		return
	_open = false
	if _anim != null and _anim.is_valid():
		_anim.kill()
	_anim = create_tween()
	_anim.set_parallel(true)
	_anim.tween_property(_panel, "position", Vector2(SCREEN.x, 0.0), 0.15) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_anim.tween_property(_overlay, "modulate:a", 0.0, 0.15)
	_anim.chain().tween_callback(func() -> void: _overlay.visible = false)


func is_open() -> bool:
	return _open


func _on_overlay_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_drawer()


func _select(level: int) -> void:
	select_level(level)


func select_level(level: int) -> void:
	SaveManager.set_difficulty_override(level)
	_open = false
	if _anim != null and _anim.is_valid():
		_anim.kill()
	_overlay.visible = false
	if _on_changed.is_valid():
		_on_changed.call(level)
