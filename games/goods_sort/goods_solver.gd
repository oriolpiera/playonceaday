class_name GoodsSolver
extends RefCounted
## DFS solver for Goods Sort: finds a sequence of legal moves that clears every
## shelf. Pure and deterministic; state keys are canonicalised over shelf order
## because shelves are interchangeable. Node- and depth-limited.

const Rules := preload("res://games/goods_sort/goods_rules.gd")

var capacity := 4
var node_limit := 20000
var max_depth := 80
var nodes := 0
var limit_hit := false
var memo: Dictionary = {}
var _shelf_count := 0


## Returns an Array of [from_shelf, to_shelf] moves, or [] if no solution was
## found (inspect `limit_hit` to distinguish unsolvable from search limit).
func solve(shelves_in: Array, p_capacity: int, p_limit: int = 20000, p_max_depth: int = 80) -> Array:
	capacity = p_capacity
	node_limit = p_limit
	max_depth = p_max_depth
	nodes = 0
	limit_hit = false
	memo.clear()
	_shelf_count = shelves_in.size()
	var shelves := Rules.clone_shelves(shelves_in)
	var goods := Rules.goods_count(shelves)
	if goods <= 0:
		return []
	var path: Array = []
	if _dfs(shelves, goods, path):
		return path.duplicate()
	return []


func _dfs(shelves: Array, goods: int, path: Array) -> bool:
	nodes += 1
	if nodes > node_limit:
		limit_hit = true
		return false
	if goods <= 0:
		return true
	if path.size() >= max_depth:
		limit_hit = true
		return false
	var key := _state_key(shelves)
	if memo.has(key):
		return false
	# Mark on entry so cycles/pruned states are not re-explored.
	memo[key] = true

	var candidates: Array = []
	var seen_sources: Dictionary = {}
	for from_idx in _shelf_count:
		var src: Array = shelves[from_idx]
		if src.is_empty():
			continue
		var src_key := _encode_shelf(src)
		if seen_sources.has(src_key):
			continue
		seen_sources[src_key] = true
		var item := int(src[src.size() - 1])
		var seen_dest: Dictionary = {}
		for to_idx in _shelf_count:
			if to_idx == from_idx:
				continue
			var dst: Array = shelves[to_idx]
			if dst.size() >= capacity:
				continue
			var dst_key := _encode_shelf(dst)
			if seen_dest.has(dst_key):
				continue
			seen_dest[dst_key] = true
			# Moving a lone item onto an empty shelf changes nothing canonical.
			if dst.is_empty() and src.size() == 1:
				continue
			var score := 3
			if not dst.is_empty():
				if _would_clear(dst, item):
					score = 0
				elif int(dst[dst.size() - 1]) == item:
					score = 1
				else:
					score = 2
			candidates.append({"from": from_idx, "to": to_idx, "score": score})
	if candidates.is_empty():
		return false
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a["score"])
		var sb := int(b["score"])
		if sa != sb:
			return sa < sb
		if int(a["from"]) != int(b["from"]):
			return int(a["from"]) < int(b["from"])
		return int(a["to"]) < int(b["to"])
	)

	for mv in candidates:
		if limit_hit:
			return false
		var from_idx := int(mv["from"])
		var to_idx := int(mv["to"])
		var next_shelves := Rules.clone_shelves(shelves)
		var res := Rules.apply_move(next_shelves, from_idx, to_idx, capacity)
		if not bool(res["ok"]):
			continue
		var next_goods := goods - 3 * (res["clears"] as Array).size()
		path.append([from_idx, to_idx])
		if _dfs(next_shelves, next_goods, path):
			return true
		path.pop_back()
	return false


func _would_clear(dst: Array, item: int) -> bool:
	var count := 0
	for v in dst:
		if int(v) == item:
			count += 1
			if count >= 2:
				return true
	return false


func _encode_shelf(shelf: Array) -> String:
	var s := ""
	for item in shelf:
		s += str(int(item))
	return s


func _state_key(shelves: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for shelf in shelves:
		parts.append(_encode_shelf(shelf))
	parts.sort()
	return "|".join(parts)
