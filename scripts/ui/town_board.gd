## Compact overview. Keep row targets stable while timers and resources change.
extends Panel

const Palette := preload("res://scripts/ui/town_style.gd")
const Activity := preload("res://scripts/ui/town_activity.gd")
var game: Node
var launch: Button
var summary: Label
var close: Button
var work: Button
var stores: Button
var scroll: ScrollContainer
var list: VBoxContainer
var rows := {}
var _inventory := false
var _elapsed := 0.0
var _receipt := ""
var _receipt_until := 0

func _ready() -> void:
	hide()
	launch = Button.new()
	launch.name = "TownButton"
	launch.text = "Town"
	launch.tooltip_text = "Work, collections and storage"
	Palette.decorate(launch, "Town", "SeaButton")
	launch.pressed.connect(toggle)
	game.get_node("UILayer").add_child(launch)
	var body := VBoxContainer.new()
	add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 10
	body.offset_top = 8
	body.offset_right = -10
	body.offset_bottom = -10
	body.add_theme_constant_override("separation", 5)
	var tabs := HBoxContainer.new()
	body.add_child(tabs)
	work = _button("Work", tabs, func(): _tab(false))
	stores = _button("Storage", tabs, func(): _tab(true))
	close = _button("Close", tabs, hide)
	summary = Palette.label("", 14, Palette.HONEY)
	summary.clip_text = true
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(summary)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	SaveManager.save_activated.connect(_reset)
	get_viewport().size_changed.connect(_layout)
	call_deferred("_layout")

func _button(title: String, parent: Control, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 46
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _layout() -> void:
	var bounds := get_viewport().get_visible_rect().grow(-12)
	var top := 86.0
	if game.touch_mode and game.mobile_ui and game.mobile_ui.safe_rect.has_area():
		bounds = game.mobile_ui.safe_rect
		top = game.mobile_ui._header_height + 4.0
	var w := minf(452, bounds.size.x)
	size = Vector2(w, maxf(160, bounds.size.y - top - 2))
	position = Vector2(bounds.end.x - w, bounds.position.y + top)

func _reset() -> void:
	hide()
	_clear()

func _clear() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	rows.clear()
	scroll.scroll_vertical = 0

func toggle() -> void:
	if visible:
		hide()
		return
	if game._placement_mode_active or game._brush_bar.visible: return
	game.build_menu.hide()
	game.building_popup.hide()
	game._town_panels.hide()
	var levels = game.get_node("ProgressionPanel")
	if is_instance_valid(levels.roadmap): levels.roadmap.hide()
	if game.touch_mode: game.mobile_ui.goals_open = false
	_layout()
	_tab(false)
	show()
	move_to_front()

func _tab(inventory: bool) -> void:
	_inventory = inventory
	_receipt_until = 0
	work.theme_type_variation = "" if inventory else "SunButton"
	stores.theme_type_variation = "SunButton" if inventory else ""
	_clear()
	refresh()

func _make_row(id: Variant) -> Dictionary:
	var row := HBoxContainer.new()
	list.add_child(row)
	var info := _button("", row, _focus.bind(id))
	info.alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.clip_text = true
	info.custom_minimum_size.y = 54
	var details := VBoxContainer.new()
	info.add_child(details)
	details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	details.offset_left = 37
	details.offset_right = -5
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_theme_constant_override("separation", 0)
	var title := Palette.label("", 15)
	var caption := Palette.label("", 13, Palette.MUTED)
	for label in [title, caption]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		details.add_child(label)
	var action := _button("", row, _act.bind(id))
	action.button_down.connect(func(): action.set_meta("pressed_action", action.get_meta("action", "")))
	action.size_flags_horizontal = Control.SIZE_FILL
	action.custom_minimum_size.x = 114
	action.add_theme_font_size_override("font_size", 15)
	rows[id] = {"root": row, "info": info, "title": title, "caption": caption, "button": action}
	return rows[id]

func _update(id: Variant, title: String, line: String, icon: String, action: String, color: Color, enabled: bool) -> void:
	var row: Dictionary = rows[id] if rows.has(id) else _make_row(id)
	row.title.text = title
	row.caption.text = line
	row.caption.add_theme_color_override("font_color", color)
	row.info.icon = Palette.icon(icon)
	row.info.tooltip_text = title + "\n" + line
	row.button.text = "+ " + action if action in ["Worker", "Hauler"] else action
	row.button.set_meta("action", action)
	row.button.disabled = not enabled
	row.button.theme_type_variation = "SunButton" if action == "Collect" else "SeaButton" if action != "View" else ""

func refresh() -> void:
	if not SaveManager.current_save: return
	if _inventory:
		summary.text = "On hand  /  Storage capacity"
		for key in DataManager.rules.market:
			var id := int(key)
			var stock := InventoryManager.amount(id)
			var cap := InventoryManager.capacity(id)
			var full := stock >= cap
			var title := Activity.resource_name(id)
			var amount := "%s / %s" % [Activity.quantity(stock), "Unlimited" if is_inf(cap) else Activity.quantity(cap)]
			_update(id, title, amount + (" · Full" if full else ""), title, "Market", Palette.CORAL if full else Palette.MINT, true)
		return
	var idle := WorkerManager.idle_villagers().size()
	var tasks := []
	var live := {}
	for site in SaveManager.current_save.town_layouts.Vanilla.starting_objects:
		var status := Activity.report(site)
		if status.is_empty(): continue
		live[site.instance_id] = true
		tasks.append([site, status])
	for id in rows.keys():
		if not live.has(id):
			var old: Control = rows[id].root
			list.remove_child(old)
			old.queue_free()
			rows.erase(id)
	# Prioritize pickups and empty jobs only on opening. Never shuffle under a finger.
	if rows.is_empty(): tasks.sort_custom(func(a, b): return a[1].priority < b[1].priority)
	summary.text = "%d free  /  %d villagers    ·    Tap a name to locate" % [idle, WorkerManager.total_population()]
	if tasks.is_empty(): summary.text = "Build a workplace to give villagers a job."
	if Time.get_ticks_msec() < _receipt_until: summary.text = _receipt
	for pair in tasks:
		var site: BuildingInstance = pair[0]
		var task: Dictionary = pair[1]
		var title: String = DataManager.get_building_definition(site.def_id).display_name
		var can_hire: bool = task.action not in ["Worker", "Hauler"] or idle > 0
		var tint := [Palette.HONEY, Palette.CORAL, Palette.MUTED, Palette.MINT, Palette.MUTED]
		_update(site.instance_id, title, task.line, task.icon, task.action, tint[task.priority], can_hire)

func _focus(id: Variant) -> void:
	if _inventory:
		_market(id)
		return
	var site := WorkerManager.instance_by_id(id)
	if not site:
		refresh()
		return
	hide()
	game._on_building_instance_selected(site)
	var definition = DataManager.get_building_definition(site.def_id)
	var footprint := TownGridGeometry.footprint_size(definition.width, definition.height, site.rotation_degrees)
	var target := TownGridGeometry.cell_to_world(Vector2(site.x, site.y) + Vector2(footprint) * 0.5)
	var center := Vector2(game.building_popup.position.x * 0.5, get_viewport_rect().size.y * 0.55)
	game._pan_camera(center - game.world_container.to_global(target))

func _market(id: int) -> void:
	hide()
	game._town_panels.open_market(id)

func _act(id: Variant) -> void:
	if not visible or not rows.has(id): return
	if _inventory:
		_market(id)
		return
	var site := WorkerManager.instance_by_id(id)
	if not site:
		refresh()
		return
	var task := Activity.report(site)
	var action: Button = rows[id].button
	var expected: String = action.get_meta("pressed_action", action.get_meta("action"))
	if action.has_meta("pressed_action"): action.remove_meta("pressed_action")
	if task.is_empty() or task.action != expected:
		refresh()
		return
	match task.action:
		"Collect":
			_receipt = game._collect_resources(site)
			_receipt_until = Time.get_ticks_msec() + 2500
		"Worker": WorkerManager.assign_worker(site)
		"Hauler": WorkerManager.assign_hauler(site)
		"Market":
			var pending := Activity.pickup(site)
			if not pending.is_empty(): _market(pending.id)
			elif task.icon == "Wheat": _market(40)
			else: _market(EconomyManager.recipe_for(site).output_resource_id)
		_: _focus(id)
	if visible: refresh()

func _process(delta: float) -> void:
	if not visible: return
	_elapsed += delta
	if _elapsed >= 0.5:
		_elapsed = 0
		refresh()
