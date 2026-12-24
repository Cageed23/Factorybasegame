class_name WorldGenerator
extends VoxelGeneratorScript
## Shape of the untouched world: a forest valley around y = 0, closed in by high
## cliffs, solid rock below. Runs on worker threads, so it only reads its members.
##
## Every point stores its distance to the surface in metres: negative inside
## rock, positive in the open. The smooth mesh is made from that.

const HILL_HEIGHT := 5.0
## The ground is flat around the safehouse and turns into hills further out.
const FLAT_RADIUS := 9.0
const HILLS_FROM := 32.0

## The cliffs rise between these distances from the safehouse, in metres.
const CLIFF_FOOT := 50.0
const CLIFF_TOP := 64.0
const CLIFF_HEIGHT := 38.0
## How far the line of the cliffs swings in and out.
const CLIFF_SWING := 9.0
## The cliffs climb in this many big steps.
const LEDGES := 3.0

## The soil on top of the rock is this many metres thick. The cliffs are bare.
const DIRT_DEPTH := 4.0

const MAX_DISTANCE := 4.0

var _hills := FastNoiseLite.new()
var _swing := FastNoiseLite.new()
var _crags := FastNoiseLite.new()


func _init() -> void:
	_hills.seed = 11
	_hills.frequency = 0.018
	_swing.seed = 3
	_swing.frequency = 0.03
	_crags.seed = 8
	_crags.frequency = 0.07


func _get_used_channels_mask() -> int:
	return 1 << VoxelBuffer.CHANNEL_SDF


func _generate_block(buffer: VoxelBuffer, origin: Vector3i, _lod: int) -> void:
	var size := buffer.get_size()
	var heights: PackedFloat32Array = []
	var lowest := -HILL_HEIGHT
	var highest := CLIFF_HEIGHT + HILL_HEIGHT * 2.0
	# Only blocks that can touch the surface need the exact heights.
	if origin.y <= highest + MAX_DISTANCE and origin.y + size.y >= lowest - MAX_DISTANCE:
		for z in size.z:
			for x in size.x:
				heights.append(hill_height(origin.x + x, origin.z + z))
		var sorted := heights.duplicate()
		sorted.sort()
		lowest = sorted[0]
		highest = sorted[-1]
	if origin.y > highest + MAX_DISTANCE:
		buffer.fill_f(MAX_DISTANCE, VoxelBuffer.CHANNEL_SDF)
		return
	if origin.y + size.y < lowest - MAX_DISTANCE:
		buffer.fill_f(-MAX_DISTANCE, VoxelBuffer.CHANNEL_SDF)
		return
	for z in size.z:
		for x in size.x:
			var height := heights[z * size.x + x]
			for y in size.y:
				var distance := clampf(origin.y + y - height, -MAX_DISTANCE, MAX_DISTANCE)
				buffer.set_voxel_f(distance, x, y, z, VoxelBuffer.CHANNEL_SDF)


## Height of the natural surface.
func hill_height(x: float, z: float) -> float:
	var distance := Vector2(x, z).length()
	var rise := smoothstep(FLAT_RADIUS, HILLS_FROM, distance)
	if rise == 0.0:
		return 0.0
	var height := _hills.get_noise_2d(x, z) * HILL_HEIGHT * rise
	var climb := _climb(x, z)
	if climb > 0.0:
		# Steep walls with narrow ledges in between.
		var step := climb * LEDGES
		var ledges := (floorf(step) + smoothstep(0.15, 0.85, step - floorf(step))) / LEDGES
		height += lerpf(climb, ledges, 0.7) * CLIFF_HEIGHT
		height += _crags.get_noise_2d(x, z) * HILL_HEIGHT * minf(climb * 4.0, 1.0)
	return height


## Thickness of the soil. It ends where the cliffs begin.
func soil_depth(x: float, z: float) -> float:
	return DIRT_DEPTH * (1.0 - smoothstep(0.0, 0.12, _climb(x, z)))


## 0 on the valley floor, 1 on top of the cliffs.
func _climb(x: float, z: float) -> float:
	var distance := Vector2(x, z).length()
	if distance < CLIFF_FOOT - CLIFF_SWING:
		return 0.0
	distance += _swing.get_noise_2d(x, z) * CLIFF_SWING
	return clampf((distance - CLIFF_FOOT) / (CLIFF_TOP - CLIFF_FOOT), 0.0, 1.0)
