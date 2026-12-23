class_name Hud
extends CanvasLayer
## Crosshair, air and health, inventory, tool bar and short messages.

const ITEM_NAMES := {"stone": "Gestein", "iron": "Eisenerz", "coal": "Kohle", "wood": "Holz"}

var player: Player

var _inventory := Label.new()
var _message := Label.new()
var _aimed := Label.new()
var _progress := ProgressBar.new()
var _gauges := {}
var _room := Label.new()
var _warning := Label.new()
var _danger := ColorRect.new()
var _death := Label.new()
var _cheats := Label.new()
var _slots: Array[Label] = []
var _message_time := 0.0


static func cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for item: String in cost:
		parts.append("%d %s" % [cost[item], ITEM_NAMES[item]])
	return ", ".join(parts)


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A dark outline keeps the text readable against the bright sky.
	root.theme = Theme.new()
	root.theme.set_constant("outline_size", "Label", 5)
	root.theme.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.75))
	add_child(root)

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
	_aimed.custom_minimum_size.x = 300
	_aimed.modulate.a = 0.8
	_add(root, _aimed, Control.PRESET_CENTER)
	_aimed.position.y += 52

	_inventory.add_theme_font_size_override("font_size", 20)
	_add(root, _inventory, Control.PRESET_TOP_LEFT, 20)
	_create_gauges(root)

	_warning.add_theme_font_size_override("font_size", 26)
	_warning.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.custom_minimum_size.x = 800
	_add(root, _warning, Control.PRESET_CENTER_TOP, 90)

	var help := Label.new()
	help.text = "WASD laufen · Leertaste springen · Linksklick benutzen\n" \
			+ "1–8 oder Mausrad: Werkzeug · R Rohr drehen · X Gebautes abbauen\n" \
			+ "E Tür, Generator befüllen · F1 Cheats · Esc Maus frei"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.modulate.a = 0.7
	_add(root, help, Control.PRESET_TOP_RIGHT, 20)

	_cheats.text = "CHEAT-MODUS: unverwundbar, Bauen kostenlos\nLeertaste hoch · Umschalt runter · F2 Oberfläche · F3 Safehouse"
	_cheats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cheats.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	_add(root, _cheats, Control.PRESET_TOP_RIGHT, 20)
	_cheats.position.y = 125

	_message.add_theme_font_size_override("font_size", 20)
	_message.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.custom_minimum_size.x = 800
	_add(root, _message, Control.PRESET_CENTER_BOTTOM, 120)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	for i in Player.TOOLS.size():
		var slot := Label.new()
		slot.custom_minimum_size = Vector2(148, 62)
		slot.add_theme_font_size_override("font_size", 14)
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.text = "%d  %s\n%s" % [i + 1, Player.TOOL_NAMES[i], _slot_cost(Player.TOOLS[i])]
		bar.add_child(slot)
		_slots.append(slot)
	_add(root, bar, Control.PRESET_CENTER_BOTTOM, 24)

	_death.add_theme_font_size_override("font_size", 34)
	_death.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death.custom_minimum_size.x = 900
	_death.visible = false
	_add(root, _death, Control.PRESET_CENTER)
	_death.position.y -= 110

	player.died.connect(_show_death)
	player.changed.connect(_refresh)
	player.message.connect(show_message)
	_refresh()


func _process(delta: float) -> void:
	_progress.visible = player.dig_progress > 0.0
	_progress.value = player.dig_progress
	_aimed.text = player.aimed_name
	_message_time -= delta
	_update_air()
	_message.visible = _message_time > 0.0


func _update_air() -> void:
	_gauges.oxygen.value = player.oxygen
	_gauges.poison.value = player.poison
	_gauges.health.value = player.health / Player.MAX_HEALTH
	var place := "Draußen" if player.room == null else "Raum: %d m³" % int(player.room.volume())
	_room.text = "%s\nStrom: %d erzeugt, %d benötigt" % [
			place, player.world.power_supply, player.world.power_demand]
	if player.room and not player.room.breaches.is_empty():
		_warning.text = "Leck zur Oberfläche! Mit Spritzbeton abdichten."
	elif player.poison > Player.MAX_POISON:
		_warning.text = "Gift in der Luft!"
	elif player.oxygen < Player.NO_OXYGEN:
		_warning.text = "Kein Sauerstoff! Du erstickst!"
	elif player.oxygen < Player.LOW_OXYGEN:
		_warning.text = "Der Sauerstoff wird knapp!"
	else:
		_warning.text = ""
	_danger.color.a = 0.55 * (1.0 - player.health / Player.MAX_HEALTH)


func _show_death(reason: String) -> void:
	_death.text = reason + "\nR drücken, um neu anzufangen"
	_death.visible = true


func _create_gauges(root: Control) -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 230
	for gauge: Array in [
			["oxygen", "Sauerstoff", Color(0.35, 0.7, 0.95)],
			["poison", "Gift", Color(0.7, 0.75, 0.2)],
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
	_add(root, box, Control.PRESET_TOP_LEFT, 20)
	box.position.y = 150


func show_message(text: String, seconds := 3.0) -> void:
	_message.text = text
	_message_time = seconds


func _refresh() -> void:
	_cheats.visible = player.is_cheating
	var lines: PackedStringArray = []
	for item: String in ITEM_NAMES:
		lines.append("%s: %d" % [ITEM_NAMES[item], int(player.inventory[item])])
	_inventory.text = "\n".join(lines)
	for i in _slots.size():
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(4)
		style.bg_color = Color(0.75, 0.45, 0.12, 0.85) if i == player.tool_index else Color(0.05, 0.06, 0.07, 0.75)
		_slots[i].add_theme_stylebox_override("normal", style)


func _slot_cost(tool_name: String) -> String:
	match tool_name:
		"dig":
			return "gedrückt halten"
		"fill":
			return "nach Menge"
		"ladder":
			return cost_text(Ladder.COST)
		"pipe":
			return cost_text(Pipe.COST)
		"foundation":
			return cost_text(Player.FOUNDATION_COST)
	return cost_text(Machine.TYPES[tool_name].cost)


func _add(root: Control, control: Control, preset: Control.LayoutPreset, margin := 0) -> void:
	root.add_child(control)
	control.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset in [
			Control.PRESET_CENTER, Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM] else control.grow_horizontal
