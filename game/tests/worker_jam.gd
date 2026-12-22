# Simulates a crowd of workers gathering from one spot, and fails if any of them quits
# while there is still something nearby to gather. No window, runs faster than real time.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/worker_jam.gd
#
# Optional settings, put in front of the command, e.g. SECS=60 WORKERS=20 godot ...
#   SECS     game seconds to simulate (default 120)
#   WORKERS  how many workers, including the 4 you start with (default 12)
#   GATHER   what to gather: wood, water, iron_ore, copper_ore, silver_ore, silicon (default wood)
#   ENDLESS  1 = deposits never run out
extends SceneTree

const FPS := 30            # must match --fixed-fps
const SEARCH_RADIUS := 14  # how far a worker looks for its next deposit (_resume_gather in main.gd)

var main
var frame := 0
var secs := int(_setting("SECS", "120"))
var workers := int(_setting("WORKERS", "12"))
var gather := _setting("GATHER", "wood")
var start_amount := 0
var stopped := {}   # worker number -> true once it has stopped
var quit_early := 0


func _setting(key: String, default: String) -> String:
	var value := OS.get_environment(key)
	return default if value == "" else value


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:   # give the scene a moment to get ready
		if not _setup():
			quit(1)
			return true
	elif frame > 3:
		_check_workers()
		if frame >= 3 + secs * FPS:
			_report()
			return true
	return false


func _setup() -> bool:
	main.start_game(1)
	var home: Vector2i = main.starts[0]
	for i in range(200):   # rows of workers near the town center
		if main.units.size() >= workers:
			break
		var cell := home + Vector2i(-6 + i % 10, 7 + i / 10)
		if main.in_map(cell) and not main.grid.is_point_solid(cell):
			main.spawn("human", [cell])
	var spot: Vector2i = main._find_deposit_near(gather, home, 60)
	if spot == main.NO_CELL:
		print("FAIL: no %s found near the start" % gather)
		return false
	if _setting("ENDLESS", "0") == "1":
		for cell in main.deposits:
			main.deposits[cell].amount = 1000000.0
	start_amount = int(main.stock[0].get(gather, 0))
	for unit in main.units:
		main.order_gather(unit, spot)
	return true


func _check_workers() -> void:
	for i in main.units.size():
		var unit = main.units[i]
		if unit.gather_state != "" or stopped.has(i):
			continue
		stopped[i] = true
		var left: bool = main._find_deposit_near(gather, unit.gather_cell, SEARCH_RADIUS) != main.NO_CELL
		if left:
			quit_early += 1
		print("worker %d stopped at %d s (%s)" % [i, (frame - 3) / FPS, "QUIT EARLY" if left else "nothing left nearby"])


func _report() -> void:
	print("%d workers, %d s: gathered %d %s, %d stopped, %d quit early" % [
		main.units.size(), secs, int(main.stock[0].get(gather, 0)) - start_amount, gather, stopped.size(), quit_early])
	print("PASS" if quit_early == 0 else "FAIL")
	quit(0 if quit_early == 0 else 1)
