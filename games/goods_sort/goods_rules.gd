class_name GoodsRules
extends RefCounted
## Pure rules for Goods Sort.
## - shelves: Array of Array[int]; index 0 is the back/bottom item, the last
##   element is the exposed/front item that can be moved.
## - capacity: maximum number of items on every shelf.
## - A move moves the exposed item of one shelf onto another shelf with room,
##   then clears any triple of identical goods on the destination (cascading
##   one group at a time).


static func clone_shelves(shelves: Array) -> Array:
	var out: Array = []
	for shelf in shelves:
		var copy: Array = []
		for item in shelf:
			copy.append(int(item))
		out.append(copy)
	return out


static func goods_count(shelves: Array) -> int:
	var total := 0
	for shelf in shelves:
		total += (shelf as Array).size()
	return total


static func all_empty(shelves: Array) -> bool:
	return goods_count(shelves) == 0


static func can_move(shelves: Array, from_idx: int, to_idx: int, capacity: int) -> bool:
	if from_idx < 0 or to_idx < 0 or from_idx >= shelves.size() or to_idx >= shelves.size():
		return false
	if from_idx == to_idx:
		return false
	var from_shelf: Array = shelves[from_idx]
	var to_shelf: Array = shelves[to_idx]
	if from_shelf.is_empty():
		return false
	if to_shelf.size() >= capacity:
		return false
	return true


## Mutates `shelves`: pops the exposed item from `from_idx`, pushes it onto
## `to_idx` and resolves triples there. Returns:
## {"ok", "from", "to", "item", "slot", "clears": [{"shelf", "item", "removed"}]}
## where `slot` is the destination slot the item first landed in and `removed`
## is the ascending list of positions cleared in that shelf.
static func apply_move(shelves: Array, from_idx: int, to_idx: int, capacity: int) -> Dictionary:
	if not can_move(shelves, from_idx, to_idx, capacity):
		return {"ok": false}
	var from_shelf: Array = shelves[from_idx]
	var to_shelf: Array = shelves[to_idx]
	var item: int = int(from_shelf.pop_back())
	var slot := to_shelf.size()
	to_shelf.append(item)
	var clears := resolve_triples(shelves, to_idx)
	return {
		"ok": true,
		"from": from_idx,
		"to": to_idx,
		"item": item,
		"slot": slot,
		"clears": clears,
	}


## Removes triples of identical goods from one shelf until none remain.
## Returns one event per cleared group, in resolution order.
static func resolve_triples(shelves: Array, shelf_idx: int) -> Array:
	var events: Array = []
	if shelf_idx < 0 or shelf_idx >= shelves.size():
		return events
	var shelf: Array = shelves[shelf_idx]
	while true:
		var counts: Dictionary = {}
		for item in shelf:
			var kind := int(item)
			counts[kind] = int(counts.get(kind, 0)) + 1
		var chosen := -1
		for item in shelf:
			var kind := int(item)
			if int(counts.get(kind, 0)) >= 3:
				chosen = kind
				break
		if chosen < 0:
			break
		# Pop the three exposed-most copies of `chosen`.
		var removed_desc: Array[int] = []
		var i := shelf.size() - 1
		while i >= 0 and removed_desc.size() < 3:
			if int(shelf[i]) == chosen:
				removed_desc.append(i)
			i -= 1
		for idx in removed_desc:
			shelf.remove_at(int(idx))
		var removed_asc: Array[int] = removed_desc.duplicate()
		removed_asc.reverse()
		events.append({"shelf": shelf_idx, "item": chosen, "removed": removed_asc})
	return events


## True when at least one legal move exists (needs two shelves, goods present
## and at least one free slot somewhere).
static func has_any_move(shelves: Array, capacity: int) -> bool:
	if shelves.size() < 2:
		return false
	var has_goods := false
	var has_space := false
	for shelf in shelves:
		var size := (shelf as Array).size()
		if size > 0:
			has_goods = true
		if size < capacity:
			has_space = true
	return has_goods and has_space
