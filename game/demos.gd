# The scenes behind "Demos" on the title screen. Each one sets up a small situation on a
# normal one-player map. To add one: an entry in LIST and a _setup_<id> function.
extends RefCounted

const LIST := [
	{"id": "battle", "name": "Robot battle",
		"about": "Two equal squads fight it out.",
		"caption": "Robot battle\nYour squad is on the left and red is on the right. Units pick their own targets,\nor select yours and right-click to take over."},
	{"id": "signal", "name": "Signal loss",
		"about": "Why long cables need a repeater.",
		"caption": "Signal loss\nBoth data centers have the same solar panels and the same length of cable.\nEach cable tile loses 5%, so only the line with a repeater still works.\nHover over things to see their numbers."},
	{"id": "wood", "name": "Lumber rush",
		"about": "Twelve workers clear a grove.",
		"caption": "Lumber rush\nTwelve workers cut trees and carry the wood home on their own."},
]

const SQUAD := ["tank", "tank", "cyborg", "cyborg", "cyborg", "dog", "dog", "drone1", "drone2"]

var main
var id := ""
var origin := Vector2i.ZERO   # bottom corner of the cleared area
var over := false


static func info(demo_id: String) -> Dictionary:
	for entry in LIST:
		if entry.id == demo_id:
			return entry
	return {}


func setup(game, demo_id: String) -> void:
	main = game
	id = demo_id
	call("_setup_" + id)


func tick() -> void:
	if id == "battle" and not over:
		_tick_battle()


func _look_at(cell: Vector2, zoom: float) -> void:
	main.camera.position = main.cell_to_world(cell)
	main.camera.zoom = Vector2(zoom, zoom)


# Finds the closest dry, unbuilt rectangle to the start and removes the trees and rocks in it.
func _clear_area(w: int, h: int) -> void:
	var home: Vector2i = main.starts[0]
	var best := INF
	for dx in range(-45, 46):
		for dy in range(-45, 46):
			var corner := home + Vector2i(dx, dy)
			var distance := Vector2(corner + Vector2i(w, h) / 2 - home).length()
			if distance < best and _is_open(corner, w, h):
				best = distance
				origin = corner
	for x in w:
		for y in h:
			var cell := origin + Vector2i(x, y)
			if main.deposits.has(cell):
				main._deplete(cell)


func _is_open(corner: Vector2i, w: int, h: int) -> bool:
	for x in w:
		for y in h:
			var cell := corner + Vector2i(x, y)
			if not main.in_map(cell) or main.water_depth.has(cell) or main.occupied.has(cell):
				return false
	for unit in main.units:
		if Rect2i(corner, Vector2i(w, h)).has_point(main.world_to_cell(unit.node.position)):
			return false
	return true


func _setup_wood() -> void:
	var home: Vector2i = main.starts[0]
	for i in range(200):
		if main.units.size() >= 12:
			break
		var cell := home + Vector2i(-6 + i % 10, 7 + i / 10)
		if main.in_map(cell) and not main.grid.is_point_solid(cell):
			main.spawn("human", [cell])
	var tree: Vector2i = main._find_deposit_near("wood", home, 60)
	if tree == main.NO_CELL:
		return
	for unit in main.units:
		main.order_gather(unit, tree)
	_look_at((Vector2(home) + Vector2(tree)) / 2.0 + Vector2(1, 1), 2.0)


func _setup_signal() -> void:
	const LENGTH := 18
	_clear_area(LENGTH + 4, 9)
	for line in 2:
		var row := 1 + line * 5
		for x in LENGTH:
			var with_repeater := line == 1 and x == LENGTH / 2
			main.place("repeater" if with_repeater else "cable", origin + Vector2i(x, row), 0, true)
		for x in 3:
			main.place("solar", origin + Vector2i(x, row + 1), 0, true)
			main.place("solar", origin + Vector2i(x, row - 1), 0, true)
		main.place("data", origin + Vector2i(LENGTH, row), 0, true)
	_look_at(Vector2(origin) + Vector2(LENGTH / 2.0 + 1, 4), 1.0)


func _setup_battle() -> void:
	_clear_area(15, 15)
	main.stock.append(main.START_STOCK.duplicate())
	main.metal_unlocked.append(false)
	var blue := SQUAD.duplicate()
	var red := SQUAD.duplicate()
	blue.shuffle()   # same robots in a different order, so each battle goes its own way
	red.shuffle()
	for i in SQUAD.size():
		# the squads line up on the left and right of the screen
		var across := i - SQUAD.size() / 2
		var middle := Vector2i(7, 7) + Vector2i(1, 1) * across
		main.spawn(blue[i], [origin + middle + Vector2i(-3, 3)]).player = 0
		main.spawn(red[i], [origin + middle + Vector2i(3, -3)]).player = 1
	_look_at(Vector2(origin) + Vector2(7, 7), 2.0)


func _tick_battle() -> void:
	var alive := [0, 0]
	for unit in main.units:
		if unit.info.damage <= 0 or unit.info.get("builder", false):
			continue
		alive[unit.player] += 1
		if unit.target != null or not unit.path.is_empty():
			continue
		var best := INF
		for other in main.units:
			if other.player == unit.player or other.dead or other.info.get("builder", false):
				continue
			var distance: float = other.node.position.distance_to(unit.node.position)
			if distance < best:
				best = distance
				unit.target = other
	if alive[0] == 0 or alive[1] == 0:
		over = true
		main.show_notice("Your squad wins!" if alive[0] > 0 else ("Red wins!" if alive[1] > 0 else "Nobody is left standing!"))
