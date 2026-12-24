class_name Belt
extends StaticBody3D
## One metre of conveyor belt. It carries items to the next belt or into a machine.

## Metres per second, and the distance between two items.
const SPEED := 1.0
const SPACING := 0.5
const HEIGHT := 0.32

var cell: Vector3i
var direction: Vector3i:
	set(value):
		direction = value
		rotation.y = atan2(value.x, value.z)
## Items on the belt, the one furthest ahead comes first. Each is a dictionary:
## id, at (0 = start, 1 = end), from (direction it came in) and node (its model).
var items: Array[Dictionary] = []

static var _base: Mesh
static var _surface: Mesh
static var _models := {}


static func create(at: Vector3i, to: Vector3i) -> Belt:
	if _base == null:
		_create_shared()
	var belt := Belt.new()
	belt.cell = at
	belt.direction = to
	belt.position = Vector3(at) + Vector3(0.5, Foundation.TOP, 0.5)
	# Can be aimed at, but nobody stumbles over it.
	belt.collision_layer = 2
	for mesh: Mesh in [_base, _surface]:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		belt.add_child(instance)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.9, HEIGHT, 1.0)
	shape.position.y = HEIGHT / 2.0
	belt.add_child(shape)
	return belt


## Items may come from behind or from the side, but not from the front.
func has_room(from: Vector3i) -> bool:
	return from != -direction and (items.is_empty() or items[-1].at > SPACING)


func put(id: String, from: Vector3i) -> void:
	if not _models.has(id):
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.36, 0.16, 0.2) if id == "ingot" else Vector3(0.28, 0.24, 0.3)
		mesh.material = Machine._metal(Items.DATA[id].color)
		_models[id] = mesh
	var node := MeshInstance3D.new()
	node.mesh = _models[id]
	node.top_level = true
	add_child(node)
	items.append({"id": id, "at": 0.0, "from": from, "node": node})
	_show(items[-1])


## Moves the items. Calls hand_over(id) for an item that has reached the end;
## it stays on the belt until that returns true.
func move(delta: float, hand_over: Callable) -> void:
	var limit := 1.0
	for item in items:
		item.at = maxf(item.at, minf(item.at + SPEED * delta, limit))
		limit = item.at - SPACING
		_show(item)
	if not items.is_empty() and items[0].at >= 1.0 and hand_over.call(items[0].id):
		items[0].node.queue_free()
		items.pop_front()


func contents() -> Dictionary:
	var result := {}
	for item in items:
		result[item.id] = result.get(item.id, 0.0) + 1.0
	return result


## Items enter from their side, reach the middle and leave at the end.
func _show(item: Dictionary) -> void:
	var way := Vector3(item.from) * minf(item.at - 0.5, 0.0) + Vector3(direction) * maxf(item.at - 0.5, 0.0)
	item.node.global_position = Vector3(cell) + Vector3(0.5, Foundation.TOP + HEIGHT + 0.1, 0.5) + way
	item.node.global_basis = Basis(Vector3.UP, atan2(direction.x, direction.z) + PI / 2.0)


static func _create_shared() -> void:
	var dark := Machine._metal(Color(0.20, 0.21, 0.23))
	var tool := SurfaceTool.new()
	for part: Array in [
			[Vector3(0.7, 0.08, 1.0), Vector3(0, HEIGHT - 0.06, 0)],
			[Vector3(0.08, 0.2, 1.0), Vector3(0.39, HEIGHT - 0.04, 0)],
			[Vector3(0.08, 0.2, 1.0), Vector3(-0.39, HEIGHT - 0.04, 0)],
			[Vector3(0.7, HEIGHT - 0.1, 0.1), Vector3(0, HEIGHT / 2.0 - 0.05, 0)]]:
		var box := BoxMesh.new()
		box.size = part[0]
		tool.append_from(box, 0, Transform3D(Basis.IDENTITY, part[1]))
	_base = tool.commit()
	_base.surface_set_material(0, dark)
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.7, 1.0)
	plane.center_offset = Vector3(0, HEIGHT - 0.01, 0)
	plane.material = ShaderMaterial.new()
	plane.material.shader = load("res://shaders/belt.gdshader")
	plane.material.set_shader_parameter("speed", SPEED)
	_surface = plane
