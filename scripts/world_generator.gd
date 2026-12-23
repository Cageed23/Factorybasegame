class_name WorldGenerator
extends VoxelGeneratorScript
## Poisoned surface at y = 0, rock with ore veins below, start room at START_ROOM.
## Runs on worker threads, so it must only read its members.

const DIRT_DEPTH := 4
const BOTTOM := -64
## Hollow part of the start room, in blocks.
const START_ROOM := AABB(Vector3(-4, -20, -4), Vector3(9, 4, 9))
## The foundation patch the player starts with, one block below the room.
const START_PATCH := Rect2i(-1, -1, 3, 3)

var _surface := FastNoiseLite.new()
var _iron := FastNoiseLite.new()
var _coal := FastNoiseLite.new()


func _init() -> void:
	_surface.seed = 11
	_surface.frequency = 0.02
	_iron.seed = 23
	_iron.frequency = 0.11
	_coal.seed = 37
	_coal.frequency = 0.09


func _get_used_channels_mask() -> int:
	return 1 << VoxelBuffer.CHANNEL_TYPE


func _generate_block(buffer: VoxelBuffer, origin: Vector3i, _lod: int) -> void:
	var size := buffer.get_size()
	if origin.y > 8 or origin.y + size.y < BOTTOM:
		return
	for z in size.z:
		for x in size.x:
			var wx := origin.x + x
			var wz := origin.z + z
			var ground := int(_surface.get_noise_2d(wx, wz) * 6.0)
			for y in size.y:
				var id := block_at(wx, origin.y + y, wz, ground)
				if id != Blocks.AIR:
					buffer.set_voxel(id, x, y, z, VoxelBuffer.CHANNEL_TYPE)


func block_at(x: int, y: int, z: int, ground: int) -> int:
	if y > ground or y < BOTTOM:
		return Blocks.AIR
	if y == BOTTOM:
		return Blocks.BEDROCK
	if START_ROOM.has_point(Vector3(x, y, z)):
		return Blocks.AIR
	if y == int(START_ROOM.position.y) - 1 and START_PATCH.has_point(Vector2i(x, z)):
		return Blocks.FOUNDATION
	if y > ground - DIRT_DEPTH:
		return Blocks.DIRT
	if _iron.get_noise_3d(x, y, z) > 0.42:
		return Blocks.IRON_ORE
	if _coal.get_noise_3d(x, y, z) > 0.45:
		return Blocks.COAL
	return Blocks.STONE
