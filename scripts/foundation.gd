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
	var texture := NoiseTexture2D.new()
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.80, 0.79, 0.77))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	texture.color_ramp = ramp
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
