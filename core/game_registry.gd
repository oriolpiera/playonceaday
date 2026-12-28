class_name GameRegistry
extends RefCounted
## Catalogue of playable games: ids, display titles, scenes, practice difficulty.

const GAMES := {
	"bolt_sort": {
		"title": "BOLT SORT",
		"scene": "res://games/bolt_sort/bolt_sort_game.tscn",
		"practice_difficulty": 2,
	},
	"pipe_rotate": {
		"title": "PIPE ROTATE",
		"scene": "res://games/pipe_rotate/pipe_rotate_game.tscn",
		"practice_difficulty": 2,
	},
	"lights_out": {
		"title": "LIGHTS OUT",
		"scene": "res://games/lights_out/lights_out_game.tscn",
		"practice_difficulty": 2,
	},
	"pixel_pop": {
		"title": "PIXEL POP",
		"scene": "res://games/pixel_pop/pixel_pop_game.tscn",
		"practice_difficulty": 2,
	},
	"sand_sort": {
		"title": "SAND SORT",
		"scene": "res://games/sand_sort/sand_sort_game.tscn",
		"practice_difficulty": 2,
	},
}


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


static func title(game_id: String) -> String:
	return str(GAMES.get(game_id, {}).get("title", game_id))


static func practice_difficulty(game_id: String) -> int:
	return int(GAMES.get(game_id, {}).get("practice_difficulty", 1))
