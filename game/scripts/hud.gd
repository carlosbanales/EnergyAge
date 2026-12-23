# The bar along the top: resources, people, power and the menu button. Under it: what you are placing, and the text of a demo.
# Point at anything in the bar for an explanation. main.gd calls update_stock and update_power.
extends Control

signal menu_pressed

const Style := preload("res://scripts/ui_style.gd")
const HEIGHT := 56.0
const WARNING := Color("ff9a5c")

# Icons, 12 x 12 pixels. o = outline, a = main colour, b = light, c = dark, . = nothing
const SHAPES := {
	"log": ["............", "............", "..oooooooo..", ".oaaaaaaobo.", "oaacaaaobbbo", "oaaaaaaobcbo", "oacaacaobbbo", "oaaaaaaobbbo", ".oaaaaaaobo.", "..oooooooo..", "............", "............"],
	"drop": [".....oo.....", ".....oo.....", "....oaao....", "....oaao....", "...oaaaao...", "..oabaaaao..", "..oabaaaao..", ".oabaaaaaco.", ".oabaaaaaco.", ".oaaaaaacco.", "..oaaaacco..", "...oooooo..."],
	"wheat": [".....oo.....", "....oabo....", ".oo.oaao.oo.", "oabooaaooabo", "oaaaoaaoaaao", ".ooaaaaaaoo.", "oabooaaooabo", "oaaaoaaoaaao", ".ooaaaaaaoo.", "...ooccoo...", "....occo....", ".....oo....."],
	"ingot": ["............", "............", "............", "...oooooo...", "..obbbbbbo..", "..obbbbbbo..", ".oaaaaaaaao.", ".oaaaaaaaao.", "oaaaaaaaacco", "occcccccccco", "oooooooooooo", "............"],
	"crystal": [".....oo.....", "....obao....", "....obao....", ".oo.obao.oo.", "obaoobaoobao", "obaoobaoobao", "obaoobaoobao", "obaaobaoabao", ".obaobaobao.", ".occacacaco.", "..oooooooo..", "............"],
	"person": ["....oooo....", "...obbbbo...", "...obbbbo...", "...obbbbo...", "....oooo....", "..ooaaaaoo..", ".oaaaaaaaao.", ".oaaaaaaaao.", ".oaoaaaaoao.", ".oaoaaaaoao.", "..ooaccaoo..", "....oooo...."],
	"bolt": [".....ooooo..", "....oabbo...", "...oabbo....", "..oabbo.....", "..oabbooo...", ".oaaabbbo...", ".oooabbo....", "...oabo.....", "..oabo......", "..oao.......", ".oao........", ".oo........."],
	"battery": ["....oooo....", "..oocccooo..", "..oooooooo..", "..obaaaaco..", "..obaaaaco..", "..obbbbbco..", "..oooooooo..", "..obaaaaco..", "..obaaaaco..", "..obaaaaco..", "..oooooooo..", "............"],
}

var values := {}      # name -> the big number
var notes := {}       # name -> the small text under it
var chips := {}       # name -> the whole block (for its explanation)
var bar: PanelContainer
var menu_button: Button
var hint: Label
var hint_box: PanelContainer
var caption: Label
var caption_box: PanelContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Style.theme()
	bar = PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Style.box(6))
	bar.anchor_right = 1.0
	bar.offset_left = 12
	bar.offset_right = -12
	bar.offset_top = 8
	bar.offset_bottom = 8 + HEIGHT
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)
	_chip(row, "wood", "log", Color("b5763c"), 80, "Wood", "Cut trees")
	_chip(row, "water", "drop", Color("3f97e8"), 80, "Water", "Fetch it from lakes and rivers")
	_chip(row, "food", "wheat", Color("e6c14a"), 80, "Food", "Grow it on farms. Trains people")
	_line(row)
	_chip(row, "iron", "ingot", Color("7f8ea6"), 88, "Iron", "Foundries smelt it from iron ore (dark rocks with rusty tops)")
	_chip(row, "copper", "ingot", Color("d9774a"), 88, "Copper", "Foundries smelt it from copper ore (rocks with green tops)")
	_chip(row, "silver", "ingot", Color("cfdcf0"), 88, "Silver", "Foundries smelt it from silver ore (rocks with bright crystals)")
	_chip(row, "silicon", "crystal", Color("b07cf0"), 80, "Silicon", "Dig it out of the purple crystals")
	_line(row)
	_chip(row, "people", "person", Color("4f8fe0"), 88, "People", "Workers and engineers / beds.\nBuild houses for more")
	_line(row)
	_chip(row, "power", "bolt", Color("ffc832"), 150, "Power", "")
	_chip(row, "battery", "battery", Color("52d98a"), 130, "Battery", "")
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(space)
	menu_button = Button.new()
	menu_button.text = "Menu"
	menu_button.tooltip_text = "Settings, controls, save (Esc)"
	menu_button.custom_minimum_size = Vector2(72, 0)
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())
	row.add_child(menu_button)

	hint_box = _text_box()
	hint_box.anchor_left = 0.5
	hint_box.anchor_right = 0.5
	hint_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint = hint_box.get_child(0)
	caption_box = _text_box()
	caption_box.offset_left = 12
	caption = caption_box.get_child(0)


func _text_box() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(8, Color("2b3c54"), Color(0.05, 0.07, 0.1, 0.85), 1))
	panel.offset_top = HEIGHT + 16
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	panel.add_child(Label.new())
	add_child(panel)
	return panel


func _line(row: Control) -> void:
	var line := ColorRect.new()
	line.color = Color("2b3c54")
	line.custom_minimum_size = Vector2(1, 0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)


func _chip(row: Control, id: String, shape: String, color: Color, width: float, title: String, about: String) -> void:
	var chip := HBoxContainer.new()
	chip.custom_minimum_size = Vector2(width, 0)
	chip.add_theme_constant_override("separation", 6)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.tooltip_text = title + ("\n" + about if about != "" else "")
	row.add_child(chip)
	var icon := TextureRect.new()
	icon.texture = _icon(SHAPES[shape], color)
	icon.custom_minimum_size = Vector2(24, 24)
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(icon)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -4)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(column)
	var value := Label.new()
	value.add_theme_font_size_override("font_size", 17)
	column.add_child(value)
	var note := Label.new()
	note.text = title
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Style.MUTED)
	column.add_child(note)
	values[id] = value
	notes[id] = note
	chips[id] = chip


func _icon(shape: Array, color: Color) -> ImageTexture:
	var image := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	var colors := {"o": Color("05080e"), "a": color, "b": color.lightened(0.45), "c": color.darkened(0.35)}
	for y in 12:
		for x in 12:
			image.set_pixel(x, y, colors.get(shape[y][x], Color.TRANSPARENT))
	return ImageTexture.create_from_image(image)


func update_stock(have: Dictionary, people: int, beds: int) -> void:
	for id in ["wood", "water", "food", "iron", "copper", "silver", "silicon"]:
		values[id].text = str(int(have[id]))
	for id in ["iron", "copper", "silver"]:
		notes[id].text = "%s  +%d ore" % [id.capitalize(), have[id + "_ore"]] if have[id + "_ore"] > 0 else id.capitalize()
	values.people.text = "%d / %d" % [people, beds]
	values.people.modulate = WARNING if people >= beds else Color.WHITE


# Everything in watts and watt-hours.
func update_power(made: float, used: float, lost: float, short: bool, stored: float, room: float) -> void:
	values.power.text = "%s / %s" % [_short(used) + "W", _short(made) + "W"]
	values.power.modulate = WARNING if short else Color.WHITE
	notes.power.text = "TOO LITTLE POWER" if short else "Power used / made"
	chips.power.tooltip_text = "Power\nMachines use %d W, your solar panels make %d W\nand %d W is lost in the wires" % [used, made, lost] \
		+ ("\nNot enough power: machines are running slow" if short else "")
	values.battery.text = "%s / %s" % ["%.1f" % (stored / 1000.0), "%.1f kWh" % (room / 1000.0)] if room > 0.0 else "none"
	chips.battery.tooltip_text = "Battery\nEnergy kept in your energy stations and cargo rovers"


func _short(amount: float) -> String:
	return "%.1f k" % (amount / 1000.0) if amount >= 1000.0 else "%d " % roundi(amount)


# What a click on the map does now ("" = the normal thing, so there is nothing to explain).
func show_hint(text: String) -> void:
	hint.text = text
	hint_box.visible = text != ""
	hint_box.reset_size()


func show_caption(text: String) -> void:
	caption.text = text
	caption_box.visible = text != ""


func covers(point: Vector2) -> bool:
	return bar.get_global_rect().has_point(point)
