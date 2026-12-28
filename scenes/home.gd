extends Control
## Home screen: play daily, see streak, practice.

const Daily := preload("res://core/daily_seed.gd")
const Gen := preload("res://games/bolt_sort/level_generator.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")

const GAME_SCENE := "res://games/bolt_sort/bolt_sort_game.tscn"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	for child in get_children():
		child.queue_free()

	var bg := ColorRect.new()
	bg.color = Ui.BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 26)
	v.custom_minimum_size = Vector2(780, 0)
	center.add_child(v)

	var today := Daily.today_string()
	var streak := SaveManager.current_streak(today)
	var done_today := SaveManager.is_daily_done(today)

	var title := Ui.label("BOLT SORT", 108, Ui.TEXT)
	v.add_child(title)
	v.add_child(Ui.label("Daily puzzle  -  %s" % today, 36, Ui.MUTED))

	if streak > 0:
		v.add_child(Ui.label("Streak: %d   (best %d)" % [streak, SaveManager.best_streak()], 44, Ui.TEXT))
	else:
		v.add_child(Ui.label("Start your streak today", 40, Ui.MUTED))

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	v.add_child(gap)

	if done_today:
		var res := SaveManager.get_daily_result(today)
		v.add_child(Ui.label("Today cleared in %s" % Ui.format_time(int(res.get("time_ms", 0))), 38, Ui.ACCENT))
		var replay := Ui.button("REPLAY DAILY", Ui.ACCENT, Color("#0e131b"), 44)
		replay.pressed.connect(_on_daily)
		v.add_child(replay)
	else:
		var play := Ui.button("PLAY DAILY", Ui.ACCENT, Color("#0e131b"), 46)
		play.pressed.connect(_on_daily)
		v.add_child(play)

	var practice := Ui.button("PRACTICE", Ui.SECONDARY, Ui.TEXT, 40)
	practice.pressed.connect(_on_practice)
	v.add_child(practice)

	var best_ms := SaveManager.practice_best_time_ms()
	if best_ms > 0:
		v.add_child(Ui.label("Practice best: %s" % Ui.format_time(best_ms), 32, Ui.MUTED))

	v.add_child(Ui.label("Tap a visible screw to sort it into its colour box", 30, Ui.MUTED))
	v.add_child(Ui.label("Complete a box to unlock the next colour", 30, Ui.MUTED))


func _on_daily() -> void:
	GameSession.mode = "daily"
	GameSession.date_string = Daily.today_string()
	GameSession.seed_value = Daily.for_date(GameSession.date_string)
	GameSession.difficulty = int(Gen.load_config()["daily_difficulty"])
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_practice() -> void:
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.difficulty = 2
	GameSession.seed_value = int(randi() & 0x7fffffff)
	get_tree().change_scene_to_file(GAME_SCENE)
