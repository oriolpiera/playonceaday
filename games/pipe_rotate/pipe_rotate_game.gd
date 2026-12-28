extends Node2D
## Pipe Rotate controller: builds the grid, handles taps, computes water flow, win state.

const Gen := preload("res://games/pipe_rotate/pipe_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const TileView := preload("res://games/pipe_rotate/pipe_tile_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")

const GAME_ID := "pipe_rotate"
const BOARD := Vector2(1080.0, 1920.0)
const PLAY_CENTER := Vector2(540.0, 840.0)
const GRID_MAX := Vector2(960.0, 1040.0)
const MAX_CELL := 200.0
const TURN_TIME := 0.12
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 3
var seed_value := 0
var size := 6
var source_idx := 0
var par := 0
var tiles: Array[PipeTileView] = []
var wet_count := 0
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
var cell_size := 120.0
var _flow_gen := 0


func _ready() -> void:
	_consume_session()
	_build_scene()
	_build_board()
	_recompute_flow(false)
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

	var title := Ui.label("PIPE ROTATE", 44, Ui.MUTED)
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

	progress_label = Ui.label("0 / 0", 34, Ui.MUTED)
	progress_label.position = Vector2(0, 272)
	progress_label.size = Vector2(BOARD.x, 40)
	ui_layer.add_child(progress_label)


func _build_board() -> void:
	if not level_override.is_empty():
		level = level_override
	else:
		level = Gen.generate(seed_value, difficulty)
	size = int(level["size"])
	source_idx = int(level["source"])
	par = int(level["par"])
	cell_size = clampf(minf(GRID_MAX.x / float(size), GRID_MAX.y / float(size)), 60.0, MAX_CELL)
	var grid_px := cell_size * float(size)
	grid_origin = PLAY_CENTER - Vector2(grid_px, grid_px) * 0.5
	var defs: Array = level["tiles"]
	for i in defs.size():
		var t: Dictionary = defs[i]
		var view: PipeTileView = TileView.new()
		view.setup(int(t["mask"]), int(t["rot"]), cell_size, i == source_idx)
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
	tiles[idx].rotate_cw()
	taps += 1
	AudioManager.play("rotate")
	_schedule_flow()


func _schedule_flow() -> void:
	_flow_gen += 1
	var gen := _flow_gen
	await get_tree().create_timer(TURN_TIME).timeout
	if gen == _flow_gen and not finished:
		_recompute_flow(true)


func _recompute_flow(animate: bool) -> void:
	var cells := size * size
	var masks := PackedInt32Array()
	masks.resize(cells)
	for i in cells:
		masks[i] = tiles[i].current_mask()

	var wet := PackedByteArray()
	wet.resize(cells)
	wet[source_idx] = 1
	var count := 1
	var queue: Array[int] = [source_idx]
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cx := cur % size
		var cy := cur / size
		for d in 4:
			if (masks[cur] & (1 << d)) == 0:
				continue
			var dirv: Vector2i = DIRS[d]
			var nx: int = cx + dirv.x
			var ny: int = cy + dirv.y
			if nx < 0 or ny < 0 or nx >= size or ny >= size:
				continue
			var nb: int = ny * size + nx
			if wet[nb] == 1:
				continue
			if (masks[nb] & (1 << ((d + 2) % 4))) == 0:
				continue
			wet[nb] = 1
			count += 1
			queue.append(nb)

	if animate and count > wet_count:
		AudioManager.play("link", 1.0, -5.0)
	wet_count = count
	for i in cells:
		tiles[i].set_wet(wet[i] == 1)
	progress_label.text = "%d / %d" % [wet_count, cells]

	if wet_count == cells and animate and not finished:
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
		"title": "PIPE COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
