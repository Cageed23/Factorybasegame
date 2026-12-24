class_name Forest
extends StaticBody3D
## The trees around the safehouse. Each tree is one collision shape of this body
## and one instance in the meshes, all with the same number.

const RADIUS := 95.0
## No trees where the ground rises more than this over two metres.
const MAX_SLOPE := 1.6
const CLEARING := 9.0
## Average distance between trees, and how many of the possible places are used.
const SPACING := 5.0
const DENSITY := 0.8
const DEAD_SHARE := 0.3
const WOOD_PER_TREE := 8.0
const SECONDS_TO_CHOP := 3.0

var _trunks := MultiMeshInstance3D.new()
var _crowns := MultiMeshInstance3D.new()


func plant(generator: WorldGenerator) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var places: Array[Transform3D] = []
	var steps := int(RADIUS / SPACING)
	for gz in range(-steps, steps + 1):
		for gx in range(-steps, steps + 1):
			var x := (gx + rng.randf_range(-0.45, 0.45)) * SPACING
			var z := (gz + rng.randf_range(-0.45, 0.45)) * SPACING
			var distance := Vector2(x, z).length()
			if rng.randf() > DENSITY or distance < CLEARING or distance > RADIUS:
				continue
			if absf(generator.hill_height(x + 1.0, z) - generator.hill_height(x - 1.0, z)) > MAX_SLOPE \
					or absf(generator.hill_height(x, z + 1.0) - generator.hill_height(x, z - 1.0)) > MAX_SLOPE:
				continue
			var size := rng.randf_range(0.75, 1.35)
			var turned := Basis(Vector3.UP, rng.randf() * TAU) \
					* Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05))
			places.append(Transform3D(turned.scaled(Vector3.ONE * size),
					Vector3(x, generator.hill_height(x, z) - 0.2, z)))

	_fill(_trunks, _trunk_mesh(), places.size())
	_fill(_crowns, _crown_mesh(), places.size())
	for i in places.size():
		_trunks.multimesh.set_instance_transform(i, places[i])
		_trunks.multimesh.set_instance_color(i, Color.WHITE.darkened(rng.randf() * 0.4))
		var is_dead := rng.randf() < DEAD_SHARE
		_crowns.multimesh.set_instance_transform(i, _hidden(places[i]) if is_dead else places[i])
		_crowns.multimesh.set_instance_color(i,
				Color(0.055, 0.085, 0.045).lerp(Color(0.12, 0.11, 0.05), rng.randf()))
		var shape := CollisionShape3D.new()
		shape.shape = CylinderShape3D.new()
		shape.shape.radius = 0.24 * places[i].basis.get_scale().x
		shape.shape.height = 8.0
		shape.position = places[i].origin + Vector3.UP * 4.0
		add_child(shape)


## Removes a tree. The number is the shape index of a ray hit.
func chop(number: int) -> void:
	var shape: CollisionShape3D = shape_owner_get_owner(shape_find_owner(number))
	shape.set_deferred("disabled", true)
	for mesh in [_trunks, _crowns]:
		mesh.multimesh.set_instance_transform(
				number, _hidden(mesh.multimesh.get_instance_transform(number)))


static func _hidden(place: Transform3D) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), place.origin + Vector3.DOWN * 5.0)


func _fill(node: MultiMeshInstance3D, mesh: Mesh, count: int) -> void:
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = count
	add_child(node)


static func _trunk_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	_add_cone(tool, 0.26, 0.05, 9.0, Vector3(0, 4.5, 0), Vector3.ZERO)
	# Bare branches, visible on dead trees.
	for i in 9:
		var turn := i * 2.4
		var tilt := Vector3(1.15, turn, 0)
		var out := Basis.from_euler(tilt) * Vector3.UP
		_add_cone(tool, 0.05, 0.01, 1.8 - i * 0.12, Vector3(0, 2.8 + i * 0.6, 0) + out * 0.8, tilt)
	return _finish(tool, Color(0.21, 0.17, 0.14))


static func _crown_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	for i in 6:
		_add_cone(tool, 2.0 - i * 0.3, 0.12, 2.1 - i * 0.12, Vector3(0, 3.0 + i * 1.15, 0),
				Vector3(0.05 * sin(i * 2.0), i * 0.7, 0.05 * cos(i * 3.0)))
	return _finish(tool, Color.WHITE)


static func _add_cone(tool: SurfaceTool, bottom: float, top: float, height: float,
		at: Vector3, tilt: Vector3) -> void:
	var cone := CylinderMesh.new()
	cone.bottom_radius = bottom
	cone.top_radius = top
	cone.height = height
	cone.radial_segments = 9
	cone.rings = 1
	tool.append_from(cone, 0, Transform3D(Basis.from_euler(tilt), at))


static func _finish(tool: SurfaceTool, color: Color) -> Mesh:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	var mesh := tool.commit()
	mesh.surface_set_material(0, material)
	return mesh
