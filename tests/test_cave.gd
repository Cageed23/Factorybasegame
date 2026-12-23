class_name TestCave
## Digs a cave for the tests, deep below the safehouse and not connected to it.

const FLOOR := -20


static func dig(world: World) -> Air.Room:
	var area := AABB(Vector3(-12, FLOOR - 6, -12), Vector3(24, 16, 24))
	for i in 1500:
		if world.terrain.get_voxel_tool().is_area_editable(area) and world.is_ready_around(House.START):
			break
		await world.get_tree().physics_frame
	# Unbreakable rock would get in the way here, it has its own test.
	world.ground._hard.threshold = 2.0
	for y: float in [FLOOR + 1.0, FLOOR + 2.0, FLOOR + 3.0]:
		for z in range(-4, 5):
			for x in range(-4, 5):
				world.dig(Vector3(x, y, z))
	for z in range(-1, 2):
		for x in range(-1, 2):
			world.place_foundation(Vector3i(x, FLOOR, z))
	return world.air.room_at(Vector3(0, FLOOR + 1, 0))


## Puts the player into the cave and waits until the ground is ready.
static func enter(player: Player, tree: SceneTree) -> void:
	player.position = Vector3(0.5, FLOOR + 0.4, 2.5)
	player.rotation.y = 0.0
	for i in 1500:
		await tree.physics_frame
		if player.world.is_ready_around(player.position) and player.is_on_floor():
			return
