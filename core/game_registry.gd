class_name GameRegistry
extends RefCounted
## Catalogue of playable games: ids, display titles, scenes, practice difficulty,
## and per-game difficulty limits read from data/<game_id>/difficulty.json.

const GAMES := {
	"bolt_sort": {
		"title": "BOLT SORT",
		"scene": "res://games/bolt_sort/bolt_sort_game.tscn",
		"practice_difficulty": 5,
		"image": "res://assets/game_cards/bolt_sort.png",
	},
	"pipe_rotate": {
		"title": "PIPE ROTATE",
		"scene": "res://games/pipe_rotate/pipe_rotate_game.tscn",
		"image": "res://assets/game_cards/pipe_rotate.png",
		"practice_difficulty": 3,
	},
	"lights_out": {
		"title": "LIGHTS OUT",
		"scene": "res://games/lights_out/lights_out_game.tscn",
		"image": "res://assets/game_cards/lights_out.png",
		"practice_difficulty": 4,
	},
	"pixel_pop": {
		"title": "PIXEL POP",
		"scene": "res://games/pixel_pop/pixel_pop_game.tscn",
		"image": "res://assets/game_cards/pixel_pop.png",
		"practice_difficulty": 4,
	},
	"sand_sort": {
		"title": "SAND SORT",
		"scene": "res://games/sand_sort/sand_sort_game.tscn",
		"image": "res://assets/game_cards/sand_sort.png",
		"practice_difficulty": 4,
	},
	"cube_arrows": {
		"title": "CUBE ARROWS",
		"scene": "res://games/cube_arrows/cube_arrows_game.tscn",
		"image": "res://assets/game_cards/cube_arrows.png",
		"practice_difficulty": 3,
	},
	"farm": {
		"title": "FARM TYCOON",
		"scene": "res://games/farm/farm_game.tscn",
		"image": "res://assets/game_cards/farm.png",
		"practice_difficulty": 3,
	},
	"long_arrows": {
		"title": "LONG ARROWS",
		"scene": "res://games/long_arrows/long_arrows_game.tscn",
		"image": "res://assets/game_cards/long_arrows.png",
		"practice_difficulty": 3,
	},
	"nonogram": {
		"title": "NONOGRAM",
		"scene": "res://games/nonogram/nonogram_game.tscn",
		"image": "res://assets/game_cards/nonogram.png",
		"practice_difficulty": 3,
	},
	"parking_jam": {
		"title": "PARKING JAM",
		"scene": "res://games/parking_jam/parking_jam_game.tscn",
		"image": "res://assets/game_cards/parking_jam.png",
		"practice_difficulty": 3,
	},
	"water_sort": {
		"title": "WATER SORT",
		"scene": "res://games/water_sort/water_sort_game.tscn",
		"image": "res://assets/game_cards/water_sort.png",
		"practice_difficulty": 3,
	},
	"block_jam": {
		"title": "BLOCK JAM",
		"scene": "res://games/block_jam/block_jam_game.tscn",
		"image": "res://assets/game_cards/block_jam.png",
		"practice_difficulty": 3,
	},
	"goods_sort": {
		"title": "GOODS SORT",
		"scene": "res://games/goods_sort/goods_sort_game.tscn",
		"image": "res://assets/game_cards/goods_sort.png",
		"practice_difficulty": 3,
	},
	"sushi_skewers": {
		"title": "SUSHI SKEWERS",
		"scene": "res://games/sushi_skewers/sushi_skewers_game.tscn",
		"image": "res://assets/game_cards/sushi_skewers.png",
		"practice_difficulty": 3,
	},
}

static var _configs: Dictionary = {}


static func _config_for(game_id: String) -> Dictionary:
	if _configs.has(game_id):
		return _configs[game_id]
	var path := "res://data/%s/difficulty.json" % game_id
	var cfg: Dictionary = {}
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				cfg = parsed
	_configs[game_id] = cfg
	return cfg


static func ids() -> Array:
	var out: Array = GAMES.keys()
	out.sort()
	return out


static func has_game(game_id: String) -> bool:
	return GAMES.has(game_id)


static func get_game(game_id: String) -> Dictionary:
	return GAMES.get(game_id, {})


static func scene_path(game_id: String) -> String:
	return str(GAMES.get(game_id, {}).get("scene", ""))


static func image_path(game_id: String) -> String:
	var path := str(GAMES.get(game_id, {}).get("image", ""))
	if path == "" or not ResourceLoader.exists(path):
		return ""
	return path


static func title(game_id: String) -> String:
	return str(GAMES.get(game_id, {}).get("title", game_id))


static func practice_difficulty(game_id: String) -> int:
	return int(GAMES.get(game_id, {}).get("practice_difficulty", 1))


static func max_difficulty(game_id: String) -> int:
	var cfg := _config_for(game_id)
	return maxi(1, int(cfg.get("max_difficulty", 1)))


static func daily_difficulty(game_id: String) -> int:
	var cfg := _config_for(game_id)
	return clampi(int(cfg.get("daily_difficulty", 1)), 1, max_difficulty(game_id))


## level_override == 0 means "use the game's defaults" (daily or practice).
## Any override is clamped to the game's max difficulty.
static func resolve_difficulty(game_id: String, mode: String, level_override: int) -> int:
	var mx := max_difficulty(game_id)
	if level_override > 0:
		return clampi(level_override, 1, mx)
	if mode == "daily":
		return daily_difficulty(game_id)
	return clampi(practice_difficulty(game_id), 1, mx)


## Highest difficulty across all games (for the global selector).
static func global_max_difficulty() -> int:
	var mx := 1
	for gid in ids():
		mx = maxi(mx, max_difficulty(str(gid)))
	return mx
