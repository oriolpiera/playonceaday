class_name DailySeed
extends RefCounted
## Deterministic seed derivation for daily puzzles.
## Same date string -> same seed on every device and every run.

const PREFIX := "bolt_sort:"


static func for_date(date_string: String) -> int:
	return int((PREFIX + date_string).hash() & 0x7fffffff)


static func today_string() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]
