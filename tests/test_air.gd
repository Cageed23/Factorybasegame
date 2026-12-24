extends SceneTree
## Checks air, power and survival without a window:
## godot --headless --path . --script res://tests/test_air.gd

const FLOOR := TestCave.FLOOR

var _failed := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var world: World = main.world
	var player: Player = main.player
	# The poison has already filled the valley.
	world.cloud.time = PoisonCloud.DELAY + PoisonCloud.INFLOW
	var room := await TestCave.dig(world)
	await TestCave.enter(player, self)
	_check(world.air.rooms.size() == 2 and player.room == room, "Haus und Höhle haben getrennte Luft")
	_check(_matches_ground(world, room), "Luft kennt genau die offenen Stellen")
	_check(room.oxygen == 0.0, "Eine frische Höhle hat keinen Sauerstoff")
	room.oxygen = room.volume()
	player.health = Player.MAX_HEALTH

	# Digging thins the air. The amount of oxygen stays the same.
	var volume := room.volume()
	var oxygen := room.oxygen
	for x in range(-2, 3):
		world.dig(Vector3(x, FLOOR + 1.5, -5.0))
		world.dig(Vector3(x, FLOOR + 1.5, -6.2))
	_check(room.volume() > volume + 10.0 and is_equal_approx(room.oxygen, oxygen), "Graben verdünnt die Luft")
	_check(_matches_ground(world, room), "Luft folgt dem Graben")

	# A separate hollow in the rock is its own room without oxygen.
	world.dig(Vector3(20, -20, 20))
	_check(world.air.rooms.size() == 3 and world.air.room_at(Vector3(20, -20, 20)).oxygen == 0.0, "Abgetrennter Hohlraum ist leer")

	# Machines: power by order, fuel, oxygen in, poison out.
	for x in range(-3, 3):
		for z in range(-3, 1):
			world.place_foundation(Vector3i(x, FLOOR, z))
	var generator := world.place_machine("generator", Vector3i(-3, FLOOR, -3))
	var turbine := world.place_machine("turbine", Vector3i(-1, FLOOR, -3))
	_check(generator != null and turbine != null, "Generator und Turbine stehen")
	generator.add("coal", 6.0)
	# A pipe straight up, everything around it stays closed. test_world.gd checks real routes.
	for y in range(turbine.port().y, 7):
		var pipe := Pipe.create(Vector3i(turbine.port().x, y, turbine.port().z), Vector3i.UP)
		pipe.links.assign([Vector3i.DOWN, Vector3i.UP] if y < 6 else [Vector3i.DOWN])
		world.pipes[pipe.cell] = pipe
		world.add_child(pipe)
	room.oxygen = room.volume() * 0.5
	var before := room.oxygen_share()
	for i in 600:
		world._physics_process(0.1)
	_check(room.oxygen_share() > before + 0.2, "Turbine bringt Sauerstoff")
	_check(room.poison_share() > 0.05, "Ohne Filter kommt Gift mit")
	generator.stock.coal = 20.0
	var filter := world.place_machine("filter", Vector3i(1, FLOOR, -3))
	for i in 600:
		world._physics_process(0.1)
	_check(room.poison_share() < 0.02, "Filter reinigt die Luft")
	var second := world.place_machine("filter", Vector3i(-3, FLOOR, -1))
	world._physics_process(0.1)
	_check(turbine.powered and filter.powered and not second.powered, "Zu wenig Strom trifft die neueste Maschine")
	generator.stock.coal = 0.05
	for i in 20:
		world._physics_process(0.1)
	_check(not generator.powered and not turbine.powered, "Ohne Kohle steht alles still")

	# A shaft to the surface, outside the house, lets poison in, concrete closes it again.
	var y := float(FLOOR + 4)
	for x in range(3, 11):
		world.dig(Vector3(x, y, 3))
	while y < 2.0:
		world.dig(Vector3(10, y, 3))
		y += 1.0
	_check(not room.breaches.is_empty(), "Schacht zur Oberfläche ist ein Leck")
	for i in 100:
		world._physics_process(0.1)
	_check(room.poison_share() > 0.15, "Gift strömt ein")
	for x in [9.0, 10.0, 11.0]:
		for z in [2.0, 3.0, 4.0]:
			world.fill(Vector3(x, FLOOR + 8, z))
			world.fill(Vector3(x, FLOOR + 9, z))
	var below := world.air.room_at(Vector3(0, FLOOR + 1, 0))
	_check(below.breaches.is_empty(), "Spritzbeton dichtet das Leck ab")
	_check(world.material_at(Vector3(10, FLOOR + 8, 3)) == Ground.CONCRETE, "Dort ist jetzt Beton")
	_check(_matches_ground(world, below), "Luft folgt dem Abdichten")
	var loot := world.dig(Vector3(10, FLOOR + 8, 3))
	_check(loot.has(Ground.CONCRETE) and not loot.has(Ground.IRON), "Beton gibt kein neues Erz")

	# Breathing.
	below = world.air.room_at(Vector3(0, FLOOR + 1, 0))
	world.set_physics_process(false)
	below.breaches.clear()
	below.oxygen = below.volume()
	below.poison = 0.0
	player.health = 50.0
	await _wait(60)
	_check(player.health > 50.2, "Gute Luft heilt")
	# As long as the gauge shows anything, nobody suffocates.
	below.oxygen = below.volume() * 0.02
	player.health = 50.0
	await _wait(60)
	_check(player.oxygen > Player.NO_OXYGEN and player.health >= 50.0, "Mit Restsauerstoff erstickst du nicht")
	player.health = 50.0
	below.oxygen = 0.0
	await _wait(60)
	_check(player.health < 50.0, "Ohne Sauerstoff verlierst du Gesundheit")
	player.health = 1.0
	await _wait(60)
	_check(player.is_dead, "Ohne Gesundheit ist das Spiel vorbei")

	print("FEHLER: %d" % _failed if _failed else "ALLE TESTS OK")
	quit(1 if _failed else 0)


## Compares the room with a fresh search through the real ground.
func _matches_ground(world: World, room: Air.Room) -> bool:
	for cell: Vector3i in room.cells:
		if world.terrain.get_voxel_tool().get_voxel_f(cell) <= 0.0:
			return false
		for side in Air.SIDES:
			var next := cell + side
			if not room.cells.has(next) and not world.air.is_outside(next) and world._distance(next) > 0.0:
				return false
	return true


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failed += 1
	print(("ok      " if ok else "FEHLER  ") + text)
