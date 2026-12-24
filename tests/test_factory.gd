extends SceneTree
## Checks inventory, crafting, drill, belts, smelter, crate and goals without a window:
## godot --headless --path . --script res://tests/test_factory.gd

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
	var room := await TestCave.dig(world)
	room.oxygen = room.volume()
	for z in range(-4, 4):
		for x in range(-4, 4):
			world.place_foundation(Vector3i(x, FLOOR, z))

	# Crafting and the inventory.
	player.inventory.ingot = 10.0
	player.inventory.stone = 20.0
	_check(not player.craft("smelter") or player.inventory.stone == 0.0, "Schmelzofen kostet 20 Gestein")
	_check(player.inventory.smelter == 1.0 and not player.can_craft("smelter"), "Er liegt im Inventar, ein zweiter geht nicht")
	player.craft("belt")
	_check(player.inventory.belt == 2.0 and player.inventory.ingot == 9.0, "Ein Barren gibt zwei Förderbänder")
	_check(not player._use_up("turbine"), "Maschinen muss man vorher herstellen")
	player.inventory.pipe = 0.0
	_check(player._use_up("pipe") and player.inventory.pipe == 1.0 and player.inventory.ingot == 8.0, "Kleinteile entstehen beim Bauen")

	# The screen: the number keys fill the bar.
	var screen: InventoryScreen = main.hud.find_children("*", "InventoryScreen", true, false)[0]
	_press(KEY_5)
	_check(player.tool() == "pipe", "Taste 5 wählt das Rohr")
	_press(KEY_TAB)
	_check(screen.visible, "Tab öffnet das Inventar")
	player.inventory.wood = 8.0
	screen.refresh()
	screen._recipes.crate.button.pressed.emit()
	_check(player.inventory.crate == 1.0 and screen._recipes.crate.button.disabled, "Der Knopf stellt ein Lager her")
	screen._describe("drill")
	_press(KEY_0)
	_check(player.quickbar[9] == "drill" and not player.quickbar.has("filter"), "Erzbohrer liegt auf der 0")
	screen.put_in_bar("drill", 0)
	_check(player.quickbar[0] == "drill" and player.quickbar[9] == "dig", "Plätze werden getauscht")
	screen.put_in_bar("iron", 3)
	_check(player.quickbar[3] == "foundation", "Rohstoffe kommen nicht in die Leiste")
	_press(KEY_TAB)
	_check(not screen.visible, "Tab schließt es wieder")

	# Every front has two cells right in front of the machine.
	for turns in 4:
		var machine := Machine.create("smelter", Vector3i.ZERO, turns)
		var cells := machine.front_cells()
		var ok := cells.size() == 2
		for cell in cells:
			ok = ok and Vector3(cell).distance_to(Vector3(0.5, 0, 0.5) + Vector3(machine.front()) * 1.5) < 0.6
		_check(ok, "Vorderseite passt nach %d Drehungen" % turns)
		machine.free()

	# Drill (iron) -> belt -> smelter -> belt around a corner -> crate.
	var generator := world.place_machine("generator", Vector3i(-4, FLOOR, -4))
	generator.add("coal", 20.0)
	var drill := world.place_machine("drill", Vector3i(-1, FLOOR, -4), 1)
	drill.ore = "iron"
	_check(drill.front() == Vector3i.RIGHT, "Bohrer schaut nach rechts")
	world.place_belt(Vector3i(1, FLOOR, -4), Vector3i.RIGHT)
	var smelter := world.place_machine("smelter", Vector3i(2, FLOOR, -4))
	smelter.add("coal", 5.0)
	_check(world.place_belt(Vector3i(2, FLOOR, -4), Vector3i.RIGHT) == null, "Kein Band unter einer Maschine")
	world.place_belt(Vector3i(2, FLOOR, -2), Vector3i.BACK)
	world.place_belt(Vector3i(2, FLOOR, -1), Vector3i.LEFT)
	world.place_belt(Vector3i(1, FLOOR, -1), Vector3i.LEFT)
	var crate := world.place_machine("crate", Vector3i(-1, FLOOR, -2), 2)
	_check(crate != null and smelter != null, "Alle Maschinen stehen")
	for i in 700:
		world._physics_process(0.1)
	print("        Nach 70 s: %d Barren im Lager" % crate.amount("ingot"))
	_check(crate.amount("ingot") >= 15.0 and crate.amount("ingot") <= 24.0, "Aus Erz werden von selbst Barren im Lager")
	_check(crate.amount("iron") == 0.0 and drill.powered, "Das Erz bleibt im Ofen")

	# Nothing gets lost when the way is blocked.
	world.remove_belt(world.belts[Vector3i(1, FLOOR, -1)])
	for i in 200:
		world._physics_process(0.1)
	var waiting: Belt = world.belts[Vector3i(2, FLOOR, -1)]
	_check(waiting.items.size() == 2 and smelter.amount("ingot") > 1.0, "Am Ende der Strecke stauen sich die Barren")
	_check(waiting.items[0].at - waiting.items[1].at >= Belt.SPACING - 0.01, "Sie halten Abstand")

	# Coal by belt keeps the generator alive.
	world.place_belt(Vector3i(-4, FLOOR, -2), Vector3i.FORWARD)
	generator.stock.coal = 5.0
	_check(not world.is_fuel_automatic, "Noch bringt kein Band Kohle")
	world.belts[Vector3i(-4, FLOOR, -2)].put("coal", Vector3i.FORWARD)
	for i in 20:
		world._physics_process(0.1)
	_check(world.is_fuel_automatic and generator.amount("coal") > 5.5, "Das Band füllt den Generator")

	# Lamps show power and air.
	var lamp := world.place_lamp(Vector3(0, FLOOR + 0.1, 2.5), Vector3.UP)
	room = world.air.room_at(lamp.air_point())
	room.oxygen = room.volume()
	room.poison = 0.0
	generator.stock.coal = 20.0
	world._physics_process(0.1)
	_check(lamp.state == Lamp.State.GOOD, "Lampe: " + lamp.status())
	generator.stock.coal = 3.0
	world._physics_process(0.1)
	_check(lamp.state == Lamp.State.WEAK, "Lampe: " + lamp.status())
	generator.stock.coal = 20.0
	room.oxygen = room.volume() * 0.1
	world._physics_process(0.1)
	_check(lamp.state == Lamp.State.THIN_AIR, "Lampe: " + lamp.status())
	room.poison = room.volume() * 0.12
	world._physics_process(0.1)
	_check(lamp.state == Lamp.State.POISON, "Lampe: " + lamp.status())
	_check(room.poison_share() < Player.MAX_POISON, "Sie warnt, bevor das Gift schadet")
	generator.stock.coal = 0.0
	world._physics_process(0.1)
	_check(lamp.state == Lamp.State.NO_POWER and world.has_power_failed(), "Lampe: " + lamp.status())
	room.oxygen = room.volume()
	room.poison = 0.0
	generator.stock.coal = 20.0

	# Hanging one with the tool, and taking it down again.
	await TestCave.enter(player, self)
	player.position = Vector3(-2.5, FLOOR + 0.3, 2.5)
	player.rotation.y = PI / 2.0
	player.camera.rotation.x = 0.0
	player.inventory.lamp = 1.0
	player.select_item("lamp")
	await _wait(3)
	player.use_tool()
	_check(world.lamps.size() == 2 and player.inventory.lamp == 0.0, "Spieler hängt eine Lampe an die Wand")
	await _wait(3)
	_check(player.aim().get("collider") is Lamp, "Lampe im Blick")
	player.dismantle()
	_check(world.lamps.size() == 1 and player.inventory.lamp == 1.0, "X legt sie ins Inventar zurück")

	# E empties and fills, X gives everything back.
	await TestCave.enter(player, self)
	player.position = Vector3(3.0, FLOOR + 0.3, 0.5)
	player.rotation.y = 0.0
	player.camera.rotation.x = -0.25
	player.inventory.iron = 7.0
	await _wait(3)
	_check(player.aim().get("collider") == smelter, "Ofen im Blick")
	var ready := floorf(smelter.amount("ingot"))
	var before: float = player.inventory.ingot
	player.interact()
	_check(player.inventory.ingot == before + ready and player.inventory.iron == 0.0, "E holt Barren und füllt Erz ein")
	player.dismantle()
	_check(player.inventory.smelter == 2.0 and player.inventory.iron >= 6.0, "X legt den Ofen samt Inhalt ins Inventar")

	# The scanner finds real ore.
	for id: String in ["iron", "coal"]:
		var time := Time.get_ticks_msec()
		var place := world.find_ore(id, player.position, Player.SCAN_REACH)
		_check(place != Vector3.INF and world.material_at(place) == id, "%s gefunden, %.0f m entfernt, %d ms" % [
				id, place.distance_to(player.position), Time.get_ticks_msec() - time])
		var below := world.ore_below(Vector3i(place) + Vector3i(-1, 2, -1))
		_check(below != "stone", "Ein Bohrer darüber fördert %s" % below)

	# Goals go on one by one.
	var goals: Goals = main.hud.goals
	_check(not goals.is_finished() and goals.text() != "", "Ziel: " + goals.text().replace("\n", " "))
	for id: String in player.collected:
		player.collected[id] = 100.0
	world.place_machine("smelter", Vector3i(2, FLOOR, -4))
	for i in 12:
		goals.update()
	_check(goals._index == 7, "Ziele folgen dem Spielstand (%d)" % goals._index)

	print("FEHLER: %d" % _failed if _failed else "ALLE TESTS OK")
	quit(1 if _failed else 0)


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failed += 1
	print(("ok      " if ok else "FEHLER  ") + text)
