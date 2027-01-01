## Read-only view of live town state, shared by the map and the Town drawer.
## All transactions still go through the existing managers.
extends RefCounted

static func resource_name(id: int) -> String:
	var definition = DataManager.get_resource_definition(id)
	return definition.display_name if definition else "Goods"

static func quantity(amount: float) -> String:
	if is_equal_approx(amount, roundf(amount)): return str(roundi(amount))
	return "<0.1" if amount < 0.1 else "%.1f" % amount

static func pickup(site: BuildingInstance) -> Dictionary:
	if site.tax_gold > 0:
		return {"id": 1, "amount": site.tax_gold, "tax": true, "full": false}
	var blocked := {}
	for id in site.stored_resources:
		var amount: float = site.stored_resources[id]
		if amount <= 0: continue
		var entry := {"id": id, "amount": amount, "tax": false, "full": InventoryManager.free_space(id) <= 0}
		if not entry.full: return entry
		blocked = entry
	return blocked

static func remaining(site: BuildingInstance, recipe: ProductionRecipe) -> int:
	var rate := 1
	if recipe.per_worker_rate:
		rate = 0
		for id in site.assigned_worker_ids:
			if EconomyManager._staff_ready([id]): rate += 1
	return ceili(maxf(0, recipe.cycle_seconds - site.cycle_elapsed) / maxi(rate, 1))

static func report(site: BuildingInstance) -> Dictionary:
	if not site.construction_complete or site.pending_upgrade_id >= 0:
		var upgrade := site.pending_upgrade_id >= 0
		var target = DataManager.get_building_definition(site.pending_upgrade_id if upgrade else site.def_id)
		var left: float = target.build_time_seconds - (site.upgrade_elapsed if upgrade else site.construction_elapsed)
		return _entry("Upgrade" if upgrade else "Building", "%ds left" % ceili(maxf(0, left)), "Time", "View", 3)
	var goods := pickup(site)
	if not goods.is_empty():
		var name := resource_name(goods.id)
		if goods.full: return _entry(name, "Storage full", "Stores", "Market", 0)
		return _entry(quantity(goods.amount) + " " + name, "Tax ready" if goods.tax else "Ready", name, "Collect", 0)
	var recipe := EconomyManager.recipe_for(site)
	if not recipe:
		var tax: Dictionary = HistoricalGameplay.profile(site.def_id).get("tax", {})
		if tax.is_empty(): return {}
		var mins := ceili(maxf(0, float(tax.seconds) - site.tax_elapsed) / 60)
		return _entry("Next tax", "%dh %02dm" % [mins / 60, mins % 60], "Gold", "View", 4)
	var product := resource_name(recipe.output_resource_id)
	if site.assigned_worker_ids.is_empty():
		return _entry(product, "No worker", "Town", "Worker", 1)
	var reason := EconomyManager.pause_reason(site)
	if reason.begins_with("Staff"):
		var traveling := false
		var hungry := false
		for id in site.assigned_worker_ids:
			var person := EconomyManager._find_villager_by_id(id)
			if not person: continue
			traveling = traveling or person.activity == "traveling"
			hungry = hungry or person.is_hungry
		if traveling: return _entry(product, "On the way", "Time", "View", 3)
		if hungry: return _entry(product, "Needs food", "Wheat", "Market", 1)
		return _entry(product, "Route blocked", "Goal", "View", 1)
	if not reason.is_empty():
		if reason.contains("storage full"): return _entry(product, "Storage full", "Stores", "Market", 1)
		return _entry(product, reason, "Goal", "View", 1)
	if recipe.hauler_max > 0 and site.assigned_hauler_ids.is_empty():
		return _entry(product, "Manual pickup", "Collect", "Hauler", 2)
	return _entry(product, "%ds left" % remaining(site, recipe), product, "View", 3)

static func _entry(what: String, state: String, badge: String, action: String, priority: int) -> Dictionary:
	return {"line": what + " · " + state, "icon": badge, "action": action, "priority": priority}
