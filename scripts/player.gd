class_name Player
extends CharacterBody3D
## First-person movement, breathing, digging and building.

signal changed
signal message(text: String)
signal died(reason: String)

const SPEED := 5.0
const JUMP_VELOCITY := 7.2
const GRAVITY := 20.0
const REACH := 6.0
const FLY_SPEED := 14.0
const START := Vector3(0.5, WorldGenerator.START_FLOOR + 0.3, 2.5)
const MOUSE_SENSITIVITY := 0.0023
const FOUNDATION_COST := {"stone": 4}
const TOOLS := ["dig", "fill", "foundation", "generator", "turbine", "filter"]
const TOOL_NAMES := ["Abbauhammer", "Spritzbeton", "Foundation", "Generator", "Luftturbine", "Luftfilter"]

const MAX_HEALTH := 100.0
## Oxygen the player uses, in cubic metres per second.
const BREATHING := 0.6
## Below this share of oxygen a warning appears. Only a complete lack does harm.
const LOW_OXYGEN := 0.25
const NO_OXYGEN := 0.005
## Above this share of poison it gets dangerous.
const MAX_POISON := 0.15
## Health lost per second at worst, and won back in good air.
const DAMAGE := 7.0
const HEALING := 2.0

var world: World
## Cubic metres of each item. Digging adds fractions, the HUD shows whole numbers.
var inventory := {"stone": 0.0, "iron": 0.0, "coal": 0.0}
var tool_index := 0
var dig_progress := 0.0
var health := MAX_HEALTH
## Shares of oxygen and poison in the air around the player, from 0 to 1.
var oxygen := 1.0
var poison := 0.0
var room: Air.Room
var is_dead := false
## Cheat mode for testing: fly through rock, no damage, free building, fast digging.
var is_cheating := false
## What the crosshair points at: a material or a machine.
var aimed_name := ""
var camera := Camera3D.new()

## Where the player last stood in the open, to get out of the rock after flying.
var _last_open := START
var _collision := CollisionShape3D.new()
var _preview := MeshInstance3D.new()
var _preview_box := BoxMesh.new()
var _preview_ball := SphereMesh.new()
var _preview_material := StandardMaterial3D.new()
var _debris := CPUParticles3D.new()


func _ready() -> void:
	position = START
	_collision.shape = CapsuleShape3D.new()
	_collision.shape.radius = 0.35
	_collision.shape.height = 1.75
	_collision.position.y = 0.875
	add_child(_collision)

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

	_preview_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_ball.radius = World.FILL_RADIUS
	_preview_ball.height = World.FILL_RADIUS * 2.0
	_preview.material_override = _preview_material
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview.top_level = true
	_preview.visible = false
	add_child(_preview)
	_create_debris()


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
		return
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
		elif event.physical_keycode == KEY_E:
			refuel()
		elif event.keycode == KEY_F1:
			set_cheating(not is_cheating)
		elif event.keycode == KEY_F2 and is_cheating:
			fly_to_surface()
		elif event.keycode == KEY_F3 and is_cheating:
			position = START
		elif event.keycode >= KEY_1 and event.keycode < KEY_1 + TOOLS.size():
			select_tool(event.keycode - KEY_1)


func _physics_process(delta: float) -> void:
	if is_dead or not (is_cheating or world.is_ready_around(global_position)):
		return
	var input := Vector2.ZERO
	if _has_mouse():
		input.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		input.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var direction := basis * Vector3(input.x, 0, input.y).normalized()
	if is_cheating:
		_fly(direction, delta)
	else:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		elif _has_mouse() and Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = JUMP_VELOCITY
		move_and_slide()
	_breathe(delta)

	var using_hammer: bool = TOOLS[tool_index] == "dig"
	var hit := aim()
	var on_ground := _is_ground(hit)
	aimed_name = ""
	if using_hammer and on_ground:
		aimed_name = Ground.DATA[world.material_at(_rock_point(hit))].name
	elif not hit.is_empty() and hit.collider is Machine:
		aimed_name = hit.collider.status()
	var digging := using_hammer and _has_mouse() \
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	update_dig(digging, hit, delta)
	_update_preview(hit)


func set_cheating(active: bool) -> void:
	is_cheating = active
	# Without a body the player passes through rock.
	_collision.disabled = active
	velocity = Vector3.ZERO
	if active:
		health = MAX_HEALTH
	elif not _fits(position):
		position = _last_open
	changed.emit()


func fly_to_surface() -> void:
	var height := maxf(world.air.hill_height(position.x, position.z), 0.0)
	position.y = height + 3.0


func _fly(direction: Vector3, delta: float) -> void:
	if _has_mouse():
		direction.y = float(Input.is_physical_key_pressed(KEY_SPACE)) \
				- float(Input.is_physical_key_pressed(KEY_SHIFT))
	position += direction * FLY_SPEED * delta
	if _fits(position):
		_last_open = position


## True if the player's whole body is in the open.
func _fits(at: Vector3) -> bool:
	for height: float in [0.5, 1.0, 1.7]:
		if not world.is_open(at + Vector3.UP * height):
			return false
	return true


func select_tool(index: int) -> void:
	tool_index = index
	changed.emit()


## What the crosshair points at: ground, foundation or machine. Empty if nothing is in reach.
func aim() -> Dictionary:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(
			from, from - camera.global_basis.z * REACH, 0xFFFFFFFF, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func update_dig(active: bool, hit: Dictionary, delta: float) -> void:
	if not active or not _is_ground(hit) or not world.can_dig(hit.position):
		dig_progress = 0.0
		return
	var id := world.material_at(_rock_point(hit))
	dig_progress += delta / Ground.DATA[id].seconds * (4.0 if is_cheating else 1.0)
	if dig_progress < 1.0:
		return
	dig_progress = 0.0
	# Aim slightly into the rock, so that each strike takes a proper bite.
	var loot := world.dig(hit.position - hit.normal * 0.3)
	for material: String in loot:
		var drop: String = Ground.DATA[material].drop
		if drop != "":
			inventory[drop] += loot[material]
	_debris.global_position = hit.position + hit.normal * 0.2
	_debris.direction = hit.normal
	_debris.color = Ground.DATA[id].color
	_debris.restart()
	changed.emit()


func use_tool() -> void:
	var hit := aim()
	if TOOLS[tool_index] == "foundation":
		var spot := _floor_point(hit)
		if spot == Vector3.INF:
			return
		var free := world.nearest_foundation_cell(spot)
		if free == World.NO_CELL:
			message.emit("Hier fehlt Platz: Hebe den Raum erst aus, etwa 2 Meter hoch.")
		elif _pay(FOUNDATION_COST):
			world.place_foundation(free)
		changed.emit()
		return
	if hit.is_empty() or hit.collider is Machine:
		return
	if TOOLS[tool_index] == "fill":
		_spray(hit)
	else:
		var cell := _target_cell(hit)
		var type: String = TOOLS[tool_index]
		if not world.can_place_machine(cell):
			message.emit("Braucht 2×2 Foundations und 2 Meter freie Höhe.")
		elif _is_in_the_way(cell, Machine.SIZE):
			message.emit("Du stehst im Weg.")
		elif _pay(Machine.TYPES[type].cost):
			world.place_machine(type, cell)
	changed.emit()


## Takes down the machine or foundation under the crosshair and returns its material.
func dismantle() -> void:
	var target: Object = aim().get("collider")
	if target is Machine:
		_refund(target.refund())
		world.remove_machine(target)
	elif target is Foundation:
		if world.remove_foundation(target):
			_refund(FOUNDATION_COST)
		else:
			message.emit("Baue zuerst die Maschine ab.")
	changed.emit()


## Fills the generator under the crosshair with coal.
func refuel() -> void:
	var machine := aim().get("collider") as Machine
	if machine == null or machine.type != "generator":
		return
	var amount := minf(Machine.MAX_FUEL - machine.fuel, inventory.coal)
	if amount < 0.1:
		message.emit("Du hast keine Kohle." if inventory.coal < 0.1 else "Der Generator ist voll.")
		return
	inventory.coal -= amount
	machine.fuel += amount
	changed.emit()


func _breathe(delta: float) -> void:
	var head := camera.global_position
	var found := world.air.room_at(head)
	if found:
		room = found
	elif world.air.is_outside(Vector3i(head.floor())):
		room = null
	if room:
		if not is_cheating:
			room.add_oxygen(-BREATHING * delta)
		oxygen = room.oxygen_share()
		poison = room.poison_share()
	else:
		oxygen = 1.0
		poison = 1.0

	if is_cheating:
		return
	var suffocating := 1.0 if oxygen < NO_OXYGEN else 0.0
	var poisoned := clampf((poison - MAX_POISON) / (1.0 - MAX_POISON), 0.0, 1.0)
	var harm := maxf(suffocating, poisoned)
	health = clampf(health + (-harm * DAMAGE if harm > 0.0 else HEALING) * delta, 0.0, MAX_HEALTH)
	if health <= 0.0:
		is_dead = true
		died.emit("Du bist erstickt." if suffocating > poisoned else "Das Gift hat dich umgebracht.")


func _spray(hit: Dictionary) -> void:
	if not _is_ground(hit) and not hit.collider is Foundation:
		return
	var point := _spray_point(hit)
	if not world.can_fill(point) or _is_too_close(point):
		message.emit("Zu nah an dir oder an einer Maschine.")
	elif inventory.stone < 6.0 and not is_cheating:
		message.emit("Du brauchst mindestens 6 Gestein.")
	else:
		var used := world.fill(point)
		if not is_cheating:
			inventory.stone = maxf(inventory.stone - used, 0.0)
		changed.emit()


func _spray_point(hit: Dictionary) -> Vector3:
	return hit.position + hit.normal * 0.3


func _is_too_close(point: Vector3) -> bool:
	var body := AABB(global_position - Vector3(0.35, 0, 0.35), Vector3(0.7, 1.75, 0.7))
	return body.grow(World.FILL_RADIUS + 0.2).has_point(point)


func _is_ground(hit: Dictionary) -> bool:
	return not hit.is_empty() and not (hit.collider is Machine or hit.collider is Foundation)


func _rock_point(hit: Dictionary) -> Vector3:
	return hit.position - hit.normal * 0.1


## The spot on the floor for a foundation: right at the crosshair, or straight below it
## when you look at a wall, a machine or into the distance. INF if there is no floor.
func _floor_point(hit: Dictionary) -> Vector3:
	var start := camera.global_position - camera.global_basis.z * REACH
	if not hit.is_empty():
		if hit.normal.y > 0.6 and not hit.collider is Machine:
			return hit.position
		start = hit.position + hit.normal * 0.4
	var query := PhysicsRayQueryParameters3D.create(
			start, start + Vector3.DOWN * REACH, 0xFFFFFFFF, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).get("position", Vector3.INF)


## The grid cell the selected machine would go to.
func _target_cell(hit: Dictionary) -> Vector3i:
	if hit.collider is Foundation:
		return hit.collider.cell
	return world.foundation_cell_at(hit.position)


func _is_in_the_way(cell: Vector3i, size: Vector3i) -> bool:
	return AABB(Vector3(cell), Vector3(size)).intersects(
			AABB(global_position - Vector3(0.35, 0, 0.35), Vector3(0.7, 1.75, 0.7)))


func _pay(cost: Dictionary) -> bool:
	if is_cheating:
		return true
	for item: String in cost:
		if inventory[item] < cost[item]:
			message.emit("Nicht genug Material: " + Hud.cost_text(cost))
			return false
	for item: String in cost:
		inventory[item] -= cost[item]
	return true


func _refund(cost: Dictionary) -> void:
	for item: String in cost:
		inventory[item] += cost[item]


func _has_mouse() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _update_preview(hit: Dictionary) -> void:
	_preview.visible = false
	match TOOLS[tool_index]:
		"dig":
			pass
		"fill":
			if hit.is_empty() or hit.collider is Machine:
				return
			var point := _spray_point(hit)
			_preview.visible = true
			_preview.mesh = _preview_ball
			_preview.global_transform = Transform3D(Basis.IDENTITY, point)
			_tint_preview(world.can_fill(point) and not _is_too_close(point))
		"foundation":
			var spot := _floor_point(hit)
			if spot == Vector3.INF:
				return
			var free := world.nearest_foundation_cell(spot)
			var ok := free != World.NO_CELL
			_show_box(free if ok else world.foundation_cell_at(spot), Vector3(1.0, 0.15, 1.0), ok)
		_:
			if hit.is_empty() or hit.collider is Machine:
				return
			var cell := _target_cell(hit)
			_show_box(cell, Vector3(Machine.SIZE),
					world.can_place_machine(cell) and not _is_in_the_way(cell, Machine.SIZE))


func _show_box(cell: Vector3i, size: Vector3, ok: bool) -> void:
	_preview.visible = true
	_preview.mesh = _preview_box
	_preview_box.size = size + Vector3.ONE * 0.02
	_preview.global_transform = Transform3D(Basis.IDENTITY,
			Vector3(cell) + size / 2.0 + Vector3.UP * Foundation.TOP)
	_tint_preview(ok)


func _tint_preview(ok: bool) -> void:
	_preview_material.albedo_color = Color(0.3, 1.0, 0.5, 0.18) if ok else Color(1.0, 0.25, 0.2, 0.18)


func _create_debris() -> void:
	var chunk := BoxMesh.new()
	chunk.size = Vector3(0.09, 0.07, 0.11)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	chunk.material = material
	_debris.mesh = chunk
	_debris.top_level = true
	_debris.emitting = false
	_debris.one_shot = true
	_debris.explosiveness = 1.0
	_debris.amount = 18
	_debris.lifetime = 0.7
	_debris.spread = 50.0
	_debris.initial_velocity_min = 1.5
	_debris.initial_velocity_max = 4.0
	_debris.angular_velocity_max = 400.0
	_debris.scale_amount_min = 0.4
	add_child(_debris)
