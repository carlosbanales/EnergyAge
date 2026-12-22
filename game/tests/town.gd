# Checks backup town centers: workers and engineers can build them, and you only lose when the last one is gone.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/town.gd
extends SceneTree

var main
var frame := 0
var failed := 0
var first
var spots: Array = []


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


func _build_town(unit) -> bool:
	main.selection.assign([unit])
	for r in range(7, 20):
		for x in range(-r, r + 1):
			var cell: Vector2i = main.starts[0] + Vector2i(x, r)
			if main.can_place("town", cell):
				spots.append(cell)
				return main.place("town", cell)
	return false


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		main.start_game(2)
		main.enemies.clear()
		main.minimap.visible = false
		first = main.town_of(0)
		_check("it is in the build menu", main.BUILD_MENU.has("town"))
		_check("a worker can place a town center", _build_town(main.units[0]))
		_check("it costs 300 wood and 100 water", main.stock[0].wood == 0 and main.stock[0].water == 0)
		main.stock[0].wood = 300
		main.stock[0].water = 100
		_check("an engineer can place one too", _build_town(main.spawn("engineer", [main.starts[0] + Vector2i(0, 4)])))
	elif frame == 3 + 30 * 40:
		_check("both were built", main.occupied.has(spots[0]) and main.occupied.has(spots[1]))
		_check("they add housing", main.pop_cap(0) == 18)
		main.destroy_building(first, true)
		main.check_defeats()
		_check("still in the game without the first one", not main.defeated[0])
		main.stock[0].food = 50
		main.selected_building = main.occupied[spots[0]]
		main.queue_town_unit("human")
		_check("a backup trains workers", main.town_queue[main.occupied[spots[0]]].size() == 1)
		for spot in spots:
			main.destroy_building(main.occupied[spot], true)
		main.check_defeats()
		_check("out when the last one is gone", main.defeated[0])
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
