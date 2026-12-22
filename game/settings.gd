# Player settings, saved in user://settings.cfg. Used through a preload, e.g. Settings.scroll_speed
extends RefCounted

const PATH := "user://settings.cfg"

static var fullscreen := false
static var vsync := true
static var scroll_speed := 1.0   # multiplies PAN_SPEED in main.gd
static var show_help := true     # the controls text in the top left corner


static func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return   # first run: keep the defaults above
	fullscreen = file.get_value("video", "fullscreen", fullscreen)
	vsync = file.get_value("video", "vsync", vsync)
	scroll_speed = clampf(file.get_value("game", "scroll_speed", scroll_speed), 0.5, 3.0)
	show_help = file.get_value("game", "show_help", show_help)


static func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("video", "fullscreen", fullscreen)
	file.set_value("video", "vsync", vsync)
	file.set_value("game", "scroll_speed", scroll_speed)
	file.set_value("game", "show_help", show_help)
	file.save(PATH)


static func apply() -> void:
	var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if fullscreen != is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
