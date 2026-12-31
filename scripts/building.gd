# scripts/building.gd
extends Node2D

var building_instance: BuildingInstance
const Palette := preload("res://scripts/ui/town_style.gd")
const Activity := preload("res://scripts/ui/town_activity.gd")
var _harvest_bubble: PanelContainer
var _symbol: TextureRect
var _amount: Label
var _badge_time := 0.0
var _badge_key := ""
var _badge_base := Vector2.ZERO
var _footprint := PackedVector2Array()
var _source_image: Image
var ground_anchor := Vector2.ZERO
var editing_original := false
var _storage_piles: Node2D

@onready var color_rect: ColorRect = $ColorRect
@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var area_2d: Area2D = $Area2D
@onready var collision_shape: CollisionShape2D = $Area2D/CollisionShape2D

func _ready() -> void:
	# Picking runs in Main._unhandled_input, after GUI controls consume clicks.
	area_2d.input_pickable = false
	_create_harvest_bubble()

func _create_harvest_bubble() -> void:
	_harvest_bubble = PanelContainer.new()
	_harvest_bubble.name = "HarvestBubble"
	_harvest_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_harvest_bubble.z_as_relative = false
	_harvest_bubble.z_index = 4010
	add_child(_harvest_bubble)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 3)
	_harvest_bubble.add_child(row)
	_symbol = TextureRect.new()
	_symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_symbol.custom_minimum_size = Vector2(20, 20)
	_symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_symbol)
	_amount = Palette.label("", 13)
	row.add_child(_amount)
	_harvest_bubble.hide()

func badge_hit(point: Vector2) -> bool:
	if not _harvest_bubble.visible or editing_original: return false
	var target := _harvest_bubble.get_global_rect()
	# Keep the tap area usable at normal zoom without swallowing nearby buildings.
	return target.grow_individual(3, 6, 3, 6).has_point(point)

func _update_badge() -> void:
	var icon := ""
	var text := ""
	var border := Palette.HONEY
	var goods := Activity.pickup(building_instance)
	if not building_instance.construction_complete or building_instance.pending_upgrade_id >= 0:
		var upgrade := building_instance.pending_upgrade_id >= 0
		var target = DataManager.get_building_definition(building_instance.pending_upgrade_id if upgrade else building_instance.def_id)
		var elapsed := building_instance.upgrade_elapsed if upgrade else building_instance.construction_elapsed
		icon = "Time"
		text = "%ds" % maxi(1, ceili(target.build_time_seconds - elapsed))
	elif not goods.is_empty():
		icon = Activity.resource_name(goods.id)
		text = "Full" if goods.full else "+" + Activity.quantity(goods.amount)
		border = Palette.CORAL if goods.full else Palette.HONEY
	elif building_instance.assigned_worker_ids.is_empty() and EconomyManager.recipe_for(building_instance):
		icon = "Town"
		text = "Job"
		border = Palette.MINT
	var key := icon + text
	if _badge_key == key: return
	_badge_key = key
	_harvest_bubble.visible = not icon.is_empty()
	if icon.is_empty(): return
	_symbol.texture = Palette.icon(icon)
	_amount.text = text
	_amount.add_theme_color_override("font_color", border)
	var style := Palette.box(Palette.INK, border, 13, true)
	style.content_margin_left = 6
	style.content_margin_right = 7
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	_harvest_bubble.add_theme_stylebox_override("panel", style)
	_harvest_bubble.reset_size()

func _process(delta: float) -> void:
	if not building_instance or building_instance.instance_id.is_empty(): return
	modulate.a = 0.25 if editing_original else (1.0 if building_instance.construction_complete else 0.65)
	if editing_original:
		_harvest_bubble.hide()
		_badge_key = ""
		_badge_time = 0
		return
	_badge_time -= delta
	if _badge_time <= 0:
		_badge_time = 0.3
		_update_badge()
	if _harvest_bubble.visible:
		var lift := sin(Time.get_ticks_msec() * 0.003 + position.x) * 1.5
		_harvest_bubble.position = _badge_base + Vector2(-_harvest_bubble.size.x * 0.5, lift - _harvest_bubble.size.y)

func set_building(instance: BuildingInstance):
	# Resolve child nodes on-demand in case set_building is called before add_child
	if not color_rect: color_rect = $ColorRect
	if not sprite_2d: sprite_2d = $Sprite2D
	if not area_2d: area_2d = $Area2D
	if not collision_shape: collision_shape = $Area2D/CollisionShape2D

	building_instance = instance
	var building_def = DataManager.get_building_definition(instance.def_id)
	if not building_def:
		push_error("Invalid BuildingInstance passed to set_building: def_id %d not found." % instance.def_id)
		return

	name = building_def.display_name
	z_index = clampi(int(TownGridGeometry.cell_to_world(Vector2(instance.x + building_def.width, instance.y + building_def.height)).y), 0, 4000)

	var size := TownGridGeometry.footprint_size(building_def.width, building_def.height, instance.rotation_degrees)
	_footprint = TownGridGeometry.footprint_polygon(size)
	var footprint_width: float = (size.x + size.y) * TownGridGeometry.HALF_WIDTH
	var footprint_height: float = (size.x + size.y) * TownGridGeometry.HALF_HEIGHT
	var center := TownGridGeometry.cell_to_world(Vector2(size) * 0.5)
	var building_size := Vector2(footprint_width, footprint_height)
	rotation = 0.0

	# Configure visuals
	color_rect.hide()
	
	# Configure collision shape for clicks
	var shape = RectangleShape2D.new()
	shape.size = building_size
	collision_shape.shape = shape
	# The collision shape should be centered on the building's visual
	collision_shape.position = center

	# Set color based on building type for visual distinction (default footprint colors)
	match building_def.type:
		BuildingDefinition.BuildingType.TOWNHALL:
			color_rect.color = Color(1.0, 0.84, 0.0, 0.25)
		BuildingDefinition.BuildingType.MINE:
			color_rect.color = Color(0.55, 0.27, 0.07, 0.25)
		BuildingDefinition.BuildingType.HOUSE:
			color_rect.color = Color(0.25, 0.41, 0.88, 0.25)
		_:
			color_rect.color = Color(0.3, 0.3, 0.3, 0.25)

	# Try to load and apply real art asset texture (supporting seasonal skin-swaps)
	if building_def.icon_path != "":
		var texture_path = building_def.icon_path
		
		# Check for active skin overrides (e.g. Winter / Halloween)
		if SaveManager.current_save and SaveManager.current_save.player_state:
			var active_skin = SaveManager.current_save.player_state.active_skin
			if active_skin != "Vanilla":
				var dir_path = building_def.icon_path.get_base_dir() + "/"
				var file_name = building_def.icon_path.get_file()
				var skin_path = dir_path + active_skin.to_upper() + "_" + file_name
				if ResourceLoader.exists(skin_path):
					texture_path = skin_path
					
		var texture = load(texture_path)
		if texture:
			sprite_2d.texture = texture
			_source_image = texture.get_image()
			LegacyArt.apply(sprite_2d)
			ground_anchor = BuildingVisuals.configure(sprite_2d, building_def, instance.rotation_degrees)
			z_index = clampi(int(position.y + ground_anchor.y), 0, 4000)
			sprite_2d.visible = true
		else:
			push_warning("[Building] Failed to load icon texture: %s" % texture_path)
			sprite_2d.visible = false
			color_rect.color.a = 1.0
	else:
		sprite_2d.visible = false
		color_rect.color.a = 1.0
	_badge_base = center - Vector2(0, 46)
	if sprite_2d.visible and sprite_2d.texture:
		var bounds := BuildingVisuals.visible_bounds(sprite_2d.texture)
		_badge_base = ground_anchor - Vector2(0, bounds.size.y * sprite_2d.scale.y + 7)
	_badge_time = 0
	if instance.def_id in [25, 26]:
		if not is_instance_valid(_storage_piles):
			_storage_piles = load("res://scripts/rendering/storage_piles.gd").new()
			_storage_piles.z_index = 1
			add_child(_storage_piles)
		_storage_piles.position = ground_anchor - Vector2(0, 16)
	queue_redraw()

func _draw() -> void:
	if _footprint.is_empty():
		return
	if sprite_2d.visible and building_instance and not building_instance.instance_id.is_empty():
		var shadow := PackedVector2Array()
		var size := TownGridGeometry.footprint_size(DataManager.get_building_definition(building_instance.def_id).width, DataManager.get_building_definition(building_instance.def_id).height, building_instance.rotation_degrees)
		for step in range(16):
			var angle := TAU * step / 16.0
			shadow.append(ground_anchor - Vector2(0, 5) + Vector2(cos(angle) * (size.x + size.y) * 8, sin(angle) * 5))
		draw_colored_polygon(shadow, Color(0.12, 0.19, 0.06, 0.19))
	if not building_instance or building_instance.instance_id.is_empty() or not sprite_2d.visible:
		draw_colored_polygon(_footprint, Color(0.7, 0.85, 0.5, 0.35))
		draw_polyline(PackedVector2Array([_footprint[0], _footprint[1], _footprint[2], _footprint[3], _footprint[0]]), Color(0.8, 0.9, 0.65, 0.45), 1.0)

func contains_screen_point(point: Vector2) -> bool:
	if sprite_2d.visible and _source_image != null:
		var rect := sprite_2d.get_rect()
		var local := sprite_2d.to_local(point)
		if rect.has_point(local):
			var uv := (local - rect.position) / rect.size
			if sprite_2d.flip_h:
				uv.x = 1.0 - uv.x
			# The draw shader flips the legacy texture vertically.
			var px := clampi(int(uv.x * _source_image.get_width()), 0, _source_image.get_width() - 1)
			var py := clampi(int((1.0 - uv.y) * _source_image.get_height()), 0, _source_image.get_height() - 1)
			if _source_image.get_pixel(px, py).a > 0.1:
				return true
	return Geometry2D.is_point_in_polygon(to_local(point), _footprint)
