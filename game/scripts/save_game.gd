# Saving and loading a game (one save, in user://save.dat).
# The map is always made the same way for a number of players, so only what changed is saved:
# units, buildings, building sites, cables, what is left of the trees and rocks, stock, and what the enemies are up to.
# Units and buildings are saved in order, and point at each other by their number in that order (see _ref).
# New variables that matter after loading have to be added to the lists below.
extends RefCounted

const VERSION := 1   # raise this when old saves can no longer be read
const GAME_VARS := ["clock", "emp_level", "stock", "metal_unlocked", "defeated", "outages", "tool_ready", "watch_timer"]
const UNIT_VARS := ["patrol_index", "walk_time", "goal", "blocked", "squeeze", "dizzy", "stunned", "guard", "post", "ignore_until",
	"gather_state", "gather_kind", "gather_cell", "gather_tries", "carry", "carry_kind", "hp", "cooldown", "repath", "turret_angle"]
const UNIT_REFS := ["target", "auto_target", "ignored", "drop_target"]
const AI_VARS := ["timer", "next_attack", "squad_size", "attacks", "attack_started", "victim", "found", "unreachable", "bad_spots", "no_room"]

static var path := "user://save.dat"   # tests use another file


static func exists() -> bool:
	return not read().is_empty()


static func read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var data = file.get_var() if file != null else null
	return data if data is Dictionary and data.get("version") == VERSION else {}


# False if the file could not be written. The old save stays until the new one is complete.
static func write(main) -> bool:
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_var(collect(main))
	file.close()
	return ok and DirAccess.rename_absolute(path + ".new", path) == OK


# --- saving ---

static func _ref(thing, units: Array, buildings: Array) -> Array:
	if is_instance_valid(thing):
		if thing is Sprite2D:
			return ["b", buildings.find(thing)]
		return ["u", units.find(thing)]
	return ["", -1]


static func collect(main) -> Dictionary:
	var units: Array = main.units
	var buildings: Array = main.building_hp.keys()
	var data := {"version": VERSION, "players": main.player_count, "difficulty": main.difficulty,
		"camera": main.camera.position, "zoom": main.camera.zoom, "cables": main.cables.keys(),
		"units": [], "buildings": [], "sites": [], "farms": [], "bombs": [], "enemies": [], "left": {}, "water": {}}
	for key in GAME_VARS:
		data[key] = main.get(key)
	for cell in main.deposits:
		var d: Dictionary = main.deposits[cell]
		if d.kind == "water":
			if d.amount != d.max:
				data.water[cell] = d.amount
		elif d.kind != "farm":
			data.left[cell] = d.amount
	for farm in main.farms:
		data.farms.append({"cell": farm.cells[0], "player": farm.player, "amount": farm.amount, "growth": farm.growth})
	for b in buildings:
		var info: Dictionary = main.building_hp[b]
		var entry := {"kind": info.kind, "cell": main.building_cells[b][0], "player": info.player, "hp": info.hp,
			"battery": main.battery.get(b, -1.0), "smelt": main.smelt.get(b, {}), "students": main.students.get(b, 0),
			"town_queue": main.town_queue.get(b, []), "shop_queue": main.shop_queue.get(b, [])}
		if main.is_bridge(info.kind):
			entry.plan = main.bridges.cells[entry.cell].duplicate()
			entry.plan.erase("node")
		data.buildings.append(entry)
	var sites: Array = []
	for cell in main.sites:
		var site: Dictionary = main.sites[cell]
		if site.cell != cell:
			continue   # another part of the same site
		sites.append(cell)
		var entry := {"kind": site.kind, "cell": cell, "player": site.player, "progress": site.progress}
		if site.has("plan"):
			entry.plan = site.plan
			entry.cost = site.cost
		data.sites.append(entry)
	for unit in units:
		var entry := {"kind": unit.kind, "player": unit.player, "position": unit.node.position, "path": Array(unit.path), "patrol": unit.patrol,
			"battery": main.battery.get(unit, -1.0), "frame": unit.body.frame if unit.turret != null else unit.body.frame_coords.y, "flip": unit.body.flip_h,
			"site": sites.find(unit.build_site.cell) if unit.build_site != null and not unit.build_site.done else -1,
			"site_queue": unit.build_queue.filter(func(s) -> bool: return not s.done).map(func(s) -> int: return sites.find(s.cell))}
		for key in UNIT_VARS:
			entry[key] = unit.get(key)
		for key in UNIT_REFS:
			entry[key] = _ref(unit.get(key), units, buildings)
		data.units.append(entry)
	for bomb in main.bombs:
		data.bombs.append({"cell": main.world_to_cell(bomb.sprite.position), "time": bomb.time, "level": bomb.level})
	for ai in main.enemies:
		var entry := {"attackers": ai.attackers.map(func(u) -> Array: return _ref(u, units, buildings))}
		for key in AI_VARS:
			entry[key] = ai.get(key)
		data.enemies.append(entry)
	return data


# --- loading ---

# Fills a freshly made, still empty map (see start_game in main.gd).
static func restore(main, data: Dictionary) -> void:
	for cell in main.deposits.keys():
		var d: Dictionary = main.deposits[cell]
		if d.kind == "water":
			if data.water.has(cell):
				d.amount = data.water[cell]
		elif data.left.has(cell):
			d.amount = data.left[cell]
		else:
			main._deplete(cell)   # used up
	for farm in data.farms:
		main._place_farm("farm", farm.cell, farm.player)
		main.farms[-1].amount = farm.amount
		main.farms[-1].growth = farm.growth
	var buildings: Array = []
	for entry in data.buildings:
		var b: Sprite2D
		if entry.has("plan"):
			b = main.bridges.finish(entry.kind, entry.plan, entry.player)
		else:
			main.place(entry.kind, entry.cell, entry.player, true)
			b = main.occupied[entry.cell]
		buildings.append(b)
		main.building_hp[b].hp = entry.hp
		main.building_hp[b].bar.ratio = entry.hp / main.building_hp[b].max
		if entry.battery >= 0.0:
			main.battery[b] = entry.battery
		if not entry.smelt.is_empty():
			main.smelt[b] = entry.smelt
		if entry.students > 0:
			main.students[b] = entry.students
		if not entry.town_queue.is_empty():
			main.town_queue[b] = entry.town_queue
		if not entry.shop_queue.is_empty():
			main.shop_queue[b] = entry.shop_queue
	for cell in data.cables:
		main.place("cable", cell, 0, true)
	var sites: Array = []
	for entry in data.sites:
		if entry.has("plan"):
			main.bridges.add_site(entry.kind, entry.plan, entry.player, entry.cost)
		else:
			main._start_site(entry.kind, entry.cell, entry.player)
		var site: Dictionary = main.sites[entry.cell]
		site.progress = entry.progress
		main.show_site_progress(site)
		sites.append(site)
	var units: Array = []
	for entry in data.units:
		var unit = main.spawn(entry.kind, [Vector2i.ZERO])
		unit.player = entry.player
		unit.node.position = entry.position
		unit.path.assign(entry.path)
		unit.patrol = entry.patrol
		for key in UNIT_VARS:
			unit.set(key, entry[key])
		unit.bar.ratio = unit.hp / unit.max_hp
		if unit.turret != null:
			unit.body.frame = entry.frame
		elif unit.info.get("walks", false):
			unit.body.frame_coords.y = entry.frame
		unit.body.flip_h = entry.flip
		if entry.battery >= 0.0:
			main.battery[unit] = entry.battery
		if entry.site >= 0:
			unit.build_site = sites[entry.site]
		unit.build_queue = entry.site_queue.map(func(i: int) -> Dictionary: return sites[i])
		if unit.stunned > data.clock:
			unit.node.modulate = main.STUNNED_COLOR
		units.append(unit)
	var find := func(ref: Array):
		var list: Array = {"u": units, "b": buildings}.get(ref[0], [])
		return list[ref[1]] if ref[1] >= 0 else null
	for i in units.size():
		for key in UNIT_REFS:
			units[i].set(key, find.call(data.units[i][key]))
	for key in GAME_VARS:
		if main.get(key) is Array:
			main.get(key).assign(data[key])   # these lists only take one type
		else:
			main.set(key, data[key])
	for bomb in data.bombs:
		main.arm_bomb(bomb.cell)
		main.bombs[-1].time = bomb.time
		main.bombs[-1].level = bomb.level
	for i in main.enemies.size():
		for key in AI_VARS:
			main.enemies[i].set(key, data.enemies[i][key])
		main.enemies[i].attackers = data.enemies[i].attackers.map(find).filter(func(u) -> bool: return u != null)
	main.camera.position = data.camera
	main.camera.zoom = data.zoom
	main.power_dirty = true
