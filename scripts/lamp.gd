class_name Lamp
extends StaticBody3D
## A mine lamp for walls, floors and ceilings. Its light tells how the room is doing:
## warm = all is well, flickering = power is running out, dark = no power,
## green = poison in the air, blue = little oxygen.
## The colours for air are the same as those of the gauges in the HUD.

enum State {GOOD, WEAK, POISON, THIN_AIR, NO_POWER}

const LOOKS := {
	State.GOOD: {"text": "Strom und Luft sind gut", "color": Color(1.0, 0.80, 0.55), "energy": 1.8},
	State.WEAK: {"text": "der Strom wird knapp", "color": Color(1.0, 0.62, 0.28), "energy": 1.5},
	State.POISON: {"text": "Gift in der Luft", "color": Color(0.62, 0.90, 0.18), "energy": 1.7},
	State.THIN_AIR: {"text": "wenig Sauerstoff", "color": Color(0.35, 0.62, 1.0), "energy": 1.7},
	State.NO_POWER: {"text": "kein Strom", "color": Color(1.0, 0.10, 0.05), "energy": 0.0},
}
## The lamp warns a little before the air starts to do harm.
const POISON_WARNING := 0.08
const RANGE := 10.0

var state := State.GOOD
var _time := 0.0
var _light := OmniLight3D.new()
var _glass := StandardMaterial3D.new()


static func create(at: Vector3, normal: Vector3) -> Lamp:
	var lamp := Lamp.new()
	lamp.position = at
	# Its own up direction points away from the wall.
	lamp.basis = Basis(Quaternion(Vector3.UP, normal)) if normal.y > -0.999 else Basis(Vector3.RIGHT, PI)
	lamp.collision_layer = Ladder.LAYER
	lamp.collision_mask = 0
	lamp._build()
	return lamp


## The point in the room whose air the lamp watches.
func air_point() -> Vector3:
	return position + basis.y * 0.5


## Decides what the lamp shows. No power beats everything, then comes the air.
func check(supply: int, is_weak: bool, oxygen: float, poison: float) -> void:
	if supply <= 0:
		state = State.NO_POWER
	elif poison > POISON_WARNING:
		state = State.POISON
	elif oxygen < Player.LOW_OXYGEN:
		state = State.THIN_AIR
	else:
		state = State.WEAK if is_weak else State.GOOD


func is_lit() -> bool:
	return state != State.NO_POWER


func status() -> String:
	return "Grubenlampe: " + LOOKS[state].text


func _process(delta: float) -> void:
	_time += delta
	var look: Dictionary = LOOKS[state]
	var energy: float = look.energy
	match state:
		State.WEAK:
			# Irregular dips, like a bad contact.
			energy *= 0.35 if sin(_time * 11.0) + sin(_time * 17.3) > 1.1 else 1.0
	var blend := minf(delta * 12.0, 1.0)
	_light.light_color = _light.light_color.lerp(look.color, blend)
	_light.light_energy = lerpf(_light.light_energy, energy, blend)
	_glass.emission = _light.light_color
	# Without power only the wire still glimmers. It lights up nothing.
	_glass.emission_energy_multiplier = maxf(_light.light_energy * 1.6, 0.12)


func _build() -> void:
	var dark := Machine._metal(Color(0.14, 0.15, 0.16))
	Machine._cylinder(self, 0.16, 0.06, Vector3(0, 0.03, 0), dark)
	Machine._cylinder(self, 0.09, 0.22, Vector3(0, 0.17, 0), _glass)
	Machine._cylinder(self, 0.12, 0.05, Vector3(0, 0.30, 0), dark)
	for i in 4:
		var side := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 2.0) * 0.115
		Machine._box(self, Vector3(0.02, 0.26, 0.02), side + Vector3.UP * 0.17, dark)
	_glass.albedo_color = Color(0.9, 0.85, 0.75)
	_glass.emission_enabled = true
	_glass.emission = LOOKS[state].color
	_glass.emission_energy_multiplier = 2.0
	_light.light_color = LOOKS[state].color
	_light.light_energy = 0.0
	_light.omni_range = RANGE
	_light.position.y = 0.5
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 45.0
	add_child(_light)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.36, 0.36, 0.36)
	shape.position.y = 0.18
	add_child(shape)
