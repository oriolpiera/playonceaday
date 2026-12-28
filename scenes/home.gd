extends Control
## Home hub: today's daily puzzle (chosen by DailySchedule) + practice for every game.

const Daily := preload("res://core/daily_seed.gd")
const Registry := preload("res://core/game_registry.gd")
const Schedule := preload("res://core/daily_schedule.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")

var _menu: CanvasLayer
var difficulty_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_menu = Menu.new()
	_menu.setup("", "", _on_difficulty_changed)
	add_child(_menu)


func _on_difficulty_changed(_level: int) -> void:
	_build()


func _difficulty_text() -> String:
	var override := SaveManager.get_difficulty_override()
	if override <= 0:
		return "Difficulty: Default"
	return "Difficulty: Level %d" % override


func _build() -> void:
	for child in get_children():
		if child == _menu:
			continue
		child.queue_free()

	var bg := ColorRect.new()
	bg.color = Ui.BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Scrollable so the hub keeps working as more games are added.
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(1080, 1920)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	v.custom_minimum_size = Vector2(780, 0)
	center.add_child(v)

	var today := Daily.today_string()
	var today_game := Schedule.game_for_date(today)
	var streak := SaveManager.current_streak(today_game, today)
	var done_today := SaveManager.is_daily_done(today_game, today)

	v.add_child(Ui.label("PLAY ONCE A DAY", 54, Ui.MUTED))
	v.add_child(Ui.label(today, 34, Ui.MUTED.darkened(0.1)))
	difficulty_label = Ui.label(_difficulty_text(), 30, Ui.ACCENT)
	v.add_child(difficulty_label)

	var gap_top := Control.new()
	gap_top.custom_minimum_size = Vector2(0, 26)
	v.add_child(gap_top)

	v.add_child(Ui.label("TODAY'S PUZZLE", 30, Ui.MUTED))
	v.add_child(Ui.label(Registry.title(today_game), 104, Ui.TEXT))

	if streak > 0:
		v.add_child(Ui.label("Streak: %d   (best %d)" % [streak, SaveManager.best_streak(today_game)], 44, Ui.TEXT))
	else:
		v.add_child(Ui.label("Start your streak today", 40, Ui.MUTED))

	var gap_play := Control.new()
	gap_play.custom_minimum_size = Vector2(0, 14)
	v.add_child(gap_play)

	if done_today:
		var res := SaveManager.get_daily_result(today_game, today)
		v.add_child(Ui.label("Today cleared in %s" % Ui.format_time(int(res.get("time_ms", 0))), 38, Ui.ACCENT))
		var replay := Ui.button("REPLAY DAILY", Ui.ACCENT, Color("#0e131b"), 44)
		replay.pressed.connect(_on_daily.bind(today_game))
		v.add_child(replay)
	else:
		var play := Ui.button("PLAY DAILY", Ui.ACCENT, Color("#0e131b"), 46)
		play.pressed.connect(_on_daily.bind(today_game))
		v.add_child(play)

	var gap_section := Control.new()
	gap_section.custom_minimum_size = Vector2(0, 42)
	v.add_child(gap_section)

	v.add_child(Ui.label("PRACTICE", 32, Ui.MUTED))
	for game_id in Registry.ids():
		var btn := Ui.button("PRACTICE  -  %s" % Registry.title(game_id), Ui.SECONDARY, Ui.TEXT, 36)
		btn.pressed.connect(_on_practice.bind(game_id))
		v.add_child(btn)
		var best_ms := SaveManager.practice_best_time_ms(game_id)
		if best_ms > 0:
			v.add_child(Ui.label("Best: %s" % Ui.format_time(best_ms), 28, Ui.MUTED))


func _on_daily(game_id: String) -> void:
	GameSession.game_id = game_id
	GameSession.mode = "daily"
	GameSession.date_string = Daily.today_string()
	GameSession.seed_value = Daily.for_date(game_id, GameSession.date_string)
	GameSession.difficulty = Registry.resolve_difficulty(game_id, "daily", SaveManager.get_difficulty_override())
	get_tree().change_scene_to_file(Registry.scene_path(game_id))


func _on_practice(game_id: String) -> void:
	GameSession.game_id = game_id
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.difficulty = Registry.resolve_difficulty(game_id, "practice", SaveManager.get_difficulty_override())
	GameSession.seed_value = int(randi() & 0x7fffffff)
	get_tree().change_scene_to_file(Registry.scene_path(game_id))
