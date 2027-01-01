extends Node2D

var _cells: int = 48
var grid_visible: bool = false
var placement_grid: bool = false
var _grass_mesh: ArrayMesh

func _ready() -> void:
	SaveManager.save_activated.connect(_refresh)
	EventBus.town_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if SaveManager.current_save:
		var size: int = SaveManager.current_save.player_state.active_land_size
		if size == _cells and _grass_mesh: return
		_cells = size
	_grass_mesh = null
	queue_redraw()

func set_placement_grid(enabled: bool) -> void:
	placement_grid = enabled
	queue_redraw()

func toggle_grid() -> bool:
	grid_visible = not grid_visible
	queue_redraw()
	return grid_visible

func _draw() -> void:
	var surround := TownGridGeometry.footprint_polygon(Vector2i(_cells + 20, _cells + 20))
	var offset := TownGridGeometry.cell_to_world(Vector2(-10, -10))
	for index in range(surround.size()):
		surround[index] += offset
	draw_colored_polygon(surround, Color("527f43"))
	var outline := TownGridGeometry.footprint_polygon(Vector2i(_cells, _cells))
	var depth := Vector2(0, 8)
	draw_colored_polygon(PackedVector2Array([outline[1], outline[2], outline[2] + depth, outline[1] + depth]), Color("795c3e"))
	draw_colored_polygon(PackedVector2Array([outline[2], outline[3], outline[3] + depth, outline[2] + depth]), Color("574530"))
	if _grass_mesh == null: _build_grass()
	draw_mesh(_grass_mesh, null)
	var perimeter := PackedVector2Array([outline[0], outline[1], outline[2], outline[3], outline[0]])
	draw_polyline(perimeter, Color("d6df8280"), 2, true)
	if grid_visible or placement_grid:
		for cell in range(_cells + 1):
			draw_line(TownGridGeometry.cell_to_world(Vector2(cell, 0)), TownGridGeometry.cell_to_world(Vector2(cell, _cells)), Color(0.96, 1.0, 0.82, 0.37))
			draw_line(TownGridGeometry.cell_to_world(Vector2(0, cell)), TownGridGeometry.cell_to_world(Vector2(_cells, cell)), Color(0.96, 1.0, 0.82, 0.37))

func _meadow(x: int, y: int) -> Color:
	# Sample the same color on shared vertices so tile boundaries disappear.
	var light := 0.5 + (sin(x * 0.56 + y * 0.2) + cos(y * 0.65) + sin((x - y) * 0.31)) / 6.0
	var noise := posmod((x * 73856093) ^ (y * 19349663), 101) / 100.0
	return Color("73a64d").lerp(Color("a9c65b"), light * 0.88 + noise * 0.12)

func _build_grass() -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var tile := TownGridGeometry.footprint_polygon(Vector2i.ONE)
	for x in range(_cells):
		for y in range(_cells):
			var origin := TownGridGeometry.cell_to_world(Vector2(x, y))
			var shade := _meadow(x, y)
			var polygon := PackedVector2Array()
			for corner in tile: polygon.append(corner + origin)
			_add_quad(vertices, colors, indices, polygon, shade)
			colors[-3] = _meadow(x + 1, y)
			colors[-2] = _meadow(x + 1, y + 1)
			colors[-1] = _meadow(x, y + 1)
			# Tiny meadow flecks share the existing cached surface; no extra draw calls.
			for fleck in range(3):
				var dx: float = posmod(x * 31 + y * 17 + fleck * 19, 21) - 10
				var dy: float = posmod(x * 7 + y * 29 + fleck * 11, 9) - 4
				var center := origin + Vector2(dx, 16 + dy)
				var tint := shade.lightened(0.18) if fleck % 2 == 0 else shade.darkened(0.11)
				_add_quad(vertices, colors, indices, PackedVector2Array([center + Vector2(-1.2, 0), center + Vector2(0, -0.6), center + Vector2(1.2, 0), center + Vector2(0, 0.6)]), tint)
			var patch := posmod(x * 53 + y * 97 + x * y * 7, 31)
			if patch < 8:
				var center := origin + Vector2(patch * 3 - 10, 16 + patch % 4)
				_add_blade(vertices, colors, indices, center + Vector2(-3, 1), center + Vector2(-4, -2))
				_add_blade(vertices, colors, indices, center + Vector2(1, 1), center + Vector2(2, -3))
				if patch < 3:
					var petal := Color("ffe8a0") if patch == 2 else Color("fff9df")
					for p in [center + Vector2(2, -3), center + Vector2(-4, -2)]:
						_add_quad(vertices, colors, indices, PackedVector2Array([p + Vector2(-1.6, 0), p + Vector2(0, -1.2), p + Vector2(1.6, 0), p + Vector2(0, 1.2)]), petal)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	_grass_mesh = ArrayMesh.new()
	_grass_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

func _add_quad(vertices: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, polygon: PackedVector2Array, color: Color) -> void:
	var base := vertices.size()
	for point in polygon:
		vertices.append(Vector3(point.x, point.y, 0))
		colors.append(color)
	for index in [0, 1, 2, 0, 2, 3]: indices.append(base + index)

func _add_blade(vertices: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, a: Vector2, b: Vector2) -> void:
	var normal := (b - a).orthogonal().normalized() * 0.5
	_add_quad(vertices, colors, indices, PackedVector2Array([a - normal, b - normal, b + normal, a + normal]), Color("69933f"))
