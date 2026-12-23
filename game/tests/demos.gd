# Checks that every demo on the menu starts, and that you can hack robots in the terminal demo.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/demos.gd
# With SHOT=/some/folder (and without --headless) it also saves a picture of each demo there.
extends SceneTree

const Demos := preload("res://scripts/demos.gd")

var main
var frame := 0
var at := 0
var failed := 0


func _initialize() -> void:
	_next()


func _next() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	frame = 0


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


func _reds() -> Array:
	return main.units.filter(func(u): return u.player == 1)


func _process(_delta: float) -> bool:
	frame += 1
	var id: String = Demos.LIST[at].id
	if frame == 3:
		main.start_demo(id)
	elif frame == 60:
		if OS.get_environment("SHOT") != "":
			root.get_texture().get_image().save_png(OS.get_environment("SHOT") + "/demo_" + id + ".png")
		_check(id + " starts", main.demo != null and main.demo.id == id and not main.building_hp.is_empty())
		if id == "terminal":
			_check("the command prompt button shows and works", main.panel_prompt != null and not main.panel_prompt.disabled)
			_check("the red robots walk around", _reds().size() == 5 and _reds().any(func(u): return not u.path.is_empty()))
			main.panel_prompt.pressed.emit()
			var t = main.get_children().back()
			t.run("wireshark")
			_check("four can be hacked, the cyborg cannot", t.targets.size() == 4)
			while not t.targets.is_empty():
				t._pick(t.targets[-1])
			t.run("ddos")
			t.run("exit")
			_check("one is yours now", _reds().size() == 4)
			var turned = main.units.filter(func(u): return u.player == 0 and u.guard == "fight")
			_check("and attacks its old friends at once", turned.size() == 1 and turned[0].target in _reds())
			_check("the rest go in circles, except the cyborg", _reds().filter(func(u): return u.dizzy > 0.0).size() == 3)
	elif frame == 62 and id == "terminal":
		_check("tools recharge faster here", main.tool_wait("wireshark") <= 10.0 and main.tool_wait("ddos") <= 10.0)
		var mine = main.units.filter(func(u): return u.player == 0)[0]
		mine.target = _reds()[0]
	elif frame == 63 and id == "terminal":
		_check("a red robot fights back when attacked", _reds()[0].target != null)
	elif frame == 64 and id == "terminal":
		main.units.filter(func(u): return u.player == 0 and u.guard == "fight")[0].hp = 5000.0   # so it survives them all
		main.units.filter(func(u): return u.player == 0 and u.guard == "fight")[0].target = null
	elif frame == (1500 if id == "terminal" else 64):
		if id == "terminal":
			_check("it keeps going until they are all gone (%d left)" % _reds().size(), _reds().is_empty())
		main.free()
		at += 1
		if at == Demos.LIST.size():
			print("PASS" if failed == 0 else "FAIL")
			quit(failed)
			return true
		_next()
	return false
