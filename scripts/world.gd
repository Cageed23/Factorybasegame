class_name World
extends Node3D
## Owns the ground, the foundations and the machines, and enforces the building rules.

const VIEW_DISTANCE := 64
const DIG_RADIUS := 1.2
## Rock below this height can't be dug.
const BOTTOM := -64.0

var ground := Ground.new()
var terrain := VoxelTerrain.new()
## Grid cell (Vector3i) -> Foundation. The cell's y is the floor height.
var foundations := {}
## Grid cell (Vector3i) -> Machine standing in it.
var machines := {}

var _tool: VoxelTool


func _ready() -> void:
	terrain.mesher = VoxelMesherTransvoxel.new()
	terrain.generator = WorldGenerator.new()
	terrain.max_view_distance = VIEW_DISTANCE
	terrain.material_override = ground.create_material()
	add_child(terrain)
	_tool = terrain.get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_SDF
	for z in range(-1, 2):
		for x in range(-1, 2):
			_add_foundation(Vector3i(x, WorldGenerator.START_FLOOR, z))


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


## Carves a round bite out of the ground.
## Returns how many cubic metres of each material came loose.
func dig(point: Vector3) -> Dictionary:
	var loot := {}
	if not can_dig(point):
		return loot
	var cells: Array[Vector3i] = []
	var before: PackedFloat32Array = []
	var reach := ceili(DIG_RADIUS) + 1
	var center := Vector3i(point.round())
	for z in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				var cell := center + Vector3i(x, y, z)
				cells.append(cell)
				before.append(_rock_amount(cell))
	_tool.mode = VoxelTool.MODE_REMOVE
	_tool.do_sphere(point, DIG_RADIUS)
	for i in cells.size():
		var loose := before[i] - _rock_amount(cells[i])
		if loose > 0.001:
			var id := ground.material_at(Vector3(cells[i]))
			loot[id] = loot.get(id, 0.0) + loose
	return loot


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
	for side: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		if foundations.has(cell + side):
			return true
	return false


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
	for cell in _machine_cells(origin):
		machines[cell] = machine
	_update_power()
	return machine


func remove_machine(machine: Machine) -> void:
	for cell in _machine_cells(machine.origin):
		machines.erase(cell)
	machine.queue_free()
	_update_power()


## Metres to the nearest rock surface: negative inside rock, positive in the open.
func _distance(cell: Vector3i) -> float:
	return _tool.get_voxel_f(cell)


## How much of the cubic metre around this grid point is rock, from 0 to 1.
func _rock_amount(cell: Vector3i) -> float:
	return clampf(0.5 - _distance(cell), 0.0, 1.0)


func _add_foundation(cell: Vector3i) -> Foundation:
	var foundation := Foundation.create(cell)
	add_child(foundation)
	foundations[cell] = foundation
	return foundation


## Shaves off bumps that would stick out of the plate.
func _level_ground(cell: Vector3i) -> void:
	for z in 2:
		for x in 2:
			for y in 2:
				var corner := cell + Vector3i(x, y, z)
				if _distance(corner) < y:
					_tool.set_voxel_f(corner, float(y))


func _machine_cells(origin: Vector3i) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	for y in Machine.SIZE.y:
		for z in Machine.SIZE.z:
			for x in Machine.SIZE.x:
				cells.append(origin + Vector3i(x, y, z))
	return cells


## Prototype rule: one generator anywhere powers everything.
func _update_power() -> void:
	var has_generator := machines.values().any(
			func(machine: Machine) -> bool: return machine.type == "generator")
	for machine: Machine in machines.values():
		machine.powered = has_generator
