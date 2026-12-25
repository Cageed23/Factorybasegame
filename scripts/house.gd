class_name House
extends Node3D
## The safehouse: a small cabin in the forest. Its floor has a hatch with bare
## earth, the way down. The old walls let the poison in slowly.

## Inside measures: half the width and length, and the height.
const HALF := 3.5
const HEIGHT := 3.0
const FLOOR := 0.12
const ROOF_TOP := 5.6
## Half the width of the hatch.
const HATCH := 1.3
const START := Vector3(2.3, FLOOR + 0.05, 2.0)

const WALL := 0.2

var door := Door.new()

var _wood := _planks(Color(0.34, 0.24, 0.16))
var _dark_wood := _planks(Color(0.20, 0.14, 0.10))


## All grid points inside the cabin.
static func cells() -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for x in range(-int(HALF), int(HALF) + 1):
		for y in range(1, int(HEIGHT) + 1):
			for z in range(-int(HALF), int(HALF) + 1):
				result.append(Vector3i(x, y, z))
	return result


static func contains(point: Vector3) -> bool:
	return absf(point.x) < HALF and absf(point.z) < HALF and point.y > 0.0 and point.y < HEIGHT


func _ready() -> void:
	_build_shell()
	_build_furniture()

	door.position = Vector3(-0.5, FLOOR, HALF + WALL / 2.0)
	door.build(_dark_wood)
	add_child(door)

	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 2.2
	lamp.omni_range = 9.0
	# The floor keeps the light out of the caves below.
	lamp.shadow_enabled = true
	lamp.position = Vector3(0, HEIGHT - 0.5, 0)
	add_child(lamp)
	var bulb := StandardMaterial3D.new()
	bulb.emission_enabled = true
	bulb.emission = lamp.light_color
	bulb.emission_energy_multiplier = 2.0
	_box(Vector3(0.18, 0.18, 0.18), lamp.position, bulb, false)


func _build_shell() -> void:
	var outer := HALF + WALL
	var middle := HALF + WALL / 2.0
	# Floor planks around the hatch.
	var side := (outer - HATCH) / 2.0
	for direction: float in [-1.0, 1.0]:
		_box(Vector3(outer * 2.0, 0.4, side * 2.0),
				Vector3(0, FLOOR - 0.2, direction * (HATCH + side)), _wood)
		_box(Vector3(side * 2.0, 0.4, HATCH * 2.0),
				Vector3(direction * (HATCH + side), FLOOR - 0.2, 0), _wood)
		# Side walls with a window each.
		_box(Vector3(WALL, 1.1, HALF * 2.0), Vector3(direction * middle, 0.55, 0), _wood)
		_box(Vector3(WALL, 0.9, HALF * 2.0), Vector3(direction * middle, 2.55, 0), _wood)
		for end: float in [-1.0, 1.0]:
			_box(Vector3(WALL, 1.0, 2.5), Vector3(direction * middle, 1.6, end * 2.25), _wood)
		_box(Vector3(WALL * 0.3, 1.0, 2.0), Vector3(direction * middle, 1.6, 0), _glass())
		_box(Vector3(WALL * 1.2, 1.0, 0.07), Vector3(direction * middle, 1.6, 0), _dark_wood, false)
		# Front wall left and right of the door.
		_box(Vector3(outer - 0.5, HEIGHT, WALL),
				Vector3(direction * (0.5 + (outer - 0.5) / 2.0), HEIGHT / 2.0, middle), _wood)
	_box(Vector3(1.0, HEIGHT - 2.2, WALL), Vector3(0, 2.2 + (HEIGHT - 2.2) / 2.0, middle), _wood)
	_box(Vector3(outer * 2.0, HEIGHT, WALL), Vector3(0, HEIGHT / 2.0, -middle), _wood)
	_box(Vector3(outer * 2.0, 0.15, outer * 2.0), Vector3(0, HEIGHT + 0.07, 0), _dark_wood)
	# Raised rim of the hatch, only for looks.
	for direction: float in [-1.0, 1.0]:
		_box(Vector3(HATCH * 2.0 + 0.2, 0.06, 0.1),
				Vector3(0, FLOOR + 0.02, direction * (HATCH + 0.05)), _dark_wood, false)
		_box(Vector3(0.1, 0.06, HATCH * 2.0),
				Vector3(direction * (HATCH + 0.05), FLOOR + 0.02, 0), _dark_wood, false)
	var roof := MeshInstance3D.new()
	roof.mesh = PrismMesh.new()
	roof.mesh.size = Vector3(outer * 2.0 + 1.0, ROOF_TOP - HEIGHT - 0.15, outer * 2.0 + 1.0)
	roof.mesh.material = _dark_wood
	roof.position.y = (HEIGHT + 0.15 + ROOF_TOP) / 2.0
	add_child(roof)


func _build_furniture() -> void:
	# Table, bed and shelf along the walls.
	_box(Vector3(1.5, 0.08, 0.8), Vector3(-2.6, 0.95, -2.9), _dark_wood)
	for x: float in [-3.25, -1.95]:
		_box(Vector3(0.08, 0.83, 0.7), Vector3(x, 0.53, -2.9), _dark_wood, false)
	_box(Vector3(1.0, 0.35, 2.1), Vector3(-2.9, 0.3, 2.3), _dark_wood)
	var blanket := StandardMaterial3D.new()
	blanket.albedo_color = Color(0.32, 0.36, 0.30)
	_box(Vector3(0.95, 0.16, 2.0), Vector3(-2.9, 0.55, 2.3), blanket, false)
	for y: float in [0.6, 1.2, 1.8]:
		_box(Vector3(1.8, 0.06, 0.4), Vector3(2.3, y, -3.25), _dark_wood)
	for x: float in [1.45, 3.15]:
		_box(Vector3(0.06, 1.9, 0.4), Vector3(x, 1.0, -3.25), _dark_wood, false)


func _box(size: Vector3, at: Vector3, material: Material, solid := true) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.mesh.material = material
	mesh.position = at
	add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		body.add_child(shape)
		body.position = at
		add_child(body)


static func _glass() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.7, 0.85, 0.75, 0.16)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.1
	return material


## Wood grain: noise stretched along one axis.
static func _planks(color: Color) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var image := noise.get_seamless_image(256, 256)
	image.resize(256, 32)
	image.resize(256, 256)
	image.adjust_bcs(1.3, 0.6, 1.0)
	for board in 4:
		image.fill_rect(Rect2i(0, board * 64, 256, 2), Color(0.25, 0.25, 0.25))
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_color = color.lightened(0.15)
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.12, 1.1, 0.12)
	material.roughness = 0.9
	return material


## Opens with E and closes by itself, because every open second lets poison in.
class Door:
	extends StaticBody3D

	const OPEN_SECONDS := 3.0
	const SIZE := Vector3(1.0, 2.08, 0.08)

	var time_left := 0.0

	func build(material: Material) -> void:
		var middle := Vector3(SIZE.x / 2.0, SIZE.y / 2.0, 0)
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		mesh.mesh.size = SIZE
		mesh.mesh.material = material
		mesh.position = middle
		add_child(mesh)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = SIZE
		shape.position = middle
		add_child(shape)

	func is_open() -> bool:
		return time_left > 0.0

	func open() -> void:
		time_left = OPEN_SECONDS

	func _physics_process(delta: float) -> void:
		time_left = maxf(time_left - delta, 0.0)
		# It swings outwards, so it never pushes someone against a wall.
		rotation.y = move_toward(rotation.y, -1.9 if is_open() else 0.0, delta * 5.0)
