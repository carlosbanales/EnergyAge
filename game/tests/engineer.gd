# Checks the university (workers go in, engineers come out) and who may build what: workers cannot build electrical things, engineers can, and engineers gather like workers.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/engineer.gd
extends SceneTree

var main
var frame := 0
var worker
var engineer
var uni
var food := 0
var wood := 0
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
		_check("the town center does not train engineers", main.stock[0].food == 1000 and main.town_queue.is_empty())
		main.selected_building = null
		_select(worker)
		_check("a worker can place a university", _try("university"))
	elif frame == 3 + 30 * 25:
		uni = main.occupied.get(spots.university)
		_check("the university was built", uni != null)
		main.selection.assign(main.units.slice(0, 3))
		main._right_click(uni.position)
		_check("three workers head inside", main.units.filter(func(u) -> bool: return u.gather_state == "enter").size() == 3)
	elif frame == 3 + 30 * 35:
		_check("they went inside", main.units.size() == 1 and main.students[uni] == 3)
		_check("they still use housing", main.pop_used(0) == 4)
		food = main.stock[0].food
		main.selected_building = uni
		main.queue_town_unit("human")
		_check("it does not train workers", main.town_queue.get(uni, []).is_empty())
		main.queue_town_unit("engineer")
		main.queue_town_unit("engineer")
		_check("two engineers cost 200 food", main.stock[0].food == food - 200)
		main.cancel_town_unit()
		_check("cancel refunds and lets the worker out", main.stock[0].food == food - 100 and main.units.size() == 2 and main.students[uni] == 2)
		var out: Vector2 = main.units.back().node.position
		_check("they come out right in front", out.y > uni.position.y and out.distance_to(uni.position) < 150.0)
	elif frame == 3 + 30 * 58:
		_check("not ready early", not main.units.back().info.get("engineer", false))
	elif frame == 3 + 30 * 61:
		engineer = main.units.back()
		_check("an engineer came out", engineer.info.get("engineer", false) and main.students[uni] == 1)
		main.queue_town_unit("engineer")
		main.destroy_building(uni, true)
		_check("the last worker escapes when it is destroyed", main.units.size() == 4 and not main.students.has(uni))
		worker = main.units[0]
		_check("engineers use housing", main.pop_used(0) == 4)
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
	elif frame == 3 + 30 * 88:
		_check("the solar panel was built", main.occupied.has(spots.solar))
		_check("the house was built", main.occupied.has(spots.house))
		_select(engineer)
		_check("an engineer can place a depot", _try("depot"))
	elif frame == 3 + 30 * 108:
		_check("the depot was built", main.occupied.has(spots.depot))
		main._right_click(main.cell_to_world(Vector2(main._find_deposit_near("wood", main.starts[0], 60))))
		_check("engineers gather", engineer.gather_state == "go")
		wood = main.stock[0].wood
	elif frame == 3 + 30 * 150:
		_check("an engineer brought wood home", main.stock[0].wood > wood)
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
