extends Node3D
## Builds the scene: poisoned sky, voxel world, player and HUD.

var world := World.new()
var player := Player.new()
var hud := Hud.new()


func _ready() -> void:
	_create_environment()
	add_child(world)

	player.world = world
	player.position = Vector3(0.5, WorldGenerator.START_ROOM.position.y + 0.1, 3.0)
	add_child(player)

	# Emergency light of the start room.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.55, 0.3)
	lamp.light_energy = 1.4
	lamp.omni_range = 11.0
	lamp.position = Vector3(0.5, WorldGenerator.START_ROOM.end.y - 0.4, 0.5)
	add_child(lamp)

	hud.player = player
	add_child(hud)
	hud.show_message("Hebe einen Raum aus, lege Foundations und stelle Generator und Luftfilter auf.", 10.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _create_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.34, 0.36, 0.14)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.62, 0.7)
	environment.ambient_light_energy = 0.22
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.16, 0.17, 0.08)
	environment.fog_density = 0.018
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var node := WorldEnvironment.new()
	node.environment = environment
	add_child(node)
