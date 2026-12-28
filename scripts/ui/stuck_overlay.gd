extends Control
## Shared deadlock overlay: TRY AGAIN (same board) / BACK TO HOME.
## setup({"game_id"})

const Ui := preload("res://scripts/ui/ui_style.gd")
const Registry := preload("res://core/game_registry.gd")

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
	psb.border_color = Color("#e74c3c").darkened(0.25)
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

	v.add_child(Ui.label("STUCK!", 88, Color("#e74c3c").lightened(0.15)))
	v.add_child(Ui.label(str(_info.get("message", "No visible screw matches an open box.")), 38, Ui.TEXT))
	v.add_child(Ui.label(str(_info.get("hint", "Try a different order.")), 34, Ui.MUTED))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 28)
	v.add_child(spacer)

	var retry_btn := Ui.button("TRY AGAIN", Ui.ACCENT, Color("#0e131b"), 42)
	retry_btn.pressed.connect(_on_retry)
	v.add_child(retry_btn)

	var home_btn := Ui.button("BACK TO HOME", Ui.SECONDARY, Ui.TEXT, 40)
	home_btn.pressed.connect(_on_home)
	v.add_child(home_btn)


func _on_retry() -> void:
	var game_id := str(_info.get("game_id", GameSession.game_id))
	# Same GameSession (mode/date/seed) -> same board.
	get_tree().change_scene_to_file(Registry.scene_path(game_id))


func _on_home() -> void:
	get_tree().change_scene_to_file("res://scenes/home.tscn")
