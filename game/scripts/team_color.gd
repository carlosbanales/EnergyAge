# Gives each player's sprites their own colour, using team_color.gdshader.
# Your own things keep the blue they were drawn in; everyone else's blue becomes their colour.
extends RefCounted

const TeamShader := preload("res://scripts/team_color.gdshader")

static var materials := {}   # player -> ShaderMaterial


static func material(player: int, colors: Array) -> ShaderMaterial:
	if player <= 0:
		return null
	if not materials.has(player):
		var m := ShaderMaterial.new()
		m.shader = TeamShader
		m.set_shader_parameter("team", colors[player % colors.size()])
		materials[player] = m
	return materials[player]
