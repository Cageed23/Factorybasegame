extends SceneTree
## Plays through the core loop without a window:
## godot --headless --path . --script res://tests/test_building.gd

const FLOOR := WorldGenerator.START_FLOOR

var _failed := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var world: World = main.world
	var player: Player = main.player
	for i in 1200:
		if world.is_ready_around(player.global_position):
			break
		await physics_frame
	_check(world.is_ready_around(player.global_position), "Welt wird geladen")
	await _wait(60)
	_check(player.is_on_floor(), "Spieler steht auf dem Boden")

	# Solid rock behind the start cave.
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
	for i in 8:
		player.update_dig(true, player.aim(), 1.0)
		await _wait(15)
	_check(player.inventory.stone + player.inventory.iron + player.inventory.coal > stock + 3.0, "Spieler füllt das Inventar")
	await _wait(60)
	_check(player.is_on_floor() and player.position.y < FLOOR - 1.0, "Spieler steht im eigenen Loch (%.1f)" % player.position.y)

	# Aiming and placing with the player's own tool.
	player.position = Vector3(0.5, FLOOR + 0.3, 3.4)
	player.rotation.y = 0.0
	player.camera.rotation.x = -1.0
	player.inventory.stone = 10.0
	player.select_tool(Player.TOOLS.find("foundation"))
	await _wait(30)
	var count := world.foundations.size()
	player.use_tool()
	_check(world.foundations.size() == count + 1 and is_equal_approx(player.inventory.stone, 6.0), "Spieler legt eine Foundation")
	await _wait(2)
	player.dismantle()
	_check(is_equal_approx(player.inventory.stone, 10.0), "Abbauen gibt Material zurück")

	print("FEHLER: %d" % _failed if _failed else "ALLE TESTS OK")
	quit(1 if _failed else 0)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failed += 1
	print(("ok      " if ok else "FEHLER  ") + text)
