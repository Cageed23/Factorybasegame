class_name World
extends Node3D
## Owns the ground, the foundations, the machines and the air, and enforces the building rules.

const VIEW_DISTANCE := 64
const DIG_RADIUS := 1.2
const FILL_RADIUS := 1.1
## How many metres a blocked foundation may move to find a free place.
const SNAP_RANGE := 3
## Stands for "there is no suitable cell".
const NO_CELL := Vector3i.MAX
## Rock below this height can't be dug.
const BOTTOM := -64.0

var ground := Ground.new()
var terrain := VoxelTerrain.new()
var air: Air
## Grid cell (Vector3i) -> Foundation. The cell's y is the floor height.
var foundations := {}
## Grid cell (Vector3i) -> Machine standing in it.
var machines := {}
## Machines in the order they were built. Power goes to the oldest first.
var machine_list: Array[Machine] = []
var power_supply := 0
var power_demand := 0

var _tool: VoxelTool
## Grid points (as a set) that were filled with sprayed concrete.
var _concrete := {}


func _ready() -> void:
	var generator := WorldGenerator.new()
	air = Air.new(generator)
	terrain.mesher = VoxelMesherTransvoxel.new()
	terrain.mesher.texturing_mode = VoxelMesherTransvoxel.TEXTURES_MIXEL4_S4
	terrain.generator = generator
	terrain.max_view_distance = VIEW_DISTANCE
	terrain.material_override = ground.create_material()
	add_child(terrain)
	_tool = terrain.get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_SDF
	for z in range(-1, 2):
		for x in range(-1, 2):
			_add_foundation(Vector3i(x, WorldGenerator.START_FLOOR, z))


func _physics_process(delta: float) -> void:
	air.step(delta)
	_update_power(delta)
	for machine in machine_list:
		machine.work(room_of(machine), delta)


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
	return point.y - DIG_RADIUS > BOTTOM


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
	var change := _edit(_cells_around(point, DIG_RADIUS), func() -> void:
		_tool.mode = VoxelTool.MODE_REMOVE
		_tool.do_sphere(point, DIG_RADIUS))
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
	if machines.has(cell) or machines.has(cell + Vector3i.DOWN):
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
	return not machines.has(foundation.cell)


func remove_foundation(foundation: Foundation) -> bool:
	if not can_remove_foundation(foundation):
		return false
	foundations.erase(foundation.cell)
	foundation.queue_free()
	return true


## Machines need free space and a foundation under every metre of their footprint.
func can_place_machine(origin: Vector3i) -> bool:
	for cell in _machine_cells(origin):
		if machines.has(cell) or not is_open(Vector3(cell) + Vector3(0.5, 0.6, 0.5)):
			return false
		if cell.y == origin.y and not foundations.has(cell):
			return false
		if cell.y > origin.y and foundations.has(cell):
			return false
	return true


func place_machine(type: String, origin: Vector3i) -> Machine:
	if not can_place_machine(origin):
		return null
	var machine := Machine.create(type, origin)
	machine.position.y += Foundation.TOP
	add_child(machine)
	machine_list.append(machine)
	for cell in _machine_cells(origin):
		machines[cell] = machine
	return machine


func remove_machine(machine: Machine) -> void:
	for cell in _machine_cells(machine.origin):
		machines.erase(cell)
	machine_list.erase(machine)
	machine.queue_free()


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
			if _distance(corner) < height:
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


## Generators burn coal while something needs power.
## If there isn't enough, the machines built last go without.
func _update_power(delta: float) -> void:
	power_supply = 0
	power_demand = 0
	for machine in machine_list:
		var power: int = Machine.TYPES[machine.type].power
		if power < 0:
			power_demand -= power
	for machine in machine_list:
		if machine.type == "generator":
			if power_demand > 0:
				machine.fuel = maxf(machine.fuel - delta / Machine.SECONDS_PER_COAL, 0.0)
			machine.powered = machine.fuel > 0.0
			if machine.powered:
				power_supply += Machine.TYPES[machine.type].power
	var left := power_supply
	for machine in machine_list:
		var need: int = -Machine.TYPES[machine.type].power
		if need > 0:
			machine.powered = need <= left
			if machine.powered:
				left -= need
