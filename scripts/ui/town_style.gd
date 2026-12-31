## Shared palette and original icon strip for town controls and world badges.
extends RefCounted

const SHEET := preload("res://assets/ui/town_icons.svg")
const ICONS := ["Build", "Town", "Collect", "Market", "Landscape", "Levels", "Gold", "Wood",
	"Wheat", "Cookies", "Rock", "Center town", "Save", "Time", "Goal", "Stores", "Lumber",
	"Cut Stone", "Wool", "Cloth"]
const INK := Color("172f32")
const PAPER := Color("fff3d4")
const HONEY := Color("ffcf69")
const MINT := Color("9ce5bd")
const MUTED := Color("bed3ca")
const CORAL := Color("ffad82")
static var _icons := {}

static func icon(key: String) -> Texture2D:
	if not _icons.has(key):
		var i := ICONS.find(key)
		if i == -1: return null
		var tile := AtlasTexture.new()
		tile.atlas = SHEET
		tile.region = Rect2(i * 24, 0, 24, 24)
		tile.filter_clip = true
		_icons[key] = tile
	return _icons[key]

static func box(fill: Color, edge: Color, radius: int = 9, raised: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.corner_detail = 6
	style.set_border_width_all(1)
	style.border_color = edge
	style.set_content_margin_all(0)
	if raised:
		style.shadow_color = Color("10271e59")
		style.shadow_offset = Vector2(0, 2)
		style.shadow_size = 3
	return style

static func panel() -> StyleBoxFlat:
	return box(Color("163738fa"), Color("d6ae68"), 13, true)

static func button_style(fill: Color, edge: Color, raised: bool) -> StyleBoxFlat:
	var style := box(fill, edge, 9, raised)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	if raised: style.border_width_bottom = 2
	return style

static func make_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 15
	result.set_stylebox("panel", "Panel", panel())
	result.set_color("font_color", "Label", PAPER)
	result.set_color("font_color", "LineEdit", PAPER)
	result.set_stylebox("normal", "LineEdit", button_style(Color("132f31"), Color("658477"), false))
	result.set_stylebox("read_only", "LineEdit", result.get_stylebox("normal", "LineEdit"))
	result.set_color("font_uneditable_color", "LineEdit", PAPER)
	result.set_stylebox("background", "ProgressBar", box(Color("102e2c"), Color("567265"), 6))
	result.set_stylebox("fill", "ProgressBar", box(Color("e6a53c"), HONEY, 6))
	result.set_color("font_color", "ProgressBar", PAPER)
	result.set_color("font_outline_color", "ProgressBar", INK)
	result.set_constant("outline_size", "ProgressBar", 3)
	for kind in ["TabBar", "TabContainer"]:
		result.set_stylebox("tab_selected", kind, button_style(Color("3c6f64"), HONEY, false))
		result.set_stylebox("tab_unselected", kind, button_style(Color("1a4041"), Color("39625b"), false))
		result.set_stylebox("tab_hovered", kind, button_style(Color("345e59"), MINT, false))
		# TabContainer measures its content inset from the style, not the bar's minimum size.
		for state in ["tab_selected", "tab_unselected", "tab_hovered"]:
			var style := result.get_stylebox(state, kind)
			if kind == "TabContainer":
				style.content_margin_top = 14
				style.content_margin_bottom = 14
		result.set_stylebox("panel", kind, StyleBoxEmpty.new())
		result.set_color("font_selected_color", kind, HONEY)
		result.set_color("font_unselected_color", kind, MUTED)
		result.set_color("font_hovered_color", kind, PAPER)
		result.set_font_size("font_size", kind, 14)
	result.set_type_variation("SunButton", "Button")
	result.set_type_variation("SeaButton", "Button")
	for kind in ["Button", "SunButton", "SeaButton"]:
		var gold: bool = kind == "SunButton"
		var sea: bool = kind == "SeaButton"
		var bg := Color("efb34e") if gold else Color("247564") if sea else Color("234849")
		var edge := Color("ffe99c") if gold else Color("8acc9e") if sea else Color("598177")
		result.set_stylebox("normal", kind, button_style(bg, edge, true))
		result.set_stylebox("hover", kind, button_style(bg.lightened(0.12), HONEY, true))
		result.set_stylebox("pressed", kind, button_style(bg.darkened(0.12), HONEY, false))
		result.set_stylebox("disabled", kind, button_style(Color("253e3e"), Color("455d58"), false))
		var focus := box(Color.TRANSPARENT, Color("fce9a9"))
		focus.set_border_width_all(2)
		result.set_stylebox("focus", kind, focus)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			result.set_color(key, kind, INK if gold else PAPER)
		result.set_color("font_disabled_color", kind, Color("99afa7"))
		result.set_constant("h_separation", kind, 5)
	return result

static func decorate(button: Button, key: String, variant: String = "") -> void:
	if not variant.is_empty(): button.theme_type_variation = variant
	if not key.is_empty():
		button.icon = icon(key)
		button.add_theme_constant_override("icon_max_width", 21)

static func label(text: String, size: int, color: Color = PAPER) -> Label:
	var value := Label.new()
	value.text = text
	value.add_theme_font_size_override("font_size", size)
	value.add_theme_color_override("font_color", color)
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return value
