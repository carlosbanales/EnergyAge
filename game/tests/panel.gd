# Checks that the black menu at the bottom keeps its size and its buttons stay put, whatever is selected or pointed at.
#
#   godot --headless --fixed-fps 30 --path game --script res://tests/panel.gd
extends SceneTree

var main
var frame := 0
var failed := 0
var cases: Array = []
var box := Rect2()
var first := Vector2.ZERO
var button_at := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _place(kind: String):
	for r in range(5, 40):
		for x in range(-r, r):
			var c: Vector2i = main.starts[0] + Vector2i(x, -r)
			if main.can_place(kind, c):
				main.place(kind, c, 0, true)
				return main.occupied[c]


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		main.start_game(1)
		main.minimap.visible = false
		for kind in ["town", "house", "university", "data", "depot", "foundry"]:
			cases.append([kind, _place(kind)])
		var workers: Array = main.units.duplicate()
		var kinds: Array = main.RESOURCES.keys()
		for i in 4:   # the longest text: busy workers carrying different things
			workers[i].carry = 5.0
			workers[i].carry_kind = kinds[i]
		cases.append(["workers", null])
		cases.append(["workers, level 2 EMP", null])
		main.stock[0].food = 1000
		main.selected_building = cases[0][1]
		main.queue_town_unit("human")
		main.queue_town_unit("human")
	if frame < 4 or frame % 4 != 0:
		return false
	# every few frames: check the last thing, then point at the next button
	var buttons: Array = main.panel_buttons.get_children()
	if button_at > 0 and not cases.is_empty():
		var now: Rect2 = main.command_panel.get_global_rect()
		var name: String = cases[0][0]
		if box.size == Vector2.ZERO:
			box = now
			print("the box is ", box)
		if not is_equal_approx(now.position.y, box.position.y) or not is_equal_approx(now.size.y, box.size.y):
			print("WRONG %s, button %d: the box is %s" % [name, button_at - 1, now])
			failed += 1
		if now.end.y > main.get_viewport_rect().size.y:
			print("WRONG %s: the box runs off the screen" % name)
			failed += 1
		if not buttons.is_empty():
			if first == Vector2.ZERO:
				first = buttons[0].global_position
			if not buttons[0].global_position.is_equal_approx(first):
				print("WRONG %s, button %d: the buttons moved to %s" % [name, button_at - 1, buttons[0].global_position])
				failed += 1
			buttons[mini(button_at - 1, buttons.size() - 1)].mouse_exited.emit()
		if button_at > buttons.size():
			print("checked ", name, ", ", buttons.size(), " buttons")
			cases.pop_front()
			button_at = 0
	if cases.is_empty():
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	if button_at == 0:
		main.selection.clear()
		main.selected_building = cases[0][1]
		if cases[0][1] == null:
			main.selection.assign(main.units)
			main.emp_level = 2 if "2" in cases[0][0] else 1
			main.panel_key = ""
		main.panel_timer = 0.0
		main.update_command_panel(0.0)
		buttons = main.panel_buttons.get_children()
	if button_at < buttons.size():
		buttons[button_at].mouse_entered.emit()
	button_at += 1
	main.panel_timer = 0.0
	return false
