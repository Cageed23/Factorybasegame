class_name PoisonCloud
extends MultiMeshInstance3D
## The poison outside. At first the cliffs keep it out of the valley. Then it
## pours over them and creeps from all sides towards the safehouse.

## Seconds from the start of the game until the poison comes over the cliffs.
const DELAY := 600.0
## Seconds it then takes to fill the whole valley.
const INFLOW := 240.0
## Distance of the front from the safehouse at the beginning, in metres.
const START_RADIUS := 86.0
## The front is not sharp: the poison thickens over twice this many metres.
const EDGE := 12.0

const PUFFS := 260
const PUFF_SIZE := 17.0
## The visible cloud reaches this far behind the front.
const PUFF_DEPTH := 26.0

## Seconds since the start of the game.
var time := 0.0

var _generator: WorldGenerator
var _puffs: Array[Vector3] = []
var _material := ShaderMaterial.new()


func _init(generator: WorldGenerator) -> void:
	_generator = generator


func seconds_left() -> float:
	return maxf(DELAY - time, 0.0)


## How much of the valley is filled, from 0 to 1.
func progress() -> float:
	return clampf((time - DELAY) / INFLOW, 0.0, 1.0)


## Distance between the safehouse and the front, in metres.
func front() -> float:
	return lerpf(START_RADIUS, -EDGE, progress())


## Share of poison in the open air at a point, from 0 to 1.
func share_at(point: Vector3) -> float:
	return smoothstep(front() - EDGE, front() + EDGE, Vector2(point.x, point.z).length())


## Jumps to the next stage, for testing: the poison arrives, then it has filled the valley.
func skip() -> void:
	time = DELAY if time < DELAY else DELAY + INFLOW


func _ready() -> void:
	_material.shader = load("res://shaders/poison.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * PUFF_SIZE
	quad.material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = PUFFS
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-130, -20, -130), Vector3(260, 90, 260))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for i in PUFFS:
		# x = direction, y = height above the ground, z = distance behind the front.
		_puffs.append(Vector3(TAU * i / PUFFS, rng.randf_range(0.0, 5.0), rng.randf() * PUFF_DEPTH))
		multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))


func _process(_delta: float) -> void:
	var radius := front()
	# Close to the house the fog takes over, see main.gd.
	visible = radius > 0.0
	_material.set_shader_parameter("strength", smoothstep(0.0, 25.0, radius))
	for i in PUFFS:
		var puff := _puffs[i]
		var out := radius + puff.z
		var x := cos(puff.x) * out
		var z := sin(puff.x) * out
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY,
				Vector3(x, _generator.hill_height(x, z) + puff.y, z)))
