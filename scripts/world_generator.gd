class_name WorldGenerator
extends VoxelGeneratorScript
## Shape of the untouched world: hilly poisoned surface around y = 0, solid rock
## below, and the start cave. Runs on worker threads, so it only reads its members.
##
## Every point stores its distance to the nearest rock surface in metres:
## negative inside rock, positive in the open. The smooth mesh is made from that.

const HILL_HEIGHT := 4.0
## Half the width, height and length of the start cave, and its centre.
const START_SIZE := Vector3(4.5, 2.2, 4.5)
const START_CENTER := Vector3(0, -17.8, 0)
## Height of the start cave's floor.
const START_FLOOR := -20

const MAX_DISTANCE := 4.0

var _hills := FastNoiseLite.new()
var _bumps := FastNoiseLite.new()


func _init() -> void:
	_hills.seed = 11
	_hills.frequency = 0.02
	_bumps.seed = 3
	_bumps.frequency = 0.18


func _get_used_channels_mask() -> int:
	return 1 << VoxelBuffer.CHANNEL_SDF


func _generate_block(buffer: VoxelBuffer, origin: Vector3i, _lod: int) -> void:
	var size := buffer.get_size()
	if origin.y > HILL_HEIGHT + MAX_DISTANCE:
		buffer.fill_f(MAX_DISTANCE, VoxelBuffer.CHANNEL_SDF)
		return
	var block := AABB(Vector3(origin), Vector3(size))
	var cave := AABB(START_CENTER - START_SIZE, START_SIZE * 2.0).grow(MAX_DISTANCE + 1.0)
	if block.end.y < -HILL_HEIGHT - MAX_DISTANCE and not block.intersects(cave):
		buffer.fill_f(-MAX_DISTANCE, VoxelBuffer.CHANNEL_SDF)
		return
	for z in size.z:
		for x in size.x:
			for y in size.y:
				var distance := distance_at(Vector3(origin + Vector3i(x, y, z)))
				buffer.set_voxel_f(distance, x, y, z, VoxelBuffer.CHANNEL_SDF)


func hill_height(x: float, z: float) -> float:
	return _hills.get_noise_2d(x, z) * HILL_HEIGHT


func distance_at(point: Vector3) -> float:
	var above_ground := point.y - hill_height(point.x, point.z)
	var outside := (point - START_CENTER).abs() - START_SIZE
	var to_cave := outside.max(Vector3.ZERO).length() + minf(outside[outside.max_axis_index()], 0.0)
	# Rough walls and ceiling, but a floor that is easy to build on.
	if point.y > START_FLOOR + 1:
		to_cave += _bumps.get_noise_3dv(point) * 1.2
	return clampf(maxf(above_ground, -to_cave), -MAX_DISTANCE, MAX_DISTANCE)
