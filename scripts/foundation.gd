class_name Foundation
extends StaticBody3D
## A one by one metre floor plate. Its body reaches into the ground to hide bumps.

const DEPTH := 1.0
## The plate lies slightly above its grid height, so rock never pokes through.
const TOP := 0.1

var cell: Vector3i

static var _plate: BoxMesh
static var _shape: BoxShape3D


static func create(at: Vector3i) -> Foundation:
	if _plate == null:
		_create_shared()
	var foundation := Foundation.new()
	foundation.cell = at
	foundation.position = Vector3(at) + Vector3(0.5, TOP - DEPTH / 2.0, 0.5)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _plate
	foundation.add_child(mesh)
	var collision := CollisionShape3D.new()
	collision.shape = _shape
	foundation.add_child(collision)
	return foundation


static func _create_shared() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	noise.fractal_octaves = 5
	var image := noise.get_seamless_image(256, 256)
	# Keep only a hint of the pattern, so that the plates stay light.
	image.adjust_bcs(1.35, 0.25, 1.0)
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.62, 0.65, 0.67)
	material.albedo_texture = texture
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.37
	material.metallic = 0.2
	material.roughness = 0.6
	_plate = BoxMesh.new()
	_plate.size = Vector3(0.97, DEPTH, 0.97)
	_plate.material = material
	_shape = BoxShape3D.new()
	_shape.size = Vector3(1.0, DEPTH, 1.0)
