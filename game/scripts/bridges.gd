# Bridges: planning where one fits, building it, walking on it and knocking it down.
# A bridge is 2 tiles wide and runs straight along the grid from bank to bank, with a ramp on each bank.
# Its middle can be any length: it is put together from the pieces in bridge_timber.png / bridge_steel.png.
# Costs, hit points and building time are the "bridge" entries in BUILDINGS (main.gd).
extends RefCounted

const MAX_LENGTH := 30            # tiles of water one bridge can cross
const DECK_HEIGHT := 11.0         # pixels the walking surface is above the ground
const ANCHOR := Vector2(64, 83)
const TeamColor := preload("res://scripts/team_color.gd")

var main
var cells := {}                   # cell -> the plan of the bridge covering it, plus "node"


func setup(game) -> void:
	main = game


# Where a bridge through this water cell would go: the shorter of the two directions.
# Returns {axis, lo, hi, row, cells, length}, or {"error": why not}. lo and hi are the ramps.
func plan(cell: Vector2i) -> Dictionary:
	if not main.water_depth.has(cell) or cells.has(cell):
		return {"error": "Bridges start on water: point at the river"}
	var best := {"error": "Too wide for a bridge here (at most %d tiles)" % MAX_LENGTH}
	for axis in 2:
		var option := _plan_along(cell, axis)
		if best.has("error") or (option.has("length") and option.length < best.length):
			if option.has("length") or option.error != "":
				best = option
	return best


func _at(axis: int, along: int, row: int) -> Vector2i:
	return Vector2i(along, row) if axis == 0 else Vector2i(row, along)


func _plan_along(cell: Vector2i, axis: int) -> Dictionary:
	var row: int = cell[1 - axis]
	var ends: Array[int] = []
	for step in [-1, 1]:
		var a: int = cell[axis]
		while main.water_depth.has(_at(axis, a, row)) or main.water_depth.has(_at(axis, a, row + 1)):
			a += step
			if absi(a - cell[axis]) > MAX_LENGTH:
				return {"error": ""}
		ends.append(a)
	var length := ends[1] - ends[0] - 1
	if length > MAX_LENGTH:
		return {"error": ""}
	var covered: Array[Vector2i] = []
	for a in range(ends[0], ends[1] + 1):
		for r in [row, row + 1]:
			var c := _at(axis, a, r)
			if not main.in_map(c) or main.occupied.has(c) or main.cables.has(c) or main.sites.has(c) or cells.has(c) \
					or (main.deposits.has(c) and not main.water_depth.has(c)):
				return {"error": "Something is in the way on the bank"}
			covered.append(c)
	for unit in main.units:
		if not unit.info.get("flies", false) and covered.has(main.world_to_cell(unit.node.position)):
			return {"error": "Someone is standing in the way"}
	return {"axis": axis, "lo": ends[0], "hi": ends[1], "row": row, "cells": covered, "length": length}


func cost(kind: String, length: int) -> Dictionary:
	var total := {}
	for key in main.BUILDINGS[kind].cost:
		total[key] = main.BUILDINGS[kind].cost[key] * length
	return total


# Pay for it and leave a building site for the workers.
func start(kind: String, cell: Vector2i, player: int) -> bool:
	var p := plan(cell)
	if p.has("error"):
		if player == 0:
			main.show_notice(p.error)
		return false
	var price := cost(kind, p.length)
	if not main.pay(player, price):
		if player == 0:
			main.show_notice("Not enough resources: this %s needs %s" % [String(main.BUILD_NAMES[kind]).to_lower(), main.cost_text(price)])
		return false
	add_site(kind, p, player, price)
	return true


func add_site(kind: String, p: Dictionary, player: int, price: Dictionary) -> void:
	var node := make_node(kind, p, player)
	main.cable_layer.add_child(node)
	var bar = main.ConstructionBar.new()
	bar.position = Vector2(0, -40)
	bar.width = 60.0
	bar.z_index = 1
	var site := {"kind": kind, "cell": p.cells[0], "player": player, "progress": 0.0, "time": main.BUILDINGS[kind].seconds_per_tile * p.length,
		"sprite": node, "bar": bar, "cells": p.cells, "size": 2, "done": false, "cost": price, "plan": p}
	show_progress(site, 0.0)
	node.add_child(bar)
	main.add_site(site)


# The bridge fills in piece by piece while it is being built.
func show_progress(site: Dictionary, ratio: float) -> void:
	var pieces: int = site.plan.length + 2
	for i in pieces:
		site.sprite.get_child(i).modulate.a = 1.0 if (pieces - i) <= ratio * pieces else 0.35


# One sprite per tile of length, far ones first so the near ones overlap them.
func make_node(kind: String, p: Dictionary, player: int) -> Sprite2D:
	var node := Sprite2D.new()
	node.position = main.cell_to_world((Vector2(_at(p.axis, p.lo, p.row)) + Vector2(_at(p.axis, p.hi, p.row + 1))) / 2.0)
	for a in range(p.hi, p.lo - 1, -1):
		var piece := Sprite2D.new()
		piece.texture = load(main.BUILDINGS[kind].pieces)
		piece.centered = false
		piece.offset = -ANCHOR
		piece.hframes = 4
		piece.vframes = 2
		piece.frame_coords = Vector2i(0 if a == p.lo else (3 if a == p.hi else 1 + posmod(a, 2)), p.axis)
		piece.material = TeamColor.material(player, main.PLAYER_COLORS)
		piece.position = main.cell_to_world((Vector2(_at(p.axis, a, p.row)) + Vector2(_at(p.axis, a, p.row + 1))) / 2.0) - node.position
		node.add_child(piece)
	return node


# The finished bridge: from now on ground units can walk over it.
func finish(kind: String, p: Dictionary, player: int) -> Sprite2D:
	var info: Dictionary = main.BUILDINGS[kind]
	var node := make_node(kind, p, player)
	main.cable_layer.add_child(node)
	var bar = main.HealthBar.new()
	bar.position = Vector2(0, -40)
	bar.width = 60.0
	bar.z_index = 1
	node.add_child(bar)
	main.building_hp[node] = {"hp": float(info.hp), "max": float(info.hp), "bar": bar, "aim": DECK_HEIGHT, "kind": kind,
		"player": player, "cost": cost(kind, p.length)}
	main.building_cells[node] = p.cells
	var entry := p.duplicate()
	entry.node = node
	for c in p.cells:
		cells[c] = entry
		main.grid.set_point_solid(c, false)
	return node


# Gone: the water is open again, and anyone on it falls in.
func remove(node: Sprite2D) -> void:
	for c in main.building_cells[node]:
		cells.erase(c)
		main.grid.set_point_solid(c, main.water_depth.has(c))
	for unit in main.units.duplicate():
		if unit.info.get("flies", false):
			continue
		unit.path.clear()   # routes over it are no good any more
		if main.water_depth.has(main.world_to_cell(unit.node.position)):
			main.kill_unit(unit)


func at(cell: Vector2i) -> Sprite2D:
	return cells[cell].node if cells.has(cell) else null


# The part of a bridge closest to a position, so it can be shot from the bank.
func closest_spot(node: Sprite2D, from: Vector2) -> Vector2:
	var best := node.position
	for c in main.building_cells[node]:
		var w: Vector2 = main.cell_to_world(Vector2(c))
		if w.distance_squared_to(from) < best.distance_squared_to(from):
			best = w
	return best


# How many pixels to raise a unit standing here: it walks up the ramp, over the deck and down again.
func lift_at(pos: Vector2) -> float:
	var entry = cells.get(main.world_to_cell(pos))
	if entry == null:
		return 0.0
	var a: float = main.world_to_cellf(pos)[entry.axis]
	var from_end := minf(a - (entry.lo - 0.5), entry.hi + 0.5 - a)
	return roundf(DECK_HEIGHT * clampf(from_end * 1.4, 0.0, 1.0))
