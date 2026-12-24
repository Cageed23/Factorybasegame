class_name Air
extends RefCounted
## Air in the safehouse and the caves. Connected open space forms one room with shared air.
## Digging makes a room bigger and its air thinner. A hole to the surface lets poison in.

## Cubic metres per second that stream in through each open metre to the surface,
## through the open door of the safehouse, and through its old walls.
const BREACH_FLOW := 5.0
const DOOR_FLOW := 1.0
const WALL_FLOW := 0.18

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

var is_door_open := false

var _room_of := {}
## The grid points inside the safehouse (used as a set).
var _house := {}
var _generator: WorldGenerator
var _cloud: PoisonCloud


func _init(generator: WorldGenerator, cloud: PoisonCloud) -> void:
	_generator = generator
	_cloud = cloud
	var room := Room.new()
	for cell in House.cells():
		_house[cell] = true
		_room_of[cell] = room
		room.cells[cell] = true
	room.oxygen = room.volume()
	rooms.append(room)


func is_outside(cell: Vector3i) -> bool:
	return cell.y > hill_height(cell.x, cell.z) and not _house.has(cell)


## Height of the natural surface.
func hill_height(x: float, z: float) -> float:
	return _generator.hill_height(x, z)


## The room at a point, or null if there is none (in rock or outside).
func room_at(point: Vector3) -> Room:
	if House.contains(point):
		return house_room()
	if point.y > hill_height(point.x, point.z):
		return null
	var corner := Vector3i(point.floor())
	for i in 8:
		var room: Room = _room_of.get(corner + Vector3i(i & 1, (i >> 1) & 1, (i >> 2) & 1))
		if room:
			return room
	return null


## The room the safehouse belongs to. Caves below it are part of it
## until something closes the way.
func house_room() -> Room:
	return _room_of[House.cells()[0]]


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
		if not room.breaches.is_empty():
			_let_in(room, BREACH_FLOW * room.breaches.size() * delta, room.breaches.keys()[0])
	_let_in(house_room(), (WALL_FLOW + (DOOR_FLOW if is_door_open else 0.0)) * delta, Vector3i.ZERO)


## Replaces some of the room's air with air from outside, as poisonous as it is there.
func _let_in(room: Room, amount: float, at: Vector3i) -> void:
	var exchanged := minf(amount / room.volume(), 1.0)
	room.oxygen = lerpf(room.oxygen, room.volume(), exchanged)
	room.poison = lerpf(room.poison, room.volume() * _cloud.share_at(Vector3(at)), exchanged)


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
