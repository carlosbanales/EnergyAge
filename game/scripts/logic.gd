# Signals: sensors, switches, gates and turrets, and the signal wires between them.
# A signal is only on or off, and is separate from power: power cables make things run, signal wires tell them what to do.
#   - wires that touch are one net; a net is on when anything puts a signal on it
#   - a sensor or switch gives its signal to all four sides, a gate only to the side its arrow points at
#   - ten times a second every part looks at its inputs and then they all change at once, so a signal needs one step
#     per gate. That fixed order is what will make loops (memory, clocks) possible.
#   - at a crossing two wires pass over each other without touching: one along x, one along y
#   - gates, lamps and switches only work on a circuit board with power. One power cable at its edge feeds the whole board, without
#     loss. A board does not feed sensors and turrets: those need their own cable
# To add a gate: an entry in BUILDINGS (main.gd), its name in GATES and a case in _wants.
# Whole circuits can be written as text, see load_circuit and data/circuits.json.
extends RefCounted

const TeamColor := preload("res://scripts/team_color.gd")
const STEP := 0.1
const SENSOR_RANGE := 270.0     # along the ground, about 6 tiles
const TURRET_RANGE := 300.0
const TURRET_DAMAGE := 30.0     # per second at full voltage
const HIT_TIME := 0.2           # seconds between two hits of the beam
const SIDES := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]   # the way a gate can face
const GATES := ["and", "or", "xor", "not"]
const CIRCUITS := "res://data/circuits.json"
const BOARD_ON := Color("14705c")
const BOARD_OFF := Color("2c4540")
const BOARD_EDGE := Color("c9a24a")
const WIRE_ON := Color("ffd24a")
const WIRE_OFF := Color("6b5326")

var main
var layer: Node2D
var board_layer: Node2D
var boards := {}       # cell -> true
var wires := {}        # cell -> the number of its net (crossings are in here too, but have two: see crossings)
var crossings := {}    # cell -> [net along x, net along y]
var net_on := {}       # number of a net -> does it carry a signal
var nets_dirty := false
var devices := {}      # building -> {kind, cell, player, on, facing, head, angle, target, wait}
var facing := 0        # which way the next gate will point (R turns it)
var timer := 0.0
var clicked := false   # has the player flipped a switch


func setup(game) -> void:
	main = game
	board_layer = main._add_layer()
	board_layer.draw.connect(_draw_boards)
	layer = main._add_layer()
	layer.draw.connect(_draw_wires)
	main.fx_layer.draw.connect(_draw_beams)


# --- putting things down and taking them away ---

func add_wire(cell: Vector2i) -> void:
	wires[cell] = -1
	nets_dirty = true


func add_crossing(cell: Vector2i) -> void:
	crossings[cell] = [-1, -1]
	add_wire(cell)


func remove_wire(cell: Vector2i) -> void:
	crossings.erase(cell)
	wires.erase(cell)
	nets_dirty = true


# main.gd calls this for every new building; only the logic parts are kept.
func added(building: Sprite2D, kind: String, cell: Vector2i, player: int) -> void:
	var info: Dictionary = main.BUILDINGS[kind]
	if not info.get("logic", false):
		return
	var d := {"kind": kind, "cell": cell, "player": player, "on": false, "facing": facing if kind in GATES else 0, "head": null, "angle": 14.0, "target": null, "wait": 0.0}
	if info.has("head"):
		var head: Sprite2D = main._make_sprite(load(info.head), info.anchor)
		head.hframes = 16
		head.frame = 14
		head.material = TeamColor.material(player, main.PLAYER_COLORS)
		building.add_child(head)
		d.head = head
	devices[building] = d
	_show(building, d)
	layer.queue_redraw()


func removed(building: Sprite2D) -> void:
	if devices.erase(building):
		layer.queue_redraw()


# --- circuit boards and power ---

# Gates, lamps and switches stand on a board. Everything else goes next to it.
func fits_on_board(kind: String) -> bool:
	return main.BUILDINGS[kind].has("on_board") or kind == "switch"


# Does the building in this cell pass power on? Small signal parts do not, only the board under them does.
func carries_power(cell: Vector2i) -> bool:
	return boards.has(cell) or not fits_on_board(main.building_hp[main.occupied[cell]].kind)


# A board gives no power to a sensor or turret right next to it, nor takes any.
func keeps_apart(a: Vector2i, b: Vector2i) -> bool:
	if boards.has(a) == boards.has(b):
		return false
	var beside: Vector2i = b if boards.has(a) else a
	return main.occupied.has(beside) and devices.has(main.occupied[beside])


# Does this part get what it needs from the board under it?
func board_power(building: Sprite2D, d: Dictionary) -> bool:
	return boards.has(d.cell) and _board_lit(d.cell) and main.power_info.get(building, {}).get("grid", {}).get("ratio", 0.0) > 0.0


# Is it putting a signal out? A switch makes no power itself: it only lets through what the board has.
func _sends(building: Sprite2D, d: Dictionary) -> bool:
	return d.on and (d.kind != "switch" or board_power(building, d))


# Drawn in rows, so a big board is still only a few shapes.
func _draw_boards() -> void:
	var lines := PackedVector2Array()
	var rim := PackedVector2Array()
	for cell in boards:
		var lit := _board_lit(cell)
		if not boards.has(cell - Vector2i(1, 0)) or _board_lit(cell - Vector2i(1, 0)) != lit:
			var last: Vector2i = cell
			while boards.has(last + Vector2i(1, 0)) and _board_lit(last + Vector2i(1, 0)) == lit:
				last.x += 1
			var a := Vector2(cell) - Vector2(0.5, 0.5)
			var b := Vector2(last) + Vector2(0.5, 0.5)
			board_layer.draw_colored_polygon(PackedVector2Array([main.cell_to_world(a), main.cell_to_world(Vector2(b.x, a.y)),
				main.cell_to_world(b), main.cell_to_world(Vector2(a.x, b.y))]), BOARD_ON if lit else BOARD_OFF)
		for i in 4:
			var out := Vector2(SIDES[i]) / 2.0
			var along := Vector2(-out.y, out.x)
			var ends := [main.cell_to_world(Vector2(cell) + out - along), main.cell_to_world(Vector2(cell) + out + along)]
			if not boards.has(cell + SIDES[i]):
				rim.append_array(ends)
			elif i < 2:
				lines.append_array(ends)
	if not lines.is_empty():
		board_layer.draw_multiline(lines, Color(0, 0, 0, 0.16), 1.0)
	if not rim.is_empty():
		board_layer.draw_multiline(rim, BOARD_EDGE, 3.0)


func _board_lit(cell: Vector2i) -> bool:
	return main.cell_voltage.get(cell, 0.0) >= main.MIN_VOLTAGE


func toggle(building: Sprite2D) -> void:
	devices[building].on = not devices[building].on
	_show(building, devices[building])


func _show(building: Sprite2D, d: Dictionary) -> void:
	if d.kind in GATES:
		building.frame = d.facing + (4 if d.on else 0)
	elif d.kind == "switch":
		building.frame = int(d.on)
	elif d.kind == "lamp":
		building.frame = int(d.on)
		layer.queue_redraw()   # its glow on the ground


# Build a circuit from text. The first row is the furthest away (highest y), the first letter pair the lowest x.
func load_circuit(name: String, corner: Vector2i, player := 0) -> void:
	var rows: Array = load(CIRCUITS).data[name]
	var before := facing
	for i in rows.size():
		var parts: PackedStringArray = rows[i].split(" ", false)
		for x in parts.size():
			var cell := corner + Vector2i(x, rows.size() - 1 - i)
			var part := parts[x]
			var kind: String = {"++": "wire", "##": "cross", "Sw": "switch", "La": "lamp", "Se": "sensor", "Tu": "turret"}.get(part, "")
			if kind == "" and part != "..":
				kind = {"A": "and", "O": "or", "X": "xor", "N": "not"}[part[0]]
				facing = ">^<v".find(part[1])
			if kind != "":
				main.place(kind, cell, player, true)
	facing = before


# --- signals ---

func _measure_nets() -> void:
	nets_dirty = false
	net_on.clear()
	for cell in wires:
		wires[cell] = -1
	for cell in crossings:
		crossings[cell] = [-1, -1]
	for start in wires:
		for way in [0, 1] if crossings.has(start) else [0]:
			if net_at(start, way) != -1:
				continue
			var number := net_on.size()
			net_on[number] = false
			_set_net(start, way, number)
			var todo: Array = [[start, way]]
			while not todo.is_empty():
				var at: Array = todo.pop_back()
				for i in 4:
					if crossings.has(at[0]) and i % 2 != at[1]:
						continue   # a crossing only goes straight on
					var next: Vector2i = at[0] + SIDES[i]
					if wires.has(next) and net_at(next, i) == -1:
						_set_net(next, i, number)
						todo.append([next, i % 2])
	layer.queue_redraw()


# The net of the wire in a cell, for something that touches it along side i (even = along x, odd = along y).
func net_at(cell: Vector2i, i: int) -> int:
	return crossings[cell][i % 2] if crossings.has(cell) else wires[cell]


func _set_net(cell: Vector2i, i: int, number: int) -> void:
	if crossings.has(cell):
		crossings[cell][i % 2] = number
	wires[cell] = number


# Can this part put a signal on a neighbouring cell?
func _gives_to(d: Dictionary, cell: Vector2i) -> bool:
	if d.kind in GATES:
		return d.cell + SIDES[d.facing] == cell
	return d.kind == "sensor" or d.kind == "switch"


# Does this part take a signal from side i? Not where the arrow is, and a NOT only from behind.
func _listens(d: Dictionary, i: int) -> bool:
	if d.kind == "not":
		return i == (d.facing + 2) % 4
	return not (d.kind in GATES and i == d.facing)


# What comes in from the sides that are connected to something: a list of true and false.
func inputs(d: Dictionary) -> Array:
	var list: Array = []
	for i in 4:
		if not _listens(d, i):
			continue
		var cell: Vector2i = d.cell + SIDES[i]
		if wires.has(cell):
			list.append(net_on.get(net_at(cell, i), false))
		elif main.occupied.has(cell) and devices.has(main.occupied[cell]):
			var other: Dictionary = devices[main.occupied[cell]]
			if _gives_to(other, d.cell):
				list.append(_sends(main.occupied[cell], other))
	return list


func _wants(building: Sprite2D, d: Dictionary) -> bool:
	if main.BUILDINGS[d.kind].has("on_board") and not board_power(building, d):
		return false   # no power: even a NOT gate has nothing to give
	match d.kind:
		"sensor":
			d.target = _nearest_enemy(building.position, d.player, SENSOR_RANGE) if strength(building) > 0.0 else null
			return d.target != null
		"and":
			var signals := inputs(d)
			return signals.size() >= 2 and not signals.has(false)
		"or", "turret", "lamp":
			return inputs(d).has(true)
		"xor":   # with more than two inputs: on when an odd number of them is
			return inputs(d).count(true) % 2 == 1
		"not":
			return not inputs(d).has(true)
	return d.on   # a switch only changes when you click it


func step() -> void:
	if nets_dirty:
		_measure_nets()
	var before := net_on.duplicate()
	for number in net_on:
		net_on[number] = false
	for building in devices:
		var d: Dictionary = devices[building]
		if _sends(building, d):
			for i in 4:
				var cell: Vector2i = d.cell + SIDES[i]
				if wires.has(cell) and _gives_to(d, cell):
					net_on[net_at(cell, i)] = true
	if net_on != before:
		layer.queue_redraw()
	var next := {}
	for building in devices:
		next[building] = _wants(building, devices[building])
	for building in next:
		if devices[building].on != next[building]:
			devices[building].on = next[building]
			_show(building, devices[building])


func tick(delta: float) -> void:
	timer += delta
	while timer >= STEP:
		timer -= STEP
		step()
	for building in devices.keys():
		var d: Dictionary = devices[building]
		if d.kind == "turret":
			_tick_turret(building, d, delta)
		elif d.kind == "sensor":
			if d.on and main.target_valid(d.target):
				_turn(d, building, delta)
			elif strength(building) > 0.0:   # without power it stands still
				d.angle = fmod(d.angle + delta * 4.0, 16.0)   # looking around
		if d.head != null:
			d.head.frame = posmod(roundi(d.angle), 16)


# --- the turret ---

func _nearest_enemy(from: Vector2, player: int, reach: float):
	var best = null
	for unit in main.units:
		var far: float = main._iso_distance(unit.node.position, from)
		if unit.player != player and far <= reach:
			reach = far
			best = unit
	return best


# Swing the head towards the target. True once it points at it.
func _turn(d: Dictionary, building: Sprite2D, delta: float) -> bool:
	var to: Vector2 = main.target_pos(d.target) - building.position
	var off := wrapf(atan2(to.x, to.y * 2.0) / (PI / 8.0) - d.angle + 8.0, 0.0, 16.0) - 8.0
	d.angle = wrapf(d.angle + clampf(off, -delta * 20.0, delta * 20.0), 0.0, 16.0)
	return absf(off) < 1.0


# How well it is powered, 0 to 1. Weak voltage means a weak beam.
func strength(building: Sprite2D) -> float:
	var power: Dictionary = main.power_info.get(building, {"state": "dead"})
	return 0.0 if power.state == "dead" else power.voltage * power.ratio


func _tick_turret(building: Sprite2D, d: Dictionary, delta: float) -> void:
	d.firing = false
	if not d.on or strength(building) <= 0.0:
		d.target = null
		return
	if d.target == null or not main.target_valid(d.target) or main._iso_distance(d.target.node.position, building.position) > TURRET_RANGE:
		d.target = _nearest_enemy(building.position, d.player, TURRET_RANGE)
	if d.target == null or not _turn(d, building, delta):
		return
	d.firing = true
	d.wait -= delta
	if d.wait <= 0.0:
		d.wait = HIT_TIME
		main.hit(d.target, TURRET_DAMAGE * HIT_TIME * strength(building))


# --- drawing ---

func _draw_wires() -> void:
	for d in devices.values():
		if d.kind == "lamp" and d.on:
			var at: Vector2 = main.cell_to_world(Vector2(d.cell))
			layer.draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
			for k in 4:
				layer.draw_circle(Vector2.ZERO, 22.0 + k * 12.0, Color(1.0, 0.8, 0.3, 0.12))
			layer.draw_set_transform(Vector2.ZERO)
	for edge in [true, false]:   # all the dark edges first, so they never cover a wire
		for cell in wires:
			if crossings.has(cell):
				continue
			layer.draw_circle(main.cell_to_world(Vector2(cell)), 3.5 if edge else 1.5, _wire_color(wires[cell], edge))
			for i in 4:
				_draw_half(cell, i, edge)
	for cell in crossings:   # one wire on the ground, the other over it
		for way in [1, 0]:
			for edge in [true, false]:
				for i in [way, way + 2]:
					_draw_half(cell, i, edge, 11.0 if edge and way == 0 else 0.0)


func _wire_color(net: int, edge: bool) -> Color:
	return Color("14161c") if edge else (WIRE_ON if net_on.get(net, false) else WIRE_OFF)


# From the middle of a cell to one of its sides, if there is something there to connect to.
func _draw_half(cell: Vector2i, i: int, edge: bool, width := 0.0) -> void:
	var next: Vector2i = cell + SIDES[i]
	var joined := wires.has(next) or crossings.has(cell)
	if not joined and main.occupied.has(next) and devices.has(main.occupied[next]):
		var d: Dictionary = devices[main.occupied[next]]
		joined = _gives_to(d, cell) or _listens(d, (i + 2) % 4)
	if joined:
		var from: Vector2 = main.cell_to_world(Vector2(cell))
		var to := from.lerp(main.cell_to_world(Vector2(next)), 0.5)
		layer.draw_line(from, to, _wire_color(net_at(cell, i), edge), width if width > 0.0 else (7.0 if edge else 3.0))


func _draw_beams() -> void:
	for building in devices:
		var d: Dictionary = devices[building]
		if not d.get("firing", false) or not main.target_valid(d.target):
			continue
		var turn: float = d.angle * PI / 8.0
		var from: Vector2 = building.position + Vector2(0, -28) + Vector2(sin(turn), cos(turn) / 2.0) * 18.0
		var to: Vector2 = main.aim_point(d.target)
		var power := strength(building)
		main.fx_layer.draw_line(from, to, Color(0.2, 0.85, 1.0, 0.35 * power), 1.0 + 7.0 * power)
		main.fx_layer.draw_line(from, to, Color(0.75, 1.0, 1.0, 0.3 + 0.7 * power), 0.5 + 2.0 * power)
		main.fx_layer.draw_circle(to, 2.0 + 3.0 * power, Color(0.8, 1.0, 1.0, 0.8))


# A ring on the ground that shows how far a sensor or turret reaches.
func draw_reach(on: CanvasItem, kind: String, at: Vector2) -> void:
	var reach: float = {"sensor": SENSOR_RANGE, "turret": TURRET_RANGE}.get(kind, 0.0)
	if reach > 0.0:
		var points := PackedVector2Array()
		for i in 49:
			points.append(at + Vector2(cos(i * TAU / 48.0), sin(i * TAU / 48.0) / 2.0) * reach)
		on.draw_polyline(points, Color(0.4, 0.9, 1.0, 0.6), 2.0)


func describe(building: Sprite2D) -> String:
	var d: Dictionary = devices[building]
	var state := "ON" if d.on else "off"
	if fits_on_board(d.kind) and not board_power(building, d):
		return "%s: no power\n%s" % [main.BUILD_NAMES[d.kind], "Connect the edge of its board to a power cable" if boards.has(d.cell) else "Put a circuit board under it"]
	match d.kind:
		"sensor":
			if strength(building) <= 0.0:
				return "Sensor: no power\nConnect it with a power cable. If the cable is long, add a repeater"
			return "Sensor: %s\nGives a signal while an enemy is inside its ring" % state
		"switch":
			return "Switch: %s\nClick it to flip it" % state
		"and":
			var signals := inputs(d)
			return "AND gate: %s\nOnly on when ALL its inputs are on (%d of %d now)%s\nThe signal leaves where the arrow points" % [state, signals.count(true), signals.size(), "\nIt needs at least 2 inputs" if signals.size() < 2 else ""]
		"or":
			return "OR gate: %s\nOn when at least one input is on" % state
		"xor":
			return "XOR gate: %s\nOn when one input is on, but not both" % state
		"not":
			return "NOT gate: %s\nFlips the signal that comes in at the back" % state
		"lamp":
			return "Lamp: %s\nLights up while it gets a signal" % state
	var text := "Laser turret: %s\n" % ("armed" if d.on else "waiting for a signal")
	return text + ("No power: connect it with a power cable" if strength(building) <= 0.0 else "Beam strength %d%%, from the voltage it gets" % roundi(strength(building) * 100.0))
