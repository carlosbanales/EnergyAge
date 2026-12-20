extends Node2D
## Energy Age: a map with all the units and buildings. Select and move units,
## place solar panels, cables, buildings and EMP bombs.

const MAP_MIN := -60
const MAP_SIZE := 120
const PAN_SPEED := 500.0
const WALK_FPS := 12.0
const DRONE_HEIGHT := 3.0   # size of the hover bob, in pixels
const FUSE_TIME := 1.5      # seconds before a placed EMP goes off
const RING_TIME := 0.11     # seconds per EMP ring
const DEMO_BOMB_CELL := Vector2i(-2, -6)
const UNIT_GAP := 30.0      # ground units keep at least this far apart (iso-corrected pixels)
const MINIMAP_SIZE := Vector2(240, 120)
const PROJECTILE_SPEED := 320.0
const SHOP_UNITS := ["cyborg", "dog", "tank", "drone1", "drone2", "drone3"]
const QUEUE_MAX := 5

# Power. Watts are real; the battery clock runs fast so you can watch it fill.
const LOSS_PER_TILE := 0.05   # each cable tile drops the voltage by this much
const MIN_VOLTAGE := 0.5      # below this a machine will not run, and a repeater cannot read the signal
const TIME_SCALE := 120.0     # 1 real second = 2 minutes of battery charging
const NEIGHBORS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const BLOCK_GIVE_UP := 1.0  # seconds blocked by a moving unit before stopping

# Neighbour order matters: it matches the cable file names.
const SIDES := {
	"NE": Vector2i(1, 0),
	"NW": Vector2i(0, 1),
	"SW": Vector2i(-1, 0),
	"SE": Vector2i(0, -1),
}

# anchor = the pixel in the image that sits on the ground point
const BUILDINGS := {
	"solar": {"texture": "res://assets/buildings/solar_panel_64.png", "anchor": Vector2(32, 40), "size": 1, "hp": 80, "gen": 300.0},
	"station": {"texture": "res://assets/buildings/energy_station_128.png", "anchor": Vector2(64, 83), "size": 2, "hp": 250, "battery_wh": 10000.0, "max_w": 2000.0},
	"data": {"texture": "res://assets/buildings/data_center_128.png", "anchor": Vector2(64, 83), "size": 2, "hp": 250, "load": 800.0},
	"shop": {"texture": "res://assets/buildings/machine_shop_128.png", "anchor": Vector2(64, 83), "size": 2, "hp": 250, "load": 1200.0},
	"repeater": {"texture": "res://assets/buildings/repeater_64.png", "anchor": Vector2(32, 40), "size": 1, "hp": 60, "load": 20.0, "relay": true},
}
const CABLE_ANCHOR := Vector2(32, 40)

# walks = has an 8-direction walk sheet; flies = ignores buildings
const UNITS := {
	"cyborg": {"name": "Cyborg", "icon": "res://assets/units/cyborg_64.png", "cost": 600.0, "build_time": 12.0, "texture": "res://assets/units/cyborg_walk.png", "anchor": Vector2(32, 53), "speed": 60.0, "walks": true, "hp": 100, "damage": 10, "range": 150.0, "cooldown": 0.6},
	"dog": {"name": "Robot dog", "icon": "res://assets/units/robot_dog_v2_64.png", "cost": 500.0, "build_time": 10.0, "texture": "res://assets/units/robot_dog_walk.png", "anchor": Vector2(32, 53), "speed": 75.0, "walks": true, "hp": 80, "damage": 6, "range": 120.0, "cooldown": 0.5},
	"tank": {"name": "Tank", "icon": "res://assets/units/tank_96.png", "cost": 2400.0, "build_time": 30.0, "texture": "res://assets/units/tank_hull_sheet.png", "anchor": Vector2(48, 59), "speed": 40.0,
		"turret": {"texture": "res://assets/units/tank_turret_sheet.png", "anchor": Vector2(80, 91)}, "turn_speed": 7.0,
		"muzzles": [Vector2(0.0, 0.9), Vector2(20.7, -1.2), Vector2(38.2, -7.1), Vector2(50.0, -15.8), Vector2(54.1, -26.2), Vector2(50.0, -36.5), Vector2(38.2, -45.3), Vector2(20.7, -51.1), Vector2(-0.0, -53.2), Vector2(-20.7, -51.1), Vector2(-38.2, -45.3), Vector2(-50.0, -36.5), Vector2(-54.1, -26.2), Vector2(-50.0, -15.8), Vector2(-38.2, -7.1), Vector2(-20.7, -1.2)],
		 "shadow": "res://assets/units/tank_shadow_96.png", "hp": 300, "damage": 25, "range": 220.0, "cooldown": 1.4},
	"drone1": {"name": "Drone Mk I", "icon": "res://assets/units/drone_level1_64.png", "cost": 400.0, "build_time": 8.0, "texture": "res://assets/units/drone_level1_64.png", "anchor": Vector2(32, 53), "speed": 80.0, "shadow": "res://assets/units/drone_shadow_64.png", "flies": true, "hp": 60, "damage": 5, "range": 140.0, "cooldown": 0.5},
	"drone2": {"name": "Drone Mk II", "icon": "res://assets/units/drone_level2_64.png", "cost": 700.0, "build_time": 12.0, "texture": "res://assets/units/drone_level2_64.png", "anchor": Vector2(32, 53), "speed": 80.0, "shadow": "res://assets/units/drone_shadow_64.png", "flies": true, "hp": 80, "damage": 8, "range": 140.0, "cooldown": 0.5},
	"drone3": {"name": "Drone Mk III", "icon": "res://assets/units/drone_level3_64.png", "cost": 1000.0, "build_time": 16.0, "texture": "res://assets/units/drone_level3_64.png", "anchor": Vector2(32, 53), "speed": 80.0, "shadow": "res://assets/units/drone_shadow_64.png", "flies": true, "hp": 100, "damage": 12, "range": 140.0, "cooldown": 0.5},
}


class StatusLight extends Node2D:
	var color := Color.GRAY:
		set(value):
			color = value
			queue_redraw()
	var fill := -1.0:  # 0..1 draws a battery gauge instead of a lamp
		set(value):
			fill = value
			queue_redraw()

	func _draw() -> void:
		if fill < 0.0:
			draw_circle(Vector2.ZERO, 3.2, Color(0.05, 0.06, 0.09))
			draw_circle(Vector2.ZERO, 2.2, color)
		else:
			draw_rect(Rect2(-13, -3, 26, 6), Color(0.05, 0.06, 0.09))
			draw_rect(Rect2(-12, -2, 24.0 * fill, 4), Color("3fd8ff"))


class HealthBar extends Node2D:
	var width := 24.0
	var ratio := 1.0:
		set(value):
			ratio = value
			queue_redraw()

	func _draw() -> void:
		if ratio >= 1.0:
			return  # only show once something has been hit
		var back := Rect2(-width / 2.0, 0.0, width, 4.0)
		draw_rect(back, Color(0, 0, 0, 0.8))
		var fill := Rect2(back.position + Vector2(1, 1), Vector2((width - 2.0) * ratio, 2.0))
		draw_rect(fill, Color.RED.lerp(Color.LIME, ratio))


class Unit:
	var info: Dictionary
	var node: Node2D          # sits on the ground point
	var body: Sprite2D
	var path: Array[Vector2] = []
	var patrol: Array = []    # cells to loop through until you give an order
	var patrol_index := 0
	var walk_time := 0.0
	var goal := Vector2i.ZERO # where the last order was heading
	var blocked := 0.0        # seconds spent stuck behind another unit
	var hp := 100.0
	var max_hp := 100.0
	var dead := false
	var target = null         # a Unit or a building Sprite2D to shoot at
	var cooldown := 0.0
	var repath := 0.0
	var bar: HealthBar
	var turret: Sprite2D      # tanks: the part that swivels on top of the hull
	var turret_angle := 0.0   # in 16ths of a full turn, 0 = facing the camera
	var turret_aligned := true


var units: Array[Unit] = []
var selection: Array[Unit] = []
var dragging := false       # left button is down in select mode
var drag_start := Vector2.ZERO         # world position where the drag began
var drag_start_screen := Vector2.ZERO  # same, in window pixels
var occupied := {}  # cell -> building Sprite2D (every cell it covers)
var cables := {}    # cell -> cable Sprite2D
var bombs: Array[Dictionary] = []   # {sprite, time}
var blasts: Array[Dictionary] = []  # {position, time, count, rings}
var mode := "select"
var emp_level := 1
var demo_timer := 1.0
var clock := 0.0
var last_cable_cell := Vector2i.ZERO
var grid := AStarGrid2D.new()

var cable_layer: Node2D
var wave_layer: Node2D
var overlay: Node2D
var object_layer: Node2D
var air_layer: Node2D
var ghost: Sprite2D
var camera: Camera2D
var help: Label
var minimap: Control
var fx_layer: Node2D
var projectiles: Array[Dictionary] = []  # {pos, target, damage, color, size}
var building_hp := {}  # building Sprite2D -> {hp, max, bar, aim, kind, light}
var battery := {}      # energy station Sprite2D -> stored watt-hours
var power_dirty := true
var cell_voltage := {} # cell -> 0..1 for every cable and building cell
var power_info := {}   # building Sprite2D -> what the tooltip needs
var grids: Array = []  # one entry per connected network
var power_label: Label
var tooltip: Label
var hud_timer := 0.0
var shop_queue := {}   # machine shop Sprite2D -> Array of {kind, progress}
var shop_menu: PanelContainer
var menu_shop: Sprite2D = null
var menu_status: Label
var menu_queue: Label
var menu_cancel: Button
var menu_buttons := {}  # unit kind -> Button
var menu_timer := 0.0


func _ready() -> void:
	grid.region = Rect2i(MAP_MIN, MAP_MIN, MAP_SIZE, MAP_SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()

	var ground := Node2D.new()
	ground.draw.connect(_draw_ground.bind(ground))
	add_child(ground)
	cable_layer = _add_layer()
	wave_layer = _add_layer()
	overlay = _add_layer()
	overlay.draw.connect(_draw_overlay)
	object_layer = _add_layer()
	object_layer.y_sort_enabled = true
	air_layer = _add_layer()
	fx_layer = _add_layer()
	fx_layer.draw.connect(_draw_projectiles)

	ghost = _make_sprite(null, Vector2.ZERO)
	ghost.visible = false
	add_child(ghost)

	camera = Camera2D.new()
	camera.zoom = Vector2(2, 2)
	add_child(camera)

	var ui := CanvasLayer.new()
	add_child(ui)
	help = Label.new()
	help.position = Vector2(12, 8)
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.add_theme_constant_override("outline_size", 5)
	ui.add_child(help)
	power_label = Label.new()
	power_label.anchor_left = 1.0
	power_label.anchor_right = 1.0
	power_label.offset_left = -560
	power_label.offset_right = -12
	power_label.offset_top = 96
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	power_label.add_theme_color_override("font_outline_color", Color.BLACK)
	power_label.add_theme_constant_override("outline_size", 5)
	ui.add_child(power_label)
	tooltip = Label.new()
	tooltip.visible = false
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.07, 0.1, 0.88)
	box.set_content_margin_all(8)
	box.set_corner_radius_all(4)
	tooltip.add_theme_stylebox_override("normal", box)
	ui.add_child(tooltip)
	_build_shop_menu(ui)
	minimap = Control.new()
	minimap.custom_minimum_size = MINIMAP_SIZE
	minimap.anchor_left = 0.0
	minimap.anchor_right = 0.0
	minimap.anchor_top = 1.0
	minimap.anchor_bottom = 1.0
	minimap.offset_left = 12
	minimap.offset_right = MINIMAP_SIZE.x + 12
	minimap.offset_top = -MINIMAP_SIZE.y - 12
	minimap.offset_bottom = -12
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP  # clicks stop here, not in the world
	minimap.draw.connect(_draw_minimap)
	minimap.gui_input.connect(_minimap_input)
	ui.add_child(minimap)
	set_mode("select")
	_build_starting_map()


func _build_starting_map() -> void:
	place("station", Vector2i(3, -2))
	battery[occupied[Vector2i(3, -2)]] = 4000.0  # starts part charged
	place("data", Vector2i(-3, 3))
	for a in range(2, 5):
		for b in range(2, 4):
			place("solar", Vector2i(a, b))
	place("cable", Vector2i(2, 1))
	drag_cable(Vector2i(2, 1), Vector2i(2, -1))
	drag_cable(Vector2i(2, 1), Vector2i(-2, 1))
	drag_cable(Vector2i(-2, 1), Vector2i(-2, 2))

	spawn("cyborg", [Vector2i(-2, 0), Vector2i(0, -2), Vector2i(-2, -4), Vector2i(-4, -2)])
	spawn("dog", [Vector2i(-5, 2), Vector2i(-5, -1), Vector2i(-7, -1), Vector2i(-7, 2)])
	spawn("tank", [Vector2i(0, -6), Vector2i(3, -3)])
	spawn("drone1", [Vector2i(-2, 3), Vector2i(-4, 1)])
	spawn("drone2", [Vector2i(0, -5), Vector2i(-2, -5)])
	spawn("drone3", [Vector2i(4, -5), Vector2i(5, -3)])


func _add_layer() -> Node2D:
	var layer := Node2D.new()
	add_child(layer)
	return layer


# First row of the image that has anything drawn in it.
func sprite_top(path: String) -> float:
	var image: Image = load(path).get_image()
	if image == null:
		return 0.0
	return float(image.get_used_rect().position.y)


func _make_sprite(texture: Texture2D, anchor: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -anchor
	return sprite


# --- grid maths ---------------------------------------------------------------

func cell_to_world(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * 32.0, -(cell.x + cell.y) * 16.0)


func world_to_cellf(point: Vector2) -> Vector2:
	var u := point.x / 32.0
	var v := -point.y / 16.0
	return Vector2((u + v) / 2.0, (v - u) / 2.0)


func world_to_cell(point: Vector2) -> Vector2i:
	return Vector2i(world_to_cellf(point).round())


func in_map(cell: Vector2i) -> bool:
	return grid.region.has_point(cell)


func footprint(cell: Vector2i, size: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in size:
		for y in size:
			cells.append(cell + Vector2i(x, y))
	return cells


# For a building, the cell whose footprint is centred under the mouse.
func build_cell(point: Vector2, size: int) -> Vector2i:
	var shift := (size - 1) / 2.0
	return Vector2i((world_to_cellf(point) - Vector2(shift, shift)).round())


# --- building -----------------------------------------------------------------

func can_place(kind: String, cell: Vector2i) -> bool:
	if kind == "cable":
		return in_map(cell) and not occupied.has(cell) and not cables.has(cell)
	if kind == "emp":
		return in_map(cell) and not occupied.has(cell)
	for c in footprint(cell, BUILDINGS[kind].size):
		if not in_map(c) or occupied.has(c) or cables.has(c):
			return false
		for unit in units:
			if not unit.info.get("flies", false) and world_to_cell(unit.node.position) == c:
				return false
	return true


func place(kind: String, cell: Vector2i) -> bool:
	if not can_place(kind, cell):
		return false
	if kind == "emp":
		arm_bomb(cell)
		return true
	if kind == "cable":
		var cable := _make_sprite(null, CABLE_ANCHOR)
		cable.position = cell_to_world(Vector2(cell))
		cable_layer.add_child(cable)
		cables[cell] = cable
	else:
		var info: Dictionary = BUILDINGS[kind]
		var building := _make_sprite(load(info.texture), info.anchor)
		var shift: float = (info.size - 1) / 2.0
		building.position = cell_to_world(Vector2(cell) + Vector2(shift, shift))
		object_layer.add_child(building)
		var top: float = info.anchor.y - sprite_top(info.texture)  # height of the artwork above the ground point
		var bar := HealthBar.new()
		bar.position = Vector2(0, -top - 5)
		bar.width = 40.0 if info.size > 1 else 24.0
		building.add_child(bar)
		building_hp[building] = {"hp": float(info.hp), "max": float(info.hp), "bar": bar, "aim": info.anchor.y * 0.4, "kind": kind}
		if info.has("load") or info.has("battery_wh"):
			var light := StatusLight.new()
			light.position = Vector2(0, -top - 13)
			if info.has("battery_wh"):
				light.fill = 0.0
				battery[building] = 0.0
			building.add_child(light)
			building_hp[building].light = light
		for c in footprint(cell, info.size):
			occupied[c] = building
			grid.set_point_solid(c, true)
		for unit in units:  # old routes may now be blocked
			if not unit.info.get("flies", false):
				unit.path.clear()
	refresh_cables()
	return true


func remove_at(cell: Vector2i) -> void:
	if cables.has(cell):
		cables[cell].queue_free()
		cables.erase(cell)
	elif occupied.has(cell):
		destroy_building(occupied[cell], false)
	refresh_cables()


func cable_name(cell: Vector2i) -> String:
	var parts: PackedStringArray = []
	for side in SIDES:
		var next: Vector2i = cell + SIDES[side]
		if cables.has(next) or occupied.has(next):
			parts.append(side)
	if parts.is_empty():
		return "cable_NE_SW"
	return "cable_" + "_".join(parts)


func refresh_cables() -> void:
	power_dirty = true  # anything that changes the wiring changes the power
	for cell in cables:
		cables[cell].texture = load("res://assets/cables/%s.png" % cable_name(cell))


# Lay cable from one cell to another without leaving diagonal gaps.
func drag_cable(from: Vector2i, to: Vector2i) -> void:
	var c := from
	while c != to:
		var d := to - c
		if absi(d.x) >= absi(d.y):
			c.x += signi(d.x)
		else:
			c.y += signi(d.y)
		place("cable", c)


# --- units --------------------------------------------------------------------

func spawn(kind: String, patrol: Array) -> Unit:
	var unit := Unit.new()
	unit.info = UNITS[kind]
	unit.patrol = []  # no default patrol: units stay put until ordered
	unit.patrol_index = 1
	unit.node = Node2D.new()
	unit.node.position = cell_to_world(Vector2(patrol[0]))
	if unit.info.has("shadow"):
		unit.node.add_child(_make_sprite(load(unit.info.shadow), unit.info.anchor))
	unit.body = _make_sprite(load(unit.info.texture), unit.info.anchor)
	if unit.info.get("walks", false):
		unit.body.hframes = 9
		unit.body.vframes = 8
		unit.body.frame_coords = Vector2i(0, 1)
	unit.node.add_child(unit.body)
	if unit.info.has("turret"):
		unit.body.hframes = 8  # hull faces one of 8 directions
		unit.body.frame = 1
		unit.turret = _make_sprite(load(unit.info.turret.texture), unit.info.turret.anchor)
		unit.turret.hframes = 16  # turret can point 16 ways
		unit.turret.frame = 2
		unit.turret_angle = 2.0
		unit.node.add_child(unit.turret)
	unit.hp = float(unit.info.hp)
	unit.max_hp = unit.hp
	unit.bar = HealthBar.new()
	unit.bar.position = Vector2(0, -unit.info.anchor.y - 4)
	unit.node.add_child(unit.bar)
	var layer: Node2D = air_layer if unit.info.get("flies", false) else object_layer
	layer.add_child(unit.node)
	units.append(unit)
	return unit


func order_move(unit: Unit, target: Vector2i) -> bool:
	if not in_map(target):
		return false
	if unit.info.get("flies", false):
		unit.path = [cell_to_world(Vector2(target))]
		return true
	if grid.is_point_solid(target):
		return false
	var ids := grid.get_id_path(world_to_cell(unit.node.position), target)
	unit.goal = target
	unit.path.clear()
	for i in range(1, ids.size()):
		unit.path.append(cell_to_world(Vector2(ids[i])))
	return not ids.is_empty()


# Sheet rows: S, SE, E, NE, N, NW, W, SW. Screen y is doubled to undo the isometric squash.
func direction_row(heading: Vector2) -> int:
	return posmod(roundi(atan2(heading.x, heading.y * 2.0) / (PI / 4.0)), 8)


func move_unit(unit: Unit, delta: float) -> void:
	if unit.path.is_empty() and not unit.patrol.is_empty():
		var goal: Vector2i = unit.patrol[unit.patrol_index]
		unit.patrol_index = (unit.patrol_index + 1) % unit.patrol.size()
		order_move(unit, goal)
	var walks: bool = unit.info.get("walks", false)
	if unit.path.is_empty():
		if walks:
			unit.body.frame_coords.x = 0  # stand still
		return
	var next := unit.path[0]
	var heading := next - unit.node.position
	if heading.length() > 0.5:
		if unit.turret != null:
			unit.body.frame = direction_row(heading)
		elif walks:
			unit.body.frame_coords.y = direction_row(heading)
		elif absf(heading.x) > 1.0:
			unit.body.flip_h = heading.x < 0
	if walks:
		unit.walk_time += delta * WALK_FPS
		unit.body.frame_coords.x = 1 + int(unit.walk_time) % 8
	var step := unit.node.position.move_toward(next, unit.info.speed * delta)
	if not unit.info.get("flies", false):
		var blocker := blocking_unit(unit, step)
		if blocker != null:
			if walks:
				unit.body.frame_coords.x = 0
			unit.blocked += delta
			if blocker.path.is_empty():
				nudge_aside(blocker, unit)
			elif unit.blocked > BLOCK_GIVE_UP:
				unit.path.clear()  # head-on with a moving unit: stop here
				unit.blocked = 0.0
			return
	unit.blocked = 0.0
	unit.node.position = step
	if unit.node.position.is_equal_approx(next):
		unit.path.remove_at(0)


# The ground unit that would be overlapped if `unit` stood at `pos`, if any.
# Units that are already overlapping may still move apart.
func blocking_unit(unit: Unit, pos: Vector2) -> Unit:
	for other in units:
		if other == unit or other.info.get("flies", false):
			continue
		var now := unit.node.position - other.node.position
		var then := pos - other.node.position
		now.y *= 2.0
		then.y *= 2.0
		if then.length() < UNIT_GAP and then.length() < now.length():
			return other
	return null


# Ask an idle unit to step to a free neighbouring cell so `pusher` can pass.
func nudge_aside(idle: Unit, pusher: Unit) -> void:
	var here := world_to_cell(idle.node.position)
	var away := idle.node.position - pusher.node.position
	var best := Vector2i.ZERO
	var best_score := -INF
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cell: Vector2i = here + d
		if not in_map(cell) or grid.is_point_solid(cell):
			continue
		var spot := cell_to_world(Vector2(cell))
		var taken := false
		for other in units:
			if other != idle and not other.info.get("flies", false):
				var gap := spot - other.node.position
				gap.y *= 2.0
				if gap.length() < UNIT_GAP:
					taken = true
		if taken:
			continue
		var score := (spot - idle.node.position).normalized().dot(away.normalized())
		if score > best_score:
			best_score = score
			best = cell
	if best_score > -INF:
		order_move(idle, best)


# --- power --------------------------------------------------------------------
# Everything that touches (cables, buildings) forms a network. Solar panels and
# charged batteries put out 100% voltage. Every cable tile loses a bit, so far away
# machines get a weak signal and draw extra watts to make up for it. Below
# MIN_VOLTAGE they stop. A repeater that can still read the signal sends out a
# fresh 100% and revives the dead stretch beyond it.

func is_relay_cell(cell: Vector2i) -> bool:
	return occupied.has(cell) and BUILDINGS[building_hp[occupied[cell]].kind].get("relay", false)


func recompute_power() -> void:
	power_dirty = false
	cell_voltage.clear()
	power_info.clear()
	grids.clear()
	var cells := {}
	for c in cables:
		cells[c] = true
	for c in occupied:
		cells[c] = true
	var seen := {}
	for start in cells:
		if seen.has(start):
			continue
		var comp: Array[Vector2i] = []
		var stack: Array[Vector2i] = [start]
		seen[start] = true
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			comp.append(c)
			for d in NEIGHBORS:
				var n: Vector2i = c + d
				if cells.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
		solve_grid(comp)
	apply_power_visuals()


func solve_grid(comp: Array[Vector2i]) -> void:
	var inside := {}
	var bcells := {}  # building -> its cells in this network
	for c in comp:
		inside[c] = true
		if occupied.has(c):
			var b: Sprite2D = occupied[c]
			if not bcells.has(b):
				bcells[b] = []
			bcells[b].append(c)

	var volt := {}
	var queue: Array[Vector2i] = []
	var relay_input := {}
	var active := {}
	var gen := 0.0
	for b in bcells:
		var info: Dictionary = BUILDINGS[building_hp[b].kind]
		var is_source := false
		if info.has("gen"):
			gen += info.gen
			is_source = true
		elif info.has("battery_wh") and battery.get(b, 0.0) > 0.0:
			is_source = true
		if is_source:
			for c in bcells[b]:
				volt[c] = 1.0
				queue.append(c)
	spread(volt, queue, inside, relay_input, active, false)
	queue.clear()
	var changed := true
	while changed:
		changed = false
		for rb in relay_input:
			if active.has(rb) or relay_input[rb] < MIN_VOLTAGE:
				continue
			active[rb] = true
			changed = true
			for c in bcells[rb]:
				volt[c] = 1.0
				queue.append(c)
		if changed:
			spread(volt, queue, inside, relay_input, active, true)
			queue.clear()

	# what each machine draws, including the watts lost on the way to it
	var draw := 0.0
	var useful := 0.0
	var loads: Array = []
	var room: Array = []
	var avail: Array = []
	var stations: Array = []
	var room_w := 0.0
	var avail_w := 0.0
	for b in bcells:
		var info: Dictionary = BUILDINGS[building_hp[b].kind]
		if info.has("battery_wh"):
			stations.append(b)
			var stored: float = battery.get(b, 0.0)
			if stored < info.battery_wh - 0.01:
				room.append(b)
				room_w += info.max_w
			if stored > 0.0:
				avail.append(b)
				avail_w += info.max_w
		if not info.has("load"):
			continue
		var v := 0.0
		if info.get("relay", false):
			v = relay_input.get(b, 0.0) if active.has(b) else 0.0
		else:
			for c in bcells[b]:
				v = maxf(v, volt.get(c, 0.0))
		if v >= MIN_VOLTAGE:
			draw += info.load / v
			useful += info.load
			loads.append([b, v, info.load])
		else:
			power_info[b] = {"state": "dead", "voltage": v, "load": info.load}

	var ratio := 1.0
	var charge := 0.0
	var discharge := 0.0
	if gen >= draw:
		charge = minf(gen - draw, room_w)
	elif draw > 0.0:
		discharge = minf(draw - gen, avail_w)
		ratio = clampf((gen + discharge) / draw, 0.0, 1.0)
	var grid := {"gen": gen, "draw": draw, "useful": useful, "loss": draw - useful,
		"ratio": ratio, "charge": charge, "discharge": discharge, "room": room, "avail": avail, "stations": stations}
	grids.append(grid)
	for e in loads:
		power_info[e[0]] = {"state": "ok" if ratio >= 0.99 else "brownout", "voltage": e[1],
			"load": e[2], "draw": e[2] / e[1], "ratio": ratio}
	for b in bcells:
		if not power_info.has(b):
			power_info[b] = {"state": "grid"}
		power_info[b].grid = grid
	for c in comp:
		cell_voltage[c] = volt.get(c, 0.0)


# Push the signal out from the cells already in the queue. When revive_only is set
# only dead cells may be rewritten, so a repeater cannot boost the wire behind it.
func spread(volt: Dictionary, queue: Array[Vector2i], inside: Dictionary,
		relay_input: Dictionary, active: Dictionary, revive_only: bool) -> void:
	var head := 0
	while head < queue.size():
		var a: Vector2i = queue[head]
		head += 1
		var v: float = volt[a]
		if v < MIN_VOLTAGE:
			continue
		for d in NEIGHBORS:
			var b: Vector2i = a + d
			if not inside.has(b):
				continue
			var nv := v
			if cables.has(b):
				nv = v * (1.0 - LOSS_PER_TILE)
			elif is_relay_cell(b):
				var rb: Sprite2D = occupied[b]
				if not active.has(rb):
					relay_input[rb] = maxf(relay_input.get(rb, 0.0), v)
				continue
			var old: float = volt.get(b, 0.0)
			if revive_only and old >= MIN_VOLTAGE:
				continue
			if nv > old + 0.0001:
				volt[b] = nv
				queue.append(b)


func apply_power_visuals() -> void:
	for cell in cables:
		var v: float = cell_voltage.get(cell, 0.0)
		if v >= MIN_VOLTAGE:
			var t := (v - MIN_VOLTAGE) / (1.0 - MIN_VOLTAGE)
			cables[cell].modulate = Color(0.62, 0.64, 0.7).lerp(Color(1.12, 1.1, 1.0), t)
		else:
			cables[cell].modulate = Color(0.32, 0.32, 0.38)
	for b in building_hp:
		var data: Dictionary = building_hp[b]
		if not data.has("light") or BUILDINGS[data.kind].has("battery_wh"):
			continue
		var info: Dictionary = power_info.get(b, {"state": "dead"})
		if info.state == "dead":
			data.light.color = Color("ff4d4d")
		elif info.state == "brownout" or info.voltage < 0.7:
			data.light.color = Color("ffd23f")
		else:
			data.light.color = Color("3ddc6b")


func battery_cap(b: Sprite2D) -> float:
	return BUILDINGS[building_hp[b].kind].battery_wh


func tick_power(delta: float) -> void:
	for g in grids:
		var step := delta * TIME_SCALE / 3600.0  # hours of game time this frame
		if g.charge > 0.0 and not g.room.is_empty():
			var wh: float = g.charge / g.room.size() * step
			for b in g.room:
				if battery.has(b):
					battery[b] = minf(battery_cap(b), battery[b] + wh)
					if battery[b] >= battery_cap(b) - 0.01:
						power_dirty = true  # full: stop charging
		if g.discharge > 0.0 and not g.avail.is_empty():
			var wh: float = g.discharge / g.avail.size() * step
			for b in g.avail:
				if battery.has(b):
					battery[b] = maxf(0.0, battery[b] - wh)
					if battery[b] <= 0.0:
						power_dirty = true  # empty: no longer a source
	for b in battery:
		if building_hp.has(b) and building_hp[b].has("light"):
			building_hp[b].light.fill = battery[b] / battery_cap(b)


func fmt_w(w: float) -> String:
	return "%.2f kW" % (w / 1000.0) if absf(w) >= 1000.0 else "%d W" % roundi(w)


func fmt_wh(wh: float) -> String:
	return "%.1f kWh" % (wh / 1000.0)


func update_hud(delta: float) -> void:
	hud_timer -= delta
	if hud_timer <= 0.0:
		hud_timer = 0.2
		var gen := 0.0
		var used := 0.0
		var lost := 0.0
		var short := false
		for g in grids:
			gen += g.gen
			used += g.useful
			lost += g.loss
			short = short or g.ratio < 0.99
		var text := "Generating %s    Using %s    Lost in wires %s" % [fmt_w(gen), fmt_w(used), fmt_w(lost)]
		if not battery.is_empty():
			var stored := 0.0
			var cap := 0.0
			for b in battery:
				stored += battery[b]
				cap += battery_cap(b)
			text += "\nBattery %s / %s" % [fmt_wh(stored), fmt_wh(cap)]
		if short:
			text += "\nNOT ENOUGH POWER: machines are running slow"
		power_label.text = text
	update_tooltip()


func update_tooltip() -> void:
	var mouse := get_viewport().get_mouse_position()
	var text := ""
	if mode == "select" and not minimap.get_global_rect().has_point(mouse) \
			and not (shop_menu.visible and shop_menu.get_global_rect().has_point(mouse)):
		text = describe_at(get_global_mouse_position())
	tooltip.visible = text != ""
	if tooltip.visible:
		tooltip.text = text
		tooltip.position = (mouse + Vector2(18, 18)).min(get_viewport_rect().size - tooltip.size - Vector2(4, 4))


func describe_at(point: Vector2) -> String:
	if unit_at(point) != null:
		return ""
	for lift in [0.0, 16.0, 32.0, 48.0]:
		var cell := world_to_cell(point + Vector2(0, lift))
		if occupied.has(cell):
			return describe_building(occupied[cell])
		if lift == 0.0 and cables.has(cell):
			return describe_cable(cell)
	return ""


func describe_cable(cell: Vector2i) -> String:
	var v: float = cell_voltage.get(cell, 0.0)
	if v < MIN_VOLTAGE:
		return "Cable\nNo signal: not linked to a power source,\nor too far from one. Add a repeater."
	return "Cable\nVoltage %d%%\nEvery tile loses %d%%. Under %d%% machines stop,\nso place a repeater before then." % [roundi(v * 100.0), roundi(LOSS_PER_TILE * 100.0), roundi(MIN_VOLTAGE * 100.0)]


func describe_building(b: Sprite2D) -> String:
	var data: Dictionary = building_hp[b]
	var info: Dictionary = BUILDINGS[data.kind]
	var pi: Dictionary = power_info.get(b, {"state": "dead"})
	var health := "Health %d / %d" % [roundi(data.hp), roundi(data.max)]
	match data.kind:
		"solar":
			return "Solar panel\nMakes %s\n%s" % [fmt_w(info.gen), health]
		"station":
			var line := "Idle"
			if pi.has("grid"):
				if pi.grid.charge > 0.0 and pi.grid.room.has(b):
					line = "Charging"
				elif pi.grid.discharge > 0.0 and pi.grid.avail.has(b):
					line = "Discharging"
			var full: float = battery.get(b, 0.0)
			if full >= info.battery_wh - 0.01:
				line = "Full"
			elif full <= 0.0:
				line = "Empty"
			return "Energy station (battery)\nStored %s / %s  (%s)\nCan give or take up to %s\n%s" % [fmt_wh(full), fmt_wh(info.battery_wh), line, fmt_w(info.max_w), health]
		"data":
			return "Data center\n" + load_text(info, pi) + "\n" + health
		"shop":
			return "Machine shop\n" + load_text(info, pi) + "\nClick it to build robots\n" + health
		"repeater":
			if pi.state == "dead":
				return "Repeater\nNo readable signal (it needs at least %d%%)\nUses %s\n%s" % [roundi(MIN_VOLTAGE * 100.0), fmt_w(info.load), health]
			return "Repeater\nInput signal %d%%, sends out 100%%\nUses %s\n%s" % [roundi(pi.voltage * 100.0), fmt_w(info.load), health]
	return health


func load_text(info: Dictionary, pi: Dictionary) -> String:
	if pi.state == "dead":
		return "Needs %s\nNO POWER: signal %d%% is below %d%%" % [fmt_w(info.load), roundi(pi.voltage * 100.0), roundi(MIN_VOLTAGE * 100.0)]
	var text := "Needs %s\nSignal %d%%, so it pulls %s\n(%s lost in the wires)" % [fmt_w(info.load), roundi(pi.voltage * 100.0), fmt_w(pi.draw), fmt_w(pi.draw - pi.load)]
	if pi.state == "brownout":
		text += "\nBROWNOUT: running at %d%% speed" % roundi(pi.ratio * 100.0)
	else:
		text += "\nRunning normally"
	return text


# --- machine shop -------------------------------------------------------------
# Click a machine shop to open its menu. Each robot costs watt-hours out of the
# batteries on the shop's network and takes time to build; a brownout slows it.

func shop_at(point: Vector2) -> Sprite2D:
	for lift in [0.0, 16.0, 32.0, 48.0]:
		var cell := world_to_cell(point + Vector2(0, lift))
		if occupied.has(cell):
			var b: Sprite2D = occupied[cell]
			return b if building_hp[b].kind == "shop" else null
	return null


func _build_shop_menu(ui: CanvasLayer) -> void:
	shop_menu = PanelContainer.new()
	shop_menu.visible = false
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.07, 0.1, 0.95)
	box.border_color = Color("3fd8ff")
	box.set_border_width_all(2)
	box.set_content_margin_all(10)
	box.set_corner_radius_all(6)
	shop_menu.add_theme_stylebox_override("panel", box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	shop_menu.add_child(col)
	var title := Label.new()
	title.text = "Machine shop: build a robot"
	col.add_child(title)
	menu_status = Label.new()
	col.add_child(menu_status)
	for kind in SHOP_UNITS:
		var info: Dictionary = UNITS[kind]
		var button := Button.new()
		button.icon = load(info.icon)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 40)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(300, 48)
		button.text = "%s     %s   |   %d s" % [info.name, fmt_wh_short(info.cost), roundi(info.build_time)]
		button.pressed.connect(queue_unit.bind(kind))
		col.add_child(button)
		menu_buttons[kind] = button
	menu_queue = Label.new()
	col.add_child(menu_queue)
	var row := HBoxContainer.new()
	col.add_child(row)
	menu_cancel = Button.new()
	menu_cancel.text = "Cancel last (refund)"
	menu_cancel.pressed.connect(cancel_last)
	row.add_child(menu_cancel)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(close_shop_menu)
	row.add_child(close)
	ui.add_child(shop_menu)


func fmt_wh_short(wh: float) -> String:
	return "%.1f kWh" % (wh / 1000.0) if wh >= 1000.0 else "%d Wh" % roundi(wh)


func open_shop_menu(shop: Sprite2D) -> void:
	menu_shop = shop
	shop_menu.visible = true
	refresh_shop_menu()
	shop_menu.reset_size()
	var screen: Vector2 = get_viewport().get_canvas_transform() * shop.global_position
	var limit := get_viewport_rect().size - shop_menu.size - Vector2(8, 8)
	shop_menu.position = (screen + Vector2(60.0 * camera.zoom.x + 20.0, -170)).clamp(Vector2(8, 100), limit.max(Vector2(8, 100)))


func close_shop_menu() -> void:
	menu_shop = null
	shop_menu.visible = false


func shop_energy(shop: Sprite2D) -> float:
	var total := 0.0
	var pi: Dictionary = power_info.get(shop, {})
	if pi.has("grid"):
		for b in pi.grid.stations:
			total += battery.get(b, 0.0)
	return total


func refresh_shop_menu() -> void:
	if menu_shop == null or not building_hp.has(menu_shop):
		return
	var pi: Dictionary = power_info.get(menu_shop, {"state": "dead"})
	var queue: Array = shop_queue.get(menu_shop, [])
	var stored := shop_energy(menu_shop)
	match pi.state:
		"dead":
			menu_status.text = "NO POWER: production stopped"
		"brownout":
			menu_status.text = "BROWNOUT: building at %d%% speed" % roundi(pi.ratio * 100.0)
		_:
			menu_status.text = "Powered"
	menu_status.text += "     Stored energy: " + fmt_wh(stored)
	for kind in SHOP_UNITS:
		var info: Dictionary = UNITS[kind]
		var button: Button = menu_buttons[kind]
		button.disabled = queue.size() >= QUEUE_MAX or stored < info.cost
		button.tooltip_text = "Queue is full" if queue.size() >= QUEUE_MAX else ("Needs %s stored in the batteries on this network" % fmt_wh(info.cost) if stored < info.cost else "Costs %s" % fmt_wh(info.cost))
	var lines: PackedStringArray = []
	for i in queue.size():
		var e: Dictionary = queue[i]
		var uname: String = UNITS[e.kind].name
		if i == 0:
			lines.append("Building %s  %d%%" % [uname, roundi(e.progress / UNITS[e.kind].build_time * 100.0)])
		else:
			lines.append("Waiting: " + uname)
	menu_queue.text = "\n".join(lines) if not lines.is_empty() else "Nothing queued"
	menu_cancel.disabled = queue.is_empty()
	keep_menu_on_screen()


# The menu grows and shrinks with the queue, so keep all of it inside the window.
func keep_menu_on_screen() -> void:
	shop_menu.reset_size()
	var limit := (get_viewport_rect().size - shop_menu.size - Vector2(8, 8)).max(Vector2(8, 100))
	shop_menu.position = shop_menu.position.clamp(Vector2(8, 100), limit)


# Take watt-hours out of the batteries on a network, split by how full each is.
func pay_energy(grid: Dictionary, wh: float) -> bool:
	var total := 0.0
	for b in grid.stations:
		total += battery.get(b, 0.0)
	if total < wh:
		return false
	for b in grid.stations:
		if battery.has(b):
			battery[b] -= wh * battery[b] / total
	power_dirty = true
	return true


func refund_energy(grid: Dictionary, wh: float) -> void:
	var live: Array = grid.stations.filter(func(b): return battery.has(b))
	for b in live:
		battery[b] = minf(battery_cap(b), battery[b] + wh / live.size())
	power_dirty = true


func queue_unit(kind: String) -> void:
	if menu_shop == null or not building_hp.has(menu_shop):
		return
	var queue: Array = shop_queue.get(menu_shop, [])
	var pi: Dictionary = power_info.get(menu_shop, {})
	if queue.size() >= QUEUE_MAX or not pi.has("grid") or not pay_energy(pi.grid, UNITS[kind].cost):
		return
	queue.append({"kind": kind, "progress": 0.0})
	shop_queue[menu_shop] = queue
	refresh_shop_menu()


func cancel_last() -> void:
	if menu_shop == null or not shop_queue.has(menu_shop) or shop_queue[menu_shop].is_empty():
		return
	var entry: Dictionary = shop_queue[menu_shop].pop_back()
	var pi: Dictionary = power_info.get(menu_shop, {})
	if pi.has("grid"):
		refund_energy(pi.grid, UNITS[entry.kind].cost)
	refresh_shop_menu()


func update_production(delta: float) -> void:
	for shop in shop_queue.keys():
		if not building_hp.has(shop):
			shop_queue.erase(shop)
			continue
		var queue: Array = shop_queue[shop]
		if queue.is_empty():
			continue
		var pi: Dictionary = power_info.get(shop, {"state": "dead"})
		var speed: float = 0.0 if pi.state == "dead" else pi.ratio
		queue[0].progress += delta * speed
		if queue[0].progress >= UNITS[queue[0].kind].build_time:
			spawn_from_shop(shop, queue[0].kind)
			queue.pop_front()
	if shop_menu.visible:
		menu_timer -= delta
		if menu_timer <= 0.0:
			menu_timer = 0.2
			refresh_shop_menu()


# The new robot appears on the first free spot beside the shop.
func spawn_from_shop(shop: Sprite2D, kind: String) -> Unit:
	var flies: bool = UNITS[kind].get("flies", false)
	var spots := spread_cells(world_to_cell(shop.position), 20)
	var chosen: Vector2i = spots[0] if not spots.is_empty() else world_to_cell(shop.position)
	for c in spots:
		var free := true
		if not flies:
			for other in units:
				if not other.info.get("flies", false) and other.node.position.distance_to(cell_to_world(Vector2(c))) < UNIT_GAP * 1.5:
					free = false
		if free:
			chosen = c
			break
	return spawn(kind, [chosen])


# --- combat -------------------------------------------------------------------

# Whatever can be shot under the cursor: a unit first, then a building.
func target_at(point: Vector2):
	var unit := unit_at(point)
	if unit != null:
		return unit
	for lift in [0.0, 16.0, 32.0, 48.0]:  # buildings are tall, so look "up" the sprite
		var cell := world_to_cell(point + Vector2(0, lift))
		if occupied.has(cell):
			return occupied[cell]
	return null


func target_valid(t) -> bool:
	if not is_instance_valid(t):
		return false
	if t is Unit:
		return not t.dead
	return building_hp.has(t)


func target_pos(t) -> Vector2:
	return t.node.position if t is Unit else t.position


func aim_point(t) -> Vector2:
	if t is Unit:
		return t.node.position + Vector2(0, -38 if t.info.get("flies", false) else -18)
	return t.position + Vector2(0, -building_hp[t].aim)


func update_attack(unit: Unit, delta: float) -> void:
	unit.cooldown -= delta
	if unit.target == null:
		return
	if not target_valid(unit.target):
		unit.target = null
		return
	var tpos := target_pos(unit.target)
	var offset := tpos - unit.node.position
	offset.y *= 2.0  # undo the isometric squash
	if offset.length() <= unit.info.range:
		unit.path.clear()
		var heading := tpos - unit.node.position
		if unit.turret != null:
			pass  # only the turret turns, see update_turret
		elif unit.info.get("walks", false):
			unit.body.frame_coords.y = direction_row(heading)
		elif absf(heading.x) > 1.0:
			unit.body.flip_h = heading.x < 0
		if unit.cooldown <= 0.0 and unit.turret_aligned:
			unit.cooldown = unit.info.cooldown
			fire(unit)
	else:
		unit.repath -= delta
		if unit.path.is_empty() or unit.repath <= 0.0:
			unit.repath = 0.5
			approach(unit, tpos)


# Walk (or fly) to somewhere within range of the target.
func approach(unit: Unit, tpos: Vector2) -> void:
	var stand: float = unit.info.range * 0.85
	var away := unit.node.position - tpos
	away.y *= 2.0
	if unit.info.get("flies", false):
		var spot := away.normalized() * stand
		spot.y /= 2.0
		unit.path = [tpos + spot]
		return
	var centre := world_to_cell(tpos)
	var best := Vector2i.ZERO
	var best_dist := INF
	for dx in range(-8, 9):
		for dy in range(-8, 9):
			var c := centre + Vector2i(dx, dy)
			if not in_map(c) or grid.is_point_solid(c):
				continue
			var w := cell_to_world(Vector2(c))
			var off := w - tpos
			off.y *= 2.0
			if off.length() > stand:
				continue
			var d := w.distance_squared_to(unit.node.position)
			if d < best_dist:
				best_dist = d
				best = c
	if best_dist < INF:
		order_move(unit, best)


# Swing the turret towards the target (or back in line with the hull) a little each frame.
func update_turret(unit: Unit, delta: float) -> void:
	if unit.turret == null:
		return
	var desired := unit.body.frame * 2.0
	if unit.target != null and target_valid(unit.target):
		var to_target := target_pos(unit.target) - unit.node.position
		desired = atan2(to_target.x, to_target.y * 2.0) / (PI / 8.0)
	var diff := wrapf(desired - unit.turret_angle + 8.0, 0.0, 16.0) - 8.0
	var step := clampf(diff, -unit.info.turn_speed * delta, unit.info.turn_speed * delta)
	unit.turret_angle = wrapf(unit.turret_angle + step, 0.0, 16.0)
	unit.turret.frame = posmod(roundi(unit.turret_angle), 16)
	unit.turret_aligned = absf(diff - step) < 0.6  # close enough to the aim to fire


func fire(unit: Unit) -> void:
	var flies: bool = unit.info.get("flies", false)
	var muzzle := Vector2(0, -38 if flies else -20)
	if unit.turret != null:
		muzzle = unit.info.muzzles[unit.turret.frame]  # the tip of the cannon
	projectiles.append({
		"pos": unit.node.position + muzzle,
		"target": unit.target,
		"damage": float(unit.info.damage),
		"color": Color("ff2020"),
		"size": 3.0 if unit.info.damage >= 20 else 2.0,  # thickness
		"dir": Vector2.RIGHT,
	})


func update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[i]
		if not target_valid(shot.target):
			projectiles.remove_at(i)
			continue
		var aim := aim_point(shot.target)
		if shot.pos.distance_to(aim) > 0.5:
			shot.dir = (aim - shot.pos).normalized()
		shot.pos = shot.pos.move_toward(aim, PROJECTILE_SPEED * delta)
		if shot.pos.distance_to(aim) < 2.0:
			projectiles.remove_at(i)
			hit(shot.target, shot.damage)


func hit(t, amount: float) -> void:
	if t is Unit:
		t.hp = maxf(0.0, t.hp - amount)
		t.bar.ratio = t.hp / t.max_hp
		if t.hp <= 0.0:
			kill_unit(t)
		else:
			flash(t.body)
	else:
		var data: Dictionary = building_hp[t]
		data.hp = maxf(0.0, data.hp - amount)
		data.bar.ratio = data.hp / data.max
		if data.hp <= 0.0:
			destroy_building(t, true)
		else:
			flash(t)


func flash(node: Node2D) -> void:
	node.modulate = Color(1.0, 0.45, 0.45)
	create_tween().tween_property(node, "modulate", Color.WHITE, 0.15)


func fade_out(node: Node2D) -> void:
	var tween := create_tween()
	tween.tween_property(node, "modulate:a", 0.0, 0.6)
	tween.tween_callback(node.queue_free)


func kill_unit(unit: Unit) -> void:
	unit.dead = true
	unit.path.clear()
	units.erase(unit)
	selection.erase(unit)
	explode(aim_point(unit), 0.7)
	unit.node.visible = false
	unit.node.queue_free()


func destroy_building(building: Sprite2D, fade: bool) -> void:
	if fade:
		explode(aim_point(building), 1.5)
	for c in occupied.keys():
		if occupied[c] == building:
			occupied.erase(c)
			grid.set_point_solid(c, false)
	building_hp.erase(building)
	battery.erase(building)
	shop_queue.erase(building)
	if menu_shop == building:
		close_shop_menu()
	if fade:
		# let the blast cover it, then remove it a moment later
		building.get_tree().create_timer(0.12).timeout.connect(building.queue_free)
	else:
		building.queue_free()
	refresh_cables()


# Particle explosion at a world position. size 1.0 is a medium blast.
func explode(pos: Vector2, size: float = 1.0) -> void:
	# fireball: orange/yellow puffs that grow, then fade to dark smoke
	var fire_colors := Gradient.new()
	fire_colors.colors = PackedColorArray([Color("fff2a0"), Color("ff8a1f"), Color("5a2a18", 0.7), Color("2a2a2a", 0.0)])
	fire_colors.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	var fire := _make_burst(pos, int(22 * size), 0.7, 30.0 * size, 90.0 * size, 5.0 * size, fire_colors)
	fire.gravity = Vector2(0, -25)   # hot gas drifts upward
	# sparks: small bright bits that fly further and fall
	var spark_colors := Gradient.new()
	spark_colors.colors = PackedColorArray([Color("ffffff"), Color("ffc040"), Color("ff6010", 0.0)])
	spark_colors.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var sparks := _make_burst(pos, int(14 * size), 0.8, 70.0 * size, 160.0 * size, 1.8, spark_colors)
	sparks.gravity = Vector2(0, 220)


func _make_burst(pos: Vector2, count: int, life: float, v_min: float, v_max: float, scale: float, colors: Gradient) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0          # all particles at once = a burst
	p.amount = count
	p.lifetime = life
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.damping_min = 40.0
	p.damping_max = 80.0
	p.scale_amount_min = scale * 0.6
	p.scale_amount_max = scale
	p.color_ramp = colors
	fx_layer.add_child(p)
	p.finished.connect(p.queue_free)
	return p


func _draw_projectiles() -> void:
	for shot in projectiles:
		# a short red bar pointing the way it is travelling, with a bright core
		var length: float = 14.0 if shot.size > 2.0 else 10.0
		var thick: float = shot.size
		fx_layer.draw_set_transform(shot.pos, shot.dir.angle(), Vector2.ONE)
		fx_layer.draw_rect(Rect2(-length / 2.0, -thick / 2.0, length, thick), shot.color)
		fx_layer.draw_rect(Rect2(-length / 2.0 + 1.0, -0.5, length - 2.0, 1.0), Color("ffb0b0"))
	fx_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# The area of the screen a unit takes up, for clicking and box selecting.
func unit_rect(unit: Unit) -> Rect2:
	var top := 58.0 if unit.info.get("flies", false) else 40.0
	var bottom := -20.0 if unit.info.get("flies", false) else 6.0
	return Rect2(unit.node.position + Vector2(-20, -top), Vector2(40, top + bottom))


func unit_at(point: Vector2) -> Unit:
	# drones are drawn on top, so look at the newest units first
	for i in range(units.size() - 1, -1, -1):
		if unit_rect(units[i]).has_point(point):
			return units[i]
	return null


# --- EMP ----------------------------------------------------------------------

func arm_bomb(cell: Vector2i) -> void:
	var sprite := _make_sprite(load("res://assets/buildings/emp_bomb_64.png"), Vector2(32, 53))
	sprite.position = cell_to_world(Vector2(cell))
	object_layer.add_child(sprite)
	bombs.append({"sprite": sprite, "time": FUSE_TIME})


func _explode(at: Vector2) -> void:
	var count := 3 if emp_level == 1 else 5
	var rings: Array[Sprite2D] = []
	for i in count:
		var ring := _make_sprite(load("res://assets/effects/emp_wave_%d.png" % (i + 1)), Vector2(128, 64))
		ring.position = at
		ring.visible = false
		wave_layer.add_child(ring)
		rings.append(ring)
	blasts.append({"time": 0.0, "count": count, "rings": rings})


func _update_emp(delta: float) -> void:
	for i in range(bombs.size() - 1, -1, -1):
		bombs[i].time -= delta
		if bombs[i].time <= 0.0:
			_explode(bombs[i].sprite.position)
			bombs[i].sprite.queue_free()
			bombs.remove_at(i)
	for i in range(blasts.size() - 1, -1, -1):
		var blast := blasts[i]
		blast.time += delta
		var step := int(blast.time / RING_TIME)
		for k in blast.count:
			var ring: Sprite2D = blast.rings[k]
			var alpha := 0.0
			if step < blast.count:
				alpha = 1.0 if k == step else (0.45 if k == step - 1 else 0.0)
			elif k == blast.count - 1:
				alpha = 0.55 if step == blast.count else 0.25
			ring.visible = alpha > 0.0
			ring.modulate.a = alpha
		if step > blast.count + 1:
			for ring in blast.rings:
				ring.queue_free()
			blasts.remove_at(i)


# --- input and drawing --------------------------------------------------------

func set_mode(new_mode: String) -> void:
	mode = new_mode
	dragging = false
	ghost.visible = false
	if mode == "cable":
		ghost.texture = load("res://assets/cables/cable_NE_SW.png")
		ghost.offset = -CABLE_ANCHOR
	elif mode == "emp":
		ghost.texture = load("res://assets/buildings/emp_bomb_64.png")
		ghost.offset = Vector2(-32, -53)
	elif BUILDINGS.has(mode):
		ghost.texture = load(BUILDINGS[mode].texture)
		ghost.offset = -BUILDINGS[mode].anchor
	_update_help()


func _update_help() -> void:
	var names := {"select": "Select", "solar": "Solar panel", "cable": "Cable",
		"station": "Energy station", "data": "Data center", "repeater": "Repeater", "shop": "Machine shop", "emp": "EMP bomb", "remove": "Remove"}
	help.text = "Mode: %s      EMP level %d\n1 Solar panel   2 Cable (drag)   3 Energy station   4 Data center   5 EMP bomb   6 Repeater   7 Machine shop   U Upgrade EMP   X Remove   Esc Select\nLeft-click or drag a box to select (Shift adds).   Right-click to move, or to shoot a unit or building.   WASD / arrows / middle drag: scroll   Wheel: zoom" % [names[mode], emp_level]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: set_mode("solar")
			KEY_2: set_mode("cable")
			KEY_3: set_mode("station")
			KEY_4: set_mode("data")
			KEY_5: set_mode("emp")
			KEY_6: set_mode("repeater")
			KEY_7: set_mode("shop")
			KEY_X: set_mode("remove")
			KEY_ESCAPE:
				if shop_menu.visible:
					close_shop_menu()
				else:
					if mode == "select":
						selection.clear()
					set_mode("select")
			KEY_U:
				emp_level = 3 - emp_level  # toggles 1 and 2
				_update_help()
	elif event is InputEventMouseButton:
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP: _zoom(1)
				MOUSE_BUTTON_WHEEL_DOWN: _zoom(-1)
				MOUSE_BUTTON_LEFT: _left_press(get_global_mouse_position())
				MOUSE_BUTTON_RIGHT: _right_click(get_global_mouse_position())
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_left_release(get_global_mouse_position())
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			camera.position -= event.relative / camera.zoom
		elif event.button_mask & MOUSE_BUTTON_MASK_LEFT and mode == "cable":
			var cell := world_to_cell(get_global_mouse_position())
			drag_cable(last_cable_cell, cell)
			last_cable_cell = cell


func _zoom(step: int) -> void:
	# whole-number zoom keeps the pixel art sharp
	var z := clampf(camera.zoom.x + step, 1.0, 4.0)
	camera.zoom = Vector2(z, z)


func _left_click(point: Vector2) -> void:
	if BUILDINGS.has(mode):
		place(mode, build_cell(point, BUILDINGS[mode].size))
	elif mode == "emp":
		place("emp", world_to_cell(point))
	elif mode == "cable":
		last_cable_cell = world_to_cell(point)
		place("cable", last_cable_cell)
	elif mode == "remove":
		remove_at(world_to_cell(point))


# Left button: build in the build modes, otherwise start a click or a drag-box.
func _left_press(point: Vector2) -> void:
	if mode == "select":
		dragging = true
		drag_start = point
		drag_start_screen = get_viewport().get_mouse_position()
	else:
		_left_click(point)


func is_box_drag() -> bool:
	return get_viewport().get_mouse_position().distance_to(drag_start_screen) > 6.0


func _left_release(point: Vector2) -> void:
	if not dragging:
		return
	var box_drag := is_box_drag()
	dragging = false
	var add := Input.is_key_pressed(KEY_SHIFT)
	close_shop_menu()
	if box_drag:
		var box := Rect2(drag_start, point - drag_start).abs()
		if not add:
			selection.clear()
		for unit in units:
			if unit_rect(unit).intersects(box) and not selection.has(unit):
				selection.append(unit)
		return
	var clicked := unit_at(point)
	if clicked == null:
		var shop := shop_at(point)
		if shop != null:
			selection.clear()
			open_shop_menu(shop)
			return
		if not add:
			selection.clear()
	elif add and selection.has(clicked):
		selection.erase(clicked)
	elif add:
		selection.append(clicked)
	else:
		selection = [clicked]


# Right button: tell the selected units where to go, or what to shoot.
func _right_click(point: Vector2) -> void:
	if mode != "select":
		set_mode("select")
		return
	if selection.is_empty():
		return
	var victim = target_at(point)
	if victim != null:
		for unit in selection:
			if unit != victim:
				unit.target = victim
				unit.repath = 0.0
		return
	# several units get their own spot, so they do not all pile onto one cell
	var order: Array[Unit] = selection.duplicate()
	order.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.node.position.distance_to(point) < b.node.position.distance_to(point))
	var spots := spread_cells(world_to_cell(point), order.size())
	for i in order.size():
		order[i].target = null
		if not spots.is_empty():
			order_move(order[i], spots[mini(i, spots.size() - 1)])


# The cell itself and then rings of free cells around it.
func spread_cells(centre: Vector2i, count: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var radius := 0
	while cells.size() < count and radius < 12:
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var c := centre + Vector2i(dx, dy)
				if in_map(c) and not grid.is_point_solid(c):
					cells.append(c)
		radius += 1
	return cells


func _process(delta: float) -> void:
	var pan := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		pan.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		pan.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		pan.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		pan.y += 1
	camera.position += pan * PAN_SPEED * delta / camera.zoom.x
	clamp_camera()
	minimap.queue_redraw()
	if power_dirty:
		recompute_power()
	tick_power(delta)
	update_production(delta)
	update_hud(delta)

	clock += delta
	for i in units.size():
		var unit := units[i]
		update_turret(unit, delta)
		update_attack(unit, delta)
		move_unit(unit, delta)
		if unit.info.get("flies", false):
			unit.body.position.y = roundf(sin(clock * 3.0 + i) * DRONE_HEIGHT)

	update_projectiles(delta)
	fx_layer.queue_redraw()

	# a demo bomb that keeps coming back, so you can watch the wave
	demo_timer -= delta
	if demo_timer <= 0.0:
		demo_timer = 6.0
		place("emp", DEMO_BOMB_CELL)
	_update_emp(delta)

	_update_ghost()
	overlay.queue_redraw()


func _update_ghost() -> void:
	if mode != "cable" and mode != "emp" and not BUILDINGS.has(mode):
		return
	var size: int = BUILDINGS[mode].size if BUILDINGS.has(mode) else 1
	var cell := build_cell(get_global_mouse_position(), size)
	var shift := (size - 1) / 2.0
	ghost.position = cell_to_world(Vector2(cell) + Vector2(shift, shift))
	ghost.modulate = Color(1, 1, 1, 0.6) if can_place(mode, cell) else Color(1, 0.3, 0.3, 0.6)
	ghost.visible = true


func _diamond(center: Vector2) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(0, -16), center + Vector2(32, 0),
		center + Vector2(0, 16), center + Vector2(-32, 0)])


# The world-space rectangle that holds the whole map.
func map_bounds() -> Rect2:
	var lo := MAP_MIN
	var hi := MAP_MIN + MAP_SIZE - 1
	var left := cell_to_world(Vector2(lo, hi))
	var right := cell_to_world(Vector2(hi, lo))
	var bottom := cell_to_world(Vector2(lo, lo))
	var top := cell_to_world(Vector2(hi, hi))
	return Rect2(left.x, top.y, right.x - left.x, bottom.y - top.y)


func clamp_camera() -> void:
	var b := map_bounds()
	camera.position = camera.position.clamp(b.position, b.end)


func world_to_mini(point: Vector2) -> Vector2:
	var b := map_bounds()
	return (point - b.position) / b.size * minimap.size


func mini_to_world(point: Vector2) -> Vector2:
	var b := map_bounds()
	return b.position + point / minimap.size * b.size


func _minimap_input(event: InputEvent) -> void:
	var pressed: bool = event is InputEventMouseButton and event.pressed \
		and event.button_index == MOUSE_BUTTON_LEFT
	var dragging: bool = event is InputEventMouseMotion \
		and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if pressed or dragging:
		camera.position = mini_to_world(event.position)
		clamp_camera()


func _draw_minimap() -> void:
	minimap.draw_rect(Rect2(Vector2.ZERO, minimap.size), Color(0, 0, 0, 0.6))
	var lo := MAP_MIN
	var hi := MAP_MIN + MAP_SIZE - 1
	var corners := PackedVector2Array()
	for c in [Vector2(lo, lo), Vector2(hi, lo), Vector2(hi, hi), Vector2(lo, hi)]:
		corners.append(world_to_mini(cell_to_world(c)))
	minimap.draw_colored_polygon(corners, Color("4a5e38"))
	for cell in cables:
		minimap.draw_rect(Rect2(world_to_mini(cell_to_world(Vector2(cell))) - Vector2(1, 0.5), Vector2(2, 1)), Color("c9a227"))
	for cell in occupied:
		minimap.draw_rect(Rect2(world_to_mini(cell_to_world(Vector2(cell))) - Vector2(1.5, 1), Vector2(3, 2)), Color("d8d8d8"))
	for unit in units:
		var color := Color.WHITE if selection.has(unit) else Color("4fd0ff")
		minimap.draw_circle(world_to_mini(unit.node.position), 2.0, color)
	var view := Rect2(camera.position - get_viewport_rect().size / camera.zoom / 2.0, get_viewport_rect().size / camera.zoom)
	var corner := world_to_mini(view.position)
	minimap.draw_rect(Rect2(corner, view.size / map_bounds().size * minimap.size), Color.WHITE, false, 1.0)
	minimap.draw_rect(Rect2(Vector2.ZERO, minimap.size), Color("202020"), false, 2.0)


func _draw_ground(ground: Node2D) -> void:
	for a in range(MAP_MIN, MAP_MIN + MAP_SIZE):
		for b in range(MAP_MIN, MAP_MIN + MAP_SIZE):
			var shade := Color("5c7344") if posmod(a + b, 2) == 0 else Color("586f41")
			ground.draw_colored_polygon(_diamond(cell_to_world(Vector2(a, b))), shade)


func _draw_overlay() -> void:
	for unit in selection:
		var ring := PackedVector2Array()
		for i in 25:
			var t := TAU * i / 24.0
			ring.append(unit.node.position + Vector2(cos(t) * 16.0, sin(t) * 8.0))
		overlay.draw_polyline(ring, Color.WHITE, 1.0)
	if dragging and is_box_drag():
		var box := Rect2(drag_start, get_global_mouse_position() - drag_start).abs()
		overlay.draw_rect(box, Color(1, 1, 1, 0.12))
		overlay.draw_rect(box, Color(1, 1, 1, 0.9), false, 1.0)
