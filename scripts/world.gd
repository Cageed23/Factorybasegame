class_name World
extends Node3D
## Owns the voxel terrain and the machines, and enforces the building rules.

const VIEW_DISTANCE := 64

var terrain := VoxelTerrain.new()
## Cell (Vector3i) -> Machine standing in it.
var machines := {}

var _tool: VoxelTool


func _ready() -> void:
	var mesher := VoxelMesherBlocky.new()
	mesher.library = Blocks.create_library()
	terrain.mesher = mesher
	terrain.generator = WorldGenerator.new()
	terrain.max_view_distance = VIEW_DISTANCE
	add_child(terrain)
	_tool = terrain.get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_TYPE


func is_ready_around(point: Vector3) -> bool:
	return terrain.is_area_meshed(AABB(point - Vector3.ONE * 6.0, Vector3.ONE * 12.0))


func get_block(cell: Vector3i) -> int:
	return _tool.get_voxel(cell)


func raycast(from: Vector3, direction: Vector3, distance: float) -> VoxelRaycastResult:
	return _tool.raycast(from, direction, distance)


func can_dig(cell: Vector3i) -> bool:
	# A block that carries a machine stays where it is.
	return Blocks.is_diggable(get_block(cell)) and not machines.has(cell + Vector3i.UP)


## Removes the block and returns what it was, or AIR if it can't be dug.
func dig(cell: Vector3i) -> int:
	if not can_dig(cell):
		return Blocks.AIR
	var id := get_block(cell)
	_set_block(cell, Blocks.AIR)
	return id


func can_place_stone(cell: Vector3i) -> bool:
	return get_block(cell) == Blocks.AIR and not machines.has(cell)


func place_stone(cell: Vector3i) -> bool:
	if not can_place_stone(cell):
		return false
	_set_block(cell, Blocks.STONE)
	return true


## A foundation replaces a floor block, so the space above must be dug out first.
func can_place_foundation(cell: Vector3i) -> bool:
	var id := get_block(cell)
	return Blocks.is_diggable(id) and id != Blocks.FOUNDATION \
			and get_block(cell + Vector3i.UP) == Blocks.AIR


func place_foundation(cell: Vector3i) -> bool:
	if not can_place_foundation(cell):
		return false
	_set_block(cell, Blocks.FOUNDATION)
	return true


## Machines need free space and a foundation under every block of their footprint.
func can_place_machine(origin: Vector3i) -> bool:
	for cell in _machine_cells(origin):
		if get_block(cell) != Blocks.AIR or machines.has(cell):
			return false
		if cell.y == origin.y and get_block(cell + Vector3i.DOWN) != Blocks.FOUNDATION:
			return false
	return true


func place_machine(type: String, origin: Vector3i) -> Machine:
	if not can_place_machine(origin):
		return null
	var machine := Machine.create(type, origin)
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


func _set_block(cell: Vector3i, id: int) -> void:
	_tool.value = id
	_tool.do_point(cell)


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
