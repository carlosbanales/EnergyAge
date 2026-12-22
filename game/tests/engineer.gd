# Checks who may build what: workers cannot build electrical things, engineers can, and engineers do not gather.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/engineer.gd
extends SceneTree

var main
var frame := 0
var worker
var engineer
var spots := {}
var failed := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


func _try(kind: String) -> bool:   # place it on the first free spot
	for r in range(3, 14):
		for x in range(-r, r + 1):
			var cell: Vector2i = main.starts[0] + Vector2i(x, r)
			if main.can_place(kind, cell):
				spots[kind] = cell
				return main.place(kind, cell)
	return false


func _select(unit) -> void:
	main.selection.clear()
	main.selection.append(unit)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		main.start_game(1)
		main.minimap.visible = false
		main.metal_unlocked[0] = true
		for key in main.stock[0]:
			main.stock[0][key] = 1000
		worker = main.units[0]
		main.selected_building = main.town_of(0)
		main.queue_town_unit("engineer")
		_check("an engineer costs twice a worker", main.stock[0].food == 1000 - 2 * main.UNITS.human.cost_res.food)
	elif frame == 3 + 30 * 13:
		main.selected_building = null
		engineer = main.units.back()
		_check("the town center trained an engineer", engineer.info.get("engineer", false))
		_check("engineers use housing", main.pop_used(0) == 5)
		_select(worker)
		_check("a worker cannot place a solar panel", not _try("solar"))
		_check("a worker cannot place a cable", not _try("cable"))
		_check("a worker can place a house", _try("house"))
		_select(engineer)
		_check("an engineer can place a cable", _try("cable"))
		_check("an engineer can place a solar panel", _try("solar"))
		_select(worker)
		main._right_click(main.cell_to_world(Vector2(spots.solar)))
		_check("a worker cannot help with the solar panel", worker.build_site == null or worker.build_site.kind == "house")
	elif frame == 3 + 30 * 40:
		_check("the solar panel was built", main.occupied.has(spots.solar))
		_check("the house was built", main.occupied.has(spots.house))
		_select(engineer)
		_check("an engineer can place a depot", _try("depot"))
	elif frame == 3 + 30 * 60:
		_check("the depot was built", main.occupied.has(spots.depot))
		main._right_click(main.cell_to_world(Vector2(main._find_deposit_near("wood", main.starts[0], 60))))
		_check("engineers do not gather", engineer.gather_state == "")
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
