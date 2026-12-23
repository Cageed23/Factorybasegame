class_name Pipe
extends StaticBody3D
## One metre of air pipe. It joins up to two neighbours, along any axis.
## Two neighbours in line make a straight piece, two around a corner make a curve.

const COST := {"iron": 1}
const RADIUS := 0.22
const DIRECTIONS: Array[Vector3i] = [
	Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]

var cell: Vector3i
## Directions to the joined neighbours, at most two. DOWN can also be a turbine.
var links: Array[Vector3i] = []
## Direction the piece was placed in. Gives a loose piece its shape.
var facing := Vector3i.UP

var _mesh := MeshInstance3D.new()

static var _straight: Mesh
static var _curve: Mesh


static func create(at: Vector3i, direction: Vector3i) -> Pipe:
	if _straight == null:
		_create_shared()
	var pipe := Pipe.new()
	pipe.cell = at
	pipe.facing = direction
	pipe.position = Vector3(at) + Vector3.ONE * 0.5
	pipe.add_child(pipe._mesh)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3.ONE * RADIUS * 3.0
	pipe.add_child(shape)
	pipe.refresh()
	return pipe


func has_open_end() -> bool:
	return links.size() < 2


## Chooses the piece that fits the neighbours.
func refresh() -> void:
	var first := links[0] if links.size() > 0 else -facing
	var second := links[1] if links.size() > 1 else -first
	_mesh.mesh = _straight if first == -second else _curve
	_mesh.basis = _straight_basis(second) if first == -second else _curve_basis(first, second)


static func _straight_basis(direction: Vector3i) -> Basis:
	var y := Vector3(direction)
	var x := Vector3.RIGHT if absf(y.x) < 0.5 else Vector3.UP
	return Basis(x, y, x.cross(y))


## The curve is drawn from below to the right, this turns it to the real directions.
static func _curve_basis(from: Vector3i, to: Vector3i) -> Basis:
	var x := Vector3(to)
	var y := -Vector3(from)
	return Basis(x, y, x.cross(y))


static func _create_shared() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.40, 0.47, 0.54)
	material.metallic = 0.45
	material.roughness = 0.5

	var tool := SurfaceTool.new()
	_add_cylinder(tool, RADIUS, 1.0, Transform3D.IDENTITY)
	for end: float in [-0.46, 0.46]:
		_add_cylinder(tool, RADIUS * 1.25, 0.08, Transform3D(Basis.IDENTITY, Vector3(0, end, 0)))
	_straight = tool.commit()
	_straight.surface_set_material(0, material)

	tool = SurfaceTool.new()
	_add_bend(tool)
	_add_cylinder(tool, RADIUS * 1.25, 0.08, Transform3D(Basis.IDENTITY, Vector3(0, -0.46, 0)))
	_add_cylinder(tool, RADIUS * 1.25, 0.08,
			Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.46, 0, 0)))
	_curve = tool.commit()
	_curve.surface_set_material(0, material)


static func _add_cylinder(tool: SurfaceTool, radius: float, height: float, at: Transform3D) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 16
	cylinder.rings = 1
	tool.append_from(cylinder, 0, at)


## A quarter ring from the bottom side of the cell to its right side.
static func _add_bend(tool: SurfaceTool) -> void:
	const STEPS := 8
	const SIDES := 16
	var center := Vector3(0.5, -0.5, 0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var uvs: PackedVector2Array = []
	var indices: PackedInt32Array = []
	for i in STEPS + 1:
		var angle := PI / 2.0 * i / STEPS
		var outward := Vector3(-cos(angle), sin(angle), 0)
		for j in SIDES + 1:
			var turn := TAU * j / SIDES
			var normal := outward * cos(turn) + Vector3.BACK * sin(turn)
			points.append(center + outward * 0.5 + normal * RADIUS)
			normals.append(normal)
			uvs.append(Vector2(float(j) / SIDES, float(i) / STEPS))
	for i in STEPS:
		for j in SIDES:
			var a := i * (SIDES + 1) + j
			var b := a + SIDES + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	tool.append_from(mesh, 0, Transform3D.IDENTITY)
