# The title screen: a small base at night whose grid switches on, with the menu on the left.
# It only draws and asks; main.gd listens to the signals and starts the game.
extends Node

signal play(players: int, difficulty: String)
signal demo(id: String)
signal resume                       # go on with the saved game

const Settings := preload("res://scripts/settings.gd")
const Demos := preload("res://scripts/demos.gd")
const EnemyAI := preload("res://scripts/enemy_ai.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const PixelText := preload("res://scripts/pixel_text.gd")

const NIGHT := Color(0.25, 0.30, 0.52)
const INK := Color("070b1a")
const LIVE := Color("ffd24a")       # anything with current in it
const LIVE_SIDE := Color("a8620f")
const DEAD := Color("3a4668")       # the same things before the power arrives
const DEAD_SIDE := Color("1b2340")
const TEXT := Color("c3cde4")
const SCENE_LAYER := 10
const LEFT := 64.0                  # left edge of the title
const MENU_LEFT := 104.0            # left edge of the menu text
const MENU_TOP := 316.0
const TITLE_PX := 11.0
const PULSE_SPEED := 3.2            # cells per second

# The base. The cable runs along b = -1 from a = LINE_FROM to LINE_TO, and "at" is the
# cell on it where a building is plugged in (it lights up when the current gets there).
const LINE_FROM := -5
const LINE_TO := 3
const BASE := [
	{"art": "buildings/solar_panel_64", "anchor": Vector2(32, 40), "cell": Vector2(-5, -2), "at": -5, "glow": 0.5},
	{"art": "buildings/solar_panel_64", "anchor": Vector2(32, 40), "cell": Vector2(-4, -2), "at": -4, "glow": 0.0},
	{"art": "buildings/solar_panel_64", "anchor": Vector2(32, 40), "cell": Vector2(-3, -2), "at": -3, "glow": 0.5},
	{"art": "buildings/energy_station_128", "anchor": Vector2(64, 83), "cell": Vector2(-2.5, 0.5), "at": -2, "glow": 1.0},
	{"art": "buildings/data_center_128", "anchor": Vector2(64, 83), "cell": Vector2(0.5, 0.5), "at": 0, "glow": 1.1, "color": Color("5fd4ff")},
	{"art": "buildings/charger_64", "anchor": Vector2(32, 53), "cell": Vector2(0, -2), "at": 0, "glow": 0.7, "color": Color("7dffb0")},
	{"art": "buildings/machine_shop_128", "anchor": Vector2(64, 83), "cell": Vector2(3.5, 0.5), "at": 3, "glow": 1.1},
	{"art": "buildings/foundry_128", "anchor": Vector2(64, 83), "cell": Vector2(2.5, -2.5), "at": 3, "glow": 1.2, "color": Color("ff8a3c")},
	{"art": "units/tank_96", "anchor": Vector2(48, 59), "cell": Vector2(1, -5)},
	{"art": "buildings/house_128", "anchor": Vector2(64, 83), "cell": Vector2(0.5, 4.5), "at": 4, "glow": 0.9},
	{"art": "resources/tree_1_64", "anchor": Vector2(32, 53), "cell": Vector2(3, 4)},
	{"art": "resources/tree_2_64", "anchor": Vector2(32, 53), "cell": Vector2(5, 3)},
	{"art": "resources/tree_2_64", "anchor": Vector2(32, 53), "cell": Vector2(4, 5)},
	{"art": "resources/tree_3_64", "anchor": Vector2(32, 53), "cell": Vector2(7, 2)},
	{"art": "resources/tree_1_64", "anchor": Vector2(32, 53), "cell": Vector2(8, 0)},
	{"art": "resources/tree_2_64", "anchor": Vector2(32, 53), "cell": Vector2(8, -2)},
	{"art": "resources/tree_1_64", "anchor": Vector2(32, 53), "cell": Vector2(-1, -7)},
	{"art": "resources/tree_2_64", "anchor": Vector2(32, 53), "cell": Vector2(0, -8)},
	{"art": "resources/silicon_64", "anchor": Vector2(32, 53), "cell": Vector2(-4, -6)},
	{"art": "resources/tree_3_64", "anchor": Vector2(32, 53), "cell": Vector2(4, -8)},
]
const WALKERS := [
	{"art": "human_walk", "row": -3.6, "from": -5.0, "to": -0.5, "speed": 0.9},
	{"art": "robot_dog_walk", "row": -4.4, "from": -6.0, "to": -1.5, "speed": 1.4},
]


# A menu entry in block letters. The highlighted one takes the current.
class MenuItem extends Button:
	const PX := 3.0
	const HEIGHT := 40.0

	func _init(label: String) -> void:
		text = ""
		tooltip_text = ""
		set_meta("label", label.to_upper())
		custom_minimum_size = Vector2(PixelText.width(label, PX) + 24, HEIGHT)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(grab_focus)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var at := Vector2(6.0 if has_focus() else 0.0, 9.0)
		var label: String = get_meta("label")
		PixelText.draw(self, label, at + Vector2(PX, PX), PX, INK)
		PixelText.draw(self, label, at, PX, LIVE if has_focus() else TEXT)


var clock := 0.0
var world: Node2D
var glow_texture: GradientTexture2D
var lamps: Array[Dictionary] = []     # {light, at, energy}
var pulses: Array[Dictionary] = []    # {node, offset}
var walkers: Array[Dictionary] = []   # {sprite, info}
var drone: Sprite2D
var ui: Control
var page: VBoxContainer
var page_name := ""
var players := 1                      # picked on the "single" page
var title_art: Control
var rail: Control


func _ready() -> void:
	_build_world()
	_build_ui()
	show_page("main")


# --- the base at night ---

func _iso(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * 32.0, -(cell.x + cell.y) * 16.0)


func _sprite(art: String, anchor: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/%s.png" % art)
	sprite.centered = false
	sprite.offset = -anchor
	return sprite


func _lamp(size: float, color: Color) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = glow_texture
	light.color = color
	light.scale = Vector2(size, size * 0.6)   # flattened, like everything on the ground
	light.energy = 0.0
	light.range_layer_min = SCENE_LAYER
	light.range_layer_max = SCENE_LAYER
	return light


func _build_world() -> void:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(0.35, 0.35, 0.35), Color.BLACK])
	fade.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	glow_texture = GradientTexture2D.new()
	glow_texture.gradient = fade
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.5)
	glow_texture.fill_to = Vector2(1.0, 0.5)
	glow_texture.width = 256
	glow_texture.height = 256

	var layer := CanvasLayer.new()
	layer.layer = SCENE_LAYER
	add_child(layer)
	var back := ColorRect.new()   # hides the empty game behind the title
	back.color = INK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(back)
	var night := CanvasModulate.new()
	night.color = NIGHT
	layer.add_child(night)
	world = Node2D.new()
	layer.add_child(world)
	var ground := Node2D.new()
	ground.draw.connect(_draw_ground.bind(ground))
	world.add_child(ground)
	for a in range(LINE_FROM, LINE_TO + 1):
		var ends := "NE" if a == LINE_FROM else ("SW" if a == LINE_TO else "NE_SW")
		var cable := _sprite("cables/cable_" + ends, Vector2(32, 40))
		cable.position = _iso(Vector2(a, -1))
		world.add_child(cable)

	for i in 3:
		var spark := Node2D.new()
		spark.draw.connect(_draw_spark.bind(spark))
		var glow := _lamp(0.45, LIVE)
		glow.energy = 1.4
		spark.add_child(glow)
		world.add_child(spark)
		pulses.append({"node": spark, "offset": i * (LINE_TO - LINE_FROM) / 3.0})

	var things := Node2D.new()
	things.y_sort_enabled = true
	world.add_child(things)
	for item in BASE:
		var sprite := _sprite(item.art, item.anchor)
		sprite.position = _iso(item.cell)
		things.add_child(sprite)
		if item.get("glow", 0.0) > 0.0:
			var lamp := _lamp(item.glow, item.get("color", Color("ffc36b")))
			lamp.position = sprite.position + Vector2(0, -6)
			world.add_child(lamp)
			lamps.append({"light": lamp, "at": item.at, "energy": 1.5})
	for info in WALKERS:
		var walker := _sprite("units/" + info.art, Vector2(32, 53))
		walker.hframes = 9
		walker.vframes = 8
		things.add_child(walker)
		walkers.append({"sprite": walker, "info": info})
	drone = _sprite("units/drone_level2_64", Vector2(32, 53))
	world.add_child(drone)
	var beam := _lamp(0.5, Color("9fe8ff"))
	beam.energy = 0.9
	drone.add_child(beam)


func _draw_ground(on: Node2D) -> void:
	var shades: Array = get_parent().BIOMES.meadow.ground
	for a in range(-40, 41):
		for b in range(-40, 41):
			if absi(a + b) > 44 or absi(a - b) > 44:
				continue
			var c := _iso(Vector2(a, b))
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -16), c + Vector2(32, 0), c + Vector2(0, 16), c + Vector2(-32, 0)]),
				shades[posmod(a + b, 2)])


func _draw_spark(on: Node2D) -> void:
	on.draw_colored_polygon(PackedVector2Array([Vector2(0, -4), Vector2(7, 0), Vector2(0, 4), Vector2(-7, 0)]), Color("fff3b8") * 4.0)


# How awake something is, 0 to 1, given when its power arrives. Flickers as it starts.
func _power_up(arrives: float) -> float:
	var t := clock - arrives
	if t <= 0.0:
		return 0.0
	if t < 0.35:
		return 0.75 if int(t * 22.0) % 2 == 0 else 0.15
	return 1.0


func _process(delta: float) -> void:
	clock += delta
	var view := get_viewport().get_visible_rect().size
	var zoom := maxf(2.0, floorf(view.y / 360.0))   # whole numbers keep the pixels square
	world.scale = Vector2(zoom, zoom)
	world.position = Vector2(view.x * 0.65, view.y * 0.50).round()

	var length := float(LINE_TO - LINE_FROM)
	for pulse in pulses:
		var along: float = clock * PULSE_SPEED - pulse.offset
		pulse.node.visible = along >= 0.0
		pulse.node.position = _iso(Vector2(LINE_FROM + fmod(maxf(along, 0.0), length), -1)) + Vector2(0, -3)
	for lamp in lamps:
		var hum := 1.0 + 0.05 * sin(clock * 5.0 + lamp.at)
		lamp.light.energy = lamp.energy * hum * _power_up((lamp.at - LINE_FROM) / PULSE_SPEED)
	for walker in walkers:
		var info: Dictionary = walker.info
		var span: float = info.to - info.from
		var step := fmod(clock * info.speed, span * 2.0)
		var out := step < span
		walker.sprite.position = _iso(Vector2(info.from + (step if out else span * 2.0 - step), info.row))
		# sheet rows go S, SE, E, NE, N, NW, W, SW
		walker.sprite.frame_coords = Vector2i(1 + int(clock * 12.0) % 8, 3 if out else 7)
	drone.position = _iso(Vector2(2.2 + 1.6 * sin(clock * 0.35), 1.4 + 1.2 * cos(clock * 0.27))) + Vector2(0, -24 + roundf(sin(clock * 3.0) * 3.0))

	title_art.queue_redraw()
	rail.queue_redraw()


# --- title and menu ---

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = SCENE_LAYER + 1
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)

	var shade := TextureRect.new()   # darkens the left side so the text is easy to read
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(INK, 0.94), Color(INK, 0.8), Color(INK, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var fade_texture := GradientTexture2D.new()
	fade_texture.gradient = fade
	shade.texture = fade_texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.anchor_bottom = 1.0
	shade.offset_right = 760
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)

	title_art = Control.new()
	title_art.position = Vector2(LEFT, 64)
	title_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_art.draw.connect(_draw_title)
	ui.add_child(title_art)
	rail = Control.new()
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.draw.connect(_draw_rail)
	ui.add_child(rail)
	page = VBoxContainer.new()
	page.position = Vector2(MENU_LEFT, MENU_TOP)
	page.add_theme_constant_override("separation", 8)
	ui.add_child(page)


func _draw_title() -> void:
	var count := 0
	for line in 2:
		var word: String = ["ENERGY", "AGE"][line]
		for i in word.length():
			var at := Vector2(i * 6.0, line * 9.0) * TITLE_PX
			var on := _power_up(0.5 + count * 0.16)
			for depth in range(6, 0, -1):   # a solid block, seen from the same side as the buildings
				PixelText.draw_letter(title_art, word[i], at + Vector2(depth, depth), TITLE_PX, DEAD_SIDE.lerp(LIVE_SIDE, on))
			PixelText.draw_letter(title_art, word[i], at, TITLE_PX, DEAD.lerp(LIVE, on))
			count += 1


# The cable beside the menu: live from the title down to the highlighted entry.
func _draw_rail() -> void:
	var x := LEFT + 8.0
	var top := MENU_TOP - 34.0
	var stops: Array[float] = []
	var live_to := top
	for child in page.get_children():
		if child is Label or child.get_child_count() + int(child.focus_mode == Control.FOCUS_ALL) == 0:
			continue   # plain text and gaps are not wired up
		var y: float = roundf(page.position.y + child.position.y + child.size.y / 2.0)
		stops.append(y)
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and (focused == child or child.is_ancestor_of(focused)):
			live_to = y
	if stops.is_empty():
		return
	rail.draw_rect(Rect2(x - 2, top, 4, stops[-1] - top), DEAD)
	rail.draw_rect(Rect2(x - 2, top, 4, live_to - top), LIVE_SIDE)
	var dot := top + fmod(clock * 90.0, 30.0)
	while dot < live_to:
		rail.draw_rect(Rect2(x - 2, dot, 4, 10.0 if dot + 10.0 < live_to else live_to - dot), LIVE)
		dot += 30.0
	for y in stops:
		var on := is_equal_approx(y, live_to)
		rail.draw_rect(Rect2(x - 7, y - 7, 14, 14), INK)
		rail.draw_rect(Rect2(x - 5, y - 5, 10, 10), LIVE if on else DEAD)
		if on:
			rail.draw_rect(Rect2(x + 7, y - 2, 14, 4), LIVE)


func show_page(which: String) -> void:
	page_name = which
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	match which:
		"main":
			if SaveGame.exists():
				_item("Continue", func() -> void: resume.emit())
			_item("Single player", show_page.bind("single"))
			_item("Multiplayer", show_page.bind("multi"))
			_item("Demos", show_page.bind("demos"))
			_item("Settings", show_page.bind("settings"))
			_item("Quit", func() -> void: get_tree().quit())
		"single":
			_text("How many players?", 24)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			page.add_child(row)
			for n in range(1, get_parent().MAX_PLAYERS + 1):
				var button := Button.new()
				button.text = str(n)
				button.custom_minimum_size = Vector2(46, 46)
				button.pressed.connect(_pick_players.bind(n))
				_style(button)
				row.add_child(button)
			_text("1 is a sandbox with the whole map to yourself.\nWith more, rivers split the map into a region each.\nThe others are computer enemies. Destroy their town centers to win!")
			_back()
			row.get_child(0).grab_focus()
			return
		"mode":
			_text("How tough are the enemies?", 24)
			_item(EnemyAI.LEVELS.regular.name, func() -> void: play.emit(players, "regular"))
			_text("Regular. They take their time before the first attack.")
			_item(EnemyAI.LEVELS.hard.name, func() -> void: play.emit(players, "hard"))
			_text("Hard. They build faster, attack sooner and send bigger squads.")
			_item("Back", show_page.bind("single"))
		"multi":
			_text("Not built yet", 24)
			_text("Playing with other people will go here.\nUntil then, single player lets you explore\nmaps made for up to 8.")
			_back()
		"demos":
			for entry in Demos.LIST:
				_item(entry.name, func() -> void: demo.emit(entry.id))
				var about := Label.new()   # next to the name
				about.text = entry.about
				about.add_theme_color_override("font_color", TEXT)
				about.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
				about.position.x = 330.0
				page.get_child(-1).add_child(about)
			_back()
		"settings":
			_toggle("Fullscreen", Settings.fullscreen, func(on: bool) -> void: Settings.fullscreen = on)
			_toggle("Smooth frames (VSync)", Settings.vsync, func(on: bool) -> void: Settings.vsync = on)
			_scroll_slider()
			_back()
	for child in page.get_children():
		if child is Control and child.focus_mode == Control.FOCUS_ALL:
			child.grab_focus()
			break


# On your own there is nobody to fight, so the difficulty does not matter.
func _pick_players(count: int) -> void:
	players = count
	if count == 1:
		play.emit(1, "regular")
	else:
		show_page("mode")


func _item(label: String, action: Callable) -> void:
	var item := MenuItem.new(label)
	item.pressed.connect(action)
	page.add_child(item)


func _back() -> void:
	_item("Back", show_page.bind("main"))


func _text(words: String, size := 16) -> void:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", TEXT)
	page.add_child(label)


func _style(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", TEXT)
	for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, LIVE)
	button.add_theme_color_override("font_pressed_color", TEXT)   # "pressed" also means "switched on"
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("151d38")
		box.draw_center = state != "focus"
		box.border_color = LIVE if state == "focus" else DEAD
		box.set_border_width_all(2)
		box.set_content_margin_all(8)
		button.add_theme_stylebox_override(state, box)
	button.mouse_entered.connect(button.grab_focus)


func _changed() -> void:
	Settings.apply()
	Settings.save_file()


func _toggle(label: String, value: bool, change: Callable) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.button_pressed = value
	button.custom_minimum_size = Vector2(380, 44)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = "%s: %s" % [label, "on" if value else "off"]
	button.toggled.connect(func(on: bool) -> void:
		button.text = "%s: %s" % [label, "on" if on else "off"]
		change.call(on)
		_changed())
	_style(button)
	page.add_child(button)


func _scroll_slider() -> void:
	var label := Label.new()
	label.add_theme_color_override("font_color", TEXT)
	label.add_theme_font_size_override("font_size", 20)
	label.text = "Map scroll speed: %d%%" % roundi(Settings.scroll_speed * 100.0)
	page.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.5
	slider.max_value = 3.0
	slider.step = 0.25
	slider.value = Settings.scroll_speed
	slider.custom_minimum_size = Vector2(380, 28)
	slider.value_changed.connect(func(value: float) -> void:
		Settings.scroll_speed = value
		label.text = "Map scroll speed: %d%%" % roundi(value * 100.0)
		_changed())
	page.add_child(slider)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and page_name != "main":
		get_viewport().set_input_as_handled()
		show_page("single" if page_name == "mode" else "main")
