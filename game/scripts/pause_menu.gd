# The menu that Esc (or the Menu button) opens. The game stands still while it is up.
extends CanvasLayer

signal quit_to_title
signal save_and_quit

const Settings := preload("res://scripts/settings.gd")
const Style := preload("res://scripts/ui_style.gd")
const CONTROLS := [
	["Left click", "Select a unit or building. Shift adds more"],
	["Drag a box", "Select several units"],
	["Right click", "Send them: move, attack, gather, or build"],
	["1 - 9 and 0", "Pick a building, with workers selected"],
	["Right click a tree, water, rocks or a farm", "Workers gather there and bring it home"],
	["Right click your university", "Send workers inside to study"],
	["H", "Train a worker, with a town center or house selected"],
	["E", "Train an engineer, with a university selected"],
	["U", "Switch the EMP between level 1 and 2"],
	["R", "Turn a gate before you place it"],
	["X", "Remove buildings and get half back"],
	["W A S D or arrows", "Move around the map (or drag with the middle button)"],
	["Mouse wheel", "Zoom"],
	["Esc", "Stop placing something, or open this menu"],
]

var title_text := "Paused"      # also used for "Victory!" and "Defeat"
var resume_text := "Resume"
var can_save := true            # not in demos, or when the game is over
var message := ""               # shown under the title, for example when saving failed
var page := "main"
var box: VBoxContainer


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps working while everything else is paused
	get_tree().paused = true
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.08, 0.7)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = Style.theme()
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(24))
	center.add_child(panel)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	show_page("main")


func show_page(which: String) -> void:
	page = which
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = {"main": title_text, "settings": "Settings", "controls": "Controls"}[which]
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	match which:
		"main":
			if message != "":
				var label := Label.new()
				label.text = message
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				box.add_child(label)
			var first := _button(resume_text, close)
			_button("Settings", show_page.bind("settings"))
			_button("Controls", show_page.bind("controls"))
			if can_save:
				_button("Save and go to main menu", func() -> void: save_and_quit.emit())
				_button("Main menu without saving", func() -> void: quit_to_title.emit())
			else:
				_button("Main menu", func() -> void: quit_to_title.emit())
			first.grab_focus()
		"settings":
			_toggle("Fullscreen", Settings.fullscreen, func(on: bool) -> void: Settings.fullscreen = on)
			_toggle("Smooth frames (VSync)", Settings.vsync, func(on: bool) -> void: Settings.vsync = on)
			_scroll_slider()
			_button("Back", show_page.bind("main")).grab_focus()
		"controls":
			var table := GridContainer.new()
			table.columns = 2
			table.add_theme_constant_override("h_separation", 28)
			table.add_theme_constant_override("v_separation", 8)
			box.add_child(table)
			for line in CONTROLS:
				for i in 2:
					var label := Label.new()
					label.text = line[i]
					label.add_theme_color_override("font_color", Style.EDGE if i == 0 else Color.WHITE)
					table.add_child(label)
			_button("Back", show_page.bind("main")).grab_focus()


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 44)
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(action)
	box.add_child(button)
	return button


func _toggle(label: String, value: bool, change: Callable) -> void:
	var button := _button("%s: %s" % [label, "on" if value else "off"], func() -> void: pass)
	button.toggle_mode = true
	button.button_pressed = value
	button.toggled.connect(func(on: bool) -> void:
		button.text = "%s: %s" % [label, "on" if on else "off"]
		change.call(on)
		_changed())


func _scroll_slider() -> void:
	var label := Label.new()
	label.text = "Map scroll speed: %d%%" % roundi(Settings.scroll_speed * 100.0)
	box.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.5
	slider.max_value = 3.0
	slider.step = 0.25
	slider.value = Settings.scroll_speed
	slider.custom_minimum_size = Vector2(320, 24)
	slider.value_changed.connect(func(value: float) -> void:
		Settings.scroll_speed = value
		label.text = "Map scroll speed: %d%%" % roundi(value * 100.0)
		_changed())
	box.add_child(slider)


func _changed() -> void:
	Settings.apply()
	Settings.save_file()


func close() -> void:
	get_tree().paused = false
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if page == "main":
			close()
		else:
			show_page("main")
