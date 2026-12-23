# Checks saving and loading: plays a while against an enemy, saves, loads, and compares everything. Then plays on.
# Also the top bar and the Esc menu. Uses its own save file, so your saved game is safe.
#
#   godot --headless --fixed-fps 15 --path game --script res://tests/save.gd
# With SHOT=/some/folder (and without --headless) it also saves pictures of the screen there.
# SECS=300 plays that many game seconds before saving.
extends SceneTree

const SaveGame := preload("res://scripts/save_game.gd")

var main
var frame := 0
var failed := 0
var before := {}
var play := 300 * 15
var loaded_at := -1
var at := Vector2i.ZERO


func _initialize() -> void:
	SaveGame.path = "user://test_save.dat"
	DirAccess.remove_absolute(SaveGame.path)
	if OS.get_environment("SECS") != "":
		play = int(OS.get_environment("SECS")) * 15
	change_scene_to_file("res://main.tscn")


func _check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		failed += 1


func _shot(name: String) -> void:
	if OS.get_environment("SHOT") != "":
		root.get_texture().get_image().save_png(OS.get_environment("SHOT") + "/" + name + ".png")


func _escape() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)


func _menu():
	var last = main.get_children().back()
	return last if last.has_signal("save_and_quit") else null


func _press(text: String) -> void:
	for button in _menu().box.get_children():
		if button is Button and button.text == text:
			button.pressed.emit()
			return
	_check("there is a button " + text, false)


# Where two saves differ, as text ("" = the same).
func _difference(a, b, where := "") -> String:
	if typeof(a) != typeof(b):
		return "%s: %s became %s" % [where, a, b]
	if a is Dictionary:
		for key in a:
			if not b.has(key):
				return "%s/%s is missing" % [where, key]
			var d := _difference(a[key], b[key], "%s/%s" % [where, key])
			if d != "":
				return d
		return "" if a.size() == b.size() else where + " has extra entries"
	if a is Array:
		if a.size() != b.size():
			return "%s: %d became %d entries" % [where, a.size(), b.size()]
		for i in a.size():
			var d := _difference(a[i], b[i], "%s/%d" % [where, i])
			if d != "":
				return d
		return ""
	return "" if a == b else "%s: %s became %s" % [where, a, b]


# A bit of everything for the player.
func _build_base() -> void:
	var home: Vector2i = main.starts[0]
	for r in range(5, 30):
		for x in range(-r, r):
			var c := home + Vector2i(x, -r)
			if at == Vector2i.ZERO and range(-1, 14).all(func(i): return range(-1, 7).all(func(j): return main.can_place("cable", c + Vector2i(i, j)))):
				at = c
	main.place("station", at, 0, true)
	for i in range(2, 6):
		main.place("cable", at + Vector2i(i, 0), 0, true)
	main.place("data", at + Vector2i(6, 0), 0, true)
	main.place("solar", at + Vector2i(2, 1), 0, true)
	main.place("shop", at + Vector2i(8, 0), 0, true)
	main.place("university", at + Vector2i(0, 3), 0, true)
	main.place("farm", at + Vector2i(4, 3), 0, true)
	main.stock[0].merge({"wood": 2000, "food": 2000, "iron": 2000, "copper": 500}, true)
	main.metal_unlocked[0] = true
	var tree: Vector2i = main._find_deposit_near("wood", home, 60)
	for unit in main.units:
		if unit.player == 0:
			main.order_gather(unit, tree)
	main.spawn("tank", [at + Vector2i(10, 4)])
	main.spawn("rover", [at + Vector2i(3, -1)])


# Things that are only halfway when the game is saved.
func _start_things() -> void:
	main.battery[main.occupied[at]] = 10000.0
	var workers: Array = main.units.filter(func(u): return u.player == 0 and u.info.get("builder", false))
	main.selection.assign(workers.slice(0, 2))
	main.place("house", at + Vector2i(8, 4), 0)
	var bank := Vector2i.ZERO
	for cell in main.water_depth:
		if not main.bridges.plan(cell).has("error"):
			bank = cell
			break
	main.place("bridge", bank, 0)
	main.bridges.finish("steel_bridge", main.bridges.plan(main.water_depth.keys().filter(func(c): return not main.bridges.plan(c).has("error"))[-1]), 0)
	main.students[main.occupied[at + Vector2i(0, 3)]] = 1
	main.town_queue[main.occupied[at + Vector2i(0, 3)]] = [{"kind": "engineer", "progress": 3.0}]
	main.shop_queue[main.occupied[at + Vector2i(8, 0)]] = [{"kind": "dog", "progress": 2.0}, {"kind": "tank", "progress": 0.0}]
	main.hit(main.occupied[at], 40.0)
	var tank = main.units.filter(func(u): return u.kind == "tank")[0]
	tank.target = main.town_of(1)
	main.arm_bomb(at + Vector2i(3, 1))


func _process(_delta: float) -> bool:
	frame += 1
	main = current_scene
	if main == null:
		return false
	if frame == 3:
		root.size = Vector2i(1280, 720)
		_check("no Continue without a save", not SaveGame.exists())
		main.start_game(2, "hard")
		_build_base()
	elif frame == play:
		_start_things()
	elif frame == play + 8:
		_shot("hud")
		var mouse := InputEventMouseMotion.new()   # rest the mouse on the bar, so a help popup shows
		mouse.position = main.hud.chips.wood.get_global_rect().get_center()
		root.push_input(mouse)
		_check("the bar fits on the screen", main.hud.bar.get_global_rect().end.x <= 1280.0 and main.hud.bar.size.y < 60.0)
		_check("the bar shows the stock", main.hud.values.wood.text == str(main.stock[0].wood))
		main.set_mode("house")
	elif frame == play + 14:
		_check("a hint shows while placing", main.hud.hint_box.visible)
		_shot("placing")
		_escape()
		_check("Esc stops placing first", main.mode == "select" and not paused and not main.hud.hint_box.visible)
		_check("something is still selected", not main.selection.is_empty())
		_escape()
		_check("then it opens the menu", paused and _menu() != null)
	elif frame == play + 16:
		_shot("menu")
		_press("Controls")
	elif frame == play + 18:
		_shot("controls")
		_escape()
		_check("Esc goes back from Controls", _menu().page == "main")
		_press("Settings")
	elif frame == play + 20:
		_shot("settings")
		_press("Back")
		before = SaveGame.collect(main)
		before = bytes_to_var(var_to_bytes(before))   # a real copy
		_press("Save and go to main menu")
	elif frame == play + 40:
		_check("back at the title", not main.game_started and not paused and SaveGame.exists())
		_shot("title")
		main.load_game()
		var after := SaveGame.collect(main)
		var different := _difference(before, after)
		_check("everything is the same after loading " + different, different == "")
		_check("units, enemies, buildings, sites and bridges are in it", before.units.size() > 10 and before.enemies.size() == 1 and before.sites.size() >= 2 and before.buildings.any(func(b): return b.has("plan")))
	elif frame == play + 46:
		_shot("loaded")
	elif frame == play + 40 + 60 * 15:
		var kinds: Array = main.building_hp.values().filter(func(d): return d.player == 0).map(func(d): return d.kind)
		_check("the house gets finished after loading", "house" in kinds)
		_check("and the training", main.units.any(func(u): return u.player == 0 and u.kind == "engineer"))
		_check("and the robot in the shop", main.shop_queue.values().any(func(q): return q.size() < 2))
		_check("the enemy plays on", main.enemies[0].town != null and main.clock > before.clock + 50.0)
		var file := FileAccess.open(SaveGame.path, FileAccess.WRITE)
		file.store_string("not a save")
		file.close()
		_check("a broken save is ignored", not SaveGame.exists())
		DirAccess.remove_absolute(SaveGame.path)
		print("PASS" if failed == 0 else "FAIL")
		quit(failed)
		return true
	return false
