extends Node3D
## Builds the scene: poisoned sky, voxel world, player and HUD.

var world := World.new()
var player := Player.new()
var hud := Hud.new()

var _environment := Environment.new()
var _sun := DirectionalLight3D.new()


func _ready() -> void:
	_create_environment()
	add_child(world)

	player.world = world
	add_child(player)

	# Emergency light of the start room.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.55, 0.3)
	lamp.light_energy = 1.4
	lamp.omni_range = 11.0
	lamp.position = Vector3(0.5, WorldGenerator.START_CENTER.y + 1.3, 0.5)
	add_child(lamp)

	hud.player = player
	add_child(hud)
	hud.show_message("Dein Sauerstoff geht zur Neige. Sammle Eisen und Kohle und baue Generator, Luftturbine und Luftfilter.", 14.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Poison gas shows as thick yellow-green fog.
func _process(delta: float) -> void:
	var blend := minf(delta * 2.0, 1.0)
	var outside := player.room == null
	var density := 0.022 if outside else lerpf(0.018, 0.09, player.poison)
	_environment.fog_density = lerpf(_environment.fog_density, density, blend)
	# The dim sun only shines outside, it would light the caves through the rock.
	_sun.visible = outside
	_environment.fog_light_color = _environment.fog_light_color.lerp(
			Color(0.16, 0.17, 0.08).lerp(Color(0.34, 0.36, 0.14), player.poison), blend)


func _create_environment() -> void:
	_sun.light_color = Color(0.95, 0.85, 0.5)
	_sun.light_energy = 0.8
	_sun.rotation = Vector3(-0.6, 0.7, 0)
	_sun.visible = false
	add_child(_sun)
	var environment := _environment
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
