class_name Machine
extends StaticBody3D
## A 2x2x2 machine that stands on foundations.

const SIZE := Vector3i(2, 2, 2)
const TYPES := {
	"generator": {"name": "Generator", "cost": {"iron": 10, "coal": 6}},
	"filter": {"name": "Luftfilter", "cost": {"iron": 12}},
}

var type: String
var origin: Vector3i
var powered := false:
	set(value):
		powered = value
		_light.light_energy = 1.6 if value else 0.0
		_lamp_material.emission_energy_multiplier = 3.0 if value else 0.0

var _rotor: Node3D
var _light := OmniLight3D.new()
var _lamp_material := StandardMaterial3D.new()


static func create(machine_type: String, at: Vector3i) -> Machine:
	var machine := Machine.new()
	machine.type = machine_type
	machine.origin = at
	machine.position = Vector3(at) + Vector3(1, 0, 1)
	machine._build()
	return machine


func _process(delta: float) -> void:
	if powered:
		_rotor.rotate_object_local(Vector3.UP, delta * 5.0)


func _build() -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(SIZE) * 0.96
	shape.position.y = 1.0
	add_child(shape)

	var is_filter := type == "filter"
	var body := _metal(Color(0.24, 0.36, 0.34) if is_filter else Color(0.46, 0.27, 0.13))
	var dark := _metal(Color(0.12, 0.13, 0.14))
	_box(self, Vector3(1.9, 0.2, 1.9), Vector3(0, 0.1, 0), dark)
	_box(self, Vector3(1.6, 1.1, 1.6), Vector3(0, 0.75, 0), body)
	for x in [-0.75, 0.75]:
		for z in [-0.75, 0.75]:
			_box(self, Vector3(0.16, 1.3, 0.16), Vector3(x, 0.75, z), dark)

	# The filter has a fan on top, the generator a flywheel on its front.
	_rotor = Node3D.new()
	add_child(_rotor)
	if is_filter:
		_rotor.position = Vector3(0, 1.45, 0)
		_cylinder(self, 0.72, 0.18, Vector3(0, 1.36, 0), dark)
	else:
		_rotor.position = Vector3(0, 0.75, 0.88)
		_rotor.rotation.x = PI / 2.0
		_cylinder(self, 0.16, 0.8, Vector3(0.45, 1.55, -0.45), dark)
	var blade := _metal(Color(0.62, 0.64, 0.62))
	for i in 3:
		var arm := _box(_rotor, Vector3(1.2, 0.06, 0.18), Vector3.ZERO, blade)
		arm.rotation.y = i * PI / 3.0

	var color := Color(0.35, 1.0, 0.65) if is_filter else Color(1.0, 0.6, 0.2)
	_lamp_material.albedo_color = color.darkened(0.6)
	_lamp_material.emission_enabled = true
	_lamp_material.emission = color
	_box(self, Vector3(0.3, 0.14, 0.06), Vector3(-0.5, 1.12, 0.82), _lamp_material)
	_light.light_color = color
	_light.omni_range = 7.0
	_light.position = Vector3(0, 1.7, 1.2)
	add_child(_light)
	powered = false


static func _metal(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.3
	material.roughness = 0.6
	return material


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, at, material)


static func _cylinder(parent: Node3D, radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return _mesh(parent, mesh, at, material)


static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance
