class_name Player
extends CharacterBody3D
## First-person movement, digging and building.

signal changed
signal message(text: String)

const SPEED := 5.0
const JUMP_VELOCITY := 7.2
const GRAVITY := 20.0
const REACH := 6.0
const MOUSE_SENSITIVITY := 0.0023
const FOUNDATION_COST := {"stone": 2}
const TOOLS := ["dig", "stone", "foundation", "generator", "filter"]
const TOOL_NAMES := ["Abbauhammer", "Gestein setzen", "Foundation", "Generator", "Luftfilter"]

var world: World
var inventory := {"stone": 0, "iron": 0, "coal": 0}
var tool_index := 0
var dig_progress := 0.0
var camera := Camera3D.new()

var _dig_cell := Vector3i.MAX
var _outline := MeshInstance3D.new()
var _outline_material := StandardMaterial3D.new()


func _ready() -> void:
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.35
	shape.shape.height = 1.75
	shape.position.y = 0.875
	add_child(shape)

	camera.position.y = 1.6
	camera.fov = 80.0
	camera.near = 0.05
	add_child(camera)
	camera.make_current()
	var headlamp := SpotLight3D.new()
	headlamp.spot_range = 22.0
	headlamp.spot_angle = 42.0
	headlamp.light_energy = 2.2
	headlamp.light_color = Color(1.0, 0.93, 0.8)
	camera.add_child(headlamp)

	var viewer := VoxelViewer.new()
	viewer.view_distance = World.VIEW_DISTANCE
	add_child(viewer)

	_outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outline.mesh = BoxMesh.new()
	_outline.material_override = _outline_material
	_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outline.top_level = true
	add_child(_outline)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _has_mouse():
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera.rotation.x = clampf(
				camera.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.55, 1.55)
	elif event is InputEventMouseButton and event.pressed:
		if not _has_mouse():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_tool(wrapi(tool_index - 1, 0, TOOLS.size()))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_tool(wrapi(tool_index + 1, 0, TOOLS.size()))
		elif event.button_index == MOUSE_BUTTON_LEFT and TOOLS[tool_index] != "dig":
			use_tool()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.physical_keycode == KEY_X:
			dismantle()
		elif event.keycode >= KEY_1 and event.keycode < KEY_1 + TOOLS.size():
			select_tool(event.keycode - KEY_1)


func _physics_process(delta: float) -> void:
	if not world.is_ready_around(global_position):
		return
	var input := Vector2.ZERO
	if _has_mouse():
		input.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		input.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var direction := basis * Vector3(input.x, 0, input.y).normalized()
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif _has_mouse() and Input.is_physical_key_pressed(KEY_SPACE):
		velocity.y = JUMP_VELOCITY
	move_and_slide()

	var digging: bool = _has_mouse() and TOOLS[tool_index] == "dig" \
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	update_dig(digging, delta)
	_update_outline()


func select_tool(index: int) -> void:
	tool_index = index
	changed.emit()


func aim() -> VoxelRaycastResult:
	var from := camera.global_position
	var direction := -camera.global_basis.z
	var hit := world.raycast(from, direction, REACH)
	# Machines are physics bodies, not blocks, so they need their own check.
	if hit and aimed_machine():
		return null
	return hit


func aimed_machine() -> Machine:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(
			from, from - camera.global_basis.z * REACH, 0xFFFFFFFF, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider") as Machine


func update_dig(active: bool, delta: float) -> void:
	var hit := aim() if active else null
	if hit == null or not world.can_dig(hit.position):
		_dig_cell = Vector3i.MAX
		dig_progress = 0.0
		return
	if hit.position != _dig_cell:
		_dig_cell = hit.position
		dig_progress = 0.0
	dig_progress += delta / Blocks.DATA[world.get_block(_dig_cell)].seconds
	if dig_progress >= 1.0:
		var drop: String = Blocks.DATA[world.dig(_dig_cell)].drop
		if drop != "":
			inventory[drop] += 1
		dig_progress = 0.0
		changed.emit()


func use_tool() -> void:
	var hit := aim()
	if hit == null:
		return
	match TOOLS[tool_index]:
		"stone":
			var cell := hit.previous_position
			if AABB(Vector3(cell), Vector3.ONE).intersects(
					AABB(global_position - Vector3(0.35, 0, 0.35), Vector3(0.7, 1.75, 0.7))):
				message.emit("Du stehst im Weg.")
			elif world.can_place_stone(cell) and _pay({"stone": 1}):
				world.place_stone(cell)
		"foundation":
			if not world.can_place_foundation(hit.position):
				message.emit("Foundations ersetzen einen Bodenblock, über dem Platz ist.")
			elif _pay(FOUNDATION_COST):
				world.place_foundation(hit.position)
		_:
			var type: String = TOOLS[tool_index]
			var origin := hit.previous_position
			if not world.can_place_machine(origin):
				message.emit("Braucht 2×2 Foundations und 2 Blöcke freie Höhe.")
			elif _overlaps_machine(origin):
				message.emit("Du stehst im Weg.")
			elif _pay(Machine.TYPES[type].cost):
				world.place_machine(type, origin)
	changed.emit()


func dismantle() -> void:
	var machine := aimed_machine()
	if machine == null:
		return
	for item: String in Machine.TYPES[machine.type].cost:
		inventory[item] += Machine.TYPES[machine.type].cost[item]
	world.remove_machine(machine)
	changed.emit()


func _overlaps_machine(origin: Vector3i) -> bool:
	return AABB(Vector3(origin), Vector3(Machine.SIZE)).intersects(
			AABB(global_position - Vector3(0.35, 0, 0.35), Vector3(0.7, 1.75, 0.7)))


func _pay(cost: Dictionary) -> bool:
	for item: String in cost:
		if inventory[item] < cost[item]:
			message.emit("Nicht genug Material: " + Hud.cost_text(cost))
			return false
	for item: String in cost:
		inventory[item] -= cost[item]
	return true


func _has_mouse() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _update_outline() -> void:
	var hit := aim()
	_outline.visible = hit != null
	if hit == null:
		return
	var cell := hit.position
	var size := Vector3.ONE
	var ok := true
	match TOOLS[tool_index]:
		"dig":
			ok = world.can_dig(cell)
		"stone":
			cell = hit.previous_position
			ok = world.can_place_stone(cell)
		"foundation":
			ok = world.can_place_foundation(cell)
		_:
			cell = hit.previous_position
			size = Vector3(Machine.SIZE)
			ok = world.can_place_machine(cell) and not _overlaps_machine(cell)
	_outline.mesh.size = size + Vector3.ONE * 0.02
	_outline.global_transform = Transform3D(Basis.IDENTITY, Vector3(cell) + size / 2.0)
	var color := Color(1, 1, 1, 0.10) if tool_index == 0 else Color(0.3, 1.0, 0.5, 0.28)
	if not ok:
		color = Color(1.0, 0.25, 0.2, 0.28)
	_outline_material.albedo_color = color
