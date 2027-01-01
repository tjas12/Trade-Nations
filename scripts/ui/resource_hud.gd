# scripts/ui/resource_hud.gd
extends Panel

const Palette := preload("res://scripts/ui/town_style.gd")
var _progress: ProgressBar

@onready var gold_label: Label = $HBoxContainer/GoldLabel
@onready var wood_label: Label = $HBoxContainer/WoodLabel
@onready var wheat_label: Label = $HBoxContainer/WheatLabel
@onready var level_label: Label = $HBoxContainer/LevelLabel
@onready var xp_label: Label = $HBoxContainer/XPLabel

# Map resource IDs to their UI labels
var _resource_labels: Dictionary = {}
var material_labels: Dictionary = {}
var rock_label: Label
var population_label: Label
var compact := false

func set_compact(enabled: bool) -> void:
	compact = enabled
	_initialize_display()

func _ready() -> void:
	population_label = Label.new()
	population_label.name = "PopulationLabel"
	$HBoxContainer.add_child(population_label)
	EventBus.population_changed.connect(_on_population_changed)
	# Resource IDs are defined in their .tres files
	# Gold = 1, Wood = 10, Wheat = 40
	_resource_labels[1] = gold_label
	_resource_labels[10] = wood_label
	_resource_labels[40] = wheat_label
	var cookies := Label.new()
	$HBoxContainer.add_child(cookies)
	_resource_labels[90040] = cookies
	rock_label = Label.new()
	$HBoxContainer.add_child(rock_label)
	_resource_labels[20] = rock_label
	for id in [11, 21, 50, 51]:
		var label := Label.new()
		$HBoxContainer.add_child(label)
		_resource_labels[id] = label
		material_labels[id] = label
	
	add_theme_stylebox_override("panel", Palette.box(Color("142f32f5"), Color("668679"), 8, true))
	$HBoxContainer.offset_left = 8
	$HBoxContainer.offset_right = -8
	$HBoxContainer.add_theme_constant_override("separation", 11)
	for id in _resource_labels:
		var definition = DataManager.get_resource_definition(id)
		if definition: _token(_resource_labels[id], definition.display_name)
	_token(population_label, "Town")
	_token(level_label, "Levels")
	gold_label.add_theme_color_override("font_color", Palette.HONEY)
	level_label.add_theme_color_override("font_color", Palette.HONEY)
	xp_label.add_theme_color_override("font_color", Palette.MINT)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("background", Palette.box(Color("305553"), Color("305553"), 1))
	_progress.add_theme_stylebox_override("fill", Palette.box(Palette.HONEY, Palette.HONEY, 1))
	xp_label.add_child(_progress)
	_progress.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_progress.offset_top = -2
	call_deferred("_initialize_display")
	
	EventBus.resource_changed.connect(_on_resource_changed)
	EventBus.level_up.connect(_on_level_up)
	EventBus.xp_changed.connect(_on_xp_changed)

func _token(label: Label, key: String) -> void:
	var inset := StyleBoxEmpty.new()
	inset.content_margin_left = 21
	label.add_theme_stylebox_override("normal", inset)
	label.add_theme_font_size_override("font_size", 14)
	var token := TextureRect.new()
	token.texture = Palette.icon(key)
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	token.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	label.add_child(token)
	token.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	token.offset_top = -9
	token.offset_bottom = 9
	token.offset_right = 18

func _initialize_display() -> void:
	_on_population_changed(WorkerManager.total_population(), WorkerManager.idle_villagers().size())
	# Init resource labels
	for res_id in _resource_labels:
		var amount = InventoryManager.amount(res_id)
		_update_label(res_id, amount)
		
	# Init progression labels
	if SaveManager.current_save and SaveManager.current_save.player_state:
		var player_state = SaveManager.current_save.player_state
		_on_level_up(player_state.mayor_level)
		_on_xp_changed(player_state.xp_total)

func _on_resource_changed(resource_id: int, new_amount: float) -> void:
	_update_label(resource_id, new_amount)
	_material_visibility()

func _update_label(resource_id: int, amount: float) -> void:
	if _resource_labels.has(resource_id):
		var label = _resource_labels[resource_id]
		var resource_def = DataManager.get_resource_definition(resource_id)
		if resource_def:
			label.text = ("%s %d" if compact else "%s: %d") % [resource_def.display_name, floor(amount)]

func _on_level_up(new_level: int) -> void:
	_material_visibility()
	level_label.text = ("Lvl %d" if compact else "Level: %d") % new_level
	# Also update XP label since the threshold changes
	if SaveManager.current_save and SaveManager.current_save.player_state:
		_on_xp_changed(SaveManager.current_save.player_state.xp_total)

func _on_xp_changed(new_xp: float) -> void:
	if SaveManager.current_save and SaveManager.current_save.player_state:
		var current_level = SaveManager.current_save.player_state.mayor_level
		var xp_for_next_level = ProgressionManager.XP_THRESHOLDS.get(current_level, INF)
		xp_label.text = ("XP %d/%s" if compact else "XP: %d/%s") % [floor(new_xp), str(xp_for_next_level) if xp_for_next_level != INF else "MAX"]
		_progress.max_value = xp_for_next_level if xp_for_next_level != INF else 1.0
		_progress.value = new_xp if xp_for_next_level != INF else 1.0

func _on_population_changed(total: int, idle: int) -> void:
	population_label.text = ("Pop %d/%d · Jobs %d · Free %d" if compact else "People: %d/%d · Jobs: %d · Free: %d") % [total, WorkerManager.housing_capacity(), total - idle, idle]

func _material_visibility() -> void:
	rock_label.visible = ProgressionManager.unlocked(DataManager.get_building_definition(9)) or InventoryManager.amount(20) > 0
	var producers := {11: 15, 21: 17, 50: 36, 51: 23}
	for id in material_labels:
		material_labels[id].visible = ProgressionManager.unlocked(DataManager.get_building_definition(producers[id])) or InventoryManager.amount(id) > 0
