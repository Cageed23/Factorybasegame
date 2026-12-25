extends SceneTree
## Checks trips to the surface, gas mask, food, planters and poison burner without a window:
## godot --headless --path . --script res://tests/test_garden.gd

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

	# Plants in the valley.
	var potatoes := world.plants.filter(func(plant: WildPlant) -> bool: return plant.kind == "potato")
	var flowers := world.plants.filter(func(plant: WildPlant) -> bool: return plant.kind == "blossom")
	_check(potatoes.size() == 18 and flowers.size() == 22, "Alle Pflanzen haben Platz (%d, %d)" % [potatoes.size(), flowers.size()])
	_check(potatoes[0].is_ripe() and not flowers[0].is_ripe(), "Kartoffeln sind reif, Giftblüten noch nicht")
	for i in 100:
		world._physics_process(1.0)
	_check(flowers[0].growth == 0.0, "Ohne Gift wachsen keine Giftblüten")
	world.cloud.time = PoisonCloud.DELAY + PoisonCloud.INFLOW
	for i in 30:
		world._physics_process(1.0)
	_check(flowers.all(func(plant: WildPlant) -> bool: return plant.is_ripe()), "Im Gift blühen sie auf")

	# Picking one with E.
	player.set_physics_process(false)
	var plant: WildPlant = potatoes[0]
	player.position = plant.position + Vector3(0, 0.2, 1.6)
	player.rotation.y = 0.0
	player.camera.rotation.x = -0.6
	for i in 3:
		await physics_frame
	player.interact()
	_check(player.inventory.seed == 1.0 and player.inventory.potato == 2.0, "E erntet Kartoffeln und einen Samen")
	player.interact()
	_check(player.inventory.seed == 1.0, "Danach ist die Pflanze leer")

	# Outside without and with the mask.
	player.health = 100.0
	for i in 20:
		player._breathe(1.0)
	_check(player.health < 75.0, "Ohne Maske schadet das Gift schnell (%d)" % player.health)
	print("        Draußen überlebst du ohne Maske %d Sekunden" % (Player.MAX_HEALTH / Player.POISONING))
	player.health = 80.0
	player.inventory.mask = 1.0
	player.inventory.cartridge = 1.0
	player.toggle_mask()
	var seconds := 0
	var last := player.health
	while player.health >= last and seconds < 500:
		last = player.health
		player._breathe(1.0)
		seconds += 1
	_check(absf(seconds - Player.CARTRIDGE_SECONDS) <= 2.0 and player.inventory.cartridge == 0.0, "Eine Patrone hält %d Sekunden" % seconds)
	player.health = 30.0
	player.inventory.blossom = 2.0
	player.craft("stimpack")
	player.use_stimpack()
	_check(player.health == 80.0 and player.inventory.stimpack == 0.0, "Stimpack heilt 50")

	# Food.
	player.food = 0.5
	player.eat()
	_check(is_equal_approx(player.food, 0.7) and player.inventory.potato == 1.0, "Eine Kartoffel macht satt")

	# A planter needs a seed, lamps and clean air.
	for z in range(-4, 4):
		for x in range(-4, 4):
			world.place_foundation(Vector3i(x, FLOOR, z))
	room.oxygen = room.volume() * 0.5
	room.poison = 0.0
	var generator := world.place_machine("generator", Vector3i(-4, FLOOR, -4))
	generator.add("coal", 20.0)
	var planter := world.place_machine("planter", Vector3i(0, FLOOR, -2))
	for i in 10:
		world._physics_process(1.0)
	_check(is_equal_approx(room.oxygen_share(), 0.5), "Ohne Samen und Licht passiert nichts")
	planter.add("seed", 1.0)
	world.place_lamp(Vector3(0, FLOOR + 3, 1), Vector3.DOWN)
	world._physics_process(0.1)
	_check(planter.lamps == 1, planter.status().replace("\n", " "))
	world.place_lamp(Vector3(2, FLOOR + 3, 1), Vector3.DOWN)
	var before := room.oxygen
	for i in 245:
		generator.stock.coal = 20.0
		world._physics_process(1.0)
	_check(planter.amount("potato") == Machine.HARVEST, planter.status().replace("\n", " "))
	_check(is_equal_approx(room.oxygen - before, minf(245 * Machine.LEAF_OXYGEN, room.volume() - before)) or room.oxygen > before + 30.0,
			"Die Blätter machen Sauerstoff (+%.0f m³)" % (room.oxygen - before))
	print("        %.1f volle Tröge ersetzen, was du atmest" % (Player.BREATHING / Machine.LEAF_OXYGEN))
	generator.stock.coal = 0.0
	world._physics_process(0.1)
	world._physics_process(0.1)
	_check(planter.lamps == 0, "Ohne Strom steht der Garten im Dunkeln")

	# The burner turns poison into power and saves coal.
	generator.stock.coal = 10.0
	var burner := world.place_machine("burner", Vector3i(-2, FLOOR, -4))
	var filter := world.place_machine("filter", Vector3i(2, FLOOR, 0))
	room.poison = room.volume() * 0.3
	for i in 3:
		world._physics_process(1.0)
	var coal := generator.amount("coal")
	for i in 20:
		world._physics_process(1.0)
	_check(burner.powered and filter.powered and generator.amount("coal") == coal, "Giftbrenner spart Kohle: " + burner.status())
	room.poison = 0.0
	burner.gas = 0.0
	for i in 20:
		world._physics_process(1.0)
	_check(not burner.powered and generator.amount("coal") < coal, "Ohne Gift springt die Kohle ein")

	# Darkness: only lamps with power light up the cave. The flashlight needs batteries.
	player.position = Vector3(0.5, FLOOR + 0.4, 2.0)
	generator.stock.coal = 20.0
	world._physics_process(0.1)
	world._physics_process(0.1)
	player.update_flashlight(1.0)
	_check(player.is_in_light and player.charge == 1.0, "Lampen mit Strom leuchten, ausgeschaltet verbraucht die Taschenlampe nichts")
	generator.stock.coal = 0.0
	world._physics_process(0.1)
	world._physics_process(0.1)
	player.is_flashlight_on = true
	player.inventory.battery = 1.0
	player.update_flashlight(Player.BATTERY_SECONDS / 2.0)
	_check(not player.is_in_light and is_equal_approx(player.charge, 0.5), "Ohne Strom ist es dunkel, und die Batterie wird leer")
	player.update_flashlight(Player.BATTERY_SECONDS)
	_check(player.charge == 1.0 and player.inventory.battery == 0.0, "Die Ersatzbatterie kommt von selbst dran")
	player.update_flashlight(Player.BATTERY_SECONDS)
	_check(player.charge == 0.0 and player._flashlight.light_energy < 0.1, "Ohne Batterie glimmt sie nur noch")
	var backpack: WildPlant = world.plants.filter(func(find: WildPlant) -> bool: return find.kind == "backpack")[0]
	_check(backpack.pick() == {"battery": 2}, "Im Rucksack liegen Batterien")
	for i in 100:
		backpack.grow(1.0, 100.0)
	_check(backpack.pick().is_empty(), "Ein leerer Rucksack füllt sich nicht wieder")

	# Hunger.
	player.position = Vector3(0.5, FLOOR + 0.4, 3.0)
	room.oxygen = room.volume()
	player.food = 0.0
	player.health = 50.0
	for i in 10:
		player._breathe(1.0)
	_check(player.health < 50.0, "Mit leerem Magen verlierst du Gesundheit")

	print("FEHLER: %d" % _failed if _failed else "ALLE TESTS OK")
	quit(1 if _failed else 0)


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failed += 1
	print(("ok      " if ok else "FEHLER  ") + text)
