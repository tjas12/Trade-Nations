extends "res://tests/test_mobile.gd"

const Activity := preload("res://scripts/ui/town_activity.gd")

func settle() -> void:
	for i in range(4): await get_tree().process_frame

# The scenario starts on an isolated profile. Images never use a player's save.
func snapshot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var directory := ProjectSettings.globalize_path("res://.validation/")
	DirAccess.make_dir_recursive_absolute(directory)
	var result := get_viewport().get_texture().get_image().save_png(directory.path_join("web-town-" + label + ".png"))
	check(result == OK, "Captured " + label)

func run() -> void:
	Autosave.set_process(false)
	EconomyManager.set_process(false)
	WorkerManager.set_process(false)
	TutorialManager.set_process(false)
	var save := GameManager.start_new_game()
	get_window().size = Vector2i(852, 393)
	game = load("res://scenes/Main.tscn").instantiate()
	add_child(game)
	await settle()
	game.mobile_ui.force_mobile = true
	game.mobile_ui.refresh()
	game._center_town()
	await settle()
	await snapshot("map")
	var more: Button = game.mobile_ui._more
	var tools: ScrollContainer = game.mobile_ui._toolbar_scroll
	await press(more)
	check(tools.scroll_horizontal > 0 and tools.get_global_rect().encloses(tools.get_node("TownActions/Load").get_global_rect()), "More brings Load into view")
	await press(more)
	check(tools.scroll_horizontal == 0, "Back restores the primary tools")
	var board = game.town_board
	var camp: BuildingInstance = save.town_layouts.Vanilla.starting_objects[1]
	var key := camp.instance_id
	var market = game._town_panels
	var marker
	for node in game.world_container.get_children():
		if node.get("building_instance") == camp: marker = node
	var bubble: Control = marker.get_node("HarvestBubble")
	check(bubble.visible and marker._amount.text == "Job", "An empty work site is marked on the map")
	var before_pickup := InventoryManager.amount(10)
	camp.stored_resources[10] = 2.0
	marker._process(0.31)
	await settle()
	var hit := bubble.get_global_rect().get_center()
	check(marker.badge_hit(hit) and not game.is_ui_point(hit), "Camp has a reachable on-map pickup")
	tap(hit)
	check(InventoryManager.amount(10) == before_pickup + 2 and camp.stored_resources[10] == 0, "Map tap collects only at that site")
	marker._process(0.31)
	await press(board.launch)
	check(board.visible and board.rows.has(key), "Town opens with real work sites")
	check(not board.launch.visible and not game.get_node("UILayer/ToggleBuildMenuButton").visible, "Map controls are hidden behind the work panel")
	check(not game._feedback.visible, "A recent pickup does not cover the jobs list")
	await snapshot("work")
	check(board.rows[key].button.text == "+ Worker", "Vacancy has a staffing action")
	await press(board.rows[key].button)
	check(camp.assigned_worker_ids.size() == 1 and WorkerManager.idle_villagers().size() == 1, "Only one villager is assigned")
	WorkerManager._update_travel(60)
	board.refresh()
	check(board.rows[key].button.text == "+ Hauler", "A camp can hire a hauler")
	EconomyManager._process_producers(11)
	var stock := InventoryManager.amount(10)
	var pending: float = camp.stored_resources[10]
	board.rows[key].button.button_down.emit()
	board.refresh()
	board._act(key)
	check(camp.assigned_hauler_ids.is_empty() and InventoryManager.amount(10) == stock, "A stale job cannot trigger a different action")
	await press(board.rows[key].button)
	check(InventoryManager.amount(10) == stock + pending and camp.stored_resources[10] == 0, "Pickup transfers the real output once")
	check(board.summary.text.contains("Wood"), "Work shows a receipt for the goods just collected")
	await press(board.rows[key].button)
	check(camp.assigned_hauler_ids.size() == 1 and WorkerManager.idle_villagers().is_empty(), "Hauler assignment uses the same worker pool")
	WorkerManager._update_travel(60)
	await settle()
	var uniforms := []
	var positions := []
	for child in game.world_container.get_children():
		if child is VillagerWalker:
			uniforms.append(child._sprite.frame)
			positions.append(child.position)
	check(uniforms.has(1) and uniforms.has(2) and positions[0] != positions[1], "Worker and hauler have distinct outfits and stand apart")
	board.refresh()
	await press(board.rows[key].info)
	check(not board.visible and game.building_popup.building_instance == camp and game.building_popup.visible, "Site name locates the correct building")
	await snapshot("details")
	var point: Vector2 = game.world_container.to_global(TownGridGeometry.cell_to_world(Vector2(camp.x + 1, camp.y + 1)))
	check(game.mobile_ui.safe_rect.has_point(point) and not game.building_popup.get_global_rect().has_point(point), "Located work site stays clear of its details drawer")
	await press(game.building_popup.close_button)
	var capacity := InventoryManager.capacity(10)
	save.inventory.resource_amounts[10] = capacity - 2
	camp.stored_resources[10] = 7.0
	game._collect_resources(camp)
	check(InventoryManager.amount(10) == capacity and camp.stored_resources[10] == 5, "Partial collection leaves overflow on site")
	game._collect_resources(camp)
	check(camp.stored_resources[10] == 5 and Activity.report(camp).action == "Market", "Full stores direct player to the market without losing goods")
	await press(board.launch)
	await press(board.stores)
	check(board.rows[10].caption.text.contains("Full"), "Storage shows full capacity")
	await press(board.rows[10].button)
	check(not board.visible and market.visible and market.market_box.visible, "Storage links directly to Market")
	var levels = game.progression_ui
	check(is_instance_valid(levels.notice) and not levels.notice.visible, "Pending rewards leave market rows accessible")
	var order: Dictionary = market._offers[10]
	var gold := InventoryManager.amount(1)
	await press(order.limit)
	await snapshot("sale")
	check(order.quantity.value == 100 and InventoryManager.amount(1) == gold, "Max only quotes the permitted batch")
	var price := int(order.price)
	check(order.sell.text.contains(str(price * 100)), "Quote shows the exact payout")
	await press(order.sell)
	check(InventoryManager.amount(1) == gold + 100 * price and InventoryManager.amount(10) == capacity - 100, "Market settles one quoted order")
	check(order.quantity.value == 1, "Sale resets the next quantity")
	check(market._offers[90040].sell.disabled, "Empty stock disables selling")
	await press(market.close)
	await settle()
	check(levels.notice.visible and not levels.notice.get_global_rect().intersects(board.launch.get_global_rect()), "The level reward returns clear of map controls")
	await press(levels.notice.get_child(1))
	var home := BuildingInstance.new()
	home.instance_id = "tax_test"
	home.def_id = 12
	home.x = 9
	home.y = 9
	save.town_layouts.Vanilla.starting_objects.append(home)
	HistoricalGameplay.update_taxes(86400)
	var tax := home.tax_gold
	gold = InventoryManager.amount(1)
	game._collect_resources(home)
	game._collect_resources(home)
	check(tax > 0 and InventoryManager.amount(1) == gold + tax and camp.stored_resources[10] == 5, "Targeted tax collection is idempotent and isolated")
	game._collect_resources()
	check(camp.stored_resources[10] == 0 and InventoryManager.amount(10) == capacity - 95, "Global pickup still works")
	board.toggle()
	await settle()
	save.town_layouts.Vanilla.starting_objects.erase(home)
	board.refresh()
	check(not board.rows.has(home.instance_id), "Removed sites leave no actionable rows")
	save.player_state.mayor_level = 50
	ProgressionManager.sync_unlocks()
	for id in [1, 10, 20, 40, 11, 21, 50, 51, 90040]: save.inventory.resource_amounts[id] = 100000
	var hud = game.get_node("UILayer/ResourceHud")
	hud._initialize_display()
	for dimensions in [Vector2i(740, 360), Vector2i(852, 393), Vector2i(1152, 648)]:
		get_window().size = dimensions
		await settle()
		game.mobile_ui.refresh()
		await settle()
		var safe: Rect2 = game.mobile_ui.safe_rect
		for label in game.mobile_ui._hud_flow.get_children():
			if label.visible: check(hud.get_global_rect().encloses(label.get_global_rect()), "Full HUD keeps %s visible at %s" % [label.text, dimensions])
		check(safe.encloses(board.get_global_rect()) and safe.encloses(board.close.get_global_rect()), "Town fits %s" % dimensions)
		check(board.scroll.size.y >= 60 and board.rows[key].info.size.x >= 160, "Complete job row fits %s" % dimensions)
		board.hide()
		market.open_market()
		await settle()
		check(safe.encloses(market.get_global_rect()) and market.scroll.size.y >= 72, "Market fits %s" % dimensions)
		check(order.label.size.x >= 120 and market.close.get_global_rect().end.y <= market.scroll.global_position.y, "Stock and Close stay visible at %s" % dimensions)
		market.hide()
		game._on_toggle_build_menu_pressed()
		EventBus.town_notice.emit("Test pickup")
		await settle()
		var starter: Button = game.build_menu._cards[10012].button
		var tabs: TabBar = game.build_menu.tab_container.get_tab_bar()
		check(tabs.get_global_rect().end.y <= starter.global_position.y and not game._feedback.visible, "Build tabs and prices remain unobstructed at %s" % dimensions)
		check(safe.encloses(game.build_menu.get_global_rect()) and safe.encloses(starter.get_global_rect()), "First building card is inside %s" % dimensions)
		if dimensions.x == 740: await snapshot("catalog")
		game.build_menu.hide()
		board.toggle()
		await settle()
	board.hide()
	game.queue_free()
	await settle()
	print("[TownTests] %d failure(s)." % failures)
	get_tree().quit(1 if failures else 0)
