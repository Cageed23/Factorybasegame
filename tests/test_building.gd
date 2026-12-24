extends SceneTree
## Plays through the core loop without a window:
## godot --headless --path . --script res://tests/test_building.gd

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
	await TestCave.dig(world)
	await TestCave.enter(player, self)
	_check(player.is_on_floor(), "Spieler steht auf dem Boden")

	# Solid rock behind the cave.
	var spot := Vector3i(0, FLOOR, -9)
	_check(not world.is_open(Vector3(1, FLOOR + 1, -8)), "Hinter der Wand ist Fels")
	_check(not world.can_place_foundation(spot), "Keine Foundation im massiven Fels")

	# Dig a room, bite by bite.
	var total := 0.0
	for z in range(-11, -4):
		for x in range(-1, 4):
			for y in [FLOOR + 1.1, FLOOR + 2.0]:
				var loot := world.dig(Vector3(x, y, z))
				for id: String in loot:
					total += loot[id]
	_check(world.is_open(Vector3(1, FLOOR + 1, -8)), "Raum ist ausgehoben")
	_check(total > 60.0 and total < 200.0, "Abbau liefert passende Menge (%.0f m³)" % total)
	var again := world.dig(Vector3(1, FLOOR + 1.1, -8))
	_check(again.is_empty(), "Leerer Raum liefert nichts %s" % again)
	_check(world.dig(Vector3(0, World.BOTTOM, 0)).is_empty(), "Grundgestein bleibt")

	_check(world.place_machine("generator", spot) == null, "Maschine ohne Foundation abgelehnt")
	for z in 2:
		for x in 2:
			_check(world.place_foundation(spot + Vector3i(x, 0, z)) != null, "Foundation gelegt")
	_check(world.place_foundation(spot) == null, "Doppelte Foundation abgelehnt")
	var generator := world.place_machine("generator", spot)
	generator.add("coal", 6.0)
	await _wait(2)
	_check(generator != null and generator.powered, "Generator läuft")
	_check(world.place_machine("filter", spot) == null, "Besetzter Platz abgelehnt")
	_check(not world.remove_foundation(world.foundations[spot]), "Foundation unter Maschine geschützt")

	var filter := world.place_machine("filter", Vector3i(0, FLOOR, 0))
	await _wait(2)
	_check(filter != null and filter.powered, "Luftfilter hat Strom")
	world.remove_machine(generator)
	await _wait(2)
	_check(not filter.powered, "Ohne Generator kein Strom")
	_check(world.remove_foundation(world.foundations[spot]), "Freie Foundation lässt sich abbauen")

	# Dig through the player, the way the mouse does, and fall into the hole.
	player.position = Vector3(3.2, FLOOR + 0.3, 3.2)
	player.camera.rotation.x = -1.5
	await _wait(30)
	var stock: float = player.inventory.stone + player.inventory.iron + player.inventory.coal
	for i in 14:
		player.update_dig(true, player.aim(), 3.0)
		await _wait(15)
	_check(player.inventory.stone + player.inventory.iron + player.inventory.coal > stock + 3.0, "Spieler füllt das Inventar")
	await _wait(60)
	_check(player.is_on_floor() and player.position.y < FLOOR - 1.0, "Spieler steht im eigenen Loch (%.1f)" % player.position.y)

	# Aiming and placing with the player's own tool.
	player.position = Vector3(0.5, FLOOR + 0.3, 3.4)
	player.rotation.y = 0.0
	player.camera.rotation.x = -1.0
	player.inventory.stone = 10.0
	player.select_item("foundation")
	await _wait(30)
	var count := world.foundations.size()
	player.use_tool()
	_check(world.foundations.size() == count + 1 and is_equal_approx(player.inventory.stone, 6.0), "Spieler legt eine Foundation")
	await _wait(2)
	player.dismantle()
	_check(player.inventory.foundation == 1.0, "Abbauen legt die Foundation ins Inventar")
	player.use_tool()
	_check(player.inventory.foundation == 0.0 and is_equal_approx(player.inventory.stone, 6.0), "Vorrat aus dem Inventar wird zuerst verbraucht")
	await _wait(2)
	player.dismantle()

	# The foundation goes where the crosshair points, or to the nearest free place.
	var beside := Vector3(2.4, FLOOR, 0.6)
	_check(world.nearest_foundation_cell(beside) == Vector3i(2, FLOOR, 0), "Freier Platz am Fadenkreuz wird genommen")
	_check(world.nearest_foundation_cell(Vector3(1.8, FLOOR, 0.5)) == Vector3i(2, FLOOR, 0), "Belegter Platz rutscht nach rechts")
	_check(world.nearest_foundation_cell(Vector3(0.5, FLOOR, 1.9)) == Vector3i(0, FLOOR, 2), "Belegter Platz rutscht nach vorn")
	_check(world.nearest_foundation_cell(Vector3(30, FLOOR, 30)) == World.NO_CELL, "Im Fels gibt es keinen Platz")
	# Sweep the view: the preview must stay close to the crosshair everywhere in the cave.
	player.position = Vector3(-2.0, FLOOR + 0.3, 2.5)
	var shown := 0
	var far := 0
	for turn in 16:
		for tilt: float in [-1.2, -0.8, -0.5, -0.2, 0.0]:
			player.rotation.y = turn * TAU / 16.0
			player.camera.rotation.x = tilt
			await physics_frame
			var target := player._floor_point(player.aim())
			if target == Vector3.INF:
				continue
			var cell := world.nearest_foundation_cell(target)
			if cell != World.NO_CELL:
				shown += 1
				var middle := Vector3(cell) + Vector3(0.5, 0, 0.5)
				if Vector2(middle.x - target.x, middle.z - target.z).length() > 2.5:
					far += 1
	print("        %d von 80 Blickrichtungen mit Platz, %d davon weiter als 2,5 m weg" % [shown, far])
	_check(shown >= 70 and far <= 8, "Vorschau bleibt am Fadenkreuz")

	# How long it takes to dig a room of 4 x 4 x 2.5 metres.
	print("        Raum mit 40 m³ dauert etwa %d Sekunden" % _seconds_for_room(world))

	# Cheat mode: free, unhurt and through solid rock.
	for id: String in player.inventory:
		player.inventory[id] = 0.0
	player.set_cheating(true)
	_check(player._use_up("turbine") and player.inventory.turbine == 0.0, "Cheat: Bauen kostet nichts")
	world.cloud.time = PoisonCloud.DELAY + PoisonCloud.INFLOW
	player.fly_to_surface()
	await _wait(5)
	_check(world.air.is_outside(Vector3i(player.position.floor())), "Cheat: An der Oberfläche")
	await _wait(120)
	_check(player.poison == 1.0 and player.health == Player.MAX_HEALTH, "Cheat: Gift schadet nicht")
	player.position = Vector3(0, -10, 0)
	player.set_cheating(false)
	for i in 600:
		await physics_frame
		if world.is_ready_around(player.position) and player.is_on_floor():
			break
	_check(player.is_on_floor() and world.is_open(player.camera.global_position), "Cheat aus: nicht im Fels stecken geblieben (%.1f)" % player.position.y)

	print("FEHLER: %d" % _failed if _failed else "ALLE TESTS OK")
	quit(1 if _failed else 0)


## Digs like a player: always at the first rock in sight.
func _seconds_for_room(world: World) -> float:
	var strikes := 0
	for x in range(20, 24):
		for y: float in [-18.0, -19.0]:
			for z in range(20, 24):
				for i in 4:
					var spot := Vector3(x, y, z)
					if world.is_open(spot):
						break
					world.dig(spot)
					strikes += 1
	return strikes * Ground.DATA[Ground.STONE].seconds


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failed += 1
	print(("ok      " if ok else "FEHLER  ") + text)
