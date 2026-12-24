class_name Machine
extends StaticBody3D
## A 2x2x2 machine that stands on foundations.

const SIZE := Vector3i(2, 2, 2)
## power = what it feeds into (+) or draws from (-) the grid.
## holds = what it takes in and how much of it, makes = what comes out at the front.
## Costs and names are in items.gd.
const TYPES := {
	"smelter": {"power": 0, "holds": {"iron": 50, "coal": 10}, "makes": ["ingot"],
			"body": Color(0.36, 0.33, 0.30), "light": Color(1.0, 0.45, 0.12)},
	"generator": {"power": 10, "holds": {"coal": 20}, "makes": [],
			"body": Color(0.46, 0.27, 0.13), "light": Color(1.0, 0.6, 0.2)},
	"burner": {"power": 6, "holds": {}, "makes": [],
			"body": Color(0.36, 0.20, 0.42), "light": Color(0.85, 0.35, 1.0)},
	"turbine": {"power": -5, "holds": {}, "makes": [],
			"body": Color(0.22, 0.30, 0.42), "light": Color(0.4, 0.75, 1.0)},
	"filter": {"power": -3, "holds": {}, "makes": [],
			"body": Color(0.24, 0.36, 0.34), "light": Color(0.35, 1.0, 0.65)},
	"planter": {"power": 0, "holds": {"seed": 1}, "makes": ["potato"],
			"body": Color(0.34, 0.24, 0.16), "light": Color.WHITE},
	"drill": {"power": -2, "holds": {}, "makes": ["stone", "iron", "coal"],
			"body": Color(0.55, 0.42, 0.10), "light": Color(1.0, 0.85, 0.3)},
	"crate": {"power": 0, "holds": {}, "makes": ["stone", "iron", "coal", "wood", "ingot", "potato", "seed", "blossom"],
			"body": Color(0.38, 0.28, 0.18), "light": Color.WHITE},
}

## Generator: how long one coal burns.
const SECONDS_PER_COAL := 12.0
## Burner: cubic metres of poison it sucks in and burns per second, and how much it stores.
const BURNER_FLOW := 1.0
const BURNER_USE := 0.12
const BURNER_TANK := 20.0
## Smelter: seconds per ingot, and how much coal that takes.
const SECONDS_PER_INGOT := 2.0
const COAL_PER_INGOT := 0.1
## Planter: seconds until a harvest in full light, pieces per harvest, how many can wait
## in it, and the oxygen its leaves make per second. A player breathes 0.3.
const SECONDS_PER_HARVEST := 240.0
const HARVEST := 2.0
const MAX_HARVEST := 6.0
const LEAF_OXYGEN := 0.15
## Lamps it needs for full light, and how near they have to be, in metres.
const LAMPS_NEEDED := 2
const LAMP_REACH := 5.5
## Drill: seconds per piece.
const SECONDS_PER_ORE := 3.0
## Smelter and drill stop when this many finished pieces lie in them.
const MAX_OUTPUT := 50.0
## Crate: pieces that fit in altogether.
const CRATE_SIZE := 400.0
## Turbine: cubic metres of surface air per second, and how much of it is poison
## when the valley is full of it.
const TURBINE_FLOW := 4.0
const SURFACE_POISON := 0.35
## Filter: cubic metres of poison removed per second.
const FILTER_FLOW := 2.0


var type: String
var origin: Vector3i
## Quarter turns to the left. Without any, the front looks along +z.
var turns := 0
## Item -> pieces inside the machine.
var stock := {}
## Planter: lamps that shine on it.
var lamps := 0
## Burner: stored poison in cubic metres.
var gas := 0.0
## Drill: what lies below it.
var ore := "stone"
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
## Smelter, drill and planter: how far the current piece is, from 0 to 1.
var _progress := 0.0
var _plants: Array[Node3D] = []
var _light := OmniLight3D.new()
var _lamp_material := StandardMaterial3D.new()


static func create(machine_type: String, at: Vector3i, quarter_turns := 0) -> Machine:
	var machine := Machine.new()
	machine.type = machine_type
	machine.origin = at
	machine.turns = quarter_turns
	machine.position = Vector3(at) + Vector3(1, 0, 1)
	machine.rotation.y = quarter_turns * PI / 2.0
	machine._build()
	return machine


func amount(item: String) -> float:
	return stock.get(item, 0.0)


## How many pieces of an item still fit in.
func room_for(item: String) -> float:
	if type == "crate":
		var total := 0.0
		for id: String in stock:
			total += stock[id]
		return CRATE_SIZE - total
	return maxf(TYPES[type].holds.get(item, 0.0) - amount(item), 0.0)


func add(item: String, number: float) -> void:
	stock[item] = amount(item) + number


## An item that is ready to leave the machine, or "" if there is none.
func next_output() -> String:
	for item: String in TYPES[type].makes:
		if amount(item) >= 1.0:
			return item
	return ""


## Direction of the front, where finished items come out.
func front() -> Vector3i:
	return Vector3i((Basis(Vector3.UP, turns * PI / 2.0) * Vector3.BACK).round())


## The two floor cells in front of the machine.
func front_cells() -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for x in SIZE.x:
		for z in SIZE.z:
			var cell := origin + Vector3i(x, 0, z) + front()
			if cell.x < origin.x or cell.x >= origin.x + SIZE.x or cell.z < origin.z or cell.z >= origin.z + SIZE.z:
				result.append(cell)
	return result


func status() -> String:
	var text: String = Items.DATA[type].name
	match type:
		"generator":
			var lasts := amount("coal") * SECONDS_PER_COAL
			return "%s: %d von %d Kohle, reicht %d:%02d min · E nachfüllen" % [
					text, ceili(amount("coal")), TYPES[type].holds.coal, int(lasts) / 60, int(lasts) % 60]
		"planter":
			if amount("seed") < 1.0:
				return text + ": braucht einen Samen · E pflanzen"
			var trouble := "" if lamps >= LAMPS_NEEDED else ", Licht von %d der %d Lampen" % [lamps, LAMPS_NEEDED]
			return "%s: zu %d %% reif%s\n%d Kartoffeln fertig · E ernten" % [
					text, int(_progress * 100.0), trouble, int(amount("potato"))]
		"burner":
			return "%s: %d von %d m³ Gift gespeichert%s" % [text, ceili(gas), int(BURNER_TANK),
					"" if gas > 0.0 else ", braucht Gift im Raum"]
		"smelter":
			var state := "schmilzt" if powered else "voll" if amount("ingot") >= MAX_OUTPUT \
					else "braucht Eisenerz" if amount("iron") < 1.0 else "braucht Kohle"
			return "%s: %s\n%d Erz, %d Kohle, %d Barren fertig · E füllen und leeren" % [
					text, state, int(amount("iron")), ceili(amount("coal")), int(amount("ingot"))]
		"drill":
			return "%s: %s%s, %d fertig · E leeren" % [text, Items.DATA[ore].name,
					"" if powered else " (kein Strom)", int(amount(ore))]
		"crate":
			var inside := {}
			for item: String in stock:
				if stock[item] >= 1.0:
					inside[item] = stock[item]
			return "%s: %s" % [text, "leer" if inside.is_empty() else Items.cost_text(inside) + " · E leeren"]
		"turbine":
			if not has_intake:
				return text + ": braucht Rohre bis über die Oberfläche"
	return text + (" läuft" if powered else ": kein Strom")


## The cell where a turbine's first pipe goes.
func port() -> Vector3i:
	var stub := Basis(Vector3.UP, turns * PI / 2.0) * Vector3(-0.5, 0, -0.5)
	return origin + Vector3i((Vector3(1, 0, 1) + stub).floor()) + Vector3i(0, SIZE.y, 0)


## Does the machine's job. outside = share of poison where its air comes from.
func work(room: Air.Room, outside: float, delta: float) -> void:
	match type:
		"smelter":
			powered = amount("iron") >= 1.0 and amount("coal") > 0.0 and amount("ingot") < MAX_OUTPUT
			if powered and _finishes(delta / SECONDS_PER_INGOT):
				add("iron", -1.0)
				add("ingot", 1.0)
			if powered:
				stock.coal = maxf(stock.coal - COAL_PER_INGOT * delta / SECONDS_PER_INGOT, 0.0)
		"drill":
			if powered and amount(ore) < MAX_OUTPUT and _finishes(delta / SECONDS_PER_ORE):
				add(ore, 1.0)
		"turbine":
			if powered and room and has_intake and room.oxygen_share() < 0.95:
				room.add_oxygen(TURBINE_FLOW * delta)
				room.add_poison(TURBINE_FLOW * SURFACE_POISON * outside * delta)
		"planter":
			# Without light nothing grows, and poison stops it too.
			var light := float(mini(lamps, LAMPS_NEEDED)) / LAMPS_NEEDED
			if room and amount("seed") >= 1.0 and light > 0.0 and room.poison_share() < Player.MAX_POISON:
				room.add_oxygen(LEAF_OXYGEN * light * delta)
				if amount("potato") < MAX_HARVEST and _finishes(light * delta / SECONDS_PER_HARVEST):
					add("potato", HARVEST)
			for plant in _plants:
				plant.visible = amount("seed") >= 1.0
				plant.scale = Vector3.ONE * lerpf(0.35, 1.0, 1.0 if amount("potato") >= 1.0 else _progress)
		"burner":
			if room:
				var taken := minf(minf(BURNER_FLOW * delta, room.poison), BURNER_TANK - gas)
				room.add_poison(-taken)
				gas += taken
		"filter":
			if powered and room:
				room.add_poison(-FILTER_FLOW * delta)


func _finishes(step: float) -> bool:
	_progress += step
	if _progress < 1.0:
		return false
	_progress -= 1.0
	return true


func _process(delta: float) -> void:
	if powered:
		_rotor.rotate_object_local(Vector3.UP, delta * 5.0)


func _build() -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(SIZE) * 0.96
	if type == "planter":
		shape.shape.size.y = 0.9
	shape.position.y = shape.shape.size.y / 2.0 + 0.04
	add_child(shape)

	var body := _metal(TYPES[type].body)
	var dark := _metal(Color(0.12, 0.13, 0.14))
	_box(self, Vector3(1.9, 0.2, 1.9), Vector3(0, 0.1, 0), dark)
	var height := 0.45 if type == "planter" else 1.1
	_box(self, Vector3(1.6, height, 1.6), Vector3(0, 0.2 + height / 2.0, 0), body)
	for x in [-0.75, 0.75]:
		for z in [-0.75, 0.75]:
			_box(self, Vector3(0.16, height + 0.2, 0.16), Vector3(x, 0.2 + height / 2.0, z), dark)

	_rotor = Node3D.new()
	add_child(_rotor)
	match type:
		"planter":
			_box(self, Vector3(1.45, 0.06, 1.45), Vector3(0, 0.66, 0), _metal(Color(0.13, 0.09, 0.06)))
			for x: float in [-0.4, 0.4]:
				for z: float in [-0.4, 0.4]:
					var plant := WildPlant.potato_model()
					plant.position = Vector3(x, 0.68, z)
					plant.rotation.y = x * 5.0 + z * 3.0
					add_child(plant)
					_plants.append(plant)
		"smelter":
			_cylinder(self, 0.34, 0.7, Vector3(-0.35, 1.6, -0.35), dark)
			_box(self, Vector3(1.0, 0.5, 0.1), Vector3(0, 0.75, 0.8), dark)
			_box(self, Vector3(0.8, 0.3, 0.1), Vector3(0, 0.75, 0.83), _lamp_material)
		"crate":
			for y: float in [0.45, 0.9]:
				_box(self, Vector3(1.66, 0.1, 1.66), Vector3(0, y, 0), dark)
			_box(self, Vector3(1.75, 0.14, 1.75), Vector3(0, 1.36, 0), body)
		"drill":
			# A tower with the bit turning in the middle.
			for x in [-0.6, 0.6]:
				for z in [-0.6, 0.6]:
					_box(self, Vector3(0.12, 0.7, 0.12), Vector3(x, 1.6, z), dark)
			_box(self, Vector3(1.4, 0.12, 1.4), Vector3(0, 1.9, 0), dark)
			_rotor.position = Vector3(0, 1.6, 0)
			_cylinder(_rotor, 0.12, 0.6, Vector3.ZERO, dark)
			_add_blades(0.7)
		"filter":
			_rotor.position = Vector3(0, 1.45, 0)
			_cylinder(self, 0.72, 0.18, Vector3(0, 1.36, 0), dark)
			_add_blades(1.2)
		_:
			_rotor.position = Vector3(0, 0.75, 0.88)
			_rotor.rotation.x = PI / 2.0
			_add_blades(1.2)
			if type == "turbine":
				# The stub for the air pipe, see port().
				_cylinder(self, Pipe.RADIUS * 1.25, 0.72, Vector3(-0.5, 1.6, -0.5), dark)
			else:
				_cylinder(self, 0.16, 0.8, Vector3(0.45, 1.55, -0.45), dark)
	if not TYPES[type].makes.is_empty():
		# The orange chute shows where items come out.
		_box(self, Vector3(1.3, 0.1, 0.2), Vector3(0, 0.36, 0.9), _metal(Color(0.85, 0.42, 0.08)))

	var color: Color = TYPES[type].light
	_lamp_material.albedo_color = color.darkened(0.6)
	_lamp_material.emission_enabled = true
	_lamp_material.emission = color
	if type != "crate" and type != "planter":
		_box(self, Vector3(0.3, 0.14, 0.06), Vector3(-0.5, 1.12, 0.82), _lamp_material)
	_light.light_color = color
	_light.omni_range = 7.0
	_light.position = Vector3(0, 1.7, 1.2)
	_light.light_energy = 0.0
	_lamp_material.emission_energy_multiplier = 0.0
	add_child(_light)


func _add_blades(length: float) -> void:
	var blade := _metal(Color(0.62, 0.64, 0.62))
	for i in 3:
		var arm := _box(_rotor, Vector3(length, 0.06, 0.18), Vector3.ZERO, blade)
		arm.rotation.y = i * PI / 3.0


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
