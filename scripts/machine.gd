class_name Machine
extends StaticBody3D
## A 2x2x2 machine that stands on foundations.

const SIZE := Vector3i(2, 2, 2)
## power = what it feeds into (+) or draws from (-) the grid.
const TYPES := {
	"generator": {"name": "Generator", "cost": {"iron": 10, "coal": 6}, "power": 10,
			"body": Color(0.46, 0.27, 0.13), "light": Color(1.0, 0.6, 0.2)},
	"turbine": {"name": "Luftturbine", "cost": {"iron": 14}, "power": -5,
			"body": Color(0.22, 0.30, 0.42), "light": Color(0.4, 0.75, 1.0)},
	"filter": {"name": "Luftfilter", "cost": {"iron": 12}, "power": -3,
			"body": Color(0.24, 0.36, 0.34), "light": Color(0.35, 1.0, 0.65)},
}

## Generator: coal that fits in, and how long one coal burns.
const MAX_FUEL := 20.0
const SECONDS_PER_COAL := 12.0
## Turbine: cubic metres of surface air per second, and how much of it is poison.
const TURBINE_FLOW := 4.0
const SURFACE_POISON := 0.35
## Filter: cubic metres of poison removed per second.
const FILTER_FLOW := 2.0


var type: String
var origin: Vector3i
## Coal in the generator.
var fuel := 0.0
## Turbine: true if pipes lead from its stub to the surface.
var has_intake := false
var powered := false:
	set(value):
		if value == powered:
			return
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
	machine.fuel = TYPES[machine_type].cost.get("coal", 0.0)
	machine._build()
	return machine


## What you get back when you take the machine down: the metal and unburnt coal.
func refund() -> Dictionary:
	var items: Dictionary = TYPES[type].cost.duplicate()
	if items.has("coal"):
		items.coal = fuel
	return items


func status() -> String:
	var text: String = TYPES[type].name
	if type == "generator":
		return "%s: %d von %d Kohle · E nachfüllen" % [text, ceili(fuel), int(MAX_FUEL)]
	if type == "turbine" and not has_intake:
		return text + ": braucht Rohre bis über die Oberfläche"
	return text + (" läuft" if powered else ": kein Strom")


## The cell where a turbine's first pipe goes.
func port() -> Vector3i:
	return origin + Vector3i(0, SIZE.y, 0)


## Moves air while the machine has power.
func work(room: Air.Room, delta: float) -> void:
	if not powered or room == null:
		return
	if type == "turbine" and has_intake and room.oxygen_share() < 0.95:
		room.add_oxygen(TURBINE_FLOW * delta)
		room.add_poison(TURBINE_FLOW * SURFACE_POISON * delta)
	elif type == "filter":
		room.add_poison(-FILTER_FLOW * delta)


func _process(delta: float) -> void:
	if powered:
		_rotor.rotate_object_local(Vector3.UP, delta * 5.0)


func _build() -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(SIZE) * 0.96
	shape.position.y = 1.0
	add_child(shape)

	var body := _metal(TYPES[type].body)
	var dark := _metal(Color(0.12, 0.13, 0.14))
	_box(self, Vector3(1.9, 0.2, 1.9), Vector3(0, 0.1, 0), dark)
	_box(self, Vector3(1.6, 1.1, 1.6), Vector3(0, 0.75, 0), body)
	for x in [-0.75, 0.75]:
		for z in [-0.75, 0.75]:
			_box(self, Vector3(0.16, 1.3, 0.16), Vector3(x, 0.75, z), dark)

	# The filter has its fan on top, the others on their front.
	_rotor = Node3D.new()
	add_child(_rotor)
	if type == "filter":
		_rotor.position = Vector3(0, 1.45, 0)
		_cylinder(self, 0.72, 0.18, Vector3(0, 1.36, 0), dark)
	else:
		_rotor.position = Vector3(0, 0.75, 0.88)
		_rotor.rotation.x = PI / 2.0
		if type == "turbine":
			# The stub for the air pipe, see port().
			_cylinder(self, Pipe.RADIUS * 1.25, 0.72, Vector3(-0.5, 1.6, -0.5), dark)
		else:
			_cylinder(self, 0.16, 0.8, Vector3(0.45, 1.55, -0.45), dark)
	var blade := _metal(Color(0.62, 0.64, 0.62))
	for i in 3:
		var arm := _box(_rotor, Vector3(1.2, 0.06, 0.18), Vector3.ZERO, blade)
		arm.rotation.y = i * PI / 3.0

	var color: Color = TYPES[type].light
	_lamp_material.albedo_color = color.darkened(0.6)
	_lamp_material.emission_enabled = true
	_lamp_material.emission = color
	_box(self, Vector3(0.3, 0.14, 0.06), Vector3(-0.5, 1.12, 0.82), _lamp_material)
	_light.light_color = color
	_light.omni_range = 7.0
	_light.position = Vector3(0, 1.7, 1.2)
	_light.light_energy = 0.0
	_lamp_material.emission_energy_multiplier = 0.0
	add_child(_light)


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
