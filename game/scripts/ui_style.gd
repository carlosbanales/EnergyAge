# The look shared by the in-game menus and panels: dark blue boxes with a bright edge.
extends RefCounted

const EDGE := Color("3fd8ff")
const MUTED := Color("8fa3bd")

static var shared: Theme


static func box(margin := 10.0, edge := EDGE, back := Color(0.05, 0.07, 0.1, 0.94), width := 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = back
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_content_margin_all(margin)
	style.set_corner_radius_all(6)
	return style


# Buttons and the help popups that appear when you point at something.
static func theme() -> Theme:
	if shared == null:
		shared = Theme.new()
		var dim := Color("2b3c54")
		shared.set_stylebox("normal", "Button", box(6, dim, Color("142031"), 1))
		shared.set_stylebox("hover", "Button", box(6, EDGE, Color("1d3049"), 1))
		shared.set_stylebox("pressed", "Button", box(6, EDGE, Color("0c1522"), 1))
		shared.set_stylebox("disabled", "Button", box(6, Color("1c2636"), Color("0f1722"), 1))
		var focus := box(6, EDGE, Color.TRANSPARENT, 2)
		focus.draw_center = false
		shared.set_stylebox("focus", "Button", focus)
		shared.set_color("font_hover_color", "Button", Color.WHITE)
		shared.set_stylebox("panel", "TooltipPanel", box(8, EDGE, Color(0.09, 0.13, 0.18), 1))   # solid, so nothing shines through
	return shared
