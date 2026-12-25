class_name WildPlant
extends StaticBody3D
## Something in the valley that is worth a trip: potatoes for food and seeds, glowing
## flowers that only grow where the poison is, and lost backpacks with batteries.
## Picked plants grow back, an empty backpack is gone.

## count = how many there are, from/to = distance from the safehouse in metres,
## spacing = distance to the next plant, gives = what one plant yields, needs_poison = grows only after the poison came,
## regrows = seconds until it can be picked again.
const KINDS := {
	"potato": {"name": "Wildkartoffel", "count": 18, "from": 12.0, "to": 54.0, "spacing": 6.0,
			"gives": {"potato": 2, "seed": 1}, "needs_poison": false, "regrows": 600.0},
	"blossom": {"name": "Giftblüte", "count": 22, "from": 38.0, "to": 58.0, "spacing": 9.0,
			"gives": {"blossom": 2}, "needs_poison": true, "regrows": 300.0},
	"backpack": {"name": "Alter Rucksack", "count": 14, "from": 16.0, "to": 56.0, "spacing": 8.0,
			"gives": {"battery": 2}, "needs_poison": false, "regrows": INF},
}
## The steepest ground they grow on: rise over two metres.
const MAX_SLOPE := 1.6
## Seconds until the first flowers are ripe, counted from when the poison reaches them.
const FIRST_BLOOM := 25.0

var kind: String
## 0 = nothing to see, 1 = ripe.
var growth := 0.0

var _seconds := FIRST_BLOOM
var _plant: Node3D
var _shape := CollisionShape3D.new()

static var _materials := {}


## Creates all plants of the valley. They stand at the same places in every game.
static func grow_all(generator: WorldGenerator) -> Array[WildPlant]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var result: Array[WildPlant] = []
	for id: String in KINDS:
		var left: int = KINDS[id].count
		for i in 2000:
			if left == 0:
				break
			var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(KINDS[id].from, KINDS[id].to)
			var place := Vector3(way.x, generator.hill_height(way.x, way.y), way.y)
			if _is_steep(generator, way) or result.any(func(other: WildPlant) -> bool:
					return other.position.distance_to(place) < KINDS[id].spacing):
				continue
			result.append(create(id, place))
			left -= 1
	return result


static func create(id: String, at: Vector3) -> WildPlant:
	var plant := WildPlant.new()
	plant.kind = id
	plant.position = at
	plant.rotation.y = at.x * 3.0
	plant.collision_layer = Ladder.LAYER
	plant.collision_mask = 0
	plant._plant = _model(id)
	plant.add_child(plant._plant)
	plant._shape.shape = CylinderShape3D.new()
	plant._shape.shape.radius = 0.5
	plant._shape.shape.height = 1.2
	plant._shape.position.y = 0.6
	plant.add_child(plant._shape)
	plant.growth = 0.0 if KINDS[id].needs_poison else 1.0
	plant._show()
	return plant


func is_ripe() -> bool:
	return growth >= 1.0


func status() -> String:
	if kind == "backpack":
		return KINDS[kind].name + " · E durchsuchen"
	return KINDS[kind].name + (" · E ernten" if is_ripe() else ", noch nicht reif")


func grow(poison: float, delta: float) -> void:
	if growth < 1.0 and (poison > 0.8 or not KINDS[kind].needs_poison):
		growth = minf(growth + delta / _seconds, 1.0)
		_show()


## Returns what came off: item -> pieces. Empty if it is not ripe.
func pick() -> Dictionary:
	if not is_ripe():
		return {}
	growth = 0.0
	_seconds = KINDS[kind].regrows
	_show()
	return KINDS[kind].gives


func _show() -> void:
	_plant.visible = growth > 0.0
	_plant.scale = Vector3.ONE * maxf(growth, 0.01)
	_shape.disabled = growth <= 0.0


static func _is_steep(generator: WorldGenerator, at: Vector2) -> bool:
	return absf(generator.hill_height(at.x + 1.0, at.y) - generator.hill_height(at.x - 1.0, at.y)) > MAX_SLOPE \
			or absf(generator.hill_height(at.x, at.y + 1.0) - generator.hill_height(at.x, at.y - 1.0)) > MAX_SLOPE


static func _model(id: String) -> Node3D:
	match id:
		"potato":
			return potato_model()
		"blossom":
			return flower_model()
	return backpack_model()


## Orange, so that it stands out in the forest.
static func backpack_model() -> Node3D:
	var model := Node3D.new()
	var cloth := Machine._metal(Color(0.72, 0.30, 0.08))
	var dark := Machine._metal(Color(0.16, 0.14, 0.12))
	cloth.metallic = 0.0
	Machine._box(model, Vector3(0.44, 0.58, 0.26), Vector3(0, 0.29, 0), cloth)
	Machine._box(model, Vector3(0.48, 0.12, 0.30), Vector3(0, 0.60, 0), cloth)
	Machine._box(model, Vector3(0.32, 0.26, 0.10), Vector3(0, 0.20, 0.17), cloth)
	for x: float in [-0.13, 0.13]:
		Machine._box(model, Vector3(0.05, 0.62, 0.03), Vector3(x, 0.32, 0.225), dark)
	Machine._cylinder(model, 0.09, 0.52, Vector3(0, 0.74, 0), dark).rotation.z = PI / 2.0
	model.rotation.x = -0.25
	return model


## A bush with pale flowers, also used in the planters.
static func potato_model() -> Node3D:
	var model := Node3D.new()
	for i in 9:
		var turn := Basis(Vector3.UP, i * 2.4) * Basis(Vector3.RIGHT, 0.35 + i % 3 * 0.3)
		var up := turn * Vector3.UP
		var length := 0.55 - i % 3 * 0.08
		Machine._cylinder(model, 0.018, length, up * length / 2.0, _material("stem")).basis = turn
		for j in 3:
			var leaf := Machine._box(model, Vector3(0.20, 0.015, 0.13),
					up * length * (0.55 + j * 0.2), _material("leaf"))
			leaf.basis = turn * Basis(Vector3.UP, j * 2.1) * Basis(Vector3.BACK, 0.35)
		if i % 3 == 0:
			Machine._cylinder(model, 0.06, 0.03, up * (length + 0.04), _material("flower")).basis = turn
	return model


## Three glowing flowers. The light helps to find them in the haze.
static func flower_model() -> Node3D:
	var model := Node3D.new()
	for i in 3:
		var turn := Basis(Vector3.UP, i * TAU / 3.0) * Basis(Vector3.RIGHT, 0.32)
		var up := turn * Vector3.UP
		var height := 1.0 - i * 0.18
		Machine._cylinder(model, 0.03, height, up * height / 2.0, _material("stem")).basis = turn
		Machine._cylinder(model, 0.07, 0.12, up * height, _material("petal")).basis = turn
		for j in 6:
			var side := turn * Basis(Vector3.UP, j * TAU / 6.0)
			Machine._box(model, Vector3(0.10, 0.02, 0.24), up * height + side * Vector3(0, 0.05, 0.15),
					_material("petal")).basis = side * Basis(Vector3.RIGHT, -0.5)
	return model


static func _material(id: String) -> StandardMaterial3D:
	if _materials.is_empty():
		_materials.stem = Machine._metal(Color(0.20, 0.32, 0.14))
		_materials.leaf = Machine._metal(Color(0.24, 0.42, 0.13))
		_materials.flower = Machine._metal(Color(0.92, 0.90, 0.98))
		_materials.petal = Machine._metal(Color(0.75, 0.25, 0.85))
		_materials.petal.emission_enabled = true
		_materials.petal.emission = Color(0.85, 0.25, 1.0)
		_materials.petal.emission_energy_multiplier = 1.4
		for material: StandardMaterial3D in _materials.values():
			material.metallic = 0.0
			material.roughness = 0.9
	return _materials[id]
