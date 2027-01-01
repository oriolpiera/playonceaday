class_name SushiRules
extends RefCounted
## Pure rules for Sushi Skewers.
## Five skewers hold stacks of sushi pieces; only the top piece of a skewer
## can be moved to the belt. The belt holds at most `belt_capacity` pieces;
## a full belt with orders left jams the kitchen (stuck).
## Serving is deterministic: repeatedly scan the active customers in queue
## order and let the first whose next recipe piece is on the belt take the
## earliest matching belt piece. This repeats until no more matches.

const GAME_ID := "sushi_skewers"
const MAX_KINDS := 6


static func clone_skewers(skewers: Array) -> Array:
	var out: Array = []
	for stack in skewers:
		out.append((stack as Array).duplicate())
	return out


static func clone_orders(orders: Array) -> Array:
	var out: Array = []
	for recipe in orders:
		out.append((recipe as Array).duplicate())
	return out


static func total_pieces(orders: Array) -> int:
	var total := 0
	for recipe in orders:
		total += (recipe as Array).size()
	return total


static func remaining_pieces(skewers: Array) -> int:
	var total := 0
	for stack in skewers:
		total += (stack as Array).size()
	return total


static func all_served(orders: Array, progress: Array) -> bool:
	for i in orders.size():
		if int(progress[i]) < (orders[i] as Array).size():
			return false
	return true


static func served_pieces(orders: Array, progress: Array) -> int:
	var total := 0
	for i in orders.size():
		total += mini(int(progress[i]), (orders[i] as Array).size())
	return total


static func orders_served(orders: Array, progress: Array) -> int:
	var count := 0
	for i in orders.size():
		if int(progress[i]) >= (orders[i] as Array).size():
			count += 1
	return count


## Global order ids of the first `active_customers` unserved orders.
static func active_order_ids(orders: Array, progress: Array, active_customers: int) -> Array:
	var out: Array = []
	var limit := maxi(1, active_customers)
	for i in orders.size():
		if int(progress[i]) < (orders[i] as Array).size():
			out.append(i)
			if out.size() >= limit:
				break
	return out


static func next_need(orders: Array, progress: Array, order_id: int) -> int:
	if order_id < 0 or order_id >= orders.size():
		return -1
	var recipe: Array = orders[order_id]
	var p := int(progress[order_id])
	if p < 0 or p >= recipe.size():
		return -1
	return int(recipe[p])


## Group a recipe into per-kind quantities for display, e.g. [0, 0, 5]
## becomes [{kind: 0, count: 2, served: 0}, {kind: 5, count: 1, served: 0}].
static func group_recipe(recipe: Array, progress: int) -> Array:
	var groups: Array = []
	var index_by_kind: Dictionary = {}
	var p := clampi(progress, 0, recipe.size())
	for i in recipe.size():
		var kind := int(recipe[i])
		var gi := int(index_by_kind.get(kind, -1))
		if gi < 0:
			gi = groups.size()
			index_by_kind[kind] = gi
			groups.append({"kind": kind, "count": 0, "served": 0})
		groups[gi]["count"] = int(groups[gi]["count"]) + 1
		if i < p:
			groups[gi]["served"] = int(groups[gi]["served"]) + 1
	return groups


## True while the belt has room and at least one skewer still has a piece.
static func has_any_action(skewers: Array, belt: Array, belt_capacity: int) -> bool:
	return belt.size() < belt_capacity and remaining_pieces(skewers) > 0


static func can_pick(skewers: Array, belt: Array, belt_capacity: int, skewer_idx: int) -> bool:
	if belt.size() >= belt_capacity:
		return false
	if skewer_idx < 0 or skewer_idx >= skewers.size():
		return false
	return not (skewers[skewer_idx] as Array).is_empty()


static func top_kind(skewers: Array, skewer_idx: int) -> int:
	if skewer_idx < 0 or skewer_idx >= skewers.size():
		return -1
	var stack: Array = skewers[skewer_idx]
	if stack.is_empty():
		return -1
	return int(stack[stack.size() - 1])


## Resolve all possible belt deliveries. Mutates belt and progress and returns
## the ordered delivery events:
##   {"order_id": int, "piece_index": int, "kind": int, "belt_index": int}
static func resolve_closure(belt: Array, orders: Array, progress: Array, active_customers: int) -> Array:
	var events: Array = []
	while true:
		var active := active_order_ids(orders, progress, active_customers)
		var delivered := false
		for oid_v in active:
			var oid := int(oid_v)
			var need := next_need(orders, progress, oid)
			if need < 0:
				continue
			var belt_pos := _first_index(belt, need)
			if belt_pos < 0:
				continue
			belt.remove_at(belt_pos)
			var piece_index := int(progress[oid])
			progress[oid] = piece_index + 1
			events.append({
				"order_id": oid,
				"piece_index": piece_index,
				"kind": need,
				"belt_index": belt_pos,
			})
			delivered = true
			break
		if not delivered:
			break
	return events


static func _first_index(arr: Array, value: int) -> int:
	for i in arr.size():
		if int(arr[i]) == value:
			return i
	return -1


## Pick the top piece of skewer `skewer_idx` and place it on the belt, then
## resolve all deliveries. Mutates skewers, belt and progress.
## Returns {"ok": bool, "kind": int, "events": Array}.
static func apply_pick(
	skewers: Array,
	belt: Array,
	orders: Array,
	progress: Array,
	active_customers: int,
	belt_capacity: int,
	skewer_idx: int
) -> Dictionary:
	if not can_pick(skewers, belt, belt_capacity, skewer_idx):
		return {"ok": false, "kind": -1, "events": []}
	var stack: Array = skewers[skewer_idx]
	var kind := int(stack.pop_back())
	belt.append(kind)
	var events := resolve_closure(belt, orders, progress, active_customers)
	return {"ok": true, "kind": kind, "events": events}


## Stuck when orders remain but the belt is full (or no skewer piece is left).
static func is_stuck(skewers: Array, orders: Array, progress: Array, belt: Array, belt_capacity: int) -> bool:
	if all_served(orders, progress):
		return false
	return not has_any_action(skewers, belt, belt_capacity)
