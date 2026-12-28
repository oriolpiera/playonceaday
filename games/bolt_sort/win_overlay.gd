extends Control
## Win screen overlay for Bolt Sort.

const Ui := preload("res://scripts/ui/ui_style.gd")

var _info: Dictionary = {}


func setup(info: Dictionary) -> void:
	_info = info


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.06, 0.09, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("#18202c")
	psb.border_color = Color("#2c3a4f")
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(40)
	psb.content_margin_left = 56.0
	psb.content_margin_right = 56.0
	psb.content_margin_top = 48.0
	psb.content_margin_bottom = 48.0
	panel.add_theme_stylebox_override("panel", psb)
	panel.custom_minimum_size = Vector2(840, 0)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 24)
	panel.add_child(v)

	v.add_child(Ui.label("BOARD CLEAR!", 80, Ui.ACCENT))
	v.add_child(Ui.label(Ui.format_time(int(_info.get("time_ms", 0))), 120, Ui.TEXT))
	v.add_child(Ui.label("%d taps" % int(_info.get("taps", 0)), 36, Ui.MUTED))

	if str(_info.get("mode", "daily")) == "daily":
		var streak := int(_info.get("streak", 0))
		var streak_text := "Streak: %d" % streak
		if bool(_info.get("new_best", false)):
			streak_text += "  -  NEW BEST!"
		v.add_child(Ui.label(streak_text, 44, Ui.TEXT))
	else:
		var best_ms := int(_info.get("best_ms", 0))
		var best_text := "Best: %s" % Ui.format_time(best_ms)
		if bool(_info.get("new_best", false)):
			best_text += "  -  NEW BEST!"
		v.add_child(Ui.label(best_text, 44, Ui.TEXT))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 28)
	v.add_child(spacer)

	var home_btn := Ui.button("BACK TO HOME", Ui.ACCENT, Color("#0e131b"), 42)
	home_btn.pressed.connect(_on_home)
	v.add_child(home_btn)

	if str(_info.get("mode", "daily")) == "daily":
		var practice_btn := Ui.button("PRACTICE", Ui.SECONDARY, Ui.TEXT, 40)
		practice_btn.pressed.connect(_on_practice)
		v.add_child(practice_btn)


func _on_home() -> void:
	get_tree().change_scene_to_file("res://scenes/home.tscn")


func _on_practice() -> void:
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.difficulty = 2
	GameSession.seed_value = int(randi() & 0x7fffffff)
	get_tree().change_scene_to_file("res://games/bolt_sort/bolt_sort_game.tscn")
