extends Node2D
class_name VillagerWalker

var villager_id: String = ""
var role: int = 0
var home_pos: Vector2
var work_pos: Vector2
var _label: Label
const PEOPLE := preload("res://assets/ui/villagers.svg")
var _sprite: Sprite2D
var _stride := 0
var _direction := 1.0
var _phase := 0.0
var standing_offset := Vector2.ZERO
var _last_point := Vector2.INF
var _citizen: Villager
var _source_save: Resource
static var _hover_until := 0
static var _hover_parent := 0
static var _nearest_id := ""

func configure(id: String, _name: String, v_role: int, home: Vector2, work: Vector2) -> void:
	villager_id = id
	role = v_role
	home_pos = home
	work_pos = work

func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = PEOPLE
	_sprite.hframes = 3
	_sprite.scale = Vector2.ONE * 0.4
	_sprite.position.y = -16
	_phase = float(abs(villager_id.hash()) % 100) * 0.0628
	add_child(_sprite)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.position = Vector2(-42, -49)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

func _process(delta: float) -> void:
	if not SaveManager.current_save: return
	if _source_save != SaveManager.current_save or _citizen == null:
		_source_save = SaveManager.current_save
		_citizen = EconomyManager._find_villager_by_id(villager_id)
	if _citizen == null:
		queue_free()
		return
	visible = _citizen.map_position.x >= 0
	var point := TownGridGeometry.cell_to_world(_citizen.map_position + Vector2(0.5, 0.5))
	var walking := _citizen.activity == "traveling"
	if _last_point.is_finite() and absf(point.x - _last_point.x) > 0.01:
		_direction = signf(point.x - _last_point.x)
	_last_point = point
	position = point if walking else point + standing_offset
	_sprite.flip_h = _direction < 0
	role = _citizen.role
	_sprite.frame = 0 if role == Villager.Role.UNASSIGNED else (2 if role == Villager.Role.HAULER else 1)
	var stride := 0
	if walking:
		_phase += delta * 16.0
		stride = roundi(3 * sin(_phase))
	if stride != _stride:
		_stride = stride
		queue_redraw()
	_sprite.position.y = -16.0 - absf(float(stride)) * 0.45
	z_index = clampi(int(position.y), 0, 4000)
	_refresh_hover()
	_label.visible = _nearest_id == villager_id
	if _label.visible: _label.text = "%s · %s" % [_citizen.villager_name, _citizen.activity]

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.35))
	draw_circle(Vector2.ZERO, 9, Color("22391e55"))
	draw_set_transform(Vector2.ZERO)
	for side in [-1, 1]:
		var foot := Vector2(side * (3 + _stride), -1 - maxi(0, side * _stride) * 0.6)
		draw_line(Vector2(side * 3, -7), foot, Color("503b30"), 3.2, true)
		draw_line(foot - Vector2(_direction, 0), foot + Vector2(_direction * 2.5, 0), Color("332929"), 2.5, true)

func _refresh_hover() -> void:
	var now := Time.get_ticks_msec()
	var parent_id := get_parent().get_instance_id()
	if now < _hover_until and _hover_parent == parent_id: return
	_hover_parent = parent_id
	_hover_until = now + 100
	_nearest_id = ""
	if get_parent().get_parent().get("touch_mode") == true: return
	var mouse := get_global_mouse_position()
	var nearest_distance := 45.0
	for other in get_parent().get_children():
		if not other is VillagerWalker or not other.visible: continue
		var distance: float = mouse.distance_to(other.global_position)
		if distance < nearest_distance or (is_equal_approx(distance, nearest_distance) and other.villager_id < _nearest_id):
			nearest_distance = distance
			_nearest_id = other.villager_id
