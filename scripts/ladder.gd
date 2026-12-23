class_name Ladder
extends StaticBody3D
## One metre of ladder on a wall. The player passes through it and can climb.

const COST := {"wood": 1}
const LENGTH := 1.0
## Physics layer 2: rays hit it, but the player doesn't bump into it.
const LAYER := 2


## The ladder's front looks along the wall's normal.
static func create(at: Vector3, normal: Vector3) -> Ladder:
	var ladder := Ladder.new()
	ladder.position = at
	ladder.rotation.y = atan2(normal.x, normal.z)
	ladder.collision_layer = LAYER
	ladder.collision_mask = 0
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.45, 0.33, 0.2)
	for x: float in [-0.25, 0.25]:
		ladder._bar(Vector3(0.06, LENGTH, 0.06), Vector3(x, LENGTH / 2.0, 0), material)
	for i in 3:
		ladder._bar(Vector3(0.5, 0.045, 0.045), Vector3(0, (i + 0.5) / 3.0, 0), material)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.6, LENGTH, 0.12)
	shape.position.y = LENGTH / 2.0
	ladder.add_child(shape)
	return ladder


func _bar(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.mesh.material = material
	mesh.position = at
	add_child(mesh)
