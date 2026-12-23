extends Node3D
## Builds the scene: forest, safehouse, voxel world, player, HUD, light and air.

## Daylight fades between these depths below the surface, in metres.
const DAYLIGHT_FADE_FROM := 0.5
const DAYLIGHT_FADE_TO := 9.0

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

	hud.player = player
	add_child(hud)
	hud.show_message("Die Luft im Wald ist vergiftet, und das Haus hält sie nicht ewig draußen.\n"
			+ "Grab dich durch die Luke im Boden nach unten.", 16.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Outside the air is clear with a hint of green. Below, daylight disappears
## and poison shows as thick fog.
func _process(delta: float) -> void:
	var head := player.camera.global_position
	var depth := world.air.hill_height(head.x, head.z) - head.y
	var daylight := 1.0 - smoothstep(DAYLIGHT_FADE_FROM, DAYLIGHT_FADE_TO, depth)
	var indoors := House.contains(head)
	_sun.light_energy = 1.1 * daylight
	_sun.visible = daylight > 0.0

	var cave_color := Color(0.10, 0.10, 0.09).lerp(Color(0.30, 0.36, 0.14), player.poison)
	var cave_density := lerpf(0.015, 0.06, player.poison)
	var blend := minf(delta * 3.0, 1.0)
	_environment.fog_light_color = _environment.fog_light_color.lerp(
			cave_color.lerp(Color(0.62, 0.72, 0.56), daylight), blend)
	_environment.fog_density = lerpf(_environment.fog_density,
			lerpf(cave_density, 0.009, daylight), blend)
	_environment.ambient_light_energy = lerpf(_environment.ambient_light_energy,
			lerpf(0.2, 0.35 if indoors else 0.75, daylight), blend)


func _create_environment() -> void:
	_sun.light_color = Color(1.0, 0.95, 0.80)
	_sun.rotation = Vector3(-0.75, 0.6, 0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 70.0
	add_child(_sun)

	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.42, 0.55, 0.53)
	sky.sky_horizon_color = Color(0.70, 0.79, 0.66)
	sky.ground_horizon_color = Color(0.62, 0.72, 0.56)
	sky.ground_bottom_color = Color(0.40, 0.46, 0.36)
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = Sky.new()
	_environment.sky.sky_material = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.66, 0.74, 0.70)
	_environment.ambient_light_energy = 0.35
	_environment.fog_enabled = true
	_environment.fog_light_color = Color(0.62, 0.72, 0.56)
	_environment.fog_density = 0.009
	_environment.fog_sky_affect = 0.0
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var node := WorldEnvironment.new()
	node.environment = _environment
	add_child(node)
