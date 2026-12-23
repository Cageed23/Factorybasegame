class_name Air
extends RefCounted
## Air in the caves. Connected open space forms one room with shared air.
## Digging makes a room bigger and its air thinner. A hole to the surface lets poison in.

## Share of oxygen the start cave has at the beginning.
const START_OXYGEN := 0.9
## Cubic metres per second that stream in through each open metre to the surface.
const BREACH_FLOW := 5.0

const SIDES: Array[Vector3i] = [
	Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]


class Room:
	## All open cells (used as a set). One cell is one cubic metre.
	var cells := {}
	## The cells that touch the open sky.
	var breaches := {}
	## Cubic metres of oxygen-rich air and of poison gas in the room.
	var oxygen := 0.0
	var poison := 0.0

	func volume() -> float:
		return float(cells.size())

	func oxygen_share() -> float:
		return oxygen / maxf(volume(), 1.0)

	func poison_share() -> float:
		return poison / maxf(volume(), 1.0)

	func add_oxygen(amount: float) -> void:
		oxygen = clampf(oxygen + amount, 0.0, volume())

	func add_poison(amount: float) -> void:
		poison = clampf(poison + amount, 0.0, volume())


var rooms: Array[Room] = []

var _room_of := {}
var _generator: WorldGenerator


func _init(generator: WorldGenerator) -> void:
	_generator = generator
	var reach := Vector3i(WorldGenerator.START_SIZE.ceil()) + Vector3i.ONE * 2
	var center := Vector3i(WorldGenerator.START_CENTER.round())
	var open: Array[Vector3i] = []
	for z in range(-reach.z, reach.z + 1):
		for y in range(-reach.y, reach.y + 1):
			for x in range(-reach.x, reach.x + 1):
				var cell := center + Vector3i(x, y, z)
				if generator.distance_at(Vector3(cell)) > 0.0:
					open.append(cell)
	open_cells(open)
	for room in rooms:
		room.oxygen = room.volume() * START_OXYGEN


func is_outside(cell: Vector3i) -> bool:
	return cell.y > hill_height(cell.x, cell.z)


## Height of the natural surface.
func hill_height(x: float, z: float) -> float:
	return _generator.hill_height(x, z)


## The room at a point, or null if there is none (in rock or outside).
func room_at(point: Vector3) -> Room:
	var corner := Vector3i(point.floor())
	for i in 8:
		var room: Room = _room_of.get(corner + Vector3i(i & 1, (i >> 1) & 1, (i >> 2) & 1))
		if room:
			return room
	return null


## Call this when rock was removed. Joins rooms that are now connected.
func open_cells(cells: Array[Vector3i]) -> void:
	for cell in cells:
		if is_outside(cell) or _room_of.has(cell):
			continue
		var room: Room = null
		var breach := false
		for side in SIDES:
			var neighbour: Room = _room_of.get(cell + side)
			if neighbour and neighbour != room:
				room = _merge(room, neighbour) if room else neighbour
			breach = breach or is_outside(cell + side)
		if room == null:
			room = Room.new()
			rooms.append(room)
		room.cells[cell] = true
		_room_of[cell] = room
		if breach:
			room.breaches[cell] = true


## Call this when rock was added. Splits rooms that are now separated.
func close_cells(cells: Array[Vector3i]) -> void:
	var affected := {}
	for cell in cells:
		var room: Room = _room_of.get(cell)
		if room == null:
			continue
		# The rock pushes its share of the air out, so the mixture stays the same.
		var remaining := 1.0 - 1.0 / room.volume()
		room.oxygen *= remaining
		room.poison *= remaining
		room.cells.erase(cell)
		room.breaches.erase(cell)
		_room_of.erase(cell)
		affected[room] = true
	for room: Room in affected:
		_split(room)


func step(delta: float) -> void:
	for room in rooms:
		if room.breaches.is_empty():
			continue
		var exchanged := minf(BREACH_FLOW * room.breaches.size() * delta / room.volume(), 1.0)
		room.oxygen = lerpf(room.oxygen, room.volume(), exchanged)
		room.poison = lerpf(room.poison, room.volume(), exchanged)


func _merge(a: Room, b: Room) -> Room:
	var big := a if a.cells.size() >= b.cells.size() else b
	var small := b if big == a else a
	for cell: Vector3i in small.cells:
		_room_of[cell] = big
	big.cells.merge(small.cells)
	big.breaches.merge(small.breaches)
	big.oxygen += small.oxygen
	big.poison += small.poison
	rooms.erase(small)
	return big


func _split(room: Room) -> void:
	rooms.erase(room)
	var oxygen := room.oxygen_share()
	var poison := room.poison_share()
	var left := room.cells.duplicate()
	while not left.is_empty():
		var part := Room.new()
		var queue: Array[Vector3i] = [left.keys()[0]]
		left.erase(queue[0])
		while not queue.is_empty():
			var cell: Vector3i = queue.pop_back()
			part.cells[cell] = true
			_room_of[cell] = part
			if room.breaches.has(cell):
				part.breaches[cell] = true
			for side in SIDES:
				if left.erase(cell + side):
					queue.append(cell + side)
		part.oxygen = part.volume() * oxygen
		part.poison = part.volume() * poison
		rooms.append(part)
