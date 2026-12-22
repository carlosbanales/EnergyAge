# Checks clicking on units: a near miss still counts, but clicks meant for something else are left alone.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/clicking.gd
extends SceneTree

var main
var frame := 0
var failed := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


# Right-click with one unit selected and report what it is now attacking.
func _attack(unit, point: Vector2):
	unit.target = null
	unit.gather_state = ""
	main.selection.assign([unit])
	main._right_click(point)
	return unit.target


func _left_click(point: Vector2) -> void:
	main.selection.clear()
	main.dragging = true
	main.drag_start = point
	main._left_release(point)


func _process(_delta: float) -> bool:
	frame += 1
	if frame != 3:
		return false
	main.start_game(2)
	main.enemies.clear()
	var home: Vector2i = main.starts[0]
	var mine = main.spawn("drone1", [home + Vector2i(-4, -4)])
	var foe = main.spawn("drone1", [home + Vector2i(-9, -9)])
	foe.player = 1
	var worker = main.units[0]
	for zoom in [1.0, 2.0]:
		main.camera.zoom = Vector2(zoom, zoom)
		var box: Rect2 = main.unit_rect(foe)
		var middle := box.get_center()
		_check("zoom %d: a direct hit" % zoom, _attack(mine, middle) == foe)
		for side in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			var edge: Vector2 = middle + side * box.size / 2.0
			_check("zoom %d: 25 pixels off still hits %s" % [zoom, side], _attack(mine, edge + side * 25.0 / zoom) == foe)
			_check("zoom %d: 60 pixels off is a move %s" % [zoom, side], _attack(mine, edge + side * 60.0 / zoom) == null)
	main.camera.zoom = Vector2.ONE
	# an enemy drone hovering over one of your own units
	foe.node.position = mine.node.position
	_check("an enemy over your own unit can be attacked", _attack(worker, main.unit_rect(foe).get_center()) == foe)
	# and over a tree: the drone if you hit it, the tree if you do not
	var tree: Vector2i = main._find_deposit_near("wood", home, 60)
	var trunk: Vector2 = main.cell_to_world(Vector2(tree))
	foe.node.position = trunk + Vector2(0, 30)
	_check("an enemy in front of a tree can be attacked", _attack(worker, main.unit_rect(foe).get_center()) == foe)
	foe.node.position = trunk + Vector2(45, 30)
	_check("a tree near an enemy can still be gathered", _attack(worker, trunk) == null and worker.gather_state == "go")
	foe.node.position = main.cell_to_world(Vector2(home + Vector2i(-20, -20)))
	_left_click(main.unit_rect(mine).get_center() + Vector2(30, 0))
	_check("selecting your own unit forgives 10 pixels", main.selection == [mine])
	_left_click(main.unit_rect(mine).get_center() + Vector2(90, 0))
	_check("clicking empty ground selects nothing", main.selection.is_empty())
	_left_click(main.town_of(0).position)
	_check("the town center can still be clicked", main.selected_building == main.town_of(0))
	print("PASS" if failed == 0 else "FAIL")
	quit(failed)
	return true
