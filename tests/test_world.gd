extends SceneTree
## Checks the start in the forest, hard rock, ladders and pipes without a window:
## godot --headless --path . --script res://tests/test_world.gd

var _failed := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var world: World = main.world
	var player: Player = main.player
	for i in 1500:
		if world.is_ready_around(player.position) and player.is_on_floor():
			break
		await physics_frame
	_check(House.contains(player.camera.global_position), "Start im Safehouse")
	_check(player.room == world.air.house_room() and player.poison < 0.02, "Drinnen ist die Luft sauber")

	# The valley is clean until the poison comes over the cliffs.
	var cloud := world.cloud
	_check(cloud.seconds_left() > 590.0 and cloud.share_at(Vector3(45, 0, 0)) == 0.0, "Zu Beginn ist das Tal frei von Gift")
	world.air._let_in(world.air.house_room(), 50.0, Vector3i.ZERO)
	_check(world.air.house_room().poison == 0.0, "Offene Türen schaden noch nicht")
	cloud.time = PoisonCloud.DELAY + 90.0
	_check(cloud.share_at(Vector3(70, 0, 0)) > 0.5 and cloud.share_at(Vector3(10, 0, 0)) == 0.0, "Das Gift kommt von den Felsen her")
	cloud.time = PoisonCloud.DELAY + PoisonCloud.INFLOW
	_check(cloud.share_at(Vector3.ZERO) == 1.0, "Am Ende ist das ganze Tal vergiftet")
	var lowest := INF
	for i in 72:
		var way := Vector2.from_angle(TAU * i / 72.0)
		var rim := world.air.hill_height(way.x * 76.0, way.y * 76.0)
		lowest = minf(lowest, rim)
	print("        Niedrigste Stelle der Felsen: %.0f m" % lowest)
	_check(lowest > 28.0, "Das Tal ist ringsum geschlossen")

	# How long until the air in the house does harm, without any digging.
	var house := world.air.house_room()
	var seconds := 0
	while house.poison_share() < Player.MAX_POISON and seconds < 3000:
		world.air.step(1.0)
		seconds += 1
	print("        Im Haus wird die Luft nach %d Sekunden schädlich" % seconds)
	_check(seconds > 120 and seconds < 420, "Das Haus schützt nur einige Minuten")
	house.poison = 0.0

	# Outside.
	player.position = Vector3(0.0, 0.3, 6.0)
	await _wait(60)
	_check(player.room == null and player.poison == 1.0 and player.health < 100.0, "Draußen ist die Luft giftig")
	print("        Draußen überlebst du %d Sekunden" % (Player.MAX_HEALTH / Player.POISONING))

	# Through the door: it blocks, opens, and closes again.
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	await _wait(2)
	_check(player.aim().get("collider") is House.Door, "Tür im Blick")
	player.interact()
	await _wait(40)
	_check(not player.aim().get("collider") is House.Door and world.air.is_door_open, "E öffnet die Tür")
	player.velocity = Vector3.ZERO
	for i in 60:
		player.position.z -= 0.05
		await physics_frame
	_check(House.contains(player.camera.global_position), "Durch die Tür ins Haus (%.1v)" % player.position)
	await _wait(200)
	_check(not world.air.is_door_open, "Tür schließt von selbst")

	# Dig down through the hatch.
	_check(not world.can_place_foundation(Vector3i(0, 0, 0)), "Keine Foundation im Haus")
	for y in range(0, -10, -1):
		world.dig(Vector3(0, y, 0))
	_check(world.is_open(Vector3(0, -9, 0)), "Schacht unter der Luke")
	_check(world.air.room_at(Vector3(0, -8, 0)) == world.air.house_room(), "Schacht und Haus teilen die Luft")
	_check(world.air.house_room().breaches.is_empty(), "Der Schacht hat kein Leck")

	# Ladders: down there without them, up with them.
	player.position = Vector3(0, -8.5, 0)
	await _wait(60)
	_check(player.position.y < -8.0, "Ohne Leiter bleibst du unten")
	for y in range(-10, 1):
		world.place_ladder(Vector3(0, y, -0.8), Vector3.BACK)
	_check(world.can_climb(player.position), "Leiter in Reichweite")
	_check(world.has_ladder_at(Vector3(0, -5, -0.8)), "Leiter hängt an der Wand")

	player.set_physics_process(false)
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	for i in 600:
		player.walk(Vector2(0, -1), false, 1.0 / 60.0)
		await physics_frame
		if player.position.z < -1.8:
			break
	_check(player.position.y > 0.0 and House.contains(player.position + Vector3.UP), "Auf der Leiter zurück ins Haus (%.1v)" % player.position)
	player.set_physics_process(true)

	# Rock that can't be dug.
	var hard := Vector3.INF
	var count := 0
	var total := 0
	for x in range(-20, 21):
		for y in range(-30, -10):
			for z in range(-20, 21, 4):
				total += 1
				if world.material_at(Vector3(x, y, z)) == Ground.HARD:
					count += 1
					if hard == Vector3.INF and world.ground._hard._sample(Vector3(x, y, z)) > world.ground._hard.threshold + 0.03:
						hard = Vector3(x, y, z)
	print("        %d %% des Gesteins sind Urgestein" % (100.0 * count / total))
	_check(count > total * 0.1 and count < total * 0.4, "Urgestein ist verteilt")
	_check(world.dig(hard).is_empty() and not world.is_open(hard), "Urgestein hält stand")
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		for i in 8:
			world.dig(hard + side * (4.0 - i * 0.5))
	_check(not world.is_open(hard), "Urgestein bleibt auch, wenn man ringsum gräbt")

	# Chopping a tree.
	var forest := world.forest
	var wood: float = player.inventory.wood
	player._chop({"shape": 3, "position": Vector3.ZERO, "normal": Vector3.UP}, 10.0)
	await _wait(2)
	_check(player.inventory.wood == wood + Forest.WOOD_PER_TREE and forest.get_child(3 + 2).disabled, "Baum gefällt, Holz bekommen")

	await _test_pipes(world, player)

	print("FEHLER: %d" % _failed if _failed else "ALLE TESTS OK")
	quit(1 if _failed else 0)


func _test_pipes(world: World, player: Player) -> void:
	var room := await TestCave.dig(world)
	for z in range(-3, 1):
		for x in range(-3, 1):
			world.place_foundation(Vector3i(x, TestCave.FLOOR, z))
	var turbine := world.place_machine("turbine", Vector3i(-3, TestCave.FLOOR, -3))
	var generator := world.place_machine("generator", Vector3i(-1, TestCave.FLOOR, -3))
	_check(turbine != null and generator != null, "Turbine und Generator stehen")
	room.oxygen = room.volume() * 0.5
	for i in 50:
		world._physics_process(0.1)
	var before := room.oxygen
	for i in 50:
		world._physics_process(0.1)
	_check(not turbine.has_intake and room.oxygen <= before, "Ohne Rohre bringt die Turbine nichts")

	# Up, around two corners along x and z, then up to the surface.
	var port := turbine.port()
	var route: Array[Vector3i] = [
		Vector3i.UP, Vector3i.RIGHT, Vector3i.RIGHT, Vector3i.BACK, Vector3i.BACK]
	while port.y + route.size() - 5 < House.ROOF_TOP:
		route.append(Vector3i.UP)
	var cell := port - Vector3i.UP
	var pipes: Array[Pipe] = []
	for direction in route:
		cell += direction
		if not world.is_open(Vector3(cell) + Vector3.ONE * 0.5):
			_dig_free(world, Vector3(cell) + Vector3.ONE * 0.5)
		var pipe := world.place_pipe(cell, direction)
		if pipe:
			pipes.append(pipe)
	_check(pipes.size() == route.size(), "Alle %d Rohre gesetzt" % route.size())
	var curves := 0
	for pipe in pipes:
		if pipe.links.size() == 2 and pipe.links[0] != -pipe.links[1]:
			curves += 1
			# Both ends of the curve must point to the neighbours.
			var ends := [pipe._mesh.basis * Vector3.DOWN, pipe._mesh.basis * Vector3.RIGHT]
			_check(ends[0].is_equal_approx(Vector3(pipe.links[0])) and ends[1].is_equal_approx(Vector3(pipe.links[1])) \
					and pipe._mesh.basis.determinant() > 0.0, "Kurve passt zu den Nachbarn")
	_check(curves == 3, "Drei Kurven (%d)" % curves)
	_check(world.reaches_surface(turbine), "Leitung erreicht die Oberfläche")
	generator.stock.coal = 20.0
	before = room.oxygen_share()
	for i in 200:
		world._physics_process(0.1)
	_check(turbine.has_intake, "Mit Leitung läuft die Turbine")

	# Concrete around the pipe closes the shaft, the pipe keeps working.
	var middle := Vector3(pipes[pipes.size() / 2].cell) + Vector3.ONE * 0.5
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			for y: float in [0.0, 1.0]:
				world.fill(middle + Vector3(x, y, z))
	room = world.room_of(turbine)
	_check(room.breaches.is_empty() and world.reaches_surface(turbine), "Beton dichtet den Schacht um das Rohr ab")
	room.oxygen = room.volume() * 0.3
	before = room.oxygen
	for i in 50:
		world._physics_process(0.1)
	_check(room.oxygen > before + 10.0, "Turbine bringt Sauerstoff durch das Rohr")

	world.remove_pipe(pipes[6])
	_check(not world.reaches_surface(turbine), "Fehlt ein Rohr, ist die Leitung unterbrochen")
	world.place_pipe(pipes[6].cell, Vector3i.UP)
	_check(world.reaches_surface(turbine), "Lücke lässt sich wieder schließen")

	# The same with the player's tool.
	await TestCave.enter(player, self)
	player.set_cheating(true)
	player.position = Vector3(2.0, TestCave.FLOOR + 0.3, 2.0)
	player.camera.rotation.x = -1.2
	player.select_item("pipe")
	await _wait(3)
	var number := world.pipes.size()
	player.use_tool()
	await _wait(3)
	player.pipe_direction = Vector3i.LEFT
	player.use_tool()
	_check(world.pipes.size() == number + 2, "Spieler setzt Rohre (%d)" % (world.pipes.size() - number))


func _dig_free(world: World, point: Vector3) -> void:
	for i in 4:
		if world.is_open(point):
			return
		world.dig(point)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failed += 1
	print(("ok      " if ok else "FEHLER  ") + text)
