class_name WorldGenerator
extends VoxelGeneratorScript
## Shape of the untouched world: forest hills around y = 0, solid rock below.
## Runs on worker threads, so it only reads its members.
##
## Every point stores its distance to the surface in metres: negative inside
## rock, positive in the open. The smooth mesh is made from that.

const HILL_HEIGHT := 5.0
## The ground is flat around the safehouse and turns into hills further out.
const FLAT_RADIUS := 9.0
const HILLS_FROM := 32.0

const MAX_DISTANCE := 4.0

var _hills := FastNoiseLite.new()


func _init() -> void:
	_hills.seed = 11
	_hills.frequency = 0.018


func _get_used_channels_mask() -> int:
	return 1 << VoxelBuffer.CHANNEL_SDF


func _generate_block(buffer: VoxelBuffer, origin: Vector3i, _lod: int) -> void:
	var size := buffer.get_size()
	if origin.y > HILL_HEIGHT + MAX_DISTANCE:
		buffer.fill_f(MAX_DISTANCE, VoxelBuffer.CHANNEL_SDF)
		return
	if origin.y + size.y < -HILL_HEIGHT - MAX_DISTANCE:
		buffer.fill_f(-MAX_DISTANCE, VoxelBuffer.CHANNEL_SDF)
		return
	for z in size.z:
		for x in size.x:
			var height := hill_height(origin.x + x, origin.z + z)
			for y in size.y:
				var distance := clampf(origin.y + y - height, -MAX_DISTANCE, MAX_DISTANCE)
				buffer.set_voxel_f(distance, x, y, z, VoxelBuffer.CHANNEL_SDF)


func hill_height(x: float, z: float) -> float:
	var rise := smoothstep(FLAT_RADIUS, HILLS_FROM, Vector2(x, z).length())
	return _hills.get_noise_2d(x, z) * HILL_HEIGHT * rise if rise > 0.0 else 0.0
