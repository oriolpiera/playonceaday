class_name SushiOrderView
extends Node2D
## Active customer card: face avatar, grouped recipe icons (one big icon per
## ingredient with the needed quantity) and next-piece highlight.

const Style := preload("res://scripts/ui/arcade_style.gd")
const IngredientView := preload("res://games/sushi_skewers/sushi_ingredient_view.gd")
const Rules := preload("res://games/sushi_skewers/sushi_rules.gd")

const HAIR_COLORS := ["#5b3a29", "#2e2a3a", "#c26a3a", "#d9b44a", "#7a4fa3", "#3a7d7c"]
const SKIN_COLORS := ["#f7c9a3", "#e8b18a", "#f2d3b3", "#c98d63", "#ffd9bd", "#a9714b"]
const SHIRTS := ["#3d9bff", "#22d39a", "#ff5d73", "#a56bff", "#ff9f1c", "#ff7ad9"]
const CUSTOMER_SPRITES := [
	"res://assets/sushi_skewers/customers/customer_0.png",
	"res://assets/sushi_skewers/customers/customer_1.png",
	"res://assets/sushi_skewers/customers/customer_2.png",
	"res://assets/sushi_skewers/customers/customer_3.png",
	"res://assets/sushi_skewers/customers/customer_4.png",
	"res://assets/sushi_skewers/customers/customer_5.png",
]

static var _customer_cache: Dictionary = {}

var order_id := -1
var recipe: Array = []
var progress := 0
var card_size := Vector2(280.0, 348.0)
var icons: Array = []
var groups: Array = []
var piece_to_group: Array[int] = []
var avatar_r := 30.0
var grid_top := 84.0
var highlighted := false
var _shaking := false
var _active := false


func setup(p_order_id: int, p_recipe: Array, p_progress: int, p_size: Vector2) -> void:
	_clear_icons()
	order_id = p_order_id
	recipe = p_recipe.duplicate()
	progress = p_progress
	card_size = p_size
	_active = true
	visible = true
	_compute_metrics()
	groups = Rules.group_recipe(recipe, progress)
	_build_icons()
	_refresh_icons()
	queue_redraw()


func set_empty() -> void:
	_clear_icons()
	order_id = -1
	recipe = []
	groups = []
	piece_to_group.clear()
	progress = 0
	_active = false
	visible = false
	queue_redraw()


func has_order() -> bool:
	return _active and order_id >= 0


func update_progress(p_progress: int) -> void:
	progress = p_progress
	groups = Rules.group_recipe(recipe, progress)
	_refresh_icons()


func set_highlighted(value: bool) -> void:
	if highlighted == value:
		return
	highlighted = value
	queue_redraw()


func bounce() -> void:
	var base := scale
	var tw := create_tween()
	tw.tween_property(self, "scale", base * 1.035, 0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "scale", base, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func shake() -> void:
	if _shaking:
		return
	_shaking = true
	var base := position
	var tw := create_tween()
	for off in [Vector2(-8, 0), Vector2(8, 0), Vector2(-5, 0), Vector2(5, 0)]:
		tw.tween_property(self, "position", base + off, 0.03)
	tw.tween_property(self, "position", base, 0.03)
	tw.tween_callback(func() -> void: _shaking = false)


func cell_center_local(piece_index: int) -> Vector2:
	if piece_index >= 0 and piece_index < piece_to_group.size():
		var gi := piece_to_group[piece_index]
		if gi >= 0 and gi < icons.size():
			return (icons[gi] as Node2D).position
	return card_size * 0.5


static func _customer_texture(p_id: int) -> Texture2D:
	var idx := posmod(p_id, CUSTOMER_SPRITES.size())
	if _customer_cache.has(idx):
		return _customer_cache[idx]
	var tex: Texture2D = null
	var path: String = CUSTOMER_SPRITES[idx]
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_customer_cache[idx] = tex
	return tex


func _compute_metrics() -> void:
	var w := card_size.x
	avatar_r = clampf(w * 0.23, 44.0, 68.0)
	grid_top = avatar_r * 1.55 + 8.0


func _clear_icons() -> void:
	for icon in icons:
		if icon != null and is_instance_valid(icon):
			icon.queue_free()
	icons.clear()


func _build_icons() -> void:
	piece_to_group.clear()
	if recipe.is_empty() or groups.is_empty():
		return
	var kind_to_group := {}
	for gi in groups.size():
		kind_to_group[int(groups[gi]["kind"])] = gi
	for kind_v in recipe:
		piece_to_group.append(int(kind_to_group.get(int(kind_v), 0)))

	var w := card_size.x
	var h := card_size.y
	var count := groups.size()
	var tray := Rect2(10.0, grid_top, w - 20.0, h - grid_top - 12.0)
	var cols := 3
	if count <= 3:
		cols = count
	elif count == 4:
		cols = 2
	var rows := int(ceil(float(count) / float(cols)))
	var pad := 8.0
	var gap := 6.0
	var cell_w := (tray.size.x - pad * 2.0 - gap * float(cols - 1)) / float(cols)
	var cell_h := (tray.size.y - pad * 2.0 - gap * float(rows - 1)) / float(rows)
	var cell := minf(minf(cell_w, cell_h), 132.0)
	var icon_size := cell * 0.90
	var grid_h := cell * float(rows) + gap * float(rows - 1)
	var start_y := tray.position.y + (tray.size.y - grid_h) * 0.5 + cell * 0.5
	for gi in count:
		var row := gi / cols
		var col := gi % cols
		var row_count := mini(cols, count - row * cols)
		var row_w := cell * float(row_count) + gap * float(row_count - 1)
		var row_start_x := tray.position.x + (tray.size.x - row_w) * 0.5 + cell * 0.5
		var icon = IngredientView.new()
		icon.setup(int(groups[gi]["kind"]), icon_size)
		icon.position = Vector2(row_start_x + float(col) * (cell + gap), start_y + float(row) * (cell + gap))
		add_child(icon)
		icons.append(icon)


func _refresh_icons() -> void:
	var need := -1
	if progress >= 0 and progress < recipe.size():
		need = int(recipe[progress])
	for gi in icons.size():
		var icon = icons[gi]
		if icon == null:
			continue
		if gi >= groups.size():
			icon.set_served(true)
			icon.set_next_hint(false)
			icon.set_count_badge(0)
			icon.scale = Vector2.ONE
			continue
		var g: Dictionary = groups[gi]
		var remaining := int(g["count"]) - int(g["served"])
		var is_next := int(g["kind"]) == need and remaining > 0
		icon.set_served(remaining <= 0)
		icon.set_next_hint(is_next)
		icon.set_glow(false)
		icon.set_count_badge(maxi(0, remaining))
		icon.scale = Vector2(1.10, 1.10) if is_next else Vector2.ONE
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	_compute_metrics()
	var w := card_size.x
	var h := card_size.y
	var r := 28.0

	Style.gradient_round_rect(self, Rect2(0.0, 6.0, w, h), r, Color(0.16, 0.07, 0.03, 0.34), Color(0.16, 0.07, 0.03, 0.20), 8)
	Style.gradient_round_rect(self, Rect2(0.0, 0.0, w, h), r, Color("#fff6e2"), Color("#eed5aa"), 8)
	Style.outline_round_rect(self, Rect2(0.0, 0.0, w, h), r, Color("#4a2814"), 4.5, 8)
	Style.outline_round_rect(self, Rect2(4.5, 4.5, w - 9.0, h - 9.0), r - 4.0, Color(1.0, 0.99, 0.94, 0.72), 2.0, 8)

	if highlighted:
		draw_circle(Vector2(w * 0.5, h * 0.5), w * 0.62, Color(1.0, 0.72, 0.24, 0.10))
		Style.outline_round_rect(self, Rect2(-8.0, -8.0, w + 16.0, h + 16.0), r + 8.0, Color(1.0, 0.72, 0.24, 0.35), 9.0, 8)
		Style.outline_round_rect(self, Rect2(-3.0, -3.0, w + 6.0, h + 6.0), r + 3.0, Color("#ffc24a"), 5.0, 8)

	# Customer avatar: big circle half-overlapping the card's top-left corner.
	var cx := avatar_r * 0.55
	var cy := avatar_r * 0.55
	var skin := Color(SKIN_COLORS[posmod(order_id, SKIN_COLORS.size())])
	var hair := Color(HAIR_COLORS[posmod(order_id * 3 + 1, HAIR_COLORS.size())])
	var shirt := Color(SHIRTS[posmod(order_id * 5 + 2, SHIRTS.size())])

	if _customer_texture(order_id) != null:
		var tex := _customer_texture(order_id)
		draw_circle(Vector2(cx, cy), avatar_r + 4.0, Color("#4a2814"))
		draw_circle(Vector2(cx, cy), avatar_r, Color("#fff8ea"))
		var ar := avatar_r * 1.04
		draw_texture_rect(tex, Rect2(cx - ar, cy - ar, ar * 2.0, ar * 2.0), false)
		draw_arc(Vector2(cx, cy), avatar_r, 0.0, TAU, 48, Color("#4a2814"), 2.5, true)
	else:
		draw_circle(Vector2(cx, cy), avatar_r + 5.0, Color("#4a2814"))
		draw_circle(Vector2(cx, cy), avatar_r, Color("#fff8ea"))
		# Shoulders.
		Style.fill_ellipse(self, Vector2(cx, cy + avatar_r * 0.80), Vector2(avatar_r * 0.72, avatar_r * 0.42), shirt)
		# Hair back and face.
		draw_circle(Vector2(cx, cy - avatar_r * 0.16), avatar_r * 0.62, hair)
		Style.fill_ellipse(self, Vector2(cx, cy + avatar_r * 0.08), Vector2(avatar_r * 0.48, avatar_r * 0.50), skin)
		# Hair cap and fringe.
		draw_arc(Vector2(cx, cy - avatar_r * 0.15), avatar_r * 0.50, PI * 1.08, PI * 1.92, 20, hair, avatar_r * 0.24, true)
		Style.fill_ellipse(self, Vector2(cx - avatar_r * 0.28, cy - avatar_r * 0.26), Vector2(avatar_r * 0.20, avatar_r * 0.14), hair)
		Style.fill_ellipse(self, Vector2(cx + avatar_r * 0.28, cy - avatar_r * 0.26), Vector2(avatar_r * 0.20, avatar_r * 0.14), hair)
		# Eyes and smile.
		draw_circle(Vector2(cx - avatar_r * 0.20, cy + avatar_r * 0.04), avatar_r * 0.075, Color("#1b1b2f"))
		draw_circle(Vector2(cx + avatar_r * 0.20, cy + avatar_r * 0.04), avatar_r * 0.075, Color("#1b1b2f"))
		draw_arc(Vector2(cx, cy + avatar_r * 0.22), avatar_r * 0.20, PI * 0.15, PI * 0.85, 12, Color("#7a3b32"), maxf(2.0, avatar_r * 0.07), true)
		# Blush.
		draw_circle(Vector2(cx - avatar_r * 0.36, cy + avatar_r * 0.16), avatar_r * 0.085, Color(1.0, 0.55, 0.55, 0.35))
		draw_circle(Vector2(cx + avatar_r * 0.36, cy + avatar_r * 0.16), avatar_r * 0.085, Color(1.0, 0.55, 0.55, 0.35))

	# Recipe tray: dark lacquer inset so the colorful sushi icons pop.
	var tray := Rect2(10.0, grid_top, w - 20.0, h - grid_top - 12.0)
	Style.gradient_round_rect(self, tray, 18.0, Color("#3a2a22"), Color("#241814"), 6)
	Style.outline_round_rect(self, tray, 18.0, Color(0.93, 0.73, 0.42, 0.60), 2.0, 6)

	# Order progress, right aligned beside the avatar.
	var font := ThemeDB.fallback_font
	var total := recipe.size()
	var txt := "%d/%d" % [mini(progress, total), total]
	draw_string(font, Vector2(w - 78.0, 33.0), txt, HORIZONTAL_ALIGNMENT_RIGHT, 64.0, 19, Color("#7a4a2b"))
