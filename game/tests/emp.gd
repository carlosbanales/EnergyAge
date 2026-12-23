# Checks the EMP: robots freeze, power goes out and comes back, people are fine, level 2 is stronger and costs more.
# Also the data center: its command prompt needs power, and the commands work.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/emp.gd
extends SceneTree

var main
var frame := 0
var failed := 0
var at := Vector2i.ZERO
var data
var mine
var foe
var outside
var worker
var start := 0.0
var step := 0
var stood := Vector2.ZERO


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


func _state() -> String:
	return main.power_info.get(data, {"state": "dead"}).state


func _bomb(level: int) -> void:
	main.emp_level = level
	main.arm_bomb(at)
	main.emp_level = 3 - level   # switching after placing it must not change it
	start = main.clock + main.FUSE_TIME


func _said(terminal, line: String) -> String:
	terminal.output.clear()
	terminal.run(line)
	return terminal.output.get_parsed_text()


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		main.start_game(2)
		main.enemies.clear()
		main.minimap.visible = false
		for r in range(5, 30):   # clear ground for a small network
			for x in range(-r, r):
				var c: Vector2i = main.starts[0] + Vector2i(x, -r)
				if at == Vector2i.ZERO and range(-3, 12).all(func(i): return range(-3, 5).all(func(j): return main.can_place("cable", c + Vector2i(i, j)))):
					at = c
		main.place("data", at, 0, true)
		data = main.occupied[at]
		for i in range(2, 8):
			main.place("cable", at + Vector2i(i, 0), 0, true)
		for j in 4:
			main.place("solar", at + Vector2i(8, j), 0, true)
		mine = main.spawn("dog", [at + Vector2i(-1, 0)])
		foe = main.spawn("drone1", [at + Vector2i(0, -1)])
		foe.player = 1
		foe.info = foe.info.duplicate()
		foe.info.damage = 0   # only here to be frozen
		outside = main.spawn("dog", [at + Vector2i(6, 3)])
		worker = main.spawn("human", [at + Vector2i(-1, 1)])
	elif frame == 10:
		_check("the data center has power", _state() == "ok")
		main.emp_level = 1
		var cheap: Dictionary = main.cost_of("emp")
		main.emp_level = 2
		_check("level 2 costs more", main.cost_of("emp").iron > cheap.iron)
		_bomb(1)
	elif step == 0 and frame > 10 and main.clock > start + 0.5:
		step = 1
		_check("robots of both sides freeze", mine.stunned > main.clock and foe.stunned > main.clock)
		_check("robots further away do not", outside.stunned == 0.0)
		_check("the power is out", _state() == "dead")
		stood = mine.node.position
		main.order_move(mine, at + Vector2i(-3, 3))
		_check("people can still walk", main.order_move(worker, at + Vector2i(-3, 4)) and worker.stunned == 0.0)
	elif step == 1 and main.clock > start + 9.5:
		step = 2
		_check("still frozen after 9 seconds", mine.node.position == stood)
		_check("the worker walked", main.world_to_cell(worker.node.position) == at + Vector2i(-3, 4))
	elif step == 2 and main.clock > start + 12.0:
		step = 3
		_check("robots wake up first and carry on", mine.node.position != stood)
		_check("while the power is still out", _state() == "dead")
	elif step == 3 and main.clock > start + 15.5:
		step = 4
		_check("the power comes back after 15 seconds", _state() == "ok" and main.outages.is_empty())
		mine.target = null
		mine.path.clear()
		mine.node.position = main.cell_to_world(Vector2(at + Vector2i(-1, 0)))
		_bomb(2)
	elif step == 4 and main.clock > start + 19.0:
		step = 5
		_check("level 2 still freezes after 19 seconds", mine.stunned > main.clock)
	elif step == 5 and main.clock > start + 29.0:
		step = 6
		_check("and cuts the power for 30", _state() == "dead" and mine.stunned == 0.0)
		main.selected_building = data
		main.open_terminal()
		_check("the command prompt needs power", not paused)
	elif step == 6 and main.clock > start + 30.5:
		_check("the power is back again", _state() == "ok")
		main._left_release(data.position)   # nothing: no click was started
		main.dragging = true
		main.drag_start = data.position
		main._left_release(data.position)
		_check("clicking the data center selects it", main.selected_building == data)
		main.panel_timer = 0.0
		main.update_command_panel(0.0)
		_check("it has a command prompt button", main.panel_prompt != null and not main.panel_prompt.disabled)
		main.panel_prompt.pressed.emit()
		var t = main.get_children().back()
		_check("it opens and the game waits", paused)
		_check("ls", "readme.txt" in _said(t, "ls") and "lessons/" in _said(t, "ls"))
		_check("cat", "Welcome" in _said(t, "cat readme.txt"))
		t.run("cd lessons")
		_check("cd and pwd", "/lessons" in _said(t, "pwd"))
		_check("cat with a full path and live numbers", "Signal:  %d%%" % roundi(main.power_info[data].voltage * 100.0) in _said(t, "cat /status/power.txt"))
		_check("no unfilled numbers", not "{" in _said(t, "cat ../status/base.txt"))
		t.run("cd ..")
		t.run("cd ..")
		_check("cd .. stops at the top", _said(t, "pwd").strip_edges() == "/")
		_check("mistakes are explained", "help" in _said(t, "dance") and "ls" in _said(t, "cd nowhere") and "cat" in _said(t, "cd readme.txt"))
		t.run("exit")
		_check("exit goes back to the game", not paused)
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
