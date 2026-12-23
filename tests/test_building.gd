extends SceneTree
## Plays through the core loop without a window:
## godot --headless --path . --script res://tests/test_building.gd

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
	for i in 60:
		await physics_frame
	_check(player.is_on_floor(), "Spieler steht auf dem Boden")

	# Dig a 4x3x4 room into the wall behind the start room.
	var floor_y := int(WorldGenerator.START_ROOM.position.y)
	for z in range(-8, -4):
		for y in range(floor_y, floor_y + 3):
			for x in range(0, 4):
				_check(world.dig(Vector3i(x, y, z)) != Blocks.AIR, "Block %d,%d,%d abgebaut" % [x, y, z], true)
	_check(world.get_block(Vector3i(1, floor_y, -6)) == Blocks.AIR, "Raum ist hohl")

	var spot := Vector3i(1, floor_y, -7)
	_check(world.place_machine("generator", spot) == null, "Maschine ohne Foundation abgelehnt")
	for z in 2:
		for x in 2:
			_check(world.place_foundation(spot + Vector3i(x, -1, z)), "Foundation gelegt", true)
	_check(not world.can_place_foundation(Vector3i(20, floor_y, 20)), "Keine Foundation im massiven Fels")
	var generator := world.place_machine("generator", spot)
	_check(generator != null and generator.powered, "Generator läuft")
	_check(world.place_machine("filter", spot) == null, "Besetzter Platz abgelehnt")
	_check(world.dig(spot + Vector3i.DOWN) == Blocks.AIR, "Foundation unter Maschine geschützt")

	var filter := world.place_machine("filter", Vector3i(0, floor_y, 0))
	_check(filter != null and filter.powered, "Luftfilter hat Strom")
	world.remove_machine(generator)
	_check(not filter.powered, "Ohne Generator kein Strom")

	# Dig through the player, the way the mouse does.
	player.camera.rotation.x = -1.5
	player.position = Vector3(3.5, floor_y + 0.1, 3.5)
	for i in 10:
		await physics_frame
	var before: int = player.inventory.stone + player.inventory.iron + player.inventory.coal
	for i in 120:
		player.update_dig(true, 1.0 / 60.0)
	_check(player.inventory.stone + player.inventory.iron + player.inventory.coal > before, "Abbau füllt das Inventar")

	print("FEHLER: %d" % _failed if _failed else "ALLE TESTS OK")
	quit(1 if _failed else 0)


func _check(ok: bool, text: String, quiet := false) -> void:
	if not ok:
		_failed += 1
	if not ok or not quiet:
		print(("ok      " if ok else "FEHLER  ") + text)
