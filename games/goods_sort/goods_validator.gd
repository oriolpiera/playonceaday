class_name GoodsValidator
extends RefCounted
## Pure validator for Goods Sort levels: schema, shelf/capacity and triple-count
## invariants, and full replay of `solution` to an empty board.

const Rules := preload("res://games/goods_sort/goods_rules.gd")
const MAX_KINDS := 8
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "shelf_count", "shelf_capacity",
	"item_kinds", "shuffle_depth", "triple_count", "shelves", "solution",
]


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	for key in REQUIRED_KEYS:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "goods_sort":
		errors.append("wrong game id: %s" % str(level["game"]))

	var shelf_count := int(level["shelf_count"])
	var capacity := int(level["shelf_capacity"])
	var item_kinds := int(level["item_kinds"])
	var shuffle_depth := int(level["shuffle_depth"])
	var triple_count := int(level["triple_count"])
	if shelf_count < 2 or shelf_count > 12:
		errors.append("shelf_count out of range: %d" % shelf_count)
	if capacity < 1 or capacity > 8:
		errors.append("shelf_capacity out of range: %d" % capacity)
	if item_kinds < 1 or item_kinds > MAX_KINDS:
		errors.append("item_kinds out of range: %d" % item_kinds)
	if shuffle_depth < 0:
		errors.append("shuffle_depth negative: %d" % shuffle_depth)
	if errors.size() > 0 and (shelf_count < 2 or capacity < 1 or item_kinds < 1):
		return {"ok": false, "errors": errors}

	var shelves: Variant = level["shelves"]
	if not (shelves is Array):
		errors.append("shelves is not an array")
		return {"ok": false, "errors": errors}
	var shelf_list: Array = shelves
	if shelf_list.size() != shelf_count:
		errors.append("shelf count %d != shelf_count %d" % [shelf_list.size(), shelf_count])
		return {"ok": false, "errors": errors}

	var kind_counts: Array[int] = []
	for _k in item_kinds:
		kind_counts.append(0)
	var total_goods := 0
	for s in shelf_count:
		var shelf: Variant = shelf_list[s]
		if not (shelf is Array):
			errors.append("shelf %d is not an array" % s)
			continue
		var stack: Array = shelf
		if stack.is_empty():
			errors.append("shelf %d is empty" % s)
		if stack.size() > capacity:
			errors.append("shelf %d over capacity (%d > %d)" % [s, stack.size(), capacity])
		var per_kind: Dictionary = {}
		for value in stack:
			var kind := int(value)
			if kind < 0 or kind >= item_kinds:
				errors.append("shelf %d has invalid item %d" % [s, kind])
				continue
			kind_counts[kind] += 1
			per_kind[kind] = int(per_kind.get(kind, 0)) + 1
			total_goods += 1
		for kind in per_kind.keys():
			if int(per_kind[kind]) >= 3:
				errors.append("shelf %d starts with %d identical goods of kind %d" % [s, int(per_kind[kind]), int(kind)])

	if total_goods <= 0:
		errors.append("level has no goods")
	if total_goods >= shelf_count * capacity:
		errors.append("level has no free slot (%d goods, %d slots)" % [total_goods, shelf_count * capacity])
	if total_goods % 3 != 0:
		errors.append("total goods %d not divisible by 3" % total_goods)
	if total_goods / 3 != triple_count:
		errors.append("triple_count %d != goods/3 %d" % [triple_count, total_goods / 3])
	for kind in item_kinds:
		if kind_counts[kind] <= 0:
			errors.append("item kind %d not present" % kind)
		elif kind_counts[kind] % 3 != 0:
			errors.append("item kind %d count %d not a multiple of 3" % [kind, kind_counts[kind]])

	var solution: Variant = level["solution"]
	if not (solution is Array):
		errors.append("solution is not an array")
		return {"ok": errors.is_empty(), "errors": errors}
	if (solution as Array).is_empty():
		errors.append("solution is empty")

	if errors.is_empty():
		_replay(shelf_list, capacity, solution as Array, errors)

	return {"ok": errors.is_empty(), "errors": errors}


static func _replay(shelves_in: Array, capacity: int, solution: Array, errors: Array[String]) -> void:
	var shelves := Rules.clone_shelves(shelves_in)
	for step in solution.size():
		var value: Variant = solution[step]
		if not (value is Array) or (value as Array).size() != 2:
			errors.append("step %d: move must be [from, to]" % step)
			return
		var pair: Array = value
		var from_idx := int(pair[0])
		var to_idx := int(pair[1])
		if from_idx < 0 or from_idx >= shelves.size() or to_idx < 0 or to_idx >= shelves.size():
			errors.append("step %d: shelf index out of range [%d, %d]" % [step, from_idx, to_idx])
			return
		if not Rules.can_move(shelves, from_idx, to_idx, capacity):
			errors.append("step %d: illegal move %d -> %d" % [step, from_idx, to_idx])
			return
		var result := Rules.apply_move(shelves, from_idx, to_idx, capacity)
		if not bool(result["ok"]):
			errors.append("step %d: move rejected" % step)
			return
	if not Rules.all_empty(shelves):
		errors.append("goods remain after solution (%d)" % Rules.goods_count(shelves))
