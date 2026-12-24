class_name Ground
## What the ground is made of: materials, ore veins and the look of the rock.

const STONE := "stone"
const DIRT := "dirt"
const IRON := "iron"
const COAL := "coal"
const CONCRETE := "concrete"
const HARD := "hard"

## seconds = time per strike, drop = item that lands in the inventory.
const DATA := {
	STONE: {"name": "Gestein", "seconds": 1.3, "drop": "stone", "color": Color(0.45, 0.41, 0.37)},
	DIRT: {"name": "Walderde", "seconds": 0.7, "drop": "", "color": Color(0.27, 0.20, 0.13)},
	IRON: {"name": "Eisenerz", "seconds": 2.0, "drop": "iron", "color": Color(0.62, 0.27, 0.11)},
	CONCRETE: {"name": "Spritzbeton", "seconds": 1.0, "drop": "stone", "color": Color(0.46, 0.48, 0.49)},
	HARD: {"name": "Urgestein (nicht abbaubar)", "seconds": 0.0, "drop": "", "color": Color(0.17, 0.20, 0.25)},
	COAL: {"name": "Kohle", "seconds": 1.5, "drop": "coal", "color": Color(0.05, 0.05, 0.06)},
}

## Share of the rock that is ore, from 0 (none) to 1 (everything).
const IRON_SHARE := 0.10
const COAL_SHARE := 0.08
## Share of the rock that can never be dug. You have to plan around it.
const HARD_SHARE := 0.22

## The vein pattern is a cube of this many metres that repeats.
const VEIN_SIZE := 64
## The shader knows the height of the surface and the soil in a square of this many metres.
const MAP_SIZE := 512

static var _rock: ImageTexture
static var _rock_normal: ImageTexture
static var _surface: ImageTexture

var _generator: WorldGenerator
var _iron := VeinField.new(34, IRON_SHARE, 0.06)
var _coal := VeinField.new(29, COAL_SHARE, 0.06)
var _hard := VeinField.new(36, HARD_SHARE, 0.05)


func _init(generator: WorldGenerator) -> void:
	_generator = generator


## Material of untouched ground. The same rules are in shaders/rock.gdshader, so what you see is what you dig.
func material_at(point: Vector3) -> String:
	if point.y > _generator.hill_height(point.x, point.z) - _generator.soil_depth(point.x, point.z):
		return DIRT
	if _hard.has(point):
		return HARD
	if _iron.has(point):
		return IRON
	if _coal.has(point):
		return COAL
	return STONE


func vein(id: String) -> VeinField:
	return _iron if id == IRON else _coal


func create_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/rock.gdshader")
	if _rock == null:
		_create_rock_textures()
		_create_surface_map()
	material.set_shader_parameter("rock", _rock)
	material.set_shader_parameter("rock_normal", _rock_normal)
	material.set_shader_parameter("iron_veins", _iron.texture)
	material.set_shader_parameter("coal_veins", _coal.texture)
	material.set_shader_parameter("hard_veins", _hard.texture)
	material.set_shader_parameter("hard_threshold", _hard.threshold)
	material.set_shader_parameter("surface_map", _surface)
	material.set_shader_parameter("map_size", float(MAP_SIZE))
	material.set_shader_parameter("iron_threshold", _iron.threshold)
	material.set_shader_parameter("coal_threshold", _coal.threshold)
	material.set_shader_parameter("vein_size", float(VEIN_SIZE))
	for id: String in DATA:
		material.set_shader_parameter(id + "_color", DATA[id].color)
	return material


## Draws the rock structure once. It is kept, so restarting the game is quick.
static func _create_rock_textures() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	noise.frequency = 0.012
	noise.fractal_octaves = 6
	noise.fractal_gain = 0.55
	# Bends the cells, so that they look like broken rock instead of bubbles.
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 40.0
	noise.domain_warp_frequency = 0.01
	var image := noise.get_seamless_image(1024, 1024)
	var normals: Image = image.duplicate()
	normals.convert(Image.FORMAT_RGBA8)
	normals.bump_map_to_normal_map(14.0)
	image.generate_mipmaps()
	normals.generate_mipmaps()
	_rock = ImageTexture.create_from_image(image)
	_rock_normal = ImageTexture.create_from_image(normals)


func _create_surface_map() -> void:
	var image := Image.create(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RGF)
	for y in MAP_SIZE:
		for x in MAP_SIZE:
			var east := x + 0.5 - MAP_SIZE / 2.0
			var south := y + 0.5 - MAP_SIZE / 2.0
			image.set_pixel(x, y, Color(
					_generator.hill_height(east, south), _generator.soil_depth(east, south), 0))
	_surface = ImageTexture.create_from_image(image)


## A repeating cube of noise. Values above the threshold are ore.
class VeinField:
	var texture := ImageTexture3D.new()
	var threshold: float
	var _values: PackedByteArray

	func _init(vein_seed: int, share: float, frequency: float) -> void:
		var noise := FastNoiseLite.new()
		noise.seed = vein_seed
		noise.frequency = frequency
		noise.fractal_octaves = 2
		var images := noise.get_seamless_image_3d(VEIN_SIZE, VEIN_SIZE, VEIN_SIZE)
		texture.create(Image.FORMAT_L8, VEIN_SIZE, VEIN_SIZE, VEIN_SIZE, false, images)
		for image in images:
			_values.append_array(image.get_data())
		threshold = _threshold_for(share)

	func has(point: Vector3) -> bool:
		return _sample(point) > threshold

	## True well inside a vein. Quick, because it looks at one value only.
	func is_rich(cell: Vector3i) -> bool:
		return _value(cell) / 255.0 > threshold + 0.03

	## Blends the eight nearest values, exactly like the graphics card does.
	func _sample(point: Vector3) -> float:
		var shifted := point - Vector3.ONE * 0.5
		var corner := Vector3i(shifted.floor())
		var t := shifted - Vector3(corner)
		var sum := 0.0
		for i in 8:
			var offset := Vector3i(i & 1, (i >> 1) & 1, (i >> 2) & 1)
			var weight := (t.x if offset.x else 1.0 - t.x) \
					* (t.y if offset.y else 1.0 - t.y) \
					* (t.z if offset.z else 1.0 - t.z)
			sum += weight * _value(corner + offset)
		return sum / 255.0

	func _value(cell: Vector3i) -> int:
		return _values[posmod(cell.x, VEIN_SIZE)
				+ posmod(cell.y, VEIN_SIZE) * VEIN_SIZE
				+ posmod(cell.z, VEIN_SIZE) * VEIN_SIZE * VEIN_SIZE]

	func _threshold_for(share: float) -> float:
		var sorted := _values.duplicate()
		sorted.sort()
		return sorted[clampi(int(sorted.size() * (1.0 - share)), 0, sorted.size() - 1)] / 255.0
