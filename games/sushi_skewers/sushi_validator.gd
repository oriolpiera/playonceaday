class_name SushiValidator
extends RefCounted
## Pure validator for Sushi Skewers levels: schema, ingredient multiset,
## order/skewer invariants and full replay of `solution` (skewer picks).

const Rules := preload("res://games/sushi_skewers/sushi_rules.gd")
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "skewer_count", "ingredient_kinds",
	"active_customers", "belt_capacity", "order_count", "min_recipe",
	"max_recipe", "total_pieces", "skewers", "orders", "solution",
]


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	for key in REQUIRED_KEYS:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if str(level["game"]) != "sushi_skewers":
		errors.append("wrong game id: %s" % str(level["game"]))
	var skewer_count := int(level["skewer_count"])
	var kinds := int(level["ingredient_kinds"])
	var active_customers := int(level["active_customers"])
	var belt_capacity := int(level["belt_capacity"])
	var order_count := int(level["order_count"])
	var min_recipe := int(level["min_recipe"])
	var max_recipe := int(level["max_recipe"])
	var total_pieces := int(level["total_pieces"])
	if skewer_count < 2 or skewer_count > 10:
		errors.append("skewer_count out of range: %d" % skewer_count)
	if kinds < 2 or kinds > Rules.MAX_KINDS:
		errors.append("ingredient_kinds out of range: %d" % kinds)
	if active_customers < 1 or active_customers > 5:
		errors.append("active_customers out of range: %d" % active_customers)
	if belt_capacity < 2 or belt_capacity > 10:
		errors.append("belt_capacity out of range: %d" % belt_capacity)
	if order_count < 1 or order_count > 40:
		errors.append("order_count out of range: %d" % order_count)
	if min_recipe < 1 or max_recipe < min_recipe:
		errors.append("recipe length range invalid: %d..%d" % [min_recipe, max_recipe])
	if errors.size() > 0:
		return {"ok": false, "errors": errors}

	var skewers_v: Variant = level["skewers"]
	var orders_v: Variant = level["orders"]
	if not (skewers_v is Array) or not (orders_v is Array):
		errors.append("skewers/orders must be arrays")
		return {"ok": false, "errors": errors}
	var skewers: Array = skewers_v
	var orders: Array = orders_v
	if skewers.size() != skewer_count:
		errors.append("skewer count %d != skewer_count %d" % [skewers.size(), skewer_count])
	if orders.size() != order_count:
		errors.append("order count %d != order_count %d" % [orders.size(), order_count])

	var skewer_counts: Array[int] = []
	var order_counts: Array[int] = []
	for _k in kinds:
		skewer_counts.append(0)
		order_counts.append(0)
	var skewer_total := 0
	for s in skewers.size():
		var stack_v: Variant = skewers[s]
		if not (stack_v is Array):
			errors.append("skewer %d is not an array" % s)
			continue
		var stack: Array = stack_v
		if stack.is_empty():
			errors.append("skewer %d is empty" % s)
		for kind_v in stack:
			var kind := int(kind_v)
			if kind < 0 or kind >= kinds:
				errors.append("skewer %d has invalid ingredient %d" % [s, kind])
				continue
			skewer_counts[kind] += 1
			skewer_total += 1

	var order_total := 0
	for oid in orders.size():
		var recipe_v: Variant = orders[oid]
		if not (recipe_v is Array):
			errors.append("order %d is not an array" % oid)
			continue
		var recipe: Array = recipe_v
		if recipe.size() < min_recipe or recipe.size() > max_recipe:
			errors.append("order %d length %d outside %d..%d" % [oid, recipe.size(), min_recipe, max_recipe])
		var recipe_kinds: Dictionary = {}
		for kind_v in recipe:
			var kind := int(kind_v)
			recipe_kinds[kind] = true
			if kind < 0 or kind >= kinds:
				errors.append("order %d has invalid ingredient %d" % [oid, kind])
				continue
			order_counts[kind] += 1
			order_total += 1
		if recipe_kinds.size() > 1:
			errors.append("order %d mixes ingredient kinds %s" % [oid, str(recipe_kinds.keys())])

	if order_total <= 0:
		errors.append("no order pieces")
	if total_pieces != order_total:
		errors.append("total_pieces %d != order pieces %d" % [total_pieces, order_total])
	if skewer_total != order_total:
		errors.append("skewer pieces %d != order pieces %d" % [skewer_total, order_total])
	for kind in kinds:
		if order_counts[kind] <= 0:
			errors.append("ingredient kind %d not present" % kind)
		if skewer_counts[kind] != order_counts[kind]:
			errors.append("kind %d skewer count %d != order count %d" % [kind, skewer_counts[kind], order_counts[kind]])

	var solution_v: Variant = level["solution"]
	if not (solution_v is Array):
		errors.append("solution is not an array")
		return {"ok": errors.is_empty(), "errors": errors}
	var solution: Array = solution_v
	if solution.is_empty():
		errors.append("solution is empty")
	elif solution.size() != order_total:
		errors.append("solution length %d != total_pieces %d" % [solution.size(), order_total])

	if errors.is_empty():
		_replay(skewers, orders, active_customers, belt_capacity, solution, errors)

	return {"ok": errors.is_empty(), "errors": errors}


static func _replay(
	skewers_in: Array,
	orders_in: Array,
	active_customers: int,
	belt_capacity: int,
	solution: Array,
	errors: Array[String]
) -> void:
	var skewers := Rules.clone_skewers(skewers_in)
	var orders := Rules.clone_orders(orders_in)
	var progress: Array = []
	for _i in orders.size():
		progress.append(0)
	var belt: Array = []
	for step in solution.size():
		var idx := int(solution[step])
		if idx < 0 or idx >= skewers.size():
			errors.append("step %d: skewer index out of range %d" % [step, idx])
			return
		if not Rules.can_pick(skewers, belt, belt_capacity, idx):
			errors.append("step %d: pick from skewer %d is illegal (belt jammed or empty skewer)" % [step, idx])
			return
		var result := Rules.apply_pick(skewers, belt, orders, progress, active_customers, belt_capacity, idx)
		if not bool(result["ok"]):
			errors.append("step %d: pick rejected" % step)
			return
		if not Rules.all_served(orders, progress) and Rules.is_stuck(skewers, orders, progress, belt, belt_capacity):
			errors.append("step %d: leaves the kitchen jammed" % step)
			return
	if not Rules.all_served(orders, progress):
		errors.append("orders remain after solution (%d pieces left on skewers, %d on belt)" % [
			Rules.remaining_pieces(skewers), belt.size()])
	if not belt.is_empty():
		errors.append("belt not empty after solution (%d pieces)" % belt.size())
	if Rules.remaining_pieces(skewers) != 0:
		errors.append("skewers not empty after solution (%d pieces)" % Rules.remaining_pieces(skewers))
