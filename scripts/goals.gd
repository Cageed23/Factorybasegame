class_name Goals
extends RefCounted
## A trail of goals that leads through the start. One is shown at a time.
## To add one, append a line in _init().

signal reached(text: String)

## Each goal: text, done (function that returns true) and needs (items to collect).
var _goals: Array[Dictionary] = []
var _index := 0
var _player: Player
var _world: World


func _init(player: Player) -> void:
	_player = player
	_world = player.world
	_add("Grab dich durch die Luke im Boden nach unten. L macht Licht", _has.bind({"stone": 20}))
	_add("Suche mit V nach Erz und bau es ab", _has.bind({"iron": 10, "coal": 5}))
	_add("Heb einen Raum aus und lege 4 Foundations (Taste 4)", func() -> bool: return _world.foundations.size() >= 4)
	_add("Stelle mit Tab einen Schmelzofen her und bau ihn auf", _built.bind("smelter"))
	_add("Fülle den Ofen mit E und hol Eisenbarren heraus", _has.bind({"ingot": 10}))
	_add("Baue einen Generator und fülle ihn mit Kohle", _runs.bind("generator"))
	_add("Häng eine Grubenlampe auf (Tab). Sie zeigt, wie es dem Raum geht",
			func() -> bool: return not _world.lamps.is_empty())
	_add("Baue eine Luftturbine und führe Rohre bis nach draußen", _runs.bind("turbine"))
	_add("Baue einen Luftfilter gegen das Gift", _runs.bind("filter"))
	_add("Stelle eine Gasmaske und zwei Filterpatronen her (Tab)",
			func() -> bool: return _player.inventory.mask >= 1.0 and _player.mask_seconds() >= 150.0)
	_add("Such im Tal nach Wildkartoffeln und alten Rucksäcken", _has.bind({"seed": 2, "battery": 2}))
	_add("Baue einen Pflanztrog mit zwei Lampen und pflanze einen Samen (E)", _grows)
	_add("Hol einen Erzbohrer aus dem Inventar (Tab) und setz ihn über eine Ader", _runs.bind("drill"))
	_add("Lass ein Förderband Kohle in den Generator bringen", func() -> bool: return _world.is_fuel_automatic)
	_add("Setz die Maske auf (G) und hol Giftblüten aus dem vergifteten Tal", _has.bind({"blossom": 8}))
	_add("Baue einen Giftbrenner. Er macht aus Gift Strom", _runs.bind("burner"))


## Call this regularly.
func update() -> void:
	if not is_finished() and _goals[_index].done.call():
		_index += 1
		reached.emit(_goals[_index - 1].text)


func is_finished() -> bool:
	return _index >= _goals.size()


func title() -> String:
	return "Ziel %d von %d" % [_index + 1, _goals.size()] if not is_finished() else "Alle Ziele erreicht"


func text() -> String:
	if is_finished():
		return "Dein Bunker atmet von selbst. Bau ihn aus, wie du willst."
	var goal := _goals[_index]
	var parts: PackedStringArray = []
	for item: String in goal.needs:
		parts.append("%s %d/%d" % [Items.DATA[item].name,
				mini(int(_player.collected[item]), goal.needs[item]), goal.needs[item]])
	return goal.text + ("" if parts.is_empty() else "\n" + ", ".join(parts))


func _add(goal: String, done: Callable) -> void:
	var bound := done.get_bound_arguments()
	_goals.append({"text": goal, "done": done,
			"needs": bound[0] if bound.size() > 0 and bound[0] is Dictionary else {}})


func _has(needs: Dictionary) -> bool:
	return needs.keys().all(func(item: String) -> bool: return _player.collected[item] >= needs[item])


func _built(type: String) -> bool:
	return _world.machine_list.any(func(machine: Machine) -> bool: return machine.type == type)


func _runs(type: String) -> bool:
	return _world.machine_list.any(func(machine: Machine) -> bool:
		return machine.type == type and machine.powered and (type != "turbine" or machine.has_intake))


func _grows() -> bool:
	return _world.machine_list.any(func(machine: Machine) -> bool:
		return machine.type == "planter" and machine.amount("seed") >= 1.0 and machine.lamps > 0)
