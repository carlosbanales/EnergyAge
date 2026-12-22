# Checks that workers carrying wood go to the next drop-off when the one they are walking to disappears, then keep working.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/dropoff.gd
extends SceneTree

var main
var frame := 0
var failed := 0
var crew: Array = []
var depot
var removed_at := 0
var wood := 0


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
		main.start_game(1)
		main.minimap.visible = false
		var tree: Vector2i = main._find_deposit_near("wood", main.starts[0], 60)
		for r in range(5, 14):   # a depot a short walk from the trees
			for x in range(-r, r + 1):
				if depot == null and main.can_place("depot", tree + Vector2i(x, r)):
					main.place("depot", tree + Vector2i(x, r), 0, true)
					depot = main.occupied[tree + Vector2i(x, r)]
		crew = main.units.slice(0, 2)
		for unit in crew:   # as if they had just filled up at the tree
			main.order_gather(unit, tree)
			unit.carry = 10.0
			unit.carry_kind = "wood"
			main.order_dropoff(unit, depot)
	elif frame == 10:
		_check("both are walking to the depot", crew.all(func(u) -> bool: return u.gather_state == "back" and is_same(u.drop_target, depot) and not u.path.is_empty()))
		removed_at = frame
		main.destroy_building(depot, false)   # the same as pressing X on it
		wood = main.stock[0].wood             # after the refund
	elif removed_at > 0 and frame == removed_at + 3:
		_check("both turned to the town center", crew.all(func(u) -> bool: return u.gather_state == "back" and is_same(u.drop_target, main.town_of(0))))
	elif removed_at > 0 and frame == removed_at + 30 * 40:
		_check("the wood got home", main.stock[0].wood >= wood + 20)
		_check("and they are still working", crew.all(func(u) -> bool: return u.gather_state != ""))
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
