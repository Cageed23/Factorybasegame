class_name InventoryScreen
extends Control
## The inventory (Tab): on the left what you carry, on the right what you can make.
## The game keeps running, so mind the poison.

const SLOT := Vector2(62, 62)

var player: Player

var _slots := {}
var _recipes := {}
var _details := Label.new()
## The item under the mouse. Number keys put it into the bar.
var _hovered := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Leaves room for the poison clock above and the bar below.
	center.offset_top = 50
	center.offset_bottom = -112
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(Color(0.07, 0.08, 0.09, 0.94), 14))
	center.add_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	panel.add_child(columns)

	var carried := VBoxContainer.new()
	carried.custom_minimum_size.x = 524
	carried.add_theme_constant_override("separation", 8)
	columns.add_child(carried)
	for group: String in [Items.RAW, Items.PART, Items.GEAR, Items.MACHINE]:
		carried.add_child(_title(group))
		var grid := GridContainer.new()
		grid.columns = 8
		for id: String in Items.DATA:
			if Items.DATA[id].group == group:
				grid.add_child(_create_slot(id))
		carried.add_child(grid)
	_details.custom_minimum_size = Vector2(524, 66)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_theme_font_size_override("font_size", 14)
	_details.modulate.a = 0.85
	carried.add_child(_details)

	var workshop := VBoxContainer.new()
	workshop.add_theme_constant_override("separation", 4)
	columns.add_child(workshop)
	workshop.add_child(_title("Herstellen"))
	var recipes := GridContainer.new()
	recipes.columns = 2
	workshop.add_child(recipes)
	for id: String in Items.DATA:
		if Items.DATA[id].has("cost"):
			recipes.add_child(_create_recipe(id))
	var hint := Label.new()
	hint.text = "Umschalt + Klick stellt fünfmal her"
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate.a = 0.6
	workshop.add_child(hint)

	player.changed.connect(refresh)
	player.died.connect(func(_reason: String) -> void: close())
	_describe("")


func open() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()


func close() -> void:
	if visible:
		visible = false
		_describe("")
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or player.is_dead:
		return
	if event.keycode == KEY_TAB:
		if visible:
			close()
		else:
			open()
	elif visible and event.keycode == KEY_ESCAPE:
		close()
	elif visible and Player.slot_of(event) >= 0:
		put_in_bar(_hovered, Player.slot_of(event))
	else:
		return
	get_viewport().set_input_as_handled()


## Puts an item into a slot of the bar. If it was in another slot, the two swap.
func put_in_bar(id: String, slot: int) -> void:
	if id == "" or Items.DATA[id].group in [Items.RAW, Items.GEAR]:
		return
	var before := player.quickbar.find(id)
	if before >= 0:
		player.quickbar[before] = player.quickbar[slot]
	player.quickbar[slot] = id
	player.changed.emit()


func refresh() -> void:
	if not visible:
		return
	for id: String in _slots:
		var count := int(player.inventory[id])
		_slots[id].count.text = str(count)
		_slots[id].button.icon = Items.icon(id)
		_slots[id].button.modulate.a = 1.0 if count > 0 else 0.35
	for id: String in _recipes:
		_recipes[id].picture.texture = Items.icon(id)
		_recipes[id].button.disabled = not player.can_craft(id)
		var parts: PackedStringArray = []
		var cost: Dictionary = Items.DATA[id].cost
		for item: String in cost:
			var enough: bool = player.inventory[item] >= cost[item]
			parts.append("[color=%s]%d/%d %s[/color]" % ["#9fd19a" if enough else "#e0806a",
					int(player.inventory[item]), cost[item], Items.DATA[item].name])
		_recipes[id].cost.text = "   ".join(parts)


func _create_slot(id: String) -> Control:
	var button := Button.new()
	button.custom_minimum_size = SLOT
	button.focus_mode = FOCUS_NONE
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_stylebox_override("normal", box(Color(0.15, 0.16, 0.18), 8))
	button.add_theme_stylebox_override("hover", box(Color(0.27, 0.24, 0.19), 8))
	button.add_theme_stylebox_override("pressed", box(Color(0.42, 0.28, 0.12), 8))
	button.mouse_entered.connect(_describe.bind(id))
	button.mouse_exited.connect(_describe.bind(""))
	button.pressed.connect(func() -> void:
		if id == "mask":
			player.toggle_mask()
		elif id == "potato":
			player.eat()
		elif id == "stimpack":
			player.use_stimpack()
		elif not Items.DATA[id].group in [Items.RAW, Items.GEAR]:
			player.select_item(id)
			close())
	var count := Label.new()
	count.add_theme_font_size_override("font_size", 17)
	count.mouse_filter = MOUSE_FILTER_IGNORE
	count.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 5)
	count.grow_horizontal = GROW_DIRECTION_BEGIN
	count.grow_vertical = GROW_DIRECTION_BEGIN
	button.add_child(count)
	_slots[id] = {"button": button, "count": count}
	return button


func _create_recipe(id: String) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", box(Color(0.13, 0.14, 0.16), 3))
	frame.mouse_entered.connect(_describe.bind(id))
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	frame.add_child(row)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(32, 32)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", -5)
	texts.custom_minimum_size.x = 196
	row.add_child(texts)
	var title := Label.new()
	var makes: int = Items.DATA[id].get("makes", 1)
	title.text = Items.DATA[id].name + (" ×%d" % makes if makes > 1 else "")
	title.add_theme_font_size_override("font_size", 15)
	texts.add_child(title)
	var cost := RichTextLabel.new()
	cost.bbcode_enabled = true
	cost.fit_content = true
	cost.scroll_active = false
	cost.autowrap_mode = TextServer.AUTOWRAP_OFF
	cost.mouse_filter = MOUSE_FILTER_IGNORE
	cost.add_theme_font_size_override("normal_font_size", 12)
	texts.add_child(cost)
	var button := Button.new()
	button.text = "Bauen"
	button.add_theme_font_size_override("font_size", 14)
	button.focus_mode = FOCUS_NONE
	button.mouse_entered.connect(_describe.bind(id))
	button.add_theme_stylebox_override("normal", box(Color(0.62, 0.36, 0.10), 4))
	button.add_theme_stylebox_override("hover", box(Color(0.78, 0.47, 0.14), 4))
	button.add_theme_stylebox_override("pressed", box(Color(0.50, 0.28, 0.07), 4))
	button.add_theme_stylebox_override("disabled", box(Color(0.18, 0.19, 0.21), 4))
	button.pressed.connect(func() -> void:
		for i in 5 if Input.is_key_pressed(KEY_SHIFT) else 1:
			player.craft(id))
	row.add_child(button)
	_recipes[id] = {"picture": picture, "cost": cost, "button": button}
	return frame


func _describe(id: String) -> void:
	_hovered = id
	if id == "":
		_details.text = "Zeig auf etwas, um mehr zu erfahren. Klick auf ein Bauteil oder eine Maschine nimmt sie in die Hand."
		return
	_details.text = "%s: %s" % [Items.DATA[id].name, Items.DATA[id].text]
	if not Items.DATA[id].group in [Items.RAW, Items.GEAR]:
		_details.text += "\nTaste 1 bis 0 legt es auf diesen Platz der Leiste."


func _title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.38))
	return label


static func box(color: Color, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(5)
	style.set_content_margin_all(margin)
	return style
