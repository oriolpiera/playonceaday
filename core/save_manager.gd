extends Node
## Local persistence for the Bolt Sort slice: daily results + streak + practice best.
## Autoload: SaveManager

const SAVE_PATH := "user://progress.json"
const MAX_RESULTS := 30


var data: Dictionary = {}
## Overridable so tests never touch the real save file.
var save_path := SAVE_PATH


func _ready() -> void:
	load_data()


func _default_data() -> Dictionary:
	return {
		"version": 1,
		"daily": {
			"last_played_date": "",
			"current_streak": 0,
			"best_streak": 0,
			"results": {},
		},
		"practice_best_time_ms": 0,
	}


func load_data() -> void:
	data = _default_data()
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return
	var p: Dictionary = parsed
	if p.get("daily") is Dictionary:
		var d: Dictionary = p["daily"]
		var target: Dictionary = data["daily"]
		for key in ["last_played_date", "current_streak", "best_streak", "results"]:
			if d.has(key):
				target[key] = d[key]
	if p.has("practice_best_time_ms"):
		data["practice_best_time_ms"] = int(p["practice_best_time_ms"])


func save_data() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))


func _day_number(date_string: String) -> int:
	var unix := Time.get_unix_time_from_datetime_string(date_string + "T00:00:00")
	return int(floor(unix / 86400.0))


func is_daily_done(date_string: String) -> bool:
	return data["daily"]["results"].has(date_string)


func get_daily_result(date_string: String) -> Dictionary:
	var results: Dictionary = data["daily"]["results"]
	return results.get(date_string, {})


func current_streak(date_string: String) -> int:
	var daily: Dictionary = data["daily"]
	var last: String = str(daily["last_played_date"])
	if last == "":
		return 0
	var diff := _day_number(date_string) - _day_number(last)
	if diff == 0 or diff == 1:
		return int(daily["current_streak"])
	return 0


func best_streak() -> int:
	return int(data["daily"]["best_streak"])


## Records a daily completion. Returns { streak, new_best, new_streak }.
func record_daily_win(date_string: String, time_ms: int, taps: int) -> Dictionary:
	var daily: Dictionary = data["daily"]
	var results: Dictionary = daily["results"]
	var already := results.has(date_string)
	var new_streak := false
	var new_best := false
	if already:
		var prev: Dictionary = results[date_string]
		if time_ms < int(prev.get("time_ms", time_ms)):
			results[date_string] = {"time_ms": time_ms, "taps": taps}
			save_data()
	else:
		var last: String = str(daily["last_played_date"])
		var streak := 1
		if last != "":
			var diff := _day_number(date_string) - _day_number(last)
			if diff == 1:
				streak = int(daily["current_streak"]) + 1
			elif diff == 0:
				streak = int(daily["current_streak"])
		daily["current_streak"] = streak
		daily["last_played_date"] = date_string
		if streak > int(daily["best_streak"]):
			daily["best_streak"] = streak
			new_best = true
		new_streak = true
		results[date_string] = {"time_ms": time_ms, "taps": taps}
		_prune_results(results)
		save_data()
	return {
		"streak": int(daily["current_streak"]),
		"new_streak": new_streak,
		"new_best": new_best,
	}


## Returns true if this run is a new practice best.
func record_practice(time_ms: int) -> bool:
	var best := int(data["practice_best_time_ms"])
	if best == 0 or time_ms < best:
		data["practice_best_time_ms"] = time_ms
		save_data()
		return true
	return false


func practice_best_time_ms() -> int:
	return int(data["practice_best_time_ms"])


func _prune_results(results: Dictionary) -> void:
	if results.size() <= MAX_RESULTS:
		return
	var dates: Array = results.keys()
	dates.sort()
	while dates.size() > MAX_RESULTS:
		var oldest = dates.pop_front()
		results.erase(oldest)
