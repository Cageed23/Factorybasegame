class_name Hud
extends CanvasLayer
## Crosshair, air and health, raw materials, the poison clock, goals, bar and messages.
## The inventory itself is in inventory_screen.gd.

const HELP := "WASD laufen · Leertaste springen
Linksklick benutzen, zum Abbauen gedrückt halten
1 bis 0 oder Mausrad: Leiste
Tab Inventar und Herstellen
V Eisen und Kohle suchen
E Tür, Maschine füllen und leeren, pflücken
L Taschenlampe · F essen · G Gasmaske · Q Stimpack
R drehen · X Gebautes abbauen
F1 Cheats · Esc Maus frei"
const HEADER_COLOR := Color(1.0, 0.72, 0.38)

var player: Player
var goals: Goals

var _inventory := {}
var _message := Label.new()
var _aimed := Label.new()
var _progress := ProgressBar.new()
var _gauges := {}
var _room := Label.new()
var _warning := Label.new()
var _mask := ColorRect.new()
var _mask_text := Label.new()
var _flashlight := Label.new()
var _danger := ColorRect.new()
var _death := Label.new()
var _cheats := Label.new()
var _clock := Label.new()
var _goal_title := Label.new()
var _goal_text := Label.new()
var _help := Label.new()
var _gains := Label.new()
var _slots: Array[Dictionary] = []
var _message_time := 0.0
var _gain_time := 0.0
var _gained := {}


func _ready() -> void:
	goals = Goals.new(player)
	goals.reached.connect(func(text: String) -> void: show_message("✓ " + text, 4.0))
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A dark outline keeps the text readable against the bright sky.
	root.theme = Theme.new()
	root.theme.set_constant("outline_size", "Label", 5)
	root.theme.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.75))
	add_child(root)

	_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mask.material = ShaderMaterial.new()
	_mask.material.shader = load("res://shaders/mask.gdshader")
	root.add_child(_mask)
	_danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger.color = Color(0.5, 0.0, 0.0, 0.0)
	root.add_child(_danger)

	var crosshair := ColorRect.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.custom_minimum_size = Vector2(4, 4)
	_add(root, crosshair, Control.PRESET_CENTER)

	_progress.show_percentage = false
	_progress.max_value = 1.0
	_progress.custom_minimum_size = Vector2(120, 6)
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(root, _progress, Control.PRESET_CENTER)
	_progress.position.y += 28

	_aimed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aimed.custom_minimum_size.x = 600
	_aimed.modulate.a = 0.9
	_add(root, _aimed, Control.PRESET_CENTER)
	_aimed.position.y += 52

	_gains.add_theme_font_size_override("font_size", 17)
	_gains.add_theme_color_override("font_color", Color(0.75, 0.95, 0.7))
	_add(root, _gains, Control.PRESET_CENTER)
	_gains.position += Vector2(60, -40)

	_create_gauges(root)
	_create_goals(root)

	_clock.add_theme_font_size_override("font_size", 22)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.custom_minimum_size.x = 560
	_add(root, _clock, Control.PRESET_CENTER_TOP, 18)

	_warning.add_theme_font_size_override("font_size", 26)
	_warning.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.custom_minimum_size.x = 640
	_add(root, _warning, Control.PRESET_CENTER_TOP, 90)

	_message.add_theme_font_size_override("font_size", 20)
	_message.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.custom_minimum_size.x = 800
	_add(root, _message, Control.PRESET_CENTER_BOTTOM, 130)
	_create_bar(root)

	var inventory := InventoryScreen.new()
	inventory.player = player
	root.add_child(inventory)

	_death.add_theme_font_size_override("font_size", 34)
	_death.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death.custom_minimum_size.x = 900
	_death.visible = false
	_add(root, _death, Control.PRESET_CENTER)
	_death.position.y -= 110

	player.died.connect(_show_death)
	player.changed.connect(_refresh)
	player.message.connect(show_message)
	player.gained.connect(_show_gain)
	_refresh()
	await Items.draw_icons(self)
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.physical_keycode == KEY_H:
		_help.visible = not _help.visible


func _process(delta: float) -> void:
	_progress.visible = player.dig_progress > 0.0
	_progress.value = player.dig_progress
	_aimed.text = player.aimed_name
	_message_time -= delta
	_message.visible = _message_time > 0.0
	_gain_time -= delta
	_gains.modulate.a = clampf(_gain_time * 2.0, 0.0, 1.0)
	_update_air()
	_update_clock()
	goals.update()
	_goal_title.text = goals.title()
	_goal_text.text = goals.text()


func _update_air() -> void:
	_gauges.oxygen.value = player.oxygen
	_gauges.poison.value = player.poison
	_gauges.food.value = player.food
	_gauges.health.value = player.health / Player.MAX_HEALTH
	var place := "Draußen" if player.room == null else "Raum: %d m³" % int(player.room.volume())
	_room.text = "%s\nStrom: %d erzeugt, %d benötigt" % [
			place, player.world.power_supply, player.world.power_demand]
	var seconds := ceili(player.mask_seconds())
	_mask.visible = player.is_masked
	_flashlight.text = "Taschenlampe %s: %d %%, %d Ersatz" % [
			"an" if player.is_flashlight_on else "aus", ceili(player.charge * 100.0), int(player.inventory.battery)]
	_mask.material.set_shader_parameter("mist", 1.0 - smoothstep(0.0, 25.0, player.mask_seconds()))
	_mask_text.visible = player.inventory.mask >= 1.0
	_mask_text.text = "Maske %s: %d:%02d min" % ["auf" if player.is_masked else "ab", seconds / 60, seconds % 60]
	if player.is_masked and player.poison > Player.MAX_POISON and seconds > 0:
		_warning.text = "Die Filterpatrone ist gleich leer!" if seconds < 25 else ""
	elif player.poison > Player.MAX_POISON:
		_warning.text = "Gift in der Luft!"
	elif player.oxygen < Player.NO_OXYGEN:
		_warning.text = "Kein Sauerstoff! Du erstickst!"
	elif player.oxygen < Player.LOW_OXYGEN:
		_warning.text = "Der Sauerstoff wird knapp!"
	elif player.room and not player.room.breaches.is_empty():
		_warning.text = "Leck zur Oberfläche! Mit Spritzbeton abdichten."
	elif player.food <= 0.0:
		_warning.text = "Du verhungerst!"
	elif player.world.has_power_failed():
		_warning.text = "Stromausfall! Der Generator braucht Kohle." \
				+ ("" if player.is_flashlight_on else "\nL schaltet die Taschenlampe ein.")
	elif player.world.fuel_seconds() < World.LOW_FUEL:
		_warning.text = "Die Kohle reicht noch %d Sekunden" % ceili(player.world.fuel_seconds())
	elif player.food < Player.LOW_FOOD:
		_warning.text = "Du hast Hunger. Iss mit F eine Kartoffel."
	else:
		_warning.text = ""
	_danger.color.a = 0.55 * (1.0 - player.health / Player.MAX_HEALTH)


func _update_clock() -> void:
	var cloud := player.world.cloud
	var left := ceili(cloud.seconds_left())
	if left > 0:
		_clock.text = "Das Gift erreicht das Tal in %d:%02d" % [left / 60, left % 60]
	elif cloud.progress() < 1.0:
		_clock.text = "Gift strömt ins Tal, noch %d m bis zum Safehouse" % maxi(int(cloud.front()), 0)
	else:
		_clock.text = "Das Tal ist vergiftet"
	# Calm at first, orange in the last two minutes, then green like the poison.
	_clock.add_theme_color_override("font_color", Color(0.9, 0.93, 0.88) if left > 120
			else Color(1.0, 0.7, 0.35) if left > 0 else Color(0.78, 0.88, 0.35))


func _show_death(reason: String) -> void:
	_death.text = reason + "\nR drücken, um neu anzufangen"
	_death.visible = true


func _create_gauges(root: Control) -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 230
	for gauge: Array in [
			["oxygen", "Sauerstoff", Color(0.35, 0.7, 0.95)],
			["poison", "Gift", Color(0.7, 0.75, 0.2)],
			["food", "Nahrung", Color(0.80, 0.58, 0.25)],
			["health", "Gesundheit", Color(0.8, 0.3, 0.25)]]:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = gauge[1]
		label.custom_minimum_size.x = 100
		row.add_child(label)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.step = 0.001
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(120, 12)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill := StyleBoxFlat.new()
		fill.bg_color = gauge[2]
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		box.add_child(row)
		_gauges[gauge[0]] = bar
	box.add_child(_room)
	box.add_child(_flashlight)
	box.add_child(_mask_text)
	for id: String in Items.DATA:
		if Items.DATA[id].group == Items.RAW:
			var row := HBoxContainer.new()
			var picture := _picture(Vector2(30, 30))
			row.add_child(picture)
			var label := Label.new()
			row.add_child(label)
			box.add_child(row)
			_inventory[id] = {"picture": picture, "label": label}
	_add(root, box, Control.PRESET_TOP_LEFT, 20)


func _create_goals(root: Control) -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 300
	_goal_title.add_theme_color_override("font_color", HEADER_COLOR)
	_help.text = HELP
	_help.visible = false
	_help.modulate.a = 0.85
	_cheats.text = "CHEAT-MODUS: unverwundbar, Bauen kostenlos\nLeertaste hoch · Umschalt runter\nF2 Oberfläche · F3 Safehouse · F4 Gift vorspulen"
	_cheats.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	var keys := Label.new()
	keys.text = "Tab Inventar · V Erz suchen · L Licht · H Hilfe"
	keys.modulate.a = 0.7
	for label: Label in [_goal_title, _goal_text, keys, _help, _cheats]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 300
		box.add_child(label)
	_goal_text.add_theme_font_size_override("font_size", 18)
	for label: Label in [keys, _help, _cheats]:
		label.add_theme_font_size_override("font_size", 14)
	_add(root, box, Control.PRESET_TOP_RIGHT, 20)


func _create_bar(root: Control) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	for i in Player.QUICKBAR_SIZE:
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(98, 92)
		var picture := _picture(Vector2(58, 58))
		picture.position = Vector2(20, 8)
		slot.add_child(picture)
		var number := _slot_label(slot, 15, HORIZONTAL_ALIGNMENT_LEFT, 3)
		number.text = str((i + 1) % 10)
		number.modulate.a = 0.7
		var count := _slot_label(slot, 16, HORIZONTAL_ALIGNMENT_RIGHT, 3)
		var title := _slot_label(slot, 12, HORIZONTAL_ALIGNMENT_CENTER, 70)
		bar.add_child(slot)
		_slots.append({"panel": slot, "picture": picture, "count": count, "title": title})
	_add(root, bar, Control.PRESET_CENTER_BOTTOM, 20)


func _slot_label(slot: Control, font_size: int, alignment: HorizontalAlignment, y: float) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = alignment
	label.position = Vector2(5, y)
	label.custom_minimum_size.x = slot.custom_minimum_size.x - 10
	slot.add_child(label)
	return label


func _picture(size: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size = size
	picture.size = size
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


func show_message(text: String, seconds := 3.0) -> void:
	_message.text = text
	_message_time = seconds


## Shows next to the crosshair what was just collected. Quick finds add up.
func _show_gain(item: String, amount: float) -> void:
	if _gain_time <= 0.0:
		_gained.clear()
	_gained[item] = _gained.get(item, 0.0) + amount
	_gain_time = 2.5
	var lines: PackedStringArray = []
	for id: String in _gained:
		if _gained[id] >= 0.5:
			lines.append("+%d %s" % [roundi(_gained[id]), Items.DATA[id].name])
	_gains.text = "\n".join(lines)


func _refresh() -> void:
	_cheats.visible = player.is_cheating
	for id: String in _inventory:
		_inventory[id].picture.texture = Items.icon(id)
		_inventory[id].label.text = "%d  %s" % [int(player.inventory[id]), Items.DATA[id].name]
	for i in _slots.size():
		var id := player.quickbar[i]
		var slot := _slots[i]
		slot.panel.add_theme_stylebox_override("panel", InventoryScreen.box(
				Color(0.75, 0.45, 0.12, 0.85) if i == player.tool_index else Color(0.05, 0.06, 0.07, 0.75), 0))
		slot.picture.texture = Items.icon(id)
		var is_tool := Player.TOOLS.has(id)
		slot.title.text = Player.TOOLS[id] if is_tool else Items.DATA[id].name
		slot.count.text = "" if is_tool else str(int(player.inventory[id]))
		slot.picture.modulate.a = 1.0 if is_tool or player.is_cheating or player.inventory[id] >= 1.0 \
				or (Items.DATA[id].group == Items.PART and player.can_craft(id)) else 0.35


func _add(root: Control, control: Control, preset: Control.LayoutPreset, margin := 0) -> void:
	root.add_child(control)
	control.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	if preset == Control.PRESET_CENTER_BOTTOM:
		control.grow_vertical = Control.GROW_DIRECTION_BEGIN
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset in [
			Control.PRESET_CENTER, Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM] else control.grow_horizontal
