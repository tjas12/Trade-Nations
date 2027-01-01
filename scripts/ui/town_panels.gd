extends Panel

const Palette := preload("res://scripts/ui/town_style.gd")
const Activity := preload("res://scripts/ui/town_activity.gd")
var market_box: VBoxContainer
var expansion_box: VBoxContainer
var scroll: ScrollContainer
var close: Button
var _status: Label
var _offers := {}
var _food: Button
var _title: Label

func _ready() -> void:
	hide()
	_title = Palette.label("Town market", 19, Palette.HONEY)
	add_child(_title)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var contents := VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(contents)
	market_box = VBoxContainer.new()
	market_box.add_theme_constant_override("separation", 6)
	contents.add_child(market_box)
	var intro := Palette.label("Choose a quantity to see the sale price.", 14, Palette.MUTED)
	market_box.add_child(intro)
	for key in DataManager.rules.market: _offer(int(key))
	_food = _button("Buy 1 Wheat · %d Gold" % DataManager.rules.market_buy["40"], 120)
	_food.pressed.connect(func():
		_message("Bought 1 Wheat." if SocialManager.buy_from_market(40, 1) else "Check Gold and Wheat storage.")
	)
	market_box.add_child(_food)
	expansion_box = VBoxContainer.new()
	expansion_box.add_theme_constant_override("separation", 12)
	contents.add_child(expansion_box)
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	expansion_box.add_child(info)
	var buy := _button("Purchase expansion", 180)
	buy.theme_type_variation = "SunButton"
	buy.pressed.connect(func():
		var result := expand()
		_expansion_details()
		_message(result)
	)
	expansion_box.add_child(buy)
	_status = Palette.label("", 14, Palette.MINT)
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_status)
	close = _button("Close", 86)
	close.pressed.connect(hide)
	add_child(close)
	EventBus.resource_changed.connect(_changed)
	get_viewport().size_changed.connect(_desktop)
	_desktop()

func _desktop() -> void:
	var bounds := get_viewport_rect().grow(-12)
	fit(bounds, 84)

func fit(bounds: Rect2, top: float) -> void:
	var w := minf(620, bounds.size.x)
	var h := minf(580, bounds.size.y - top)
	position = bounds.position + Vector2((bounds.size.x - w) * 0.5, top + (bounds.size.y - top - h) * 0.5)
	size = Vector2(w, h)
	_title.position = Vector2(16, 17)
	close.position = Vector2(w - 98, 6)
	close.size = Vector2(86, 48)
	scroll.position = Vector2(12, 58)
	scroll.size = Vector2(w - 24, h - 95)
	_status.position = Vector2(16, h - 30)
	_status.size = Vector2(w - 32, 24)
	_status.add_theme_font_size_override("font_size", 14)
	for quote in _offers.values():
		quote.label.add_theme_font_size_override("font_size", 15)
		quote.sell.add_theme_font_size_override("font_size", 15)
		quote.limit.add_theme_font_size_override("font_size", 14)
		quote.limit.visible = w >= 510

func _button(caption: String, width: float) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(width, 48)
	return button

func _offer(id: int) -> void:
	var row := HBoxContainer.new()
	market_box.add_child(row)
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	row.add_child(label)
	var picker := HBoxContainer.new()
	row.add_child(picker)
	var quantity := SpinBox.new()
	quantity.min_value = 1
	quantity.max_value = 100
	quantity.step = 1
	quantity.custom_minimum_size.x = 84
	quantity.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sell := _button("Sell", 126)
	sell.theme_type_variation = "SeaButton"
	row.add_child(sell)
	var less := _button("−", 48)
	var more := _button("+", 48)
	var limit := _button("Max", 54)
	for control in [less, quantity, more, limit]: picker.add_child(control)
	_offers[id] = {"row": row, "label": label, "quantity": quantity, "sell": sell,
		"less": less, "more": more, "limit": limit, "price": int(DataManager.rules.market[str(id)])}
	sell.pressed.connect(func(): _sell(id, int(quantity.value)))
	less.pressed.connect(func(): quantity.value -= 1)
	more.pressed.connect(func(): quantity.value += 1)
	limit.pressed.connect(func(): quantity.value = mini(100, floori(InventoryManager.amount(id))))
	quantity.value_changed.connect(func(_qty): _quote(id))
	_quote(id)

func _changed(id: int, _amount: float) -> void:
	if visible and _offers.has(id): _quote(id)

func _quote(id: int) -> void:
	var offer: Dictionary = _offers[id]
	var stock := floori(InventoryManager.amount(id))
	var amount := int(offer.quantity.value)
	offer.label.text = "%s  ×%d\n%d Gold each" % [Activity.resource_name(id), stock, offer.price]
	offer.sell.text = "Sell · %d Gold" % (offer.price * amount)
	offer.sell.disabled = amount > stock
	offer.less.disabled = amount <= 1
	offer.more.disabled = amount >= mini(100, stock)
	offer.limit.disabled = stock == 0 or amount == mini(100, stock)

func open_market(focus_id: int = -1) -> void:
	_title.text = "Town market"
	market_box.show()
	expansion_box.hide()
	_status.text = "Max selects up to 100 units. Tap Sell to confirm."
	for id in _offers:
		_offers[id].quantity.value = 1
		_quote(id)
	show()
	scroll.scroll_vertical = 0
	if _offers.has(focus_id): call_deferred("_focus_offer", focus_id)

func _focus_offer(id: int) -> void:
	if not visible or not market_box.visible: return
	scroll.ensure_control_visible(_offers[id].row)
	_status.text = "%s  ·  %d in town storage" % [Activity.resource_name(id), InventoryManager.amount(id)]

func open_expansion() -> void:
	_title.text = "Expand your town"
	market_box.hide()
	expansion_box.show()
	_status.text = ""
	_expansion_details()
	show()
	scroll.scroll_vertical = 0

func _expansion_details() -> void:
	var rule: Dictionary = DataManager.rules.expansion
	var side: int = SaveManager.current_save.player_state.active_land_size
	var used: bool = SaveManager.current_save.expansion_count >= 1
	expansion_box.get_child(1).visible = not used
	if used:
		expansion_box.get_child(0).text = "Your town covers %d × %d tiles. All available land is yours." % [side, side]
	else:
		expansion_box.get_child(0).text = "%d × %d  →  %d × %d tiles\n%d Gold + %d Wood  ·  Level %d" % [side, side, side + rule.increase, side + rule.increase, rule.gold, rule.wood, rule.level]

func _message(message: String) -> void:
	_status.text = message
	EventBus.town_notice.emit(message)

func _sell(id: int, quantity: int) -> void:
	if not sell_goods(id, quantity):
		_message("Not enough goods to sell that quantity.")
		return
	_message("Sold %d %s for %d Gold." % [quantity, Activity.resource_name(id), quantity * _offers[id].price])
	_offers[id].quantity.value = 1
	_quote(id)

static func sell_goods(resource: int, quantity: int) -> bool:
	return SocialManager.sell_to_market(resource, quantity)

static func expand() -> String:
	return SocialManager.expand_town()
