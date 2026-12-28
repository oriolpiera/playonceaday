extends Node2D
## Lights Out controller: builds the grid, handles taps (cross toggle), win state.

const Gen := preload("res://games/lights_out/lights_generator.gd")
const Solver := preload("res://games/lights_out/light_solver.gd")
const Daily := preload("res://core/daily_seed.gd")
const TileView := preload("res://games/lights_out/light_tile_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")

const GAME_ID := "lights_out"
const BOARD := Vector2(1080.0, 1920.0)
const PLAY_CENTER := Vector2(540.0, 840.0)
const GRID_MAX := Vector2(960.0, 1040.0)
const MAX_CELL := 190.0

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 3
var seed_value := 0
var size := 5
var par := 0
var state := 0
var press_masks: PackedInt64Array = PackedInt64Array()
var tiles: Array[LightTileView] = []
var taps := 0
var start_ms := 0
var elapsed_ms := 0
var finished := false
var level_override: Dictionary = {}  # test hook

var board_root: Node2D
var tiles_layer: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var grid_origin := Vector2.ZERO
var cell_size := 140.0


func _ready() -> void:
	_consume_session()
	_build_scene()
	_build_board()
	_update_progress()
	start_ms = Time.get_ticks_msec()
	var menu = Menu.new()
	menu.setup(GAME_ID, mode, _on_difficulty_changed)
	add_child(menu)


func _on_difficulty_changed(level: int) -> void:
	GameSession.difficulty = Registry.resolve_difficulty(GAME_ID, mode, level)
	get_tree().reload_current_scene()


func _consume_session() -> void:
	mode = GameSession.mode
	if mode == "daily":
		date_string = GameSession.date_string if GameSession.date_string != "" else Daily.today_string()
		seed_value = Daily.for_date(GAME_ID, date_string)
		difficulty = GameSession.difficulty if GameSession.difficulty > 0 else int(Gen.load_config()["daily_difficulty"])
	else:
		date_string = ""
		difficulty = maxi(1, GameSession.difficulty)
		seed_value = GameSession.seed_value if GameSession.seed_value != 0 else int(randi() & 0x7fffffff)


func _build_scene() -> void:
	var bg := ColorRect.new()
	bg.color = Ui.BG
	bg.size = BOARD
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.z_index = -100
	add_child(bg)

	var panel := Panel.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("#18202c")
	psb.set_corner_radius_all(36)
	panel.add_theme_stylebox_override("panel", psb)
	panel.position = Vector2(28, 240)
	panel.size = Vector2(1024, 1160)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = -90
	add_child(panel)

	board_root = Node2D.new()
	add_child(board_root)
	tiles_layer = Node2D.new()
	board_root.add_child(tiles_layer)
	fx_layer = Node2D.new()
	add_child(fx_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var title := Ui.label("LIGHTS OUT", 44, Ui.MUTED)
	title.position = Vector2(0, 64)
	title.size = Vector2(BOARD.x, 60)
	ui_layer.add_child(title)

	var subtitle := Ui.label("DAILY" if mode == "daily" else "PRACTICE", 30, Ui.MUTED.darkened(0.15))
	subtitle.position = Vector2(0, 122)
	subtitle.size = Vector2(BOARD.x, 40)
	ui_layer.add_child(subtitle)

	time_label = Ui.label("00:00", 96, Ui.TEXT)
	time_label.position = Vector2(0, 150)
	time_label.size = Vector2(BOARD.x, 110)
	ui_layer.add_child(time_label)

	progress_label = Ui.label("", 34, Ui.MUTED)
	progress_label.position = Vector2(0, 272)
	progress_label.size = Vector2(BOARD.x, 40)
	ui_layer.add_child(progress_label)


func _build_board() -> void:
	if not level_override.is_empty():
		level = level_override
	else:
		level = Gen.generate(seed_value, difficulty)
	size = int(level["size"])
	state = int(level["state"])
	par = int(level["par"])
	press_masks = Solver.press_masks(size)
	cell_size = clampf(minf(GRID_MAX.x / float(size), GRID_MAX.y / float(size)), 60.0, MAX_CELL)
	var grid_px := cell_size * float(size)
	grid_origin = PLAY_CENTER - Vector2(grid_px, grid_px) * 0.5
	var m := size * size
	for i in m:
		var on := ((state >> i) & 1) == 1
		var view: LightTileView = TileView.new()
		view.setup(cell_size, on)
		var cx := i % size
		var cy := i / size
		view.position = grid_origin + Vector2((float(cx) + 0.5) * cell_size, (float(cy) + 0.5) * cell_size)
		tiles_layer.add_child(view)
		tiles.append(view)


func _process(_delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)


func _update_progress() -> void:
	progress_label.text = "Lit: %d / %d" % [Solver.lit_count(state), size * size]


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	var pos := Vector2(-1, -1)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			pos = mb.position
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			pos = st.position
	if pos.x < 0.0:
		return
	_handle_tap(pos)


func _handle_tap(screen_pos: Vector2) -> void:
	var local := tiles_layer.to_local(screen_pos)
	var gx := int(floor((local.x - grid_origin.x) / cell_size))
	var gy := int(floor((local.y - grid_origin.y) / cell_size))
	if gx < 0 or gy < 0 or gx >= size or gy >= size:
		return
	_tap_cell(gy * size + gx)


func _tap_cell(idx: int) -> void:
	if finished or idx < 0 or idx >= tiles.size():
		return
	var mask := int(press_masks[idx])
	state ^= mask
	for i in size * size:
		if (mask >> i) & 1:
			tiles[i].set_lit(((state >> i) & 1) == 1)
	taps += 1
	AudioManager.play("toggle_on" if ((state >> idx) & 1) == 1 else "toggle_off")
	_update_progress()
	if state == 0:
		_win()


func _win() -> void:
	finished = true
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)
	AudioManager.play("win")
	Juice.confetti(fx_layer)

	var moves_line := "Moves: %d  -  Par %d" % [taps, par]
	if taps <= par:
		moves_line += "  -  PERFECT!"
	var lines: Array = [moves_line]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {"time_ms": elapsed_ms, "taps": taps, "par": par})
		var streak_text := "Streak: %d" % int(rec["streak"])
		if bool(rec["new_best"]):
			streak_text += "  -  NEW BEST!"
		lines.append(streak_text)
	else:
		var new_best := SaveManager.record_practice(GAME_ID, elapsed_ms)
		var best_text := "Best: %s" % Ui.format_time(SaveManager.practice_best_time_ms(GAME_ID))
		if new_best:
			best_text += "  -  NEW BEST!"
		lines.append(best_text)

	await get_tree().create_timer(0.35).timeout
	var info := {
		"game_id": GAME_ID,
		"mode": mode,
		"title": "ALL DARK!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
