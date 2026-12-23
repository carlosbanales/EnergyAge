# The command prompt of a data center: a pretend computer with files you can look through.
# The files are in data/data_center_files.json: a folder is {...}, a file is a list of lines.
# {wood}, {power} and so on in a file are replaced by numbers from the game (see open_terminal in main.gd).
# "wireshark" and "ddos" work on the real robots in the game (see the hacking part of main.gd).
# The game stands still while it is open. Later, enemy computers can use this with other files.
extends CanvasLayer

const FILES := "res://data/data_center_files.json"
const GREEN := Color("7dffb0")
const FONT_SIZE := 15
const SIZE := Vector2(0.58, 0.58)   # share of the window's width and height: together a third of the screen
const HELP := {
	"help": "show this list",
	"ls": "list what is in this folder",
	"cd": "go into a folder:  cd lessons   (cd .. goes back)",
	"pwd": "print where you are",
	"cat": "read a file:  cat readme.txt",
	"wireshark": "scan for enemy robots and pick one to take over",
	"ddos": "make the enemy robots in reach go in circles",
	"tools": "see which hacking tools are ready",
	"clear": "wipe the screen",
	"exit": "close the command prompt (Esc works too)",
}

var game                    # main.gd
var computer: Sprite2D      # the data center this runs on
var facts := {}
var files := {}
var here: PackedStringArray = []   # the folders from / down to where you are
var history: PackedStringArray = []
var history_at := 0
var output: RichTextLabel
var scroll: ScrollContainer
var prompt: Label
var input: LineEdit
var row: HBoxContainer      # the line you type on
var menu: VBoxContainer     # the robots to pick from, one label each
var targets: Array = []     # those robots (empty = not picking)
var picked := 0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps working while everything else is paused
	get_tree().paused = true
	files = load(FILES).data
	_build()
	_print("DATA CENTER  -  command prompt\nType help and press Enter to see what you can do.\nTab finishes the word you are typing.\n")
	_show_prompt()
	input.grab_focus()


func _build() -> void:
	var panel := PanelContainer.new()   # top right under the resource bar, so you can still see the map
	panel.anchor_left = 1.0 - SIZE.x
	panel.anchor_right = 1.0
	panel.anchor_bottom = SIZE.y
	panel.offset_left = -16
	panel.offset_right = -16
	panel.offset_top = 72
	panel.offset_bottom = 72
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.01, 0.03, 0.03, 0.96)
	box.border_color = Color("3fd8ff")
	box.set_border_width_all(2)
	box.set_content_margin_all(10)
	box.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Liberation Mono", "monospace"])
	# The text and the line you type on scroll together, so you type right below the last answer.
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	scroll.get_v_scroll_bar().changed.connect(_to_bottom)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	scroll.add_child(column)
	output = RichTextLabel.new()
	output.fit_content = true
	output.scroll_active = false
	output.visible = false
	output.focus_mode = Control.FOCUS_NONE
	output.mouse_filter = Control.MOUSE_FILTER_IGNORE   # the mouse wheel is for the scroll area
	output.add_theme_font_override("normal_font", font)
	output.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	output.add_theme_color_override("default_color", GREEN)
	column.add_child(output)
	menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 0)
	column.add_child(menu)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	column.add_child(row)
	prompt = Label.new()
	input = LineEdit.new()
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.keep_editing_on_text_submit = true
	input.caret_blink = true
	input.add_theme_constant_override("caret_width", 8)   # a block, like a real terminal
	input.add_theme_color_override("caret_color", Color(1, 1, 1, 0.7))
	for state in ["normal", "focus"]:
		input.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for part in [prompt, input]:
		part.add_theme_font_override("font", font)
		part.add_theme_font_size_override("font_size", FONT_SIZE)
		part.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(part)
	input.text_submitted.connect(_submit)
	input.text_changed.connect(func(_text: String) -> void: _to_bottom())


func _to_bottom() -> void:
	if not targets.is_empty():
		scroll.ensure_control_visible(menu.get_child(picked))
		return
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


func _print(text: String, color := GREEN) -> void:
	if output.get_parsed_text() != "":
		output.newline()   # before the text, not after it, or there would be a gap above the prompt
	output.push_color(color)
	output.add_text(text)
	output.pop()
	output.visible = true


func _path_text(path: PackedStringArray) -> String:
	return "/" + "/".join(path)


func _show_prompt() -> void:
	prompt.text = "you@datacenter:%s$ " % _path_text(here)


func _submit(line: String) -> void:
	input.clear()
	_print(prompt.text + line, Color.WHITE)
	if line.strip_edges() != "":
		history.append(line)
	history_at = history.size()
	run(line)
	_show_prompt()


# Do one command. Problems are explained instead of just refused, because this is for learning.
func run(line: String) -> void:
	var words := line.strip_edges().split(" ", false)
	if words.is_empty():
		return
	var what := words[1] if words.size() > 1 else ""
	match words[0].to_lower():
		"help":
			for command in HELP:
				_print("  %-10s %s" % [command, HELP[command]])
		"ls":
			var path := _resolve(what)
			var found = _find(path)
			if found == null:
				_print("ls: there is no \"%s\" here" % what)
			elif found is Dictionary:
				for name in found:
					_print("  " + name + ("/" if found[name] is Dictionary else ""))
			else:
				_print("  " + what)
		"cd":
			var path := _resolve(what) if what != "" else PackedStringArray()
			var found = _find(path)
			if found is Dictionary:
				here = path
			elif found == null:
				_print("cd: there is no folder \"%s\" here. Type ls to see what there is." % what)
			else:
				_print("cd: \"%s\" is a file. Read it with:  cat %s" % [what, what])
		"pwd":
			_print(_path_text(here))
		"cat":
			var found = _find(_resolve(what))
			if what == "":
				_print("cat: which file? For example:  cat readme.txt")
			elif found is Array:
				_print("\n".join(PackedStringArray(found)).format(facts))
			elif found == null:
				_print("cat: there is no file \"%s\" here. Type ls to see what there is." % what)
			else:
				_print("cat: \"%s\" is a folder. Go in with:  cd %s" % [what, what])
		"clear":
			output.clear()
			output.visible = false
		"wireshark":
			_wireshark()
		"ddos":
			_ddos()
		"tools":
			_print("  " + game.tools_text())
			_print("They recharge while the game runs, not while this window is open.")
		"exit":
			close()
		_:
			_print("%s: I don't know that command. Type help for the list." % words[0])


# --- hacking robots ---

# Scan, then pick a robot with the arrow keys. You see what type each one is, but not which one on the map.
func _wireshark() -> void:
	if game.tool_wait("wireshark") > 0.0:
		_recharging("wireshark")
		return
	var found: Array = game.robots_in_reach(computer)
	_print("Scanning %d tiles around this computer..." % game.SCAN_TILES)
	if found.is_empty():
		_print("No enemy robots to hack. Try again when they come closer.\n(Cyborgs cannot be hacked: they are half human.)")
		return
	_print("Found %d. Batteries here: %d Wh\nUp and Down to choose, Enter to take it over, Esc to cancel." % [found.size(), floori(game.shop_energy(computer))])
	targets = found
	for unit in targets:
		var label := Label.new()
		label.add_theme_font_override("font", prompt.get_theme_font("font"))
		label.add_theme_font_size_override("font_size", FONT_SIZE)
		menu.add_child(label)
	row.hide()
	_point_at(0)


func _point_at(index: int) -> void:
	picked = clampi(index, 0, targets.size() - 1)
	for i in targets.size():
		var label: Label = menu.get_child(i)
		label.text = "%s %-14s %5d Wh" % [">" if i == picked else " ", targets[i].info.name, roundi(game.hijack_cost(targets[i]))]
		label.add_theme_color_override("font_color", Color.WHITE if i == picked else game.PLAYER_COLORS[targets[i].player])
	scroll.ensure_control_visible(menu.get_child(picked))


# Take over the robot (null = cancelled) and go back to typing.
func _pick(unit) -> void:
	targets = []
	for label in menu.get_children():
		menu.remove_child(label)
		label.queue_free()
	row.show()
	input.grab_focus()
	if unit == null:
		_print("Cancelled.")
	elif game.hijack(unit, computer):
		_print("The %s is yours now, and turns on its old friends! Used %d Wh." % [unit.info.name, roundi(game.hijack_cost(unit))], game.PLAYER_COLORS[0])
	else:
		_print("Not enough energy: a %s takes %d Wh and there are %d Wh in the batteries here.\nConnect a charged energy station to this data center." % [unit.info.name, roundi(game.hijack_cost(unit)), floori(game.shop_energy(computer))])
	_to_bottom()


# A real "distributed denial of service": so many messages at once that the real orders get lost.
func _ddos() -> void:
	if game.tool_wait("ddos") > 0.0:
		_recharging("ddos")
		return
	var count: int = game.ddos(computer)
	if count == 0:
		_print("ddos: no enemy robots within %d tiles, so nothing was sent" % game.SCAN_TILES)
	else:
		_print("Flooding %d enemy %s with messages..." % [count, "robot" if count == 1 else "robots"])
		_print("They cannot hear their orders and go in circles for %d seconds. Type exit and watch!" % roundi(game.DDOS_TIME))


func _recharging(tool: String) -> void:
	_print("%s: recharging, ready in %d s. Time only passes when this window is closed." % [tool, ceili(game.tool_wait(tool))])


# --- the Tab key ---

# Finish the word before the cursor. With several possibilities: fill in what they share, or list them.
func _complete() -> void:
	var before := input.text.left(input.caret_column)
	var after := input.text.substr(input.caret_column)
	var words := before.split(" ", false)
	var word := "" if before == "" or before.ends_with(" ") else words[-1]
	var place := words.size() - (0 if word == "" else 1)   # 0 = the command itself
	var options: Array = []
	var start := ""   # the folders already typed, as in lessons/1_fo
	if place == 0:
		options = HELP.keys()
	elif place == 1:
		match words[0].to_lower():
			"ls", "cd", "cat":
				start = word.left(word.rfind("/") + 1)
				var folder = _find(_resolve(start))
				if folder is Dictionary:
					for name in folder:
						if folder[name] is Dictionary:
							options.append(name + "/")
						elif words[0].to_lower() != "cd":
							options.append(name)
	var typed := word.substr(start.length())
	options = options.filter(func(o: String) -> bool: return o.to_lower().begins_with(typed.to_lower()))
	if options.is_empty():
		return
	var shared: String = options[0]
	for option in options:
		while not option.begins_with(shared):
			shared = shared.left(-1)
	if options.size() == 1 and not shared.ends_with("/"):
		shared += " "
	elif options.size() > 1 and shared.length() <= typed.length():
		_print(prompt.text + input.text, Color.WHITE)
		_print("  " + "   ".join(PackedStringArray(options)))
		return
	before = before.left(before.length() - typed.length()) + shared
	input.text = before + after
	input.caret_column = before.length()


# Turns "lessons", "../status" or "/readme.txt" into the folders to walk through from /.
func _resolve(text: String) -> PackedStringArray:
	var path := PackedStringArray() if text.begins_with("/") else here.duplicate()
	for part in text.split("/", false):
		if part == "..":
			if not path.is_empty():
				path.remove_at(path.size() - 1)
		elif part != ".":
			path.append(part)
	return path


# A folder (Dictionary), a file (Array) or null.
func _find(path: PackedStringArray):
	var at = files
	for part in path:
		if not at is Dictionary or not at.has(part):
			return null
		at = at[part]
	return at


func close() -> void:
	get_tree().paused = false
	queue_free()


func _input(event: InputEvent) -> void:
	if not targets.is_empty() and event is InputEventKey:   # picking a robot: the keys are for the list
		get_viewport().set_input_as_handled()
		if event.pressed:
			match event.keycode:
				KEY_UP:
					_point_at(picked - 1)
				KEY_DOWN:
					_point_at(picked + 1)
				KEY_ENTER, KEY_KP_ENTER:
					if not event.echo:   # still holding Enter from typing the command does not count
						_pick(targets[picked])
				KEY_ESCAPE:
					_pick(null)
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		get_viewport().set_input_as_handled()   # or it would jump to another button
		_complete()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_UP, KEY_DOWN]:   # earlier commands
		get_viewport().set_input_as_handled()
		if history.is_empty():
			return
		history_at = clampi(history_at + (-1 if event.keycode == KEY_UP else 1), 0, history.size())
		input.text = history[history_at] if history_at < history.size() else ""
		input.caret_column = input.text.length()
