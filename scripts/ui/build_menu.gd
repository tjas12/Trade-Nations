extends Panel

const Palette := preload("res://scripts/ui/town_style.gd")
const Activity := preload("res://scripts/ui/town_activity.gd")
const TABS := ["HOUSE", "Work", "Shops", "Storage", "Decor", "Town"]
const GROUP := {"HOUSE": "HOUSE", "Resources": "Work", "BASIC": "Work", "WORK CAMPS": "Work",
	"shop": "Shops", "WORKSHOPS": "Shops", "STORAGE": "Storage", "TOWN UPGRADES": "Town"}
var _population_queued := false
var _price_queued := false
var _caption: Label
var _cards := {}
@onready var tab_container: TabContainer = $TabContainer

func _ready() -> void:
	_caption = Palette.label("Build", 16, Palette.HONEY)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_caption.offset_left = 16
	_caption.offset_top = 6
	_caption.offset_right = -100
	_caption.offset_bottom = 52
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.clip_text = true
	add_child(_caption)
	tab_container.offset_left = 10
	tab_container.offset_right = -10
	tab_container.offset_bottom = -10
	tab_container.offset_top = 56
	tab_container.get_tab_bar().custom_minimum_size.y = 44
	tab_container.tab_changed.connect(func(_index): _caption.text = "Build")
	resized.connect(_columns)
	_request_population()
	EventBus.level_up.connect(func(_level): _request_population())
	SaveManager.save_activated.connect(_request_population)
	EventBus.resource_changed.connect(func(_id, _amount):
		if visible and not _price_queued:
			_price_queued = true
			call_deferred("_prices")
	)
	EventBus.building_placed.connect(func(_site):
		if visible: _request_population()
	)

func _columns() -> void:
	for scroll in tab_container.get_children():
		var grid: GridContainer = scroll.get_child(0)
		grid.columns = maxi(1, int((size.x - 36) / 218))

func populate_build_menu() -> void:
	var previous := tab_container.current_tab if visible else 0
	_cards.clear()
	for child in tab_container.get_children():
		tab_container.remove_child(child)
		child.queue_free()
	var groups := {}
	for key in DataManager.rules.buildings:
		var definition := DataManager.get_building_definition(int(key))
		if not definition: continue
		var group: String = GROUP.get(definition.category, "Decor")
		if not groups.has(group): groups[group] = []
		groups[group].append(definition)
	for category in TABS:
		if not groups.has(category): continue
		var scroll := ScrollContainer.new()
		scroll.name = category
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		var grid := GridContainer.new()
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		scroll.add_child(grid)
		tab_container.add_child(scroll)
		tab_container.set_tab_title(tab_container.get_child_count() - 1, category)
		groups[category].sort_custom(func(a, b):
			if ProgressionManager.unlocked(a) != ProgressionManager.unlocked(b):
				return ProgressionManager.unlocked(a)
			if a.playable_level != b.playable_level: return a.playable_level < b.playable_level
			return a.display_name < b.display_name
		)
		for definition in groups[category]: _card(grid, definition)
	_columns()
	_prices()
	if tab_container.get_tab_count() > 0:
		tab_container.current_tab = clampi(previous, 0, tab_container.get_tab_count() - 1)
	_caption.text = "Build"

func _card(grid: GridContainer, definition: BuildingDefinition) -> void:
	var button := Button.new()
	button.set_meta("definition_id", definition.id)
	button.custom_minimum_size = Vector2(210, 112)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_contents = true
	grid.add_child(button)
	var art := Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(art)
	if ResourceLoader.exists(definition.icon_path):
		var sprite := Sprite2D.new()
		sprite.texture = load(definition.icon_path)
		var ground := BuildingVisuals.configure(sprite, definition)
		var visible_size := BuildingVisuals.visible_bounds(sprite.texture).size * sprite.scale
		var factor := minf(1.3, minf(56.0 / visible_size.x, 57.0 / visible_size.y))
		sprite.scale *= factor
		sprite.position = (sprite.position - ground) * factor + Vector2(37, 64)
		art.add_child(sprite)
	var title := _line(button, definition.display_name, 71, 9, 15, Palette.PAPER)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var meta := "%d×%d  ·  %ds" % [definition.width, definition.height, definition.build_time_seconds]
	if definition.house_capacity > 0 and definition.type == BuildingDefinition.BuildingType.HOUSE:
		meta += "  ·  %d bed%s" % [definition.house_capacity, "" if definition.house_capacity == 1 else "s"]
	_line(button, meta, 71, 30, 13, Palette.MUTED)
	var status := _line(button, "", 71, 50, 13, Palette.MINT)
	var cost := _line(button, "", 10, 73, 13, Palette.PAPER)
	cost.offset_bottom = 109
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var costs := PackedStringArray()
	for entry in definition.cost.entries:
		costs.append("%d %s" % [entry.amount, Activity.resource_name(entry.resource_id)])
	cost.text = "  ·  ".join(costs) if not costs.is_empty() else "Free"
	button.set_meta("locked", not ProgressionManager.unlocked(definition))
	button.pressed.connect(_on_building_button_pressed.bind(definition))
	button.tooltip_text = definition.display_name + "\n" + cost.text
	_cards[definition.id] = {"definition": definition, "art": art, "status": status, "cost": cost, "button": button}

func _line(parent: Button, text: String, x: int, y: int, font_size: int, color: Color) -> Label:
	var line := Palette.label(text, font_size, color)
	parent.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	line.offset_left = x
	line.offset_right = -7
	line.offset_top = y
	line.offset_bottom = y + 21
	line.clip_text = true
	return line

func _shortfall(definition: BuildingDefinition) -> String:
	var missing := PackedStringArray()
	for entry in definition.cost.entries:
		var need := ceili(entry.amount - InventoryManager.amount(entry.resource_id))
		if need > 0: missing.append("%d %s" % [need, Activity.resource_name(entry.resource_id)])
	return "Need " + " + ".join(missing) if not missing.is_empty() else ""

func _prices() -> void:
	_price_queued = false
	for card in _cards.values():
		var definition: BuildingDefinition = card.definition
		var locked := not ProgressionManager.unlocked(definition)
		var reason := HistoricalGameplay.build_reason(definition)
		var needed := _shortfall(definition)
		var status: String = "Ready to build"
		if locked: status = "Level %d" % definition.playable_level
		elif definition.type == BuildingDefinition.BuildingType.TOWNHALL: status = "Upgrade at hall"
		elif not reason.is_empty(): status = "Requirements"
		elif not needed.is_empty(): status = "Need materials"
		elif definition.id == 10012: status = "Starter home"
		card.art.modulate.a = 0.52 if locked else 1.0
		card.status.text = status
		card.status.add_theme_color_override("font_color", Palette.HONEY if not reason.is_empty() else Palette.CORAL if not needed.is_empty() else Palette.MINT)
		card.cost.add_theme_color_override("font_color", Palette.CORAL if not locked and not needed.is_empty() else Palette.PAPER)
		card.button.tooltip_text = definition.display_name + "\n" + (reason if not reason.is_empty() else needed if not needed.is_empty() else card.cost.text)

func _on_building_button_pressed(definition: BuildingDefinition) -> void:
	var reason := HistoricalGameplay.build_reason(definition)
	if reason.is_empty(): reason = _shortfall(definition)
	if not reason.is_empty():
		_caption.text = reason
		return
	EventBus.building_selected_for_placement.emit(definition)
	hide()

func _request_population() -> void:
	if _population_queued: return
	_population_queued = true
	call_deferred("_populate_queued")

func _populate_queued() -> void:
	_population_queued = false
	populate_build_menu()
