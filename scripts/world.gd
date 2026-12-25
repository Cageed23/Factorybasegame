class_name World
extends Node3D
## Owns the ground, the poison cloud, everything built and the air, and enforces the building rules.

const VIEW_DISTANCE := 128
const DIG_RADIUS := 1.0
const FILL_RADIUS := 1.1
## How many metres a blocked foundation may move to find a free place.
const SNAP_RANGE := 3
## Stands for "there is no suitable cell".
const NO_CELL := Vector3i.MAX
## Rock below this height can't be dug.
const BOTTOM := -64.0
## Lamps start to flicker when a generator has coal for fewer seconds than this.
const LOW_FUEL := 60.0

var ground: Ground
var house := House.new()
var forest := Forest.new()
var terrain := VoxelTerrain.new()
var air: Air
var cloud: PoisonCloud
## Grid cell (Vector3i) -> Foundation. The cell's y is the floor height.
var foundations := {}
## Grid cell (Vector3i) -> Machine standing in it.
var machines := {}
var ladders: Array[Ladder] = []
var lamps: Array[Lamp] = []
var plants: Array[WildPlant] = []
## Grid cell (Vector3i) -> Pipe.
var pipes := {}
## Grid cell (Vector3i) -> Belt.
var belts := {}
## True once a conveyor belt has put coal into a generator.
var is_fuel_automatic := false
## Machines in the order they were built. Power goes to the oldest first.
var machine_list: Array[Machine] = []
var power_supply := 0
var power_demand := 0

var _tool: VoxelTool
## Grid points (as a set) that were filled with sprayed concrete.
var _concrete := {}


func _ready() -> void:
	var generator := WorldGenerator.new()
	cloud = PoisonCloud.new(generator)
	add_child(cloud)
	air = Air.new(generator, cloud)
	ground = Ground.new(generator)
	terrain.mesher = VoxelMesherTransvoxel.new()
	terrain.mesher.texturing_mode = VoxelMesherTransvoxel.TEXTURES_MIXEL4_S4
	terrain.generator = generator
	terrain.max_view_distance = VIEW_DISTANCE
	terrain.material_override = ground.create_material()
	add_child(terrain)
	_tool = terrain.get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_SDF
	add_child(house)
	forest.plant(generator)
	add_child(forest)
	plants = WildPlant.grow_all(generator)
	for plant in plants:
		add_child(plant)


func _physics_process(delta: float) -> void:
	cloud.time += delta
	air.is_door_open = house.door.is_open()
	air.step(delta)
	_update_power(delta)
	for machine in machine_list:
		if machine.type == "turbine":
			machine.has_intake = reaches_surface(machine)
		elif machine.type == "planter":
			machine.lamps = lit_lamps_near(machine.position + Vector3.UP, Machine.LAMP_REACH)
		machine.work(room_of(machine), cloud.share_at(machine.position), delta)
	_move_goods(delta)
	_check_lamps()
	for plant in plants:
		plant.grow(cloud.share_at(plant.position), delta)


func room_of(machine: Machine) -> Air.Room:
	return air.room_at(Vector3(machine.origin) + Vector3(0.5, 0.5, 0.5))


func is_ready_around(point: Vector3) -> bool:
	return terrain.is_area_meshed(AABB(point - Vector3.ONE * 6.0, Vector3.ONE * 12.0))


## True if the point is in the open, not inside rock.
func is_open(point: Vector3) -> bool:
	# Blend the eight grid points around it, like the smooth mesh does.
	var corner := Vector3i(point.floor())
	var t := point - Vector3(corner)
	var layers: Array[float] = []
	for y in 2:
		var near := lerpf(_distance(corner + Vector3i(0, y, 0)), _distance(corner + Vector3i(1, y, 0)), t.x)
		var far := lerpf(_distance(corner + Vector3i(0, y, 1)), _distance(corner + Vector3i(1, y, 1)), t.x)
		layers.append(lerpf(near, far, t.z))
	return lerpf(layers[0], layers[1], t.y) > 0.0


func can_dig(point: Vector3) -> bool:
	return point.y - DIG_RADIUS > BOTTOM and material_at(point) != Ground.HARD


func material_at(point: Vector3) -> String:
	if _concrete.has(Vector3i(point.round())):
		return Ground.CONCRETE
	return ground.material_at(point)


## Carves a round bite out of the ground.
## Returns how many cubic metres of each material came loose.
func dig(point: Vector3) -> Dictionary:
	var loot := {}
	if not can_dig(point):
		return loot
	var cells := _cells_around(point, DIG_RADIUS)
	var hard := {}
	for cell in cells:
		if material_at(Vector3(cell)) == Ground.HARD:
			hard[cell] = _distance(cell)
	var change := _edit(cells, func() -> void:
		_tool.mode = VoxelTool.MODE_REMOVE
		_tool.do_sphere(point, DIG_RADIUS)
		# Hard rock stays exactly as it was.
		for cell: Vector3i in hard:
			_tool.set_voxel_f(cell, hard[cell]))
	for cell: Vector3i in change:
		# Stored distances are rounded, so ignore tiny differences.
		if change[cell] > -0.02:
			continue
		var id := material_at(Vector3(cell))
		loot[id] = loot.get(id, 0.0) - change[cell]
		if _distance(cell) > 0.0:
			_concrete.erase(cell)
	return loot


func can_fill(point: Vector3) -> bool:
	for cell: Vector3i in machines:
		if point.distance_to(Vector3(cell) + Vector3.ONE * 0.5) < FILL_RADIUS + 0.7:
			return false
	return point.y - FILL_RADIUS > BOTTOM


## Sprays a ball of concrete. Returns how many cubic metres it took.
func fill(point: Vector3) -> float:
	if not can_fill(point):
		return 0.0
	var change := _edit(_cells_around(point, FILL_RADIUS), func() -> void:
		_tool.mode = VoxelTool.MODE_ADD
		_tool.do_sphere(point, FILL_RADIUS)
		_tool.mode = VoxelTool.MODE_TEXTURE_PAINT
		_tool.texture_index = 1
		_tool.texture_opacity = 1.0
		_tool.texture_falloff = 0.3
		_tool.do_sphere(point, FILL_RADIUS + 0.8))
	var used := 0.0
	for cell: Vector3i in change:
		used += change[cell]
		if _distance(cell) <= 0.0:
			_concrete[cell] = true
	return used


## Finds the grid cell for a new foundation at a spot on the ground.
## It lines up with neighbouring foundations of nearly the same height.
func foundation_cell_at(point: Vector3) -> Vector3i:
	var cell := Vector3i(floori(point.x), roundi(point.y), floori(point.z))
	for height: int in [0, 1, -1]:
		for z in range(-1, 2):
			for x in range(-1, 2):
				if foundations.has(cell + Vector3i(x, height, z)):
					return cell + Vector3i(0, height, 0)
	return cell


## The free place for a foundation that is closest to a spot on the floor.
## The cell at the spot itself wins. If it is blocked, places next to
## existing foundations are preferred. Returns NO_CELL if nothing is near.
func nearest_foundation_cell(point: Vector3) -> Vector3i:
	var wanted := foundation_cell_at(point)
	if can_place_foundation(wanted):
		return wanted
	var best := NO_CELL
	var best_score := INF
	for z in range(-SNAP_RANGE, SNAP_RANGE + 1):
		for x in range(-SNAP_RANGE, SNAP_RANGE + 1):
			var column := Vector3(wanted) + Vector3(x + 0.5, 0, z + 0.5)
			var cell := foundation_cell_at(column)
			var score := Vector2(column.x - point.x, column.z - point.z).length()
			if not _touches_foundation(cell):
				score += 1.0
			if score < best_score and can_place_foundation(cell):
				best = cell
				best_score = score
	return best


func _touches_foundation(cell: Vector3i) -> bool:
	for side: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		if foundations.has(cell + side):
			return true
	return false


## Needs a dug-out room above, and ground below or a foundation next to it.
func can_place_foundation(cell: Vector3i) -> bool:
	for height in [-1, 0, 1]:
		if foundations.has(cell + Vector3i(0, height, 0)):
			return false
	# The safehouse has no solid ground for heavy machines.
	if absf(cell.x + 0.5) < House.HALF + 1.0 and absf(cell.z + 0.5) < House.HALF + 1.0 and cell.y > -3:
		return false
	if belts.has(cell) or machines.has(cell) or machines.has(cell + Vector3i.DOWN) or pipes.has(cell + Vector3i.DOWN):
		return false
	var middle := Vector3(cell) + Vector3(0.5, 0, 0.5)
	if not is_open(middle + Vector3.UP * 1.0) or not is_open(middle + Vector3.UP * 1.8):
		return false
	if not is_open(middle + Vector3.DOWN * 1.0):
		return true
	return _touches_foundation(cell)


func place_foundation(cell: Vector3i) -> Foundation:
	if not can_place_foundation(cell):
		return null
	_level_ground(cell)
	return _add_foundation(cell)


func can_remove_foundation(foundation: Foundation) -> bool:
	return not machines.has(foundation.cell) and not belts.has(foundation.cell)


func remove_foundation(foundation: Foundation) -> bool:
	if not can_remove_foundation(foundation):
		return false
	foundations.erase(foundation.cell)
	foundation.queue_free()
	return true


## Pipes need open space, but they may pass through the walls of the safehouse.
func can_place_pipe(cell: Vector3i) -> bool:
	return not pipes.has(cell) and not machines.has(cell) and not belts.has(cell) \
			and not foundations.has(cell + Vector3i.UP) \
			and is_open(Vector3(cell) + Vector3.ONE * 0.5)


## Adds a pipe. It joins the piece behind it first, then one more open end next to it.
func place_pipe(cell: Vector3i, direction: Vector3i) -> Pipe:
	if not can_place_pipe(cell):
		return null
	var pipe := Pipe.create(cell, direction)
	add_child(pipe)
	pipes[cell] = pipe
	var sides: Array[Vector3i] = [-direction]
	sides.append_array(Pipe.DIRECTIONS)
	for side in sides:
		if not pipe.has_open_end():
			break
		if pipe.links.has(side):
			continue
		var neighbour: Pipe = pipes.get(cell + side)
		if neighbour and neighbour.has_open_end():
			neighbour.links.append(-side)
			neighbour.refresh()
			pipe.links.append(side)
		elif side == Vector3i.DOWN and _has_port_at(cell):
			pipe.links.append(side)
	pipe.refresh()
	return pipe


func remove_pipe(pipe: Pipe) -> void:
	pipes.erase(pipe.cell)
	for side in pipe.links:
		var neighbour: Pipe = pipes.get(pipe.cell + side)
		if neighbour:
			neighbour.links.erase(-side)
			neighbour.refresh()
	pipe.queue_free()


func _has_port_at(cell: Vector3i) -> bool:
	var below: Machine = machines.get(cell + Vector3i.DOWN)
	return below != null and below.type == "turbine" and below.port() == cell


## Follows the pipes from the turbine's stub and checks if they end in the open air.
func reaches_surface(turbine: Machine) -> bool:
	var pipe: Pipe = pipes.get(turbine.port())
	if pipe == null or not pipe.links.has(Vector3i.DOWN):
		return false
	var came_from := Vector3i.DOWN
	while pipe.links.size() == 2:
		var next := pipe.links[0] if pipe.links[1] == came_from else pipe.links[1]
		if not pipes.has(pipe.cell + next):
			return false
		pipe = pipes[pipe.cell + next]
		came_from = -next
	var end := pipe.cell
	# Above the safehouse, the opening has to be over the roof.
	var over_house := absf(end.x + 0.5) < House.HALF + 0.7 and absf(end.z + 0.5) < House.HALF + 0.7
	return end.y >= (House.ROOF_TOP - 0.5 if over_house else air.hill_height(end.x + 0.5, end.z + 0.5))


func place_ladder(at: Vector3, normal: Vector3) -> Ladder:
	var ladder := Ladder.create(at, normal)
	add_child(ladder)
	ladders.append(ladder)
	return ladder


func remove_ladder(ladder: Ladder) -> void:
	ladders.erase(ladder)
	ladder.queue_free()


func place_lamp(at: Vector3, normal: Vector3) -> Lamp:
	var lamp := Lamp.create(at, normal)
	add_child(lamp)
	lamps.append(lamp)
	return lamp


func remove_lamp(lamp: Lamp) -> void:
	lamps.erase(lamp)
	lamp.queue_free()


## Seconds until the first running generator is out of coal, or INF if none is burning any.
func fuel_seconds() -> float:
	var least := INF
	for machine in machine_list:
		if machine.type == "generator" and machine.powered and power_demand > _burner_supply():
			least = minf(least, machine.amount("coal") * Machine.SECONDS_PER_COAL)
	return least


## True if generators are there and something needs power, but none of them runs.
func has_power_failed() -> bool:
	return power_supply == 0 and power_demand > 0 \
			and machine_list.any(func(machine: Machine) -> bool: return machine.type == "generator")


func _burner_supply() -> int:
	var supply := 0
	for machine in machine_list:
		if machine.type == "burner" and machine.powered:
			supply += Machine.TYPES.burner.power
	return supply


## How many lamps with power are within some metres of a point.
func lit_lamps_near(point: Vector3, reach: float) -> int:
	var count := 0
	for lamp in lamps:
		if lamp.is_lit() and lamp.position.distance_to(point) < reach:
			count += 1
	return count


func is_power_weak() -> bool:
	return power_supply < power_demand or fuel_seconds() < LOW_FUEL


## Lamps need so little power that they are not counted.
func _check_lamps() -> void:
	var is_weak := is_power_weak()
	for lamp in lamps:
		var point := lamp.air_point()
		var room := air.room_at(point)
		if room:
			lamp.check(power_supply, is_weak, room.oxygen_share(), room.poison_share())
		else:
			lamp.check(power_supply, is_weak, 1.0, cloud.share_at(point))


func has_ladder_at(at: Vector3) -> bool:
	return ladders.any(func(ladder: Ladder) -> bool: return ladder.position.distance_to(at) < 0.4)


## True if someone whose feet are here can hold on to a ladder.
func can_climb(feet: Vector3) -> bool:
	for ladder in ladders:
		var offset := feet - ladder.position
		if Vector2(offset.x, offset.z).length() < 0.9 and offset.y > -1.6 and offset.y < Ladder.LENGTH + 0.1:
			return true
	return false


## Machines need free space and a foundation under every metre of their footprint.
func can_place_machine(origin: Vector3i) -> bool:
	for cell in _machine_cells(origin):
		if machines.has(cell) or pipes.has(cell) or belts.has(cell) or not is_open(Vector3(cell) + Vector3(0.5, 0.6, 0.5)):
			return false
		if cell.y == origin.y and not foundations.has(cell):
			return false
		if cell.y > origin.y and foundations.has(cell):
			return false
	return true


func place_machine(type: String, origin: Vector3i, turns := 0) -> Machine:
	if not can_place_machine(origin):
		return null
	var machine := Machine.create(type, origin, turns)
	machine.ore = ore_below(origin)
	machine.position.y += Foundation.TOP
	add_child(machine)
	machine_list.append(machine)
	for cell in _machine_cells(origin):
		machines[cell] = machine
	var above: Pipe = pipes.get(machine.port())
	if type == "turbine" and above and above.has_open_end():
		above.links.append(Vector3i.DOWN)
		above.refresh()
	return machine


func remove_machine(machine: Machine) -> void:
	for cell in _machine_cells(machine.origin):
		machines.erase(cell)
	machine_list.erase(machine)
	var above: Pipe = pipes.get(machine.port())
	if machine.type == "turbine" and above:
		above.links.erase(Vector3i.DOWN)
		above.refresh()
	machine.queue_free()


## What a drill would bring up here: the most common ore just below it, or stone.
func ore_below(origin: Vector3i) -> String:
	var found := {Ground.IRON: 0, Ground.COAL: 0}
	for y in range(-5, 0):
		for z in range(-1, Machine.SIZE.z + 1):
			for x in range(-1, Machine.SIZE.x + 1):
				var cell := origin + Vector3i(x, y, z)
				var id := material_at(Vector3(cell))
				if found.has(id) and _distance(cell) <= 0.0:
					found[id] += 1
	var best: String = Ground.IRON if found[Ground.IRON] >= found[Ground.COAL] else Ground.COAL
	return best if found[best] >= 3 else Ground.STONE


## Where the nearest vein of an ore is, or INF if there is none within that many metres.
func find_ore(id: String, from: Vector3, reach: int) -> Vector3:
	var vein := ground.vein(id)
	var center := Vector3i(from.round())
	var best := Vector3.INF
	var best_distance := float(reach * reach)
	for y in range(-reach, reach + 1, 2):
		for z in range(-reach, reach + 1, 2):
			for x in range(-reach, reach + 1, 2):
				var distance := float(x * x + y * y + z * z)
				# The cheap checks come first, there are thousands of points.
				if distance >= best_distance or not vein.is_rich(center + Vector3i(x, y, z)):
					continue
				var cell := center + Vector3i(x, y, z)
				if material_at(Vector3(cell)) == id and _distance(cell) < 0.0:
					best = Vector3(cell)
					best_distance = distance
	return best


## Belts lie on foundations.
func can_place_belt(cell: Vector3i) -> bool:
	return foundations.has(cell) and not machines.has(cell) and not pipes.has(cell) \
			and is_open(Vector3(cell) + Vector3(0.5, 0.6, 0.5))


## Lays a belt, or turns the one that is already there.
func place_belt(cell: Vector3i, direction: Vector3i) -> Belt:
	if not can_place_belt(cell):
		return null
	if belts.has(cell):
		belts[cell].direction = direction
		return belts[cell]
	var belt := Belt.create(cell, direction)
	add_child(belt)
	belts[cell] = belt
	return belt


func remove_belt(belt: Belt) -> void:
	belts.erase(belt.cell)
	belt.queue_free()


## Belts carry items along, machines put their products on the belts at their front.
func _move_goods(delta: float) -> void:
	for cell: Vector3i in belts:
		var belt: Belt = belts[cell]
		belt.move(delta, _hand_over.bind(cell + belt.direction, belt.direction))
	for machine in machine_list:
		if machine.next_output() == "":
			continue
		for cell in machine.front_cells():
			var belt: Belt = belts.get(cell)
			var item := machine.next_output()
			if belt and item != "" and belt.has_room(machine.front()):
				machine.add(item, -1.0)
				belt.put(item, machine.front())


## Gives an item to the belt or machine at a cell. Returns false if it can't take it.
func _hand_over(item: String, to: Vector3i, direction: Vector3i) -> bool:
	var belt: Belt = belts.get(to)
	if belt:
		if not belt.has_room(direction):
			return false
		belt.put(item, direction)
		return true
	var machine: Machine = machines.get(to)
	if machine == null or machine.room_for(item) < 1.0:
		return false
	machine.add(item, 1.0)
	is_fuel_automatic = is_fuel_automatic or machine.type == "generator"
	return true


## Metres to the nearest rock surface: negative inside rock, positive in the open.
func _distance(cell: Vector3i) -> float:
	return _tool.get_voxel_f(cell)


## How much of the cubic metre around a grid point is rock, from 0 to 1.
func _rock_amount(distance: float) -> float:
	return clampf(0.5 - distance, 0.0, 1.0)


func _add_foundation(cell: Vector3i) -> Foundation:
	var foundation := Foundation.create(cell)
	add_child(foundation)
	foundations[cell] = foundation
	return foundation


## Shaves off bumps that would stick out of the plate.
func _level_ground(cell: Vector3i) -> void:
	var corners: Array[Vector3i] = []
	for i in 8:
		corners.append(cell + Vector3i(i & 1, (i >> 1) & 1, (i >> 2) & 1))
	_edit(corners, func() -> void:
		for corner in corners:
			var height := float(corner.y - cell.y)
			if _distance(corner) < height and material_at(Vector3(corner)) != Ground.HARD:
				_tool.set_voxel_f(corner, height))


func _cells_around(point: Vector3, radius: float) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	var reach := ceili(radius) + 1
	var center := Vector3i(point.round())
	for z in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				cells.append(center + Vector3i(x, y, z))
	return cells


## Changes the ground and tells the air about it.
## Returns the added (+) or removed (-) cubic metres of rock per cell.
func _edit(cells: Array[Vector3i], action: Callable) -> Dictionary:
	var before: PackedFloat32Array = []
	for cell in cells:
		before.append(_distance(cell))
	action.call()
	var change := {}
	var opened: Array[Vector3i] = []
	var closed: Array[Vector3i] = []
	for i in cells.size():
		var after := _distance(cells[i])
		var difference := _rock_amount(after) - _rock_amount(before[i])
		if absf(difference) > 0.001:
			change[cells[i]] = difference
		if before[i] <= 0.0 and after > 0.0:
			opened.append(cells[i])
		elif before[i] > 0.0 and after <= 0.0:
			closed.append(cells[i])
	air.open_cells(opened)
	air.close_cells(closed)
	return change


func _machine_cells(origin: Vector3i) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	for y in Machine.SIZE.y:
		for z in Machine.SIZE.z:
			for x in Machine.SIZE.x:
				cells.append(origin + Vector3i(x, y, z))
	return cells


## Burners and generators run while something needs power.
## If there isn't enough, the machines built last go without.
func _update_power(delta: float) -> void:
	power_supply = 0
	power_demand = 0
	for machine in machine_list:
		var power: int = Machine.TYPES[machine.type].power
		if power < 0:
			power_demand -= power
	# Poison is free, so the burners go first and coal only covers the rest.
	for machine in machine_list:
		if machine.type == "burner":
			machine.powered = machine.gas > 0.0
			if machine.powered:
				power_supply += Machine.TYPES.burner.power
				if power_demand > 0:
					machine.gas = maxf(machine.gas - Machine.BURNER_USE * delta, 0.0)
	var needs_coal := power_demand > power_supply
	for machine in machine_list:
		if machine.type == "generator":
			if needs_coal:
				machine.stock.coal = maxf(machine.amount("coal") - delta / Machine.SECONDS_PER_COAL, 0.0)
			machine.powered = machine.amount("coal") > 0.0
			if machine.powered:
				power_supply += Machine.TYPES.generator.power
	var left := power_supply
	for machine in machine_list:
		var need: int = -Machine.TYPES[machine.type].power
		if need > 0:
			machine.powered = need <= left
			if machine.powered:
				left -= need
