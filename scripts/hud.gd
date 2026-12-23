class_name Hud
extends CanvasLayer
## Crosshair, inventory, tool bar and short messages.

const ITEM_NAMES := {"stone": "Gestein", "iron": "Eisenerz", "coal": "Kohle"}

var player: Player

var _inventory := Label.new()
var _message := Label.new()
var _aimed := Label.new()
var _progress := ProgressBar.new()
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
	add_child(root)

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

	var help := Label.new()
	help.text = "WASD laufen · Leertaste springen · Linksklick benutzen\n" \
			+ "1–4 oder Mausrad: Werkzeug · X Gebautes abbauen · Esc Maus frei"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.modulate.a = 0.7
	_add(root, help, Control.PRESET_TOP_RIGHT, 20)

	_message.add_theme_font_size_override("font_size", 20)
	_message.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.custom_minimum_size.x = 800
	_add(root, _message, Control.PRESET_CENTER_BOTTOM, 120)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	for i in Player.TOOLS.size():
		var slot := Label.new()
		slot.custom_minimum_size = Vector2(170, 62)
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.text = "%d  %s\n%s" % [i + 1, Player.TOOL_NAMES[i], _slot_cost(Player.TOOLS[i])]
		bar.add_child(slot)
		_slots.append(slot)
	_add(root, bar, Control.PRESET_CENTER_BOTTOM, 24)

	player.changed.connect(_refresh)
	player.message.connect(show_message)
	_refresh()


func _process(delta: float) -> void:
	_progress.visible = player.dig_progress > 0.0
	_progress.value = player.dig_progress
	_aimed.text = player.aimed_name
	_message_time -= delta
	_message.visible = _message_time > 0.0


func show_message(text: String, seconds := 3.0) -> void:
	_message.text = text
	_message_time = seconds


func _refresh() -> void:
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
		"foundation":
			return cost_text(Player.FOUNDATION_COST)
	return cost_text(Machine.TYPES[tool_name].cost)


func _add(root: Control, control: Control, preset: Control.LayoutPreset, margin := 0) -> void:
	root.add_child(control)
	control.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset in [
			Control.PRESET_CENTER, Control.PRESET_CENTER_BOTTOM] else control.grow_horizontal
