# Checks a normal game: a hijacked robot attacks its old side at once, keeps to the orders you give, and gets hit back.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/turncoat.gd
extends SceneTree

var main
var frame := 0
var failed := 0
var spy
var friend


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		main.start_game(2)
		main.enemies.clear()
		var at: Vector2i = main.starts[0] + Vector2i(0, -9)
		main.place("station", at, 0, true)
		var data := at + Vector2i(2, 0)
		main.place("data", data, 0, true)
		main.battery[main.occupied[at]] = 9000.0
		main.power_dirty = true
		spy = main.spawn("drone1", [at + Vector2i(-4, 0)])
		friend = main.spawn("drone1", [at + Vector2i(-4, -6)])
		spy.player = 1
		friend.player = 1
	elif frame == 6:
		var data = main.building_hp.keys().filter(func(b): return main.building_hp[b].kind == "data")[0]
		_check("hijack", main.hijack(spy, data))
		_check("it goes for its old friend at once", spy.target == friend)
	elif frame == 150:
		_check("and hits it", friend.dead or friend.hp < friend.max_hp)
		main.selection.assign([spy])
		main._right_click(main.cell_to_world(Vector2(main.starts[0] + Vector2i(8, 8))))
		_check("your orders come first", spy.dead or (spy.target == null and spy.guard == ""))
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
