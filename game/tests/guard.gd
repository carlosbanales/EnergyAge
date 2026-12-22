# Checks that idle robots defend the base by themselves, go back to their post afterwards, and still obey orders.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/guard.gd
extends SceneTree

var main
var frame := 0
var failed := 0
var step := 0
var step_at := 0
var house
var guards: Array = []
var posts: Array = []
var busy
var far
var foe
var hp := 0.0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


func _raider(pos: Vector2):
	var unit = main.spawn("drone1", [main.world_to_cell(pos)])
	unit.player = 1
	return unit


func _next() -> void:
	step += 1
	step_at = frame


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		main.start_game(2)
		main.enemies.clear()
		main.minimap.visible = false
		var home: Vector2i = main.starts[0]
		for r in range(6, 12):
			for x in range(-r, r + 1):
				if house == null and main.can_place("house", home + Vector2i(x, -r)):
					main.place("house", home + Vector2i(x, -r), 0, true)
					house = main.occupied[home + Vector2i(x, -r)]
		main.building_hp[house].hp = 5000.0   # it has to outlast both raids
		var spots: Array = main.spread_cells(main.world_to_cell(house.position + Vector2(0, 420)), 12)
		for i in 3:
			guards.append(main.spawn(["drone1", "dog", "tank"][i], [spots[i * 4]]))
			posts.append(guards[i].node.position)
		busy = main.spawn("drone1", [spots[1]])
		main.selection.assign([busy])
		main._right_click(house.position + Vector2(-900, 420))
		far = main.spawn("drone1", [main.world_to_cell(house.position + Vector2(0, 1500))])
	elif frame == 30:
		_check("nobody moves while it is quiet", guards.all(func(u) -> bool: return u.target == null))
		foe = _raider(house.position + Vector2(0, -80))
		foe.target = house   # it attacks the house, far outside the guards' own range
		foe.max_hp = 400.0
		foe.hp = 400.0
		_next()
	elif step == 1 and frame == step_at + 30:
		_check("all three go and defend the house", guards.all(func(u) -> bool: return u.target == foe))
		_check("one with an order keeps going", busy.target == null and not busy.path.is_empty())
		_check("one that is far away stays put", far.target == null)
		hp = foe.hp
		_next()
	elif step == 2 and (foe.dead or frame > step_at + 30 * 40):
		_check("the raider was destroyed", foe.dead)
		_next()
	elif step == 3 and frame == step_at + 30 * 25:
		var home_again := true
		for i in 3:
			home_again = home_again and guards[i].node.position.distance_to(posts[i]) < 50.0 and guards[i].guard == ""
		_check("they went back to where they stood", home_again)
		foe = _raider(house.position + Vector2(0, -80))
		_next()
	elif step == 4 and frame == step_at + 30:
		_check("they react to an enemy that only comes close", guards[0].target == foe)
		main.selection.assign([guards[0]])
		main._right_click(posts[0] + Vector2(0, 300))
		_next()
	elif step == 5 and frame == step_at + 15:
		_check("your move order calls it off", guards[0].target == null and not guards[0].path.is_empty())
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
