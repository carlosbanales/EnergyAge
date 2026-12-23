# Checks the adding machine demo: all 256 sums, that it shows sums by itself, and that a click takes over.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/adder.gd
# With SHOT=/some/folder (and without --headless) it also saves pictures there.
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


func _shot(name: String) -> void:
	if OS.get_environment("SHOT") != "":
		root.get_texture().get_image().save_png(OS.get_environment("SHOT") + "/" + name + ".png")


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		main.title_screen.show_page("demos")
	elif frame == 6:
		_shot("demos_page")
		var last: Control = main.title_screen.page.get_child(-1)
		_check("the demos page fits on the screen", last.get_global_rect().end.y < 720.0)
		main.start_demo("adder")
		_check("everything found its place", main.logic.devices.size() == 4 * 8 + 1)
	elif frame == 100:
		_shot("adder")
		_check("it adds by itself: 5 + 3 = 8", "5 + 3 = 8" in main.hud.caption.text)
	elif frame == 110:
		main.logic.clicked = true
		var demo = main.demo
		var wrong := 0
		var slowest := 0
		for a in 16:
			for b in 16:
				demo._set_number(demo.switches[0], a)
				demo._set_number(demo.switches[1], b)
				var steps := 0
				while steps < 40:
					main.logic.step()
					steps += 1
					if demo._number(demo.lamps) != a + b:
						slowest = maxi(slowest, steps + 1)
				if demo._number(demo.lamps) != a + b:
					wrong += 1
		_check("all 256 sums are right (%d wrong), the slowest took %d steps" % [wrong, slowest], wrong == 0)
	elif frame == 300:
		_check("it leaves your switches alone", "15 + 15 = 30" in main.hud.caption.text)
		_shot("adder_max")
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
