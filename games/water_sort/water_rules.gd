class_name WaterRules
extends RefCounted
## Pure rules for Water Sort.
## Bottles are arrays of colour indices stored bottom (index 0) -> top (last).
## A pour moves the whole contiguous top run of one colour, capped by the
## target's free capacity, onto an empty bottle or a bottle with the same top
## colour. Completed bottles are only marked visually; they remain selectable.

const PALETTE := ["#ff4d6d", "#ffd23f", "#2ee6a6", "#3d9bff", "#b06bff", "#ff8c42"]


static func top_color(bottle: Array) -> int:
	if bottle.is_empty():
		return -1
	return int(bottle[bottle.size() - 1])


static func top_run(bottle: Array) -> int:
	if bottle.is_empty():
		return 0
	var color := int(bottle[bottle.size() - 1])
	var count := 0
	for i in range(bottle.size() - 1, -1, -1):
		if int(bottle[i]) == color:
			count += 1
		else:
			break
	return count


static func can_pour(bottles: Array, from_idx: int, to_idx: int, capacity: int) -> bool:
	if from_idx < 0 or to_idx < 0 or from_idx >= bottles.size() or to_idx >= bottles.size():
		return false
	if from_idx == to_idx:
		return false
	var src: Array = bottles[from_idx]
	var dst: Array = bottles[to_idx]
	if src.is_empty():
		return false
	if dst.size() >= capacity:
		return false
	if dst.is_empty():
		return true
	return top_color(src) == top_color(dst)


static func pour_amount(bottles: Array, from_idx: int, to_idx: int, capacity: int) -> int:
	if not can_pour(bottles, from_idx, to_idx, capacity):
		return 0
	var src: Array = bottles[from_idx]
	var dst: Array = bottles[to_idx]
	return mini(top_run(src), capacity - dst.size())


## Mutates `bottles` and returns the number of liquid units moved (0 if illegal).
static func pour(bottles: Array, from_idx: int, to_idx: int, capacity: int) -> int:
	var amount := pour_amount(bottles, from_idx, to_idx, capacity)
	if amount <= 0:
		return 0
	var src: Array = bottles[from_idx]
	var dst: Array = bottles[to_idx]
	var color := top_color(src)
	for _i in amount:
		src.pop_back()
		dst.append(color)
	return amount


static func is_complete(bottle: Array, capacity: int) -> bool:
	return bottle.size() == capacity and top_run(bottle) == capacity


static func is_bottle_done(bottle: Array, capacity: int) -> bool:
	return bottle.is_empty() or is_complete(bottle, capacity)


static func is_solved(bottles: Array, capacity: int) -> bool:
	for bottle in bottles:
		if not is_bottle_done(bottle, capacity):
			return false
	return true


static func has_legal_move(bottles: Array, capacity: int) -> bool:
	var n := bottles.size()
	for i in n:
		if (bottles[i] as Array).is_empty():
			continue
		for j in n:
			if i != j and can_pour(bottles, i, j, capacity):
				return true
	return false


static func is_stuck(bottles: Array, capacity: int) -> bool:
	return not is_solved(bottles, capacity) and not has_legal_move(bottles, capacity)


static func completed_count(bottles: Array, capacity: int) -> int:
	var count := 0
	for bottle in bottles:
		if is_complete(bottle, capacity):
			count += 1
	return count


static func clone_bottles(bottles: Array) -> Array:
	var out: Array = []
	for bottle in bottles:
		var copy: Array = []
		for color in bottle:
			copy.append(int(color))
		out.append(copy)
	return out
