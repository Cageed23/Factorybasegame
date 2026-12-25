class_name Items
## Everything that fits into the inventory: raw materials, parts, gear and machines.

const RAW := "Rohstoffe"
const PART := "Bauteile"
const GEAR := "Ausrüstung"
const MACHINE := "Maschinen"

## cost = what one crafting step uses up, makes = how many pieces it gives (1 if left out).
const DATA := {
	"stone": {"name": "Gestein", "group": RAW, "color": Color(0.52, 0.48, 0.44),
			"text": "Fällt beim Graben an. Für Foundations, Spritzbeton und den Schmelzofen."},
	"iron": {"name": "Eisenerz", "group": RAW, "color": Color(0.68, 0.32, 0.15),
			"text": "Der Schmelzofen macht daraus Eisenbarren."},
	"coal": {"name": "Kohle", "group": RAW, "color": Color(0.10, 0.10, 0.12),
			"text": "Brennstoff für Schmelzofen und Generator."},
	"wood": {"name": "Holz", "group": RAW, "color": Color(0.45, 0.31, 0.18),
			"text": "Von Bäumen. Für Leitern und Lager."},
	"ingot": {"name": "Eisenbarren", "group": RAW, "color": Color(0.72, 0.75, 0.78),
			"text": "Aus dem Schmelzofen. Daraus entstehen Maschinen, Rohre und Förderbänder."},
	"blossom": {"name": "Giftblüten", "group": RAW, "color": Color(0.75, 0.25, 0.85),
			"text": "Wachsen nur draußen im Gift, ein Stück vom Safehouse entfernt. Für Stimpacks und den Giftbrenner."},
	"seed": {"name": "Samen", "group": RAW, "color": Color(0.80, 0.68, 0.40),
			"text": "Von Wildkartoffeln im Tal. Ein Samen bepflanzt einen Pflanztrog für immer."},
	"potato": {"name": "Kartoffeln", "group": RAW, "color": Color(0.70, 0.52, 0.28),
			"text": "F isst eine. Wachsen wild im Tal und unter Tage im Pflanztrog."},

	"ladder": {"name": "Leiter", "group": PART, "cost": {"wood": 1},
			"text": "Ein Meter Leiter für die Wand."},
	"foundation": {"name": "Foundation", "group": PART, "cost": {"stone": 4},
			"text": "Bodenplatte. Maschinen brauchen 2×2 davon."},
	"pipe": {"name": "Rohr", "group": PART, "cost": {"ingot": 1}, "makes": 2,
			"text": "Leitet Luft. R wechselt die Richtung."},
	"belt": {"name": "Förderband", "group": PART, "cost": {"ingot": 1}, "makes": 2,
			"text": "Läuft in deine Blickrichtung, R dreht es. Braucht Foundations."},
	"lamp": {"name": "Grubenlampe", "group": PART, "cost": {"ingot": 1}, "makes": 2,
			"text": "Leuchtet warm, wenn alles gut ist. Flackern: Strom knapp. Dunkel: kein Strom. Grün: Gift. Blau: wenig Sauerstoff."},

	"mask": {"name": "Gasmaske", "group": GEAR, "cost": {"ingot": 4, "coal": 2},
			"text": "G setzt sie auf und ab. Hält Gift ab, solange eine Filterpatrone drin ist. Sauerstoff liefert sie nicht."},
	"cartridge": {"name": "Filterpatrone", "group": GEAR, "cost": {"coal": 3, "ingot": 1},
			"text": "Hält in reinem Gift 75 Sekunden. Die Maske nimmt sich von selbst die nächste."},
	"stimpack": {"name": "Stimpack", "group": GEAR, "cost": {"blossom": 2},
			"text": "Q gibt dir sofort 50 Gesundheit zurück."},
	"battery": {"name": "Batterien", "group": GEAR,
			"text": "Für die Taschenlampe (L), eine reicht 4 Minuten. Liegen in alten Rucksäcken oben im Tal."},

	"smelter": {"name": "Schmelzofen", "group": MACHINE, "cost": {"stone": 20},
			"text": "Macht aus Eisenerz und etwas Kohle Eisenbarren. Braucht keinen Strom."},
	"generator": {"name": "Generator", "group": MACHINE, "cost": {"ingot": 8, "stone": 10},
			"text": "Verbrennt Kohle und erzeugt 10 Strom."},
	"burner": {"name": "Giftbrenner", "group": MACHINE, "cost": {"ingot": 12, "blossom": 8},
			"text": "Saugt Gift aus dem Raum und macht daraus 6 Strom. Spart Kohle."},
	"turbine": {"name": "Luftturbine", "group": MACHINE, "cost": {"ingot": 10},
			"text": "Holt Luft durch Rohre von draußen. Braucht 5 Strom."},
	"filter": {"name": "Luftfilter", "group": MACHINE, "cost": {"ingot": 8},
			"text": "Entfernt Gift aus der Luft im Raum. Braucht 3 Strom."},
	"planter": {"name": "Pflanztrog", "group": MACHINE, "cost": {"wood": 8, "stone": 8},
			"text": "Aus einem Samen wachsen immer neue Kartoffeln, und die Blätter machen Sauerstoff. Braucht zwei Lampen in der Nähe."},
	"drill": {"name": "Erzbohrer", "group": MACHINE, "cost": {"ingot": 10},
			"text": "Fördert von selbst, was unter ihm liegt. Braucht 2 Strom."},
	"crate": {"name": "Lager", "group": MACHINE, "cost": {"wood": 8},
			"text": "Nimmt alles von Förderbändern an und gibt es vorne wieder aus."},
}

static var _icons := {}


static func cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for item: String in cost:
		parts.append("%d %s" % [cost[item], DATA[item].name])
	return ", ".join(parts)


## Small pictures of all items and tools. Empty until draw_icons() is done.
static func icon(id: String) -> Texture2D:
	return _icons.get(id)


## Takes a photo of each model once. The pictures are kept when the game restarts.
static func draw_icons(parent: Node) -> void:
	if not _icons.is_empty() or DisplayServer.get_name() == "headless":
		return
	var studios := {}
	for id: String in DATA.keys() + ["dig", "fill"]:
		studios[id] = _studio(id)
		parent.add_child(studios[id])
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for id: String in studios:
		_icons[id] = ImageTexture.create_from_image(studios[id].get_texture().get_image())
		studios[id].queue_free()


static func _studio(id: String) -> SubViewport:
	var studio := SubViewport.new()
	studio.size = Vector2i(128, 128)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var model := _model(id)
	studio.add_child(model)
	var bounds := _bounds(model, Transform3D.IDENTITY)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = bounds.size.length() * 0.86
	camera.basis = Basis.from_euler(Vector3(-0.5, 0.6, 0))
	camera.position = bounds.get_center() + camera.basis.z * 10.0
	studio.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.1, 0)
	sun.light_energy = 1.3
	studio.add_child(sun)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.5
	camera.environment = environment
	return studio


static func _model(id: String) -> Node3D:
	match id:
		"ladder":
			return Ladder.create(Vector3.ZERO, Vector3.BACK)
		"foundation":
			var plate := Foundation.create(Vector3i.ZERO)
			plate.scale.y = 0.2
			return plate
		"blossom":
			return WildPlant.flower_model()
		"lamp":
			return Lamp.create(Vector3.ZERO, Vector3.UP)
		"belt":
			return Belt.create(Vector3i.ZERO, Vector3i.BACK)
		"pipe":
			var pipe := Pipe.create(Vector3i.ZERO, Vector3i.UP)
			pipe.links.assign([Vector3i.DOWN, Vector3i.RIGHT])
			pipe.refresh()
			return pipe
	if Machine.TYPES.has(id):
		return Machine.create(id, Vector3i.ZERO)
	var model := Node3D.new()
	var steel := Machine._metal(Color(0.55, 0.57, 0.60))
	match id:
		"ingot":
			for i in 3:
				Machine._box(model, Vector3(0.8, 0.22, 0.34),
						Vector3(0, 0.24 if i == 2 else 0.0, [-0.2, 0.2, 0.0][i]), steel)
		"wood":
			for i in 3:
				var log := Machine._cylinder(model, 0.17, 1.1,
						Vector3(0, 0.3 if i == 2 else 0.0, [-0.18, 0.18, 0.0][i]), Machine._metal(DATA.wood.color))
				log.rotation.z = PI / 2.0
		"mask":
			var rubber := Machine._metal(Color(0.16, 0.17, 0.18))
			_ball(model, Vector3(0.62, 0.78, 0.5), Vector3.ZERO, rubber)
			for x: float in [-0.15, 0.15]:
				var glass := Machine._cylinder(model, 0.13, 0.12, Vector3(x, 0.1, 0.22), Machine._metal(Color(0.65, 0.78, 0.7)))
				glass.rotation.x = PI / 2.0
			Machine._cylinder(model, 0.13, 0.24, Vector3(0, -0.2, 0.3), steel).rotation.x = PI / 2.0
		"cartridge":
			Machine._cylinder(model, 0.3, 0.34, Vector3.ZERO, Machine._metal(Color(0.30, 0.38, 0.28)))
			Machine._cylinder(model, 0.16, 0.12, Vector3(0, 0.22, 0), steel)
		"battery":
			for x: float in [-0.2, 0.2]:
				Machine._cylinder(model, 0.15, 0.5, Vector3(x, 0, 0), Machine._metal(Color(0.12, 0.13, 0.14)))
				Machine._cylinder(model, 0.152, 0.16, Vector3(x, 0.2, 0), Machine._metal(Color(0.80, 0.50, 0.15)))
				Machine._cylinder(model, 0.05, 0.06, Vector3(x, 0.3, 0), steel)
		"stimpack":
			Machine._cylinder(model, 0.12, 0.7, Vector3.ZERO, Machine._metal(DATA.blossom.color))
			Machine._cylinder(model, 0.15, 0.14, Vector3(0, 0.4, 0), steel)
			Machine._cylinder(model, 0.02, 0.3, Vector3(0, -0.48, 0), steel)
			model.rotation.z = 0.6
		"dig":
			model.rotation.z = -0.6
			Machine._cylinder(model, 0.06, 1.3, Vector3.ZERO, Machine._metal(DATA.wood.color))
			Machine._box(model, Vector3(0.75, 0.24, 0.24), Vector3(0, 0.6, 0), steel)
		"fill":
			Machine._cylinder(model, 0.13, 0.9, Vector3(0, 0.1, 0), steel).rotation.z = 1.1
			_lump(model, Color(0.6, 0.62, 0.63), Vector3(-0.65, -0.2, 0), 0.4)
		_:
			for i in 3:
				_lump(model, DATA[id].color, [Vector3(-0.3, 0, 0.1), Vector3(0.3, -0.05, 0.2), Vector3(0.05, 0.2, -0.3)][i], 0.4 - i * 0.04)
	return model


static func _ball(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := SphereMesh.new()
	Machine._mesh(parent, mesh, at, material).scale = size


## An angular piece of rock.
static func _lump(parent: Node3D, color: Color, at: Vector3, radius: float) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 1.6
	mesh.radial_segments = 6
	mesh.rings = 2
	var tool := SurfaceTool.new()
	tool.append_from(mesh, 0, Transform3D(Basis.from_euler(at * 5.0), Vector3.ZERO))
	# Separate corners per triangle give flat faces.
	tool.deindex()
	var arrays := tool.commit_to_arrays()
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	arrays[Mesh.ARRAY_TEX_UV] = null
	var flat := ArrayMesh.new()
	flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	tool = SurfaceTool.new()
	tool.set_smooth_group(-1)
	tool.append_from(flat, 0, Transform3D.IDENTITY)
	tool.generate_normals()
	Machine._mesh(parent, tool.commit(), at, Machine._metal(color))


static func _bounds(node: Node, place: Transform3D) -> AABB:
	var result := AABB()
	if node is Node3D:
		place = place * node.transform
	if node is MeshInstance3D:
		result = place * node.get_aabb()
	for child in node.get_children():
		var inner := _bounds(child, place)
		if inner.size != Vector3.ZERO:
			result = inner if result.size == Vector3.ZERO else result.merge(inner)
	return result
