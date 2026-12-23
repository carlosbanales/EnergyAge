# Checks the data center's terminal: the Tab key, where the typing line is, and scanning for and hijacking enemy robots.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/terminal.gd
# With SHOT=/some/folder (and without --headless) it also saves pictures of the terminal there.
extends SceneTree

var main
var frame := 0
var failed := 0
var at := Vector2i.ZERO
var data
var station
var mine
var foe
var far
var cyborg
var enemy_worker
var ai
var t
var dizzy_at := Vector2.ZERO
var moved := 0.0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


func _said(line: String) -> String:
	t.output.clear()
	t.run(line)
	return t.output.get_parsed_text()


func _press(code: Key, echo := false) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	key.echo = echo
	t._input(key)


func _list() -> Array:
	return t.targets.map(func(u): return u.info.name)


func _tab(text: String) -> String:
	t.input.text = text
	t.input.caret_column = text.length()
	_press(KEY_TAB)
	return t.input.text


func _shot(name: String) -> void:
	if OS.get_environment("SHOT") != "":
		root.get_texture().get_image().save_png(OS.get_environment("SHOT") + "/" + name + ".png")


func _enemy(kind: String, cell: Vector2i):
	var unit = main.spawn(kind, [cell])
	unit.player = 1
	unit.info = unit.info.duplicate()
	unit.info.damage = 0
	return unit


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		root.size = Vector2i(1280, 720)   # without a real window it would be tiny
		main.start_game(2)
		ai = main.enemies[0]
		main.enemies.clear()
		for r in range(5, 30):
			for x in range(-r, r):
				var c: Vector2i = main.starts[0] + Vector2i(x, -r)
				if at == Vector2i.ZERO and range(-3, 8).all(func(i): return range(-3, 5).all(func(j): return main.can_place("cable", c + Vector2i(i, j)))):
					at = c
		main.place("data", at, 0, true)
		data = main.occupied[at]
		main.place("station", at + Vector2i(2, 0), 0, true)
		station = main.occupied[at + Vector2i(2, 0)]
		main.battery[station] = 5000.0
		main.power_dirty = true
		mine = main.spawn("dog", [at + Vector2i(-1, 0)])
		foe = _enemy("drone1", at + Vector2i(-3, 3))
		far = _enemy("drone1", main.starts[1])
		cyborg = _enemy("cyborg", at + Vector2i(-1, 3))
		enemy_worker = _enemy("human", at + Vector2i(-2, 3))
		main.camera.position = data.position
	elif frame == 10:
		main.selected_building = data
		main.open_terminal()
		t = main.get_children().back()
		_check("it opens", paused and t.get("input") != null)
	elif frame == 14:
		_shot("start")
		var panel: Control = t.get_child(0)
		var screen: Vector2 = root.get_visible_rect().size
		var share := panel.size.x * panel.size.y / (screen.x * screen.y)
		_check("it covers a third of the screen (%d%%)" % roundi(share * 100.0), absf(share - 0.333) < 0.03)
		_check("you type right below the text, near the top", absf(t.input.global_position.y - t.output.get_global_rect().end.y) < 3.0 and t.input.global_position.y < panel.global_position.y + panel.size.y / 2.0)
		_check("Tab finishes a command", _tab("wir") == "wireshark ")
		_check("Tab finishes a folder", _tab("cd le") == "cd lessons/")
		_check("Tab finishes a file in a folder", _tab("cat lessons/3") == "cat lessons/3_signals.txt ")
		_check("Tab does not offer files to cd", _tab("cd rea") == "cd rea")
		t.output.clear()
		_check("Tab lists several options", _tab("c") == "c" and "clear" in t.output.get_parsed_text() and "cat" in t.output.get_parsed_text())
		_check("Tab without a match does nothing", _tab("xyz") == "xyz")
		t.input.clear()
		var dog = _enemy("dog", at + Vector2i(-3, 1))
		_said("wireshark")
		_check("a scan lists enemy robots in reach, without people and cyborgs", _list() == ["Drone Mk I", "Robot dog"])
		_check("only their type shows", "Drone Mk I" in t.menu.get_child(0).text and not t.row.visible)
		_press(KEY_ENTER, true)
		_check("holding Enter does not pick one", foe.player == 1)
		_press(KEY_DOWN)
		_press(KEY_DOWN)
		_check("the arrow keys choose", t.picked == 1 and t.menu.get_child(1).text.begins_with(">"))
		_press(KEY_ESCAPE)
		_check("Esc only cancels", paused and t.row.visible and t.targets.is_empty() and dog.player == 1 and main.tool_wait("wireshark") == 0.0)
		main.battery[station] = 100.0
		_said("wireshark")
		_press(KEY_ENTER)
		_check("not without enough energy", "Not enough" in t.output.get_parsed_text() and foe.player == 1 and main.battery[station] == 100.0 and main.tool_wait("wireshark") == 0.0)
		main.battery[station] = 5000.0
		mine.target = foe
		ai.attackers = [foe]
		for i in 20:
			_enemy("dog", main.world_to_cell(dog.node.position))
		t._submit("help")
		t._submit("wireshark")
	elif frame == 16:
		_shot("pick")
		for i in 30:
			_press(KEY_DOWN)
	elif frame == 18:
		_check("a long list scrolls along", t.scroll.get_global_rect().grow(1.0).encloses(t.menu.get_child(t.picked).get_global_rect()))
		_shot("pick_end")
		for i in 30:
			_press(KEY_UP)
		_press(KEY_ENTER)
		_check("Enter takes it over", foe.player == 0 and "yours" in t.output.get_parsed_text())
		_check("it cost energy", is_equal_approx(main.battery[station], 4600.0))
		_check("your robots leave it alone", mine.target == null)
		ai._attack([])
		_check("its old owner cannot order it any more", ai.attackers.is_empty())
		for line in ["help", "wireshark", "ddos"]:
			t._submit(line)
		t.input.text = "too"
		t.input.caret_column = 3
	elif frame == 20:
		_shot("scan")
		_check("a long text scrolls, and the typing line stays in view", t.scroll.get_v_scroll_bar().max_value > t.scroll.size.y and t.scroll.get_global_rect().grow(1.0).encloses(t.input.get_global_rect()))
		t.run("exit")
		_check("exit", not paused)
		foe = main.units.back()
		dizzy_at = foe.node.position
		_check("a ddos hits enemies in reach only", foe.dizzy > 0.0 and mine.dizzy == 0.0 and far.dizzy == 0.0 and cyborg.dizzy == 0.0 and enemy_worker.dizzy == 0.0)
	elif frame > 20 and frame < 200:
		moved = maxf(moved, foe.node.position.distance_to(dizzy_at))
		if frame == 40:
			main.open_terminal()
			t = main.get_children().back()
			_check("the terminal opens while tools recharge", paused)
			_check("wireshark has to recharge", "recharging" in _said("wireshark") and t.targets.is_empty())
			_check("ddos has to recharge", "recharging" in _said("ddos"))
			t.run("exit")
	elif frame == 200:
		_check("the robot went in circles and is back where it was", moved > 10.0 and foe.dizzy == 0.0 and foe.node.position.distance_to(dizzy_at) < 1.0)
		foe = main.units.filter(func(u): return u.player == 0 and u.info.name == "Drone Mk I")[0]
	elif frame == 1300:
		main.open_terminal()
		t = main.get_children().back()
		_check("wireshark works again after a while", "Found" in _said("wireshark"))
		_press(KEY_ESCAPE)
		t.run("exit")
	elif frame == 1310:
		_check("the robot still works for you", not foe.dead and foe.player == 0 and main.order_move(foe, at))
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
