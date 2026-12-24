# The scenes behind "Demos" on the title screen. Each one sets up a small situation on a
# normal one-player map. To add one: an entry in LIST and a _setup_<id> function.
extends RefCounted

const LIST := [
	{"id": "logic", "name": "Smart defense",
		"about": "Wire up a turret that thinks for itself.",
		"caption": ""},   # changes as you go, see LOGIC_STEPS
	{"id": "adder", "name": "Adding machine",
		"about": "A calculator made of logic gates.",
		"caption": ""},   # shows the sum, see _tick_adder
	{"id": "battle", "name": "Robot battle",
		"about": "Two equal squads fight it out.",
		"caption": "Robot battle\nYour squad is on the left and red is on the right. Units pick their own targets,\nor select yours and right-click to take over."},
	{"id": "signal", "name": "Signal loss",
		"about": "Why long cables need a repeater.",
		"caption": "Signal loss\nBoth data centers have the same solar panels and the same length of cable.\nEach cable tile loses 5%, so only the line with a repeater still works.\nHover over things to see their numbers."},
	{"id": "terminal", "name": "Terminal",
		"about": "Hack enemy robots from a data center.",
		"caption": "Terminal\nPress \"Command prompt\" at the bottom (click the data center if you do not see it).\nType wireshark to turn a red robot against its friends, or ddos to make them go in circles.\nThe cyborg is half human, so it cannot be hacked. Tools recharge in 10 seconds here."},
]

# The steps of the smart defense demo. _tick_logic decides when one is done.
const LOGIC_STEPS := [
	"Smart defense, step 1 of 4\nThe radar has no power, so it sees nothing.\nPick Cable (2) and drag a line from the battery station (or any blue cable) to the radar.",
	"Smart defense, step 2 of 4\nThe radar is awake! The turret has power too, but nobody tells it when to shoot.\nPick Signal wire (1) and drag a line from the radar to the turret.",
	"Smart defense, step 3 of 4\nIt shoots by itself! Now add an off switch, so the turret needs BOTH: an enemy AND your permission.\nRemove a piece of the wire (X) and put an AND gate there, on the green board that gives it power, with its arrow (R turns it) to the turret.\nThen put a Switch against another side of the gate, and click the switch to turn it on.",
	"Smart defense, step 4 of 4\nThe gate only lets the signal through when both are on. Click the switch off, and watch the next drone get away.",
	"You built a machine that decides for itself!\nNow play: add more sensors and turrets, or make the power cable longer and see the beam get weaker.",
]
const DRONE_EVERY := 9.0
const PARTS := ["wire", "cable", "board", "sensor", "switch", "and", "turret", "or", "xor", "not", "lamp", "cross", "solar", "repeater"]
const BITS := 4            # the adding machine is this many slices next to each other
const SLICE := Vector2i(8, 19)
const SHOW := [[5, 3], [9, 6], [1, 1], [15, 1], [7, 7], [12, 10], [15, 15], [2, 8]]   # sums it does by itself until you touch it
const SHOW_TIME := 4.0

const SQUAD := ["tank", "tank", "cyborg", "cyborg", "cyborg", "dog", "dog", "drone1", "drone2"]

var main
var id := ""
var origin := Vector2i.ZERO   # bottom corner of the cleared area
var over := false
var step := 0            # smart defense: how far you are
var next_drone := 1.0
var next_sum := 1.0        # adding machine
var shown_sum := 0
var caption := ""
var switches := [[], []]   # the switches of A and of B, lowest bit first
var lamps: Array = []      # the lamps of the answer, lowest bit first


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
	elif id == "terminal":
		_tick_terminal()
	elif id == "logic":
		_tick_logic()
	elif id == "adder":
		_tick_adder()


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


func _setup_terminal() -> void:
	_clear_area(15, 15)
	main.stock.append(main.START_STOCK.duplicate())
	main.metal_unlocked.append(false)
	main.place("data", origin + Vector2i(8, 7), 0, true)
	main.place("station", origin + Vector2i(10, 7), 0, true)
	for x in 4:
		main.place("solar", origin + Vector2i(8 + x, 6), 0, true)
	var station = main.occupied[origin + Vector2i(10, 7)]
	main.battery[station] = main.battery_cap(station)
	main.power_dirty = true
	main.spawn("dog", [origin + Vector2i(9, 11)])
	var red := ["tank", "dog", "cyborg", "drone1", "drone3"]
	for i in red.size():   # each walks up and down its own lane
		var lane := [origin + Vector2i(1, 9 + i), origin + Vector2i(6, 9 + i)]
		var unit = main.spawn(red[i], lane)
		unit.player = 1
		unit.patrol = lane
	main.selected_building = main.occupied[origin + Vector2i(8, 7)]   # so its button shows right away
	_look_at(Vector2(origin) + Vector2(7, 8), 1.5)


func _tick_terminal() -> void:
	for tool in main.tool_ready:
		main.tool_ready[tool] = minf(main.tool_ready[tool], main.clock + 10.0)
	for unit in main.units:   # red leaves you alone until it is attacked
		var victim = unit.target
		if unit.player == 0 and victim != null and main.target_valid(victim) and main.target_player(victim) == 1 and victim.target == null:
			victim.target = unit
			victim.patrol = []
		elif unit.player == 0 and unit.guard == "fight" and victim == null and not main.attack_nearby(unit):
			unit.guard = ""   # a hijacked robot that has nobody left to fight


func _setup_logic() -> void:
	_clear_area(16, 16)
	main.stock.append(main.START_STOCK.duplicate())
	main.metal_unlocked.append(false)
	main.metal_unlocked[0] = true
	main.sandbox = PARTS
	main.place("turret", origin + Vector2i(7, 7))
	main.place("sensor", origin + Vector2i(3, 9))
	main.place("station", origin + Vector2i(9, 4))
	for spot in [Vector2i(11, 4), Vector2i(11, 5), Vector2i(9, 3), Vector2i(10, 3)]:
		main.place("solar", origin + spot)
	main.place_board(origin + Vector2i(4, 8), origin + Vector2i(6, 10))
	for spot in [Vector2i(8, 5), Vector2i(8, 6), Vector2i(8, 7), Vector2i(8, 8), Vector2i(8, 9), Vector2i(8, 10), Vector2i(7, 10)]:
		main.place("cable", origin + spot)
	var station = main.occupied[origin + Vector2i(9, 4)]
	main.battery[station] = main.battery_cap(station)
	_look_at(Vector2(origin) + Vector2(6.5, 6.5), 1.5)
	main.hud.show_caption(LOGIC_STEPS[0])


# Drones fly past, over the radar and the turret. They never shoot.
func _tick_logic() -> void:
	if main.clock >= next_drone:
		next_drone = main.clock + DRONE_EVERY
		var drone = main.spawn("drone1", [origin + Vector2i(-3, 11)])
		drone.player = 1
		main.order_move(drone, origin + Vector2i(16, 11))
	for unit in main.units.duplicate():
		if unit.player == 1 and unit.path.is_empty():   # it got away
			unit.dead = true
			main.units.erase(unit)
			unit.node.queue_free()
	var on := {"sensor": false, "switch": false, "and": false, "turret": false}
	var gates := 0
	var firing := false
	var awake := false
	for part in main.logic.devices:
		var d: Dictionary = main.logic.devices[part]
		awake = awake or (d.kind == "sensor" and main.logic.strength(part) > 0.0)
		on[d.kind] = on[d.kind] or d.on
		gates += int(d.kind == "and")
		firing = firing or d.get("firing", false)
	var done: bool = [awake, firing, firing and on["and"] and on["switch"], gates > 0 and on["sensor"] and not on["switch"] and not on["turret"], false][step]
	if done:
		step += 1
		main.hud.show_caption(LOGIC_STEPS[step])


# Four slices side by side. Each adds one bit of A and B, and hands its carry to the next one on the left.
func _setup_adder() -> void:
	_clear_area(SLICE.x * BITS + 9, SLICE.y + 2)
	main.stock.append(main.START_STOCK.duplicate())
	main.metal_unlocked.append(false)
	main.metal_unlocked[0] = true
	var corner := origin + Vector2i(2, 1)
	for bit in BITS:
		var at := corner + Vector2i(SLICE.x * (BITS - 1 - bit), 0)
		main.logic.load_circuit("adder_slice", at)
		switches[0].append(main.occupied[at + Vector2i(2, 18)])
		switches[1].append(main.occupied[at + Vector2i(6, 18)])
		lamps.append(main.occupied[at + Vector2i(4, 0)])
		_sign("A %d" % (1 << bit), switches[0][bit], Color("ffd24a"))
		_sign("B %d" % (1 << bit), switches[1][bit], Color("7fe0ff"))
		_sign(str(1 << bit), lamps[bit], Color.WHITE)
	main.place("lamp", corner + Vector2i(-1, 4), 0, true)   # the last carry
	lamps.append(main.occupied[corner + Vector2i(-1, 4)])
	_sign(str(1 << BITS), lamps[BITS], Color.WHITE)
	main.sandbox = PARTS
	main.place_board(corner + Vector2i(-1, 0), corner + Vector2i(SLICE.x * BITS - 1, SLICE.y - 1))
	var right := corner + Vector2i(SLICE.x * BITS, 9)   # its power: one cable
	main.place("cable", right)
	main.place("cable", right + Vector2i(1, 0))
	main.place("station", right + Vector2i(2, 0))
	main.place("solar", right + Vector2i(2, 2))
	main.place("solar", right + Vector2i(3, 2))
	var station = main.occupied[right + Vector2i(2, 0)]
	main.battery[station] = main.battery_cap(station)
	_look_at(Vector2(corner) + Vector2(SLICE.x * BITS - 1, SLICE.y - 1) / 2.0 - Vector2(3.0, 3.0), 0.52)   # a bit further out than you can zoom, so all of it fits


# What a switch or lamp is worth, written above it.
func _sign(text: String, over: Sprite2D, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(80, 36)
	label.position = Vector2(-40, -78)
	label.z_index = 1
	over.add_child(label)


# The number that a row of switches or lamps stands for.
func _number(row: Array) -> int:
	var total := 0
	for bit in row.size():
		if main.logic.devices.has(row[bit]) and main.logic.devices[row[bit]].on:
			total += 1 << bit
	return total


func _set_number(row: Array, value: int) -> void:
	for bit in row.size():
		if main.logic.devices.has(row[bit]) and main.logic.devices[row[bit]].on != (value >> bit & 1 == 1):
			main.logic.toggle(row[bit])


func _tick_adder() -> void:
	if not main.logic.clicked and main.clock >= next_sum:
		next_sum = main.clock + SHOW_TIME
		_set_number(switches[0], SHOW[shown_sum % SHOW.size()][0])
		_set_number(switches[1], SHOW[shown_sum % SHOW.size()][1])
		shown_sum += 1
	var text := "Adding machine:   %d + %d = %d\n20 gates work out the answer.\n" % [_number(switches[0]), _number(switches[1]), _number(lamps)]
	text += "Add up the numbers over the lit lamps." if main.logic.clicked else "Click any switch to take over."
	var powered := lamps.any(func(lamp): return main.logic.devices.has(lamp) and main.logic.strength(lamp) > 0.0)
	if not powered:
		text = "Adding machine:   no power\nIts brain is dark. Connect the edge\nof the board to a blue cable again."
	if text != caption:
		caption = text
		main.hud.show_caption(text)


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
