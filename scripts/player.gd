class_name Player
extends CharacterBody3D
## First-person movement, breathing, digging and building.

signal changed
signal message(text: String)
signal gained(item: String, amount: float)
signal died(reason: String)

const SPEED := 5.0
const JUMP_VELOCITY := 7.2
const GRAVITY := 20.0
const REACH := 6.0
const FLY_SPEED := 14.0
const CLIMB_SPEED := 3.0
const MOUSE_SENSITIVITY := 0.0023
## Tools that are always at hand. Everything else in the bar comes from the inventory.
const TOOLS := {"dig": "Abbauhammer", "fill": "Spritzbeton"}
const QUICKBAR_SIZE := 10
## How far the ore scanner reaches in metres, and how long it shows and rests.
const SCAN_REACH := 26
const SCAN_SECONDS := 12.0

const MAX_HEALTH := 100.0
## Oxygen the player uses, in cubic metres per second.
const BREATHING := 0.3
## Below this share of oxygen a warning appears. Only a complete lack does harm.
const LOW_OXYGEN := 0.25
const NO_OXYGEN := 0.005
## Above this share of poison it gets dangerous.
const MAX_POISON := 0.15
## Health lost per second without oxygen and in pure poison, and won back in good air.
const SUFFOCATION := 7.0
const POISONING := 2.0
const HEALING := 0.5
## Seconds a cartridge of the gas mask lasts in pure poison.
const CARTRIDGE_SECONDS := 75.0
const STIMPACK_HEALTH := 50.0
## The flashlight: seconds a battery lasts, and its brightness.
## Without a battery only a tiny share of the light is left.
const BATTERY_SECONDS := 240.0
const FLASHLIGHT_ENERGY := 1.5
const EMPTY_GLOW := 0.06
## Lamps with power light up the surroundings within this many metres.
const LAMP_REACH := 14.0
## A full stomach lasts this many seconds. One potato fills this share of it.
const FOOD_SECONDS := 900.0
const POTATO_FOOD := 0.2
const LOW_FOOD := 0.25
## Health lost per second with an empty stomach.
const STARVING := 0.5

var world: World
## Pieces of each item, see items.gd. Digging adds fractions, the HUD shows whole numbers.
var inventory := {}
## Everything ever collected, for the goals.
var collected := {}
## What the number keys select. Can be changed in the inventory.
var quickbar: Array[String] = ["dig", "fill", "ladder", "foundation", "pipe", "belt",
		"smelter", "generator", "turbine", "filter"]
var tool_index := 0
var dig_progress := 0.0
## Direction for the next pipe. ZERO follows the side you point at.
var pipe_direction := Vector3i.ZERO
## Extra quarter turns for the next machine or belt.
var extra_turns := 0
var health := MAX_HEALTH
## Shares of oxygen and poison in the air around the player, from 0 to 1.
var oxygen := 1.0
var poison := 0.0
var room: Air.Room
## How full the stomach is, from 0 to 1.
var food := 1.0
var is_masked := false
var is_flashlight_on := false
## Charge of the battery in the flashlight, from 0 to 1.
var charge := 1.0
## True in daylight or near a lamp that has power.
var is_in_light := true
## Seconds left in the cartridge that is in the mask.
var cartridge := 0.0
var is_dead := false
## Cheat mode for testing: fly through rock, no damage, free building, fast digging.
var is_cheating := false
## What the crosshair points at: a material or a machine.
var aimed_name := ""
var camera := Camera3D.new()

## Where the player last stood in the open, to get out of the rock after flying.
var _last_open := House.START
var _collision := CollisionShape3D.new()
var _preview := MeshInstance3D.new()
var _preview_box := BoxMesh.new()
var _preview_ball := SphereMesh.new()
var _preview_material := StandardMaterial3D.new()
var _debris := CPUParticles3D.new()
var _arrow := MeshInstance3D.new()
var _scan_pause := 0.0
var _flashlight := SpotLight3D.new()


func _init() -> void:
	for id: String in Items.DATA:
		inventory[id] = 0.0
		collected[id] = 0.0
	inventory.wood = 12.0
	inventory.battery = 1.0


func _ready() -> void:
	position = House.START
	rotation.y = 0.8
	# Tunnels are bumpy, so walk up steeper slopes than usual.
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.3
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
	_flashlight.spot_range = 14.0
	_flashlight.spot_angle = 32.0
	_flashlight.light_energy = 0.0
	_flashlight.light_color = Color(1.0, 0.93, 0.8)
	# Held in the right hand.
	_flashlight.position = Vector3(0.25, -0.25, 0.0)
	camera.add_child(_flashlight)

	var viewer := VoxelViewer.new()
	viewer.view_distance = World.VIEW_DISTANCE
	viewer.view_distance_vertical_ratio = 0.4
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
	# Shows the front of a machine and the direction of a belt.
	_arrow.mesh = PrismMesh.new()
	_arrow.mesh.size = Vector3(0.5, 0.5, 0.08)
	_arrow.material_override = _preview_material
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview.add_child(_arrow)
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
			select_tool(wrapi(tool_index - 1, 0, QUICKBAR_SIZE))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_tool(wrapi(tool_index + 1, 0, QUICKBAR_SIZE))
		elif event.button_index == MOUSE_BUTTON_LEFT and tool() != "dig":
			use_tool()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.physical_keycode == KEY_X:
			dismantle()
		elif event.physical_keycode == KEY_R:
			turn()
		elif event.physical_keycode == KEY_V:
			scan()
		elif event.physical_keycode == KEY_G:
			toggle_mask()
		elif event.physical_keycode == KEY_L:
			is_flashlight_on = not is_flashlight_on
		elif event.physical_keycode == KEY_F:
			eat()
		elif event.physical_keycode == KEY_Q:
			use_stimpack()
		elif event.physical_keycode == KEY_E:
			interact()
		elif event.keycode == KEY_F1:
			set_cheating(not is_cheating)
		elif event.keycode == KEY_F2 and is_cheating:
			fly_to_surface()
		elif event.keycode == KEY_F3 and is_cheating:
			position = House.START
			velocity = Vector3.ZERO
		elif event.keycode == KEY_F4 and is_cheating:
			world.cloud.skip()
		elif slot_of(event) >= 0:
			select_tool(slot_of(event))


func _physics_process(delta: float) -> void:
	if is_dead or not (is_cheating or world.is_ready_around(global_position)):
		return
	var input := Vector2.ZERO
	if _has_mouse():
		input.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		input.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	if is_cheating:
		_fly(basis * Vector3(input.x, 0, input.y).normalized(), delta)
	else:
		walk(input, _has_mouse() and Input.is_physical_key_pressed(KEY_SPACE), delta)
	_breathe(delta)
	update_flashlight(delta)
	_scan_pause -= delta

	var using_hammer := tool() == "dig"
	var hit := aim()
	var on_ground := _is_ground(hit)
	aimed_name = ""
	if using_hammer and on_ground:
		aimed_name = Ground.DATA[world.material_at(_rock_point(hit))].name
	elif not hit.is_empty() and hit.collider is Machine:
		aimed_name = hit.collider.status()
	elif not hit.is_empty() and hit.collider is WildPlant:
		aimed_name = hit.collider.status()
	elif not hit.is_empty() and hit.collider is Lamp:
		aimed_name = hit.collider.status()
	elif not hit.is_empty() and hit.collider is House.Door:
		aimed_name = "Tür · E öffnen"
	elif using_hammer and not hit.is_empty() and hit.collider is Forest:
		aimed_name = "Baum fällen"
	var digging := using_hammer and _has_mouse() \
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	update_dig(digging, hit, delta)
	_update_preview(hit)


## Walks, jumps, falls or climbs. input.y is -1 for forward and 1 for back.
func walk(input: Vector2, jump: bool, delta: float) -> void:
	var direction := basis * Vector3(input.x, 0, input.y).normalized()
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	if world.can_climb(position) and not (is_on_floor() and input.y >= 0.0 and not jump):
		# Forward climbs up, or down when you look down.
		velocity.y = -input.y * CLIMB_SPEED * (-1.0 if camera.rotation.x < -0.7 else 1.0)
		if jump:
			velocity.y = CLIMB_SPEED
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump:
		velocity.y = JUMP_VELOCITY
	move_and_slide()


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
	if Vector2(position.x, position.z).length() < 7.0:
		# Not onto the roof of the safehouse, but in front of its door.
		position = Vector3(0, 0, 10)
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


## The slot of the bar that belongs to a number key, or -1. The 0 is the tenth.
static func slot_of(event: InputEventKey) -> int:
	if event.keycode < KEY_0 or event.keycode > KEY_9:
		return -1
	return wrapi(event.keycode - KEY_1, 0, QUICKBAR_SIZE)


func tool() -> String:
	return quickbar[tool_index]


## Selects a tool or item. If it is not in the bar yet, it takes the current slot,
## but never the one of the hammer or the concrete.
func select_item(id: String) -> void:
	if not quickbar.has(id):
		quickbar[QUICKBAR_SIZE - 1 if TOOLS.has(tool()) else tool_index] = id
	select_tool(quickbar.find(id))


func select_tool(index: int) -> void:
	tool_index = index
	extra_turns = 0
	changed.emit()


## What the crosshair points at: ground, foundation or machine. Empty if nothing is in reach.
func aim() -> Dictionary:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(
			from, from - camera.global_basis.z * REACH, 0xFFFFFFFF, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func update_dig(active: bool, hit: Dictionary, delta: float) -> void:
	if active and not hit.is_empty() and hit.collider is Forest:
		_chop(hit, delta)
		return
	if not active or not _is_ground(hit) or not world.can_dig(_rock_point(hit)):
		dig_progress = 0.0
		return
	var id := world.material_at(_rock_point(hit))
	dig_progress += delta / Ground.DATA[id].seconds * (4.0 if is_cheating else 1.0)
	if dig_progress < 1.0:
		return
	dig_progress = 0.0
	# Aim slightly into the rock, so that each strike takes a proper bite.
	var center: Vector3 = hit.position - hit.normal * 0.3
	var loot := world.dig(center if world.can_dig(center) else _rock_point(hit))
	for material: String in loot:
		var drop: String = Ground.DATA[material].drop
		if drop != "":
			_gain(drop, loot[material])
	_throw_debris(hit, Ground.DATA[id].color)
	changed.emit()


func _chop(hit: Dictionary, delta: float) -> void:
	dig_progress += delta / Forest.SECONDS_TO_CHOP * (4.0 if is_cheating else 1.0)
	if dig_progress < 1.0:
		return
	dig_progress = 0.0
	world.forest.chop(hit.shape)
	_gain("wood", Forest.WOOD_PER_TREE)
	_throw_debris(hit, Color(0.4, 0.3, 0.2))
	changed.emit()


func _throw_debris(hit: Dictionary, color: Color) -> void:
	_debris.global_position = hit.position + hit.normal * 0.2
	_debris.direction = hit.normal
	_debris.color = color
	_debris.restart()


func use_tool() -> void:
	var hit := aim()
	var item := tool()
	if item == "foundation":
		var spot := _floor_point(hit)
		if spot == Vector3.INF:
			return
		var free := world.nearest_foundation_cell(spot)
		if free == World.NO_CELL:
			message.emit("Hier fehlt Platz: Hebe den Raum erst aus, etwa 2 Meter hoch.")
		elif _use_up(item):
			world.place_foundation(free)
		changed.emit()
		return
	if hit.is_empty() or (hit.collider is Machine and item != "pipe"):
		return
	match item:
		"pipe":
			_place_pipe(hit)
		"ladder":
			_place_ladder(hit)
		"fill":
			_spray(hit)
		"lamp":
			_place_lamp(hit)
		"belt":
			_place_belt(_target_cell(hit))
		_:
			_place_machine(item, _target_cell(hit))
	changed.emit()


func _place_lamp(hit: Dictionary) -> void:
	if not _can_hang_lamp(hit):
		message.emit("Lampen brauchen Fels, Boden oder eine Hauswand.")
	elif _use_up("lamp"):
		world.place_lamp(hit.position, hit.normal)


func _can_hang_lamp(hit: Dictionary) -> bool:
	return hit.collider is VoxelTerrain or hit.collider is Foundation \
			or (hit.collider is StaticBody3D and hit.collider.get_parent() is House)


func _place_belt(cell: Vector3i) -> void:
	if not world.can_place_belt(cell):
		message.emit("Förderbänder brauchen eine freie Foundation.")
	elif world.belts.has(cell) or _use_up("belt"):
		# Turning a belt that is already there costs nothing.
		world.place_belt(cell, _belt_direction())


func _place_machine(type: String, cell: Vector3i) -> void:
	if not world.can_place_machine(cell):
		message.emit("Braucht 2×2 Foundations und 2 Meter freie Höhe.")
	elif _is_in_the_way(cell, Machine.SIZE):
		message.emit("Du stehst im Weg.")
	elif _use_up(type):
		world.place_machine(type, cell, _machine_turns())


## Takes down whatever is under the crosshair. You get the piece itself back, and what was in it.
func dismantle() -> void:
	var target: Object = aim().get("collider")
	if target is Machine:
		_refund(target.type, target.stock)
		world.remove_machine(target)
	elif target is Belt:
		_refund("belt", target.contents())
		world.remove_belt(target)
	elif target is Pipe:
		_refund("pipe")
		world.remove_pipe(target)
	elif target is Lamp:
		_refund("lamp")
		world.remove_lamp(target)
	elif target is Ladder:
		_refund("ladder")
		world.remove_ladder(target)
	elif target is Foundation:
		if world.remove_foundation(target):
			_refund("foundation")
		else:
			message.emit("Baue zuerst ab, was darauf steht.")
	changed.emit()


## Opens the door, or empties the machine under the crosshair and fills it up again.
func interact() -> void:
	var target: Object = aim().get("collider")
	if target is House.Door:
		target.open()
		return
	if target is WildPlant:
		var picked: Dictionary = target.pick()
		for item: String in picked:
			_gain(item, picked[item])
		changed.emit()
		return
	var machine := target as Machine
	if machine == null:
		return
	var moved := false
	for item: String in Machine.TYPES[machine.type].makes:
		var ready := floorf(machine.amount(item))
		if ready > 0.0:
			machine.add(item, -ready)
			_gain(item, ready)
			moved = true
	var missing: PackedStringArray = []
	for item: String in Machine.TYPES[machine.type].holds:
		var number := minf(machine.room_for(item), inventory[item])
		if number >= 0.1:
			machine.add(item, number)
			inventory[item] -= number
			moved = true
		elif machine.amount(item) < 1.0:
			missing.append(Items.DATA[item].name)
	if not missing.is_empty():
		message.emit("Dir fehlt: " + ", ".join(missing))
	elif not moved:
		message.emit("Hier gibt es gerade nichts zu holen oder einzufüllen.")
	changed.emit()


## True if the inventory has everything for one crafting step.
func can_craft(id: String) -> bool:
	var cost: Dictionary = Items.DATA[id].cost
	return is_cheating or cost.keys().all(
			func(item: String) -> bool: return inventory[item] >= cost[item])


func craft(id: String) -> bool:
	if not can_craft(id):
		return false
	var cost: Dictionary = Items.DATA[id].cost
	if not is_cheating:
		for item: String in cost:
			inventory[item] -= cost[item]
	inventory[id] += Items.DATA[id].get("makes", 1)
	changed.emit()
	return true


## Takes one piece out of the inventory to build it. Small parts are made on the spot,
## machines have to be crafted first.
func _use_up(id: String) -> bool:
	if is_cheating:
		return true
	if inventory[id] < 1.0:
		var cost := Items.cost_text(Items.DATA[id].cost)
		if Items.DATA[id].group == Items.MACHINE:
			message.emit("%s fehlt im Inventar. Mit Tab herstellen: %s" % [Items.DATA[id].name, cost])
			return false
		if not craft(id):
			message.emit("Nicht genug Material: " + cost)
			return false
	inventory[id] -= 1.0
	return true


func _gain(item: String, number: float) -> void:
	inventory[item] += number
	collected[item] += number
	gained.emit(item, number)


func _refund(id: String, inside := {}) -> void:
	inventory[id] += 1.0
	for item: String in inside:
		inventory[item] += inside[item]


## Marks the nearest iron and coal in the rock.
func scan() -> void:
	if _scan_pause > 0.0:
		return
	_scan_pause = SCAN_SECONDS
	var found := false
	for id: String in [Ground.IRON, Ground.COAL]:
		var place := world.find_ore(id, camera.global_position, SCAN_REACH)
		if place != Vector3.INF:
			found = true
			_show_marker(place, "%s\n%d m" % [Items.DATA[id].name, camera.global_position.distance_to(place)],
					Color(1.0, 0.6, 0.35) if id == Ground.IRON else Color(0.75, 0.85, 1.0))
	if not found:
		message.emit("Kein Erz in %d Metern Umkreis." % SCAN_REACH)


func _show_marker(at: Vector3, text: String, color: Color) -> void:
	var marker := Label3D.new()
	marker.text = "◆\n" + text
	marker.modulate = color
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	marker.fixed_size = true
	marker.pixel_size = 0.0011
	marker.font_size = 34
	marker.outline_size = 10
	marker.position = at
	world.add_child(marker)
	get_tree().create_timer(SCAN_SECONDS).timeout.connect(marker.queue_free)


func _breathe(delta: float) -> void:
	var head := camera.global_position
	var found := world.air.room_at(head)
	if found:
		room = found
	elif head.y > world.air.hill_height(head.x, head.z):
		room = null
	if room:
		if not is_cheating:
			room.add_oxygen(-BREATHING * delta)
		oxygen = room.oxygen_share()
		poison = room.poison_share()
	else:
		oxygen = 1.0
		poison = world.cloud.share_at(head)

	if is_cheating:
		return
	var inhaled := _through_mask(poison, delta)
	food = maxf(food - delta / FOOD_SECONDS, 0.0)
	var suffocating := SUFFOCATION if oxygen < NO_OXYGEN else 0.0
	var poisoned := POISONING * clampf((inhaled - MAX_POISON) / (1.0 - MAX_POISON), 0.0, 1.0)
	var starving := STARVING if food <= 0.0 else 0.0
	var harm := maxf(maxf(suffocating, poisoned), starving)
	health = clampf(health + (-harm if harm > 0.0 else HEALING) * delta, 0.0, MAX_HEALTH)
	if health <= 0.0:
		is_dead = true
		if harm == suffocating:
			died.emit("Du bist erstickt.")
		else:
			died.emit("Das Gift hat dich umgebracht." if harm == poisoned else "Du bist verhungert.")


## How much of the poison still gets through. Uses up the cartridge.
func _through_mask(share: float, delta: float) -> float:
	if not is_masked or share < 0.01:
		return share
	if cartridge <= 0.0:
		if inventory.cartridge < 1.0:
			return share
		inventory.cartridge -= 1.0
		cartridge = CARTRIDGE_SECONDS
		message.emit("Neue Filterpatrone eingesetzt.")
		changed.emit()
	cartridge = maxf(cartridge - share * delta, 0.0)
	return 0.0


func toggle_mask() -> void:
	if inventory.mask < 1.0:
		message.emit("Du hast keine Gasmaske. Mit Tab herstellen: " + Items.cost_text(Items.DATA.mask.cost))
		return
	is_masked = not is_masked
	if is_masked and cartridge <= 0.0 and inventory.cartridge < 1.0:
		message.emit("Die Maske hat keine Filterpatrone und schützt nicht.")
	changed.emit()


## Seconds the mask still protects in pure poison, with all spare cartridges.
func mask_seconds() -> float:
	return cartridge + inventory.cartridge * CARTRIDGE_SECONDS


## Uses up the battery and puts in the next one when it is empty.
func update_flashlight(delta: float) -> void:
	var head := camera.global_position
	is_in_light = head.y > world.air.hill_height(head.x, head.z) - 1.0 \
			or world.lit_lamps_near(head, LAMP_REACH) > 0
	if is_flashlight_on and not is_cheating:
		charge = maxf(charge - delta / BATTERY_SECONDS, 0.0)
		if charge <= 0.0 and inventory.battery >= 1.0:
			inventory.battery -= 1.0
			charge = 1.0
			message.emit("Neue Batterie eingelegt.")
			changed.emit()
	# The light fades over the last tenth of the battery.
	_flashlight.light_energy = FLASHLIGHT_ENERGY * maxf(minf(charge * 10.0, 1.0), EMPTY_GLOW) \
			if is_flashlight_on else 0.0


func eat() -> void:
	if inventory.potato < 1.0:
		message.emit("Du hast nichts zu essen. Im Tal wachsen Wildkartoffeln.")
	elif food > 1.0 - POTATO_FOOD / 2.0:
		message.emit("Du bist satt.")
	else:
		inventory.potato -= 1.0
		food = minf(food + POTATO_FOOD, 1.0)
	changed.emit()


func use_stimpack() -> void:
	if inventory.stimpack < 1.0:
		message.emit("Du hast kein Stimpack.")
	elif health >= MAX_HEALTH:
		message.emit("Du bist gesund.")
	else:
		inventory.stimpack -= 1.0
		health = minf(health + STIMPACK_HEALTH, MAX_HEALTH)
		message.emit("Stimpack benutzt.")
	changed.emit()


func _spray(hit: Dictionary) -> void:
	if not (_is_ground(hit) or hit.collider is Foundation or hit.collider is Pipe):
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
	return not hit.is_empty() and hit.collider is VoxelTerrain


func _rock_point(hit: Dictionary) -> Vector3:
	return hit.position - hit.normal * 0.1


## Turns the next piece. Pipes step through automatic and then all six directions.
func turn() -> void:
	if tool() != "pipe":
		extra_turns = (extra_turns + 1) % 4
		return
	var choices: Array[Vector3i] = [Vector3i.ZERO]
	choices.append_array(Pipe.DIRECTIONS)
	pipe_direction = choices[(choices.find(pipe_direction) + 1) % choices.size()]
	if pipe_direction == Vector3i.ZERO:
		message.emit("Rohr: folgt der Seite, auf die du zeigst")
	else:
		message.emit("Rohr: feste Richtung, die Vorschau zeigt wohin")


func _place_pipe(hit: Dictionary) -> void:
	var place := _pipe_place(hit)
	if not world.can_place_pipe(place.cell):
		message.emit("Hier ist kein Platz für ein Rohr.")
	elif _use_up("pipe"):
		world.place_pipe(place.cell, place.direction)
	changed.emit()


## Cell and direction for a new pipe. Pointing at a pipe continues it,
## pointing at a turbine starts on its stub.
func _pipe_place(hit: Dictionary) -> Dictionary:
	if hit.collider is Machine and hit.collider.type == "turbine":
		return {"cell": hit.collider.port(), "direction": Vector3i.UP}
	var direction := pipe_direction
	if direction == Vector3i.ZERO:
		var axis: int = hit.normal.abs().max_axis_index()
		direction[axis] = int(signf(hit.normal[axis]))
	if hit.collider is Pipe:
		return {"cell": hit.collider.cell + direction, "direction": direction}
	var cell := Vector3i((hit.position + hit.normal * 0.5).floor())
	# Pointing just past a pipe counts as pointing at it.
	return {"cell": cell + direction if world.pipes.has(cell) else cell, "direction": direction}


func _place_ladder(hit: Dictionary) -> void:
	var place := _ladder_place(hit)
	if place.is_empty():
		message.emit("Leitern brauchen eine Wand.")
	elif _use_up("ladder"):
		world.place_ladder(place.position, place.normal)
	changed.emit()


## Position and normal for a new ladder, or empty if it doesn't fit here.
## Looking at a ladder continues it, upwards or downwards like you look.
func _ladder_place(hit: Dictionary) -> Dictionary:
	if hit.is_empty() or hit.collider is Machine:
		return {}
	if hit.collider is Ladder:
		var step := Vector3.UP if camera.rotation.x > -0.3 else Vector3.DOWN
		var at: Vector3 = hit.collider.position
		while world.has_ladder_at(at):
			at += step * Ladder.LENGTH
		var normal: Vector3 = hit.collider.basis.z
		if at.distance_to(camera.global_position) > REACH or not world.is_open(at + normal * 0.4 + Vector3.UP * 0.5):
			return {}
		return {"position": at, "normal": normal}
	if absf(hit.normal.y) > 0.7:
		return {}
	var flat := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
	var place := {"position": hit.position + flat * 0.12 + Vector3.DOWN * 0.5, "normal": flat}
	return {} if world.has_ladder_at(place.position) else place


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
	if hit.collider is Foundation or hit.collider is Belt:
		return hit.collider.cell
	return world.foundation_cell_at(hit.position)


func _is_in_the_way(cell: Vector3i, size: Vector3i) -> bool:
	return AABB(Vector3(cell), Vector3(size)).intersects(
			AABB(global_position - Vector3(0.35, 0, 0.35), Vector3(0.7, 1.75, 0.7)))


## Belts run where you look, machines turn their front to you.
func _belt_direction() -> Vector3i:
	return _direction(roundi(rotation.y / (PI / 2.0)) + 2 + extra_turns)


func _machine_turns() -> int:
	return posmod(roundi(rotation.y / (PI / 2.0)) + extra_turns, 4)


static func _direction(turns: int) -> Vector3i:
	return Vector3i((Basis(Vector3.UP, turns * PI / 2.0) * Vector3.BACK).round())


func _has_mouse() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _update_preview(hit: Dictionary) -> void:
	_preview.visible = false
	_arrow.visible = false
	match tool():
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
		"pipe":
			if hit.is_empty():
				return
			var pipe := _pipe_place(hit)
			_preview.visible = true
			_preview.mesh = _preview_box
			var thin := Vector3.ONE * Pipe.RADIUS * 2.0
			thin[Vector3(pipe.direction).abs().max_axis_index()] = 1.0
			_preview_box.size = thin
			_preview.global_transform = Transform3D(Basis.IDENTITY, Vector3(pipe.cell) + Vector3.ONE * 0.5)
			_tint_preview(world.can_place_pipe(pipe.cell))
		"ladder":
			var place := _ladder_place(hit)
			if place.is_empty():
				return
			_preview.visible = true
			_preview.mesh = _preview_box
			_preview_box.size = Vector3(0.6, Ladder.LENGTH, 0.1)
			_preview.global_transform = Transform3D(
					Basis(Vector3.UP, atan2(place.normal.x, place.normal.z)),
					place.position + Vector3.UP * Ladder.LENGTH / 2.0)
			_tint_preview(true)
		"foundation":
			var spot := _floor_point(hit)
			if spot == Vector3.INF:
				return
			var free := world.nearest_foundation_cell(spot)
			var ok := free != World.NO_CELL
			_show_box(free if ok else world.foundation_cell_at(spot), Vector3(1.0, 0.15, 1.0), ok)
		"lamp":
			if hit.is_empty():
				return
			_preview.visible = true
			_preview.mesh = _preview_box
			_preview_box.size = Vector3.ONE * 0.36
			_preview.global_transform = Transform3D(Basis.IDENTITY, hit.position + hit.normal * 0.18)
			_tint_preview(_can_hang_lamp(hit))
		"belt":
			if hit.is_empty() or hit.collider is Machine:
				return
			var cell := _target_cell(hit)
			_show_box(cell, Vector3(1.0, Belt.HEIGHT, 1.0), world.can_place_belt(cell))
			_show_arrow(_belt_direction(), 0.0)
		_:
			if hit.is_empty() or hit.collider is Machine:
				return
			var cell := _target_cell(hit)
			if tool() == "drill" and world.can_place_machine(cell):
				aimed_name = "Hier liegt: " + Items.DATA[world.ore_below(cell)].name
			_show_box(cell, Vector3(Machine.SIZE),
					world.can_place_machine(cell) and not _is_in_the_way(cell, Machine.SIZE))
			_show_arrow(_direction(_machine_turns()), 1.3)


func _show_box(cell: Vector3i, size: Vector3, ok: bool) -> void:
	_preview.visible = true
	_preview.mesh = _preview_box
	_preview_box.size = size + Vector3.ONE * 0.02
	_preview.global_transform = Transform3D(Basis.IDENTITY,
			Vector3(cell) + size / 2.0 + Vector3.UP * Foundation.TOP)
	_tint_preview(ok)


## A flat arrow on the floor, or on top of a belt.
func _show_arrow(direction: Vector3i, distance: float) -> void:
	_arrow.visible = true
	_arrow.basis = Basis(Vector3.UP, atan2(direction.x, direction.z)) * Basis(Vector3.RIGHT, PI / 2.0)
	_arrow.position = Vector3(direction) * distance
	_arrow.position.y = 0.25 - _preview_box.size.y / 2.0 + (0.0 if distance else 0.2)


func _tint_preview(ok: bool) -> void:
	_preview_material.albedo_color = Color(0.3, 1.0, 0.5, 0.25) if ok else Color(1.0, 0.25, 0.2, 0.25)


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
