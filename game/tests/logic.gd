# Checks the signals: nets, the AND gate in every direction, the switch, the sensor and the powered turret.
# Then it plays the smart defense demo, step by step. The adding machine is in adder.gd.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/logic.gd
# With SHOT=/some/folder (and without --headless) it also saves pictures of the demo there.
extends SceneTree

const Demos := preload("res://scripts/demos.gd")

var main
var frame := 0
var failed := 0
var o := Vector2i.ZERO
var flips := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


func _shot(name: String) -> void:
	if OS.get_environment("SHOT") != "":
		root.get_texture().get_image().save_png(OS.get_environment("SHOT") + "/" + name + ".png")


func _put(kind: String, x: int, y: int):
	if not main.place(kind, o + Vector2i(x, y)):
		_check("there is room for %s at %d, %d" % [kind, x, y], false)
	return main.occupied.get(o + Vector2i(x, y))


func _on(building) -> bool:
	return main.logic.devices[building].on


func _steps(count := 4) -> void:
	if main.power_dirty:
		main.recompute_power()
	for i in count:
		main.logic.step()


# A gate needs a board, and the board needs a cable.
func _unpowered() -> void:
	main.logic.facing = 0
	var gate = _put("not", 3, 3)
	_steps()
	_check("a NOT gate on the grass does nothing", not _on(gate))
	main.set_mode("board")   # drag it out with the mouse, from corner to corner
	main._left_click(main.cell_to_world(Vector2(o + Vector2i(5, 4))))
	main._left_release(main.cell_to_world(Vector2(o + Vector2i(2, 2))))
	main.set_mode("select")
	_steps()
	var lever = _put("switch", 4, 3)
	var lamp = _put("lamp", 5, 3)
	main.logic.toggle(lever)
	_steps()
	_check("the board goes under it, but has no power", main.logic.boards.size() == 21 and not _on(gate))
	main.place("cable", o + Vector2i(7, 5))
	main.place("cable", o + Vector2i(6, 5))
	main.place("cable", o + Vector2i(6, 4))
	_steps()
	_check("one cable at the edge powers it", _on(lamp))
	main.remove_at(o + Vector2i(4, 3))
	main.remove_at(o + Vector2i(5, 3))
	_steps()
	_check("no cables or turrets on a board", not main.can_place("cable", o + Vector2i(4, 3)) and _on(gate) and not main.can_place("turret", o + Vector2i(4, 3)))
	main.place("turret", o + Vector2i(1, 3), 0, true)
	_steps()
	_check("a board does not feed the turret beside it", main.logic.strength(main.occupied[o + Vector2i(1, 3)]) == 0.0)
	main._knock_out(main.cell_to_world(Vector2(o + Vector2i(4, 3))), {"range": 60.0, "stun": 1.0, "outage": 1.0})
	_steps()
	_check("an EMP knocks out the board", not _on(gate))
	main.outages.clear()
	main.power_dirty = true
	_steps()
	_check("and it comes back", _on(gate))
	main.remove_at(o + Vector2i(7, 5))
	_steps()
	_check("cut the cable and the gate goes out", not _on(gate))
	for cell in [Vector2i(3, 3), Vector2i(1, 3), Vector2i(6, 5), Vector2i(6, 4)]:
		main.remove_at(o + cell)
	for x in range(2, 6):
		for y in range(2, 5):
			main.remove_at(o + Vector2i(x, y))


# Every combination of two switches, with the gate pointing each of the four ways.
func _gates() -> void:
	for facing in 4:
		main.logic.facing = facing
		var gate = _put("and", 3, 3)
		var out: Vector2i = main.logic.SIDES[facing]
		var a: Vector2i = main.logic.SIDES[(facing + 1) % 4]
		var b: Vector2i = main.logic.SIDES[(facing + 2) % 4]
		main.place("wire", o + Vector2i(3, 3) + out)
		main.place("wire", o + Vector2i(3, 3) + a)
		var first = _put("switch", 3 + a.x * 2, 3 + a.y * 2)   # through a wire
		var second = _put("switch", 3 + b.x, 3 + b.y)            # right against it
		var right := true
		for i in 4:
			if _on(first) != (i % 2 == 1):
				main.logic.toggle(first)
			if _on(second) != (i >= 2):
				main.logic.toggle(second)
			_steps()
			var lit: bool = main.logic.net_on[main.logic.wires[o + Vector2i(3, 3) + out]]
			right = right and _on(gate) == (i == 3) and lit == (i == 3)
		_check("AND gate facing %d: only on when both are" % facing, right)
		for cell in [Vector2i(3, 3), Vector2i(3, 3) + out, Vector2i(3, 3) + a, Vector2i(3, 3) + a * 2, Vector2i(3, 3) + b]:
			main.remove_at(o + cell)
	_check("everything can be removed", main.logic.wires.is_empty() and main.logic.devices.size() == 2)
	main.logic.facing = 0
	var alone = _put("and", 3, 3)
	var only = _put("switch", 2, 3)
	main.logic.toggle(only)
	_steps()
	_check("one input is not enough", not _on(alone))
	main.remove_at(o + Vector2i(3, 3))
	main.remove_at(o + Vector2i(2, 3))


# The other gates, a crossing, and memory made of two NOT gates.
func _more() -> void:
	main.logic.facing = 0
	for kind in ["or", "xor", "not"]:
		var gate = _put(kind, 3, 3)
		var a = _put("switch", 2, 3)
		var b = _put("switch", 3, 4)
		var got := []
		for i in 4:
			if _on(a) != (i % 2 == 1):
				main.logic.toggle(a)
			if _on(b) != (i >= 2):
				main.logic.toggle(b)
			_steps()
			got.append(_on(gate))
		var right: Array = {"or": [false, true, true, true], "xor": [false, true, true, false], "not": [true, false, true, false]}[kind]
		_check(kind + " " + str(got), got == right)
		for cell in [Vector2i(3, 3), Vector2i(2, 3), Vector2i(3, 4)]:
			main.remove_at(o + cell)
	for x in range(1, 6):
		main.place("wire", o + Vector2i(x, 3))
	for y in [2, 4]:
		main.place("wire", o + Vector2i(3, y))
	_check("a wire can become a crossing", main.place("cross", o + Vector2i(3, 3)))
	var across = _put("switch", 0, 3)
	var far = _put("lamp", 6, 3)
	var side = _put("lamp", 3, 1)
	main.logic.toggle(across)
	_steps()
	_check("a crossing goes straight on and nowhere else", _on(far) and not _on(side))
	for cell in main.logic.wires.keys():
		main.remove_at(cell)
	for cell in [Vector2i(0, 3), Vector2i(6, 3), Vector2i(3, 1)]:
		main.remove_at(o + cell)
	# memory: each NOT keeps the other one off
	main.logic.facing = 0
	var first = _put("not", 2, 4)
	main.logic.facing = 2
	var second = _put("not", 2, 2)
	for cell in [Vector2i(1, 4), Vector2i(1, 3), Vector2i(1, 2), Vector2i(3, 4), Vector2i(3, 3), Vector2i(3, 2)]:
		main.place("wire", o + cell)
	var put = _put("switch", 0, 3)
	var clear = _put("switch", 4, 3)
	var kept := true
	for turn in 3:
		for button in [put, clear]:
			main.logic.toggle(button)
			_steps(6)
			main.logic.toggle(button)
			_steps(7)
			kept = kept and _on(first) == (button == clear) and _on(second) == (button == put)
	_check("two NOT gates remember one bit", kept)
	for cell in main.logic.wires.keys():
		main.remove_at(cell)
	for cell in [Vector2i(2, 4), Vector2i(2, 2), Vector2i(0, 3), Vector2i(4, 3)]:
		main.remove_at(o + cell)
	_check("all cleaned up", main.logic.wires.is_empty() and main.logic.crossings.is_empty() and main.logic.devices.size() == 2)
	main.logic.facing = 0


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		main.start_demo("logic")
		o = main.demo.origin
		main.demo.next_drone = INF
		_unpowered()
		main.place_board(o + Vector2i(0, 1), o + Vector2i(6, 5))
		main.place("cable", o + Vector2i(7, 5))
		_gates()
		_more()
		for x in 7:
			for y in range(1, 6):
				main.remove_at(o + Vector2i(x, y))
		main.remove_at(o + Vector2i(7, 5))
		_check("the test board is gone, the demo's is not", main.logic.boards.size() == 9)
		main.demo.next_drone = main.clock + 0.5
	elif frame == 60:
		_check("the menu offers the parts", main.panel_build_buttons.has("wire") and main.panel_build_buttons.has("and"))
	elif frame == 150:
		_shot("logic_start")
		var turret = main.occupied[o + Vector2i(7, 7)]
		var sensor = main.occupied[o + Vector2i(3, 9)]
		_check("the turret has power", main.logic.strength(turret) > 0.8)
		_check("the radar is blind without power, with a drone in reach", not _on(sensor) and main.demo.step == 0
			and main.units.any(func(u): return u.player == 1 and main._iso_distance(u.node.position, sensor.position) < main.logic.SENSOR_RANGE))
		main.set_mode("cable")
		main.place("cable", o + Vector2i(7, 5))
		main.drag_cable(o + Vector2i(7, 5), o + Vector2i(3, 5))
		main.drag_cable(o + Vector2i(3, 5), o + Vector2i(3, 8))
		main.set_mode("select")
	elif frame == 170:
		var turret = main.occupied[o + Vector2i(7, 7)]
		_check("with a cable it sees the drone", _on(main.occupied[o + Vector2i(3, 9)]) and main.demo.step == 1)
		_check("but the turret does nothing without a signal wire", not _on(turret))
		_shot("logic_power")
		main.set_mode("wire")
		main.place("wire", o + Vector2i(4, 9))
		main.drag_cable(o + Vector2i(4, 9), o + Vector2i(7, 9))
		main.drag_cable(o + Vector2i(7, 9), o + Vector2i(7, 8))
		main.set_mode("select")
	elif frame > 170 and frame < 500 and main.demo.step == 2 and flips == 0:
		flips = 1
		_check("with a wire it shoots", true)
		_shot("logic_fire")
	elif frame == 500:
		_check("step 2 is done", main.demo.step == 2)
		# the gate goes in the middle of the wire, arrow to the turret's side, and the switch below it
		main.remove_at(o + Vector2i(5, 9))
		main.logic.facing = 0
		_put("and", 5, 9)
		var lever = _put("switch", 5, 8)
		main.dragging = true
		main.drag_start_screen = root.get_mouse_position()
		main._left_release(lever.position)
		_check("clicking the switch turns it on", _on(lever))
	elif frame > 500 and frame < 1200 and main.demo.step == 3:
		if flips == 1:
			flips = 2
			_shot("logic_gate")
			main.logic.toggle(main.occupied[o + Vector2i(5, 8)])
	elif frame == 1200:
		_check("steps 3 and 4 are done", flips == 2 and main.demo.step == 4)
		var turret = main.occupied[o + Vector2i(7, 7)]
		_check("the switch turned the turret off", not _on(turret))
		var full: float = main.logic.strength(turret)
		main.logic.toggle(main.occupied[o + Vector2i(5, 8)])
		main.remove_at(o + Vector2i(8, 7))   # a detour makes the cable longer
		main.set_mode("cable")
		main.place("cable", o + Vector2i(9, 6))
		main.place("cable", o + Vector2i(10, 6))
		main.drag_cable(o + Vector2i(10, 6), o + Vector2i(10, 8))
		main.drag_cable(o + Vector2i(10, 8), o + Vector2i(8, 8))
		main.place("cable", o + Vector2i(8, 7))
		main.set_mode("select")
		main.remove_at(o + Vector2i(8, 6))
		set_meta("full", full)
	elif frame == 1210:
		var weak: float = main.logic.strength(main.occupied[o + Vector2i(7, 7)])
		_check("a longer cable makes the beam weaker (%d%%, was %d%%)" % [weak * 100, get_meta("full") * 100], weak > 0.4 and weak < get_meta("full"))
		main.remove_at(o + Vector2i(8, 7))
	elif frame == 1600:
		var turret = main.occupied[o + Vector2i(7, 7)]
		_check("without power it never shoots", main.logic.strength(turret) == 0.0 and not main.logic.devices[turret].firing)
		main.destroy_building(turret, true)
		_check("a destroyed turret is forgotten", not main.logic.devices.has(turret))
	elif frame == 1610:
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
