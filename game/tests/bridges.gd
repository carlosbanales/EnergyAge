# Builds a timber and a steel bridge over the river, walks units across, then has drones shoot each one down.
# Fails if a bridge cannot be crossed, if anybody can still cross once it is gone, or if steel is not the tougher one.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/bridges.gd
#
# Optional: SHOTS=/some/folder (without --headless) saves pictures along the way.
extends SceneTree

var main
var frame := 0
var kinds := ["bridge", "steel_bridge"]
var step := "start"
var since := 0.0
var spot := Vector2i.ZERO
var plan := {}
var squad: Array = []
var drones: Array = []
var build_time := {}
var fall_time := {}
var problems: Array = []
var skip := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _shot(name: String) -> void:
	var folder := OS.get_environment("SHOTS")
	if folder != "":
		root.get_texture().get_image().save_png(folder + "/" + name + ".png")


func _next(name: String) -> void:
	step = name
	since = main.clock


func _find_river() -> void:
	var a := Vector2(main.starts[0])
	var b := Vector2(main.starts[1])
	for i in range(skip, 200):
		var cell := Vector2i(a.lerp(b, i / 200.0).round())
		var p: Dictionary = main.bridges.plan(cell)
		if not p.has("error") and main.region_of(p.cells[0]) != main.region_of(p.cells[-1]):
			spot = cell
			plan = p
			return


func _bank(high: bool) -> Vector2i:   # just outside a ramp
	return main.bridges._at(plan.axis, plan.hi + 2 if high else plan.lo - 2, plan.row)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		main.start_game(2)
		main.enemies.clear()
		main.metal_unlocked[0] = true
		for key in main.stock[0]:
			main.stock[0][key] = 5000
		if OS.get_environment("SHOTS") == "":
			main.minimap.visible = false
	if frame < 5:
		return false
	var kind: String = kinds[0]
	var waited: float = main.clock - since
	if waited > 150.0:
		problems.append("%s: stuck at '%s'" % [kind, step])
		return _finish()
	match step:
		"start":
			_find_river()
			if plan.is_empty():
				problems.append("no place for a bridge")
				return _finish()
			var near: bool = main.region_of(plan.cells[0]) == 0
			squad = []
			main.selection.clear()
			for cell in main.spread_cells(_bank(not near), 4).slice(0, 4):
				squad.append(main.spawn("engineer" if kind == "steel_bridge" else "human", [cell]))
				main.selection.append(squad[-1])
			main.camera.position = main.cell_to_world(Vector2(spot))
			main.camera.zoom = Vector2(1.5, 1.5)
			set_meta("far", _bank(near))
			var before: Dictionary = main.stock[0].duplicate()
			if not main.place(kind, spot):
				problems.append(kind + " could not be placed")
				return _finish()
			var paid := {}
			for key in before:
				if before[key] != main.stock[0][key]:
					paid[key] = before[key] - main.stock[0][key]
			print("%s: %d tiles, paid %s" % [kind, plan.length, paid])
			_next("build")
		"build":
			var site = main.sites.get(plan.cells[0])
			if site != null and site.progress > 0.5 and not has_meta(kind):
				set_meta(kind, true)
				_shot(kind + "_building")
			if main.bridges.cells.has(spot):
				build_time[kind] = waited
				squad.append(main.spawn("tank", [main.spread_cells(main.world_to_cell(squad[0].node.position), 30)[-1]]))
				for i in squad.size():
					main.order_move(squad[i], main.spread_cells(get_meta("far"), 6)[i])
				_next("cross")
		"cross":
			if waited > 3.0 and not has_meta(kind + "x") and squad.any(func(u) -> bool: return u.lift > 10.0 and main.water_depth.has(main.world_to_cell(u.node.position)) and absi(main.world_to_cell(u.node.position)[plan.axis] - spot[plan.axis]) < 3):
				set_meta(kind + "x", true)
				_shot(kind + "_crossing")
			if squad.all(func(u) -> bool: return u.path.is_empty()):
				for u in squad:
					if main.region_of(main.world_to_cell(u.node.position)) == 0 or u.lift != 0.0:
						problems.append("%s: a %s did not get across" % [kind, u.info.name])
				main.order_move(squad[0], spot)   # stands in the middle when it falls
				_next("stand")
		"stand":
			if squad[0].path.is_empty():
				for i in 3:
					var drone = main.spawn("drone1", [_bank(true) + Vector2i(i, 0)])
					drone.player = 1
					drone.hp = 100000.0   # the tank defends the bridge, and this only times how strong it is
					drone.target = main.bridges.at(spot)
					drones.append(drone)
				_next("fall")
		"fall":
			if not main.bridges.cells.has(spot):
				fall_time[kind] = waited
				if not squad[0].dead:
					problems.append(kind + ": the worker on it survived")
				if not main.grid.is_point_solid(spot) or main.order_move(squad[1], main.starts[0] + Vector2i(1, 1)):
					problems.append(kind + ": still crossable after it fell")
				_shot(kind + "_gone")
				for u in drones + squad:
					if not u.dead:
						main.kill_unit(u)
				drones.clear()
				kinds.pop_front()
				if kinds.is_empty():
					return _finish()
				_next("start")
	return false


func _finish() -> bool:
	print("seconds to build with 4 workers: ", build_time, "\nseconds 3 drones need to destroy it: ", fall_time)
	if problems.is_empty() and not (build_time.bridge < build_time.steel_bridge and fall_time.bridge < fall_time.steel_bridge):
		problems.append("steel should be slower to build and slower to destroy")
	for p in problems:
		print("  ", p)
	print("PASS" if problems.is_empty() else "FAIL")
	quit(0 if problems.is_empty() else 1)
	return true
