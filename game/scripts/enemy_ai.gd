# A computer player. main.gd makes one per enemy and calls tick() every frame.
# It plays by the same rules as you: its workers really gather, build and carry things home.
#
# Once a second (twice in hard mode) it asks itself, in this order:
#   1. Am I being attacked?   -> robots at home fight back
#   2. Need more workers? -> train one. Need engineers? -> send workers to the university
#   3. What do I build next?  -> the first thing in PLAN it does not have yet
#   4. What am I short of?    -> idle workers go and gather that
#   5. Is my squad big enough? -> send it to attack someone
# Only drones can cross the rivers, so drones are all it makes.
extends RefCounted

# --- difficulty: the two modes on the menu. Change these to make the enemies easier or harder ---
const LEVELS := {
	"regular": {
		"name": "Eehh",
		"think_time": 1.5,      # seconds between decisions
		"workers": 10,
		"first_attack": 600.0,  # nobody attacks before this many seconds (10 minutes)
		"attack_gap": 150.0,    # at least this long between two attacks by the same enemy
		"first_squad": 1,       # drones in the first attack
		"squad_growth": 1,      # how many more come each time
		"biggest_squad": 5,
		"attack_time": 75.0,    # then they give up and fly home, so you can repair and catch up (0 = never)
		"patience": INF,        # seconds it waits for a full squad before going with less
		"backup_after": 2,      # attacks before it builds a second town center
		"upgrade_every": 4,     # attacks before it moves on to the next drone level
		"save_up": 2,           # how many drones it gathers resources for at a time
		"split_up": false,      # send only as many workers to a resource as it needs
	},
	"hard": {
		"name": "Alright chill",
		"think_time": 0.5,
		"workers": 18,
		"first_attack": 270.0,
		"attack_gap": 60.0,
		"first_squad": 3,
		"squad_growth": 2,
		"biggest_squad": 14,
		"attack_time": 0.0,
		"patience": 60.0,
		"backup_after": 1,
		"upgrade_every": 2,
		"save_up": 5,
		"split_up": true,
	},
}
const ENGINEERS_WANTED := 2    # they build the machine shop and solar panels
const HOME_RANGE := 600.0      # pixels around the town center it defends

# What to build, in order: [kind, how many]. Anything that gets destroyed is built again.
const PLAN := [["house", 1], ["farm", 1], ["foundry", 1], ["depot", 1], ["house", 2], ["farm", 2], ["university", 1], ["shop", 1], ["solar", 5]]
# Hard mode: more beds for more workers, and a second foundry, because iron is what holds the drones up.
const HARD_PLAN := [["house", 1], ["farm", 1], ["foundry", 1], ["depot", 1], ["house", 2], ["university", 1], ["shop", 1], ["foundry", 2], ["farm", 2], ["solar", 5], ["house", 4]]
const BUILDERS := 3            # workers sent to each building site

var main
var player := 1
var town: Sprite2D
var home := Vector2i.ZERO
var timer := 0.0
var level: Dictionary = LEVELS.regular
var plan: Array = PLAN
var next_attack := 0.0
var squad_size := 0
var attacks := 0
var attack_started := 0.0
var attackers: Array = []      # the units out on an attack
var victim := -1               # the player they are attacking
var found := {}                # resource -> cell of the deposit it is using
var unreachable := {}          # deposit cells its workers could not walk to
var bad_spots := {}            # building spots they could not walk to
var no_room := {}              # kind -> when to look for room for it again


func setup(game, number: int, difficulty := "regular") -> void:
	level = LEVELS[difficulty]
	next_attack = level.first_attack
	squad_size = level.first_squad
	if difficulty == "hard":
		plan = HARD_PLAN
	main = game
	player = number
	timer = level.think_time * number / 8.0   # so the enemies do not all think in the same frame


func tick(delta: float) -> void:
	timer -= delta
	if timer > 0.0:
		return
	timer += level.think_time
	town = main.town_of(player)
	if town == null:
		return
	home = main.world_to_cell(town.position)
	var workers: Array = []
	var army: Array = []
	for unit in main.units:
		if unit.player == player:
			if unit.gather_state == "enter":
				pass   # on the way to the university, leave them be
			elif unit.info.get("builder", false):
				workers.append(unit)
			elif unit.info.damage > 0:
				army.append(unit)
	_defend(army)
	var goal := _next_goal()
	_teach(workers)
	_train(workers)
	if goal != "":
		_build(goal, workers)
	else:
		_make_drone(army)
	_staff_sites(workers)
	_gather(workers, _shopping_list(goal, workers))
	_attack(army)


# --- fighting ---

func _defend(army: Array) -> void:
	var intruder = null
	for unit in main.units:
		if unit.player != player and unit.node.position.distance_to(town.position) < HOME_RANGE:
			intruder = unit
			break
	if intruder == null:
		return
	for unit in army:
		if unit.target == null and not attackers.has(unit):
			unit.target = intruder


func _attack(army: Array) -> void:
	attackers = attackers.filter(func(u) -> bool: return not u.dead and u.player == player)   # dead, or hijacked
	var enough := squad_size
	if main.clock >= next_attack + level.patience:
		enough = 1   # tired of waiting: go with whatever there is
	if attackers.is_empty() and army.size() >= enough and main.clock >= next_attack:
		var rivals: Array = []
		for p in main.starts.size():
			if p != player and not main.defeated[p]:
				rivals.append(p)
		if rivals.is_empty():
			return
		victim = rivals.pick_random()
		attackers = army.slice(0, squad_size)   # the rest stay home as guards
		attacks += 1
		attack_started = main.clock
		squad_size = mini(squad_size + level.squad_growth, level.biggest_squad)
		next_attack = main.clock + level.attack_gap
	if level.attack_time > 0.0 and not attackers.is_empty() and main.clock - attack_started > level.attack_time:
		for unit in attackers:
			unit.target = null
			main.order_move(unit, home)
		attackers = []
	for unit in attackers:
		if unit.target == null or not main.target_valid(unit.target):
			unit.target = _nearest_of(victim, unit.node.position)
			if unit.target == null:   # that player is gone: head home and pick someone else later
				attackers = []
				for u in army:
					main.order_move(u, home)
				return


# The closest unit or building of a player.
func _nearest_of(who: int, from: Vector2):
	var best = null
	var best_d := INF
	for unit in main.units:
		if unit.player == who and unit.node.position.distance_to(from) < best_d:
			best_d = unit.node.position.distance_to(from)
			best = unit
	for b in main.building_hp:
		if main.building_hp[b].player == who and b.position.distance_to(from) < best_d:
			best_d = b.position.distance_to(from)
			best = b
	return best


func _drone_kind() -> String:
	return "drone%d" % mini(3, 1 + attacks / int(level.upgrade_every))


func _make_drone(army: Array) -> void:
	var shop := _my_shop()
	if shop == null or army.size() >= level.biggest_squad + 2:
		return
	var queue: Array = main.shop_queue.get(shop, [])
	var kind := _drone_kind()
	if queue.is_empty() and main.pay(player, main.UNITS[kind].cost_res):
		queue.append({"kind": kind, "progress": 0.0})
		main.shop_queue[shop] = queue


# --- building ---

func _engineers(workers: Array) -> int:
	return workers.filter(func(u) -> bool: return u.info.get("engineer", false)).size()


# Who to pay for next: engineers once there is a university, workers otherwise ("" = nobody).
func _wanted_unit(workers: Array) -> String:
	var engineers := _engineers(workers)
	var gatherers := workers.size() - engineers
	if _my("university") != null and engineers + _in_training() < ENGINEERS_WANTED and gatherers > 2:
		return "engineer"
	return "human" if gatherers < level.workers else ""


func _in_training() -> int:
	return main.town_queue.get(_my("university"), []).size()


# Send workers to the university, one for each engineer it still wants, and pay for the ones inside.
func _teach(workers: Array) -> void:
	var school := _my("university")
	if school == null:
		return
	var short := ENGINEERS_WANTED - _engineers(workers) - _in_training()
	var inside: int = main.idle_students(school)
	if inside > 0:
		if main.pay(player, main.UNITS.engineer.cost_res):
			var queue: Array = main.town_queue.get(school, [])
			queue.append({"kind": "engineer", "progress": 0.0})
			main.town_queue[school] = queue
		return
	if short <= 0 or not main.can_afford(player, main.UNITS.engineer.cost_res):
		return
	if main.units.any(func(u) -> bool: return u.player == player and u.gather_state == "enter"):
		return   # one at a time
	var pupils := workers.filter(func(u) -> bool: return u.info.get("gatherer", false) and not u.info.get("engineer", false) and not main._is_building(u))
	pupils.sort_custom(func(a, b) -> bool: return a.node.position.distance_to(school.position) < b.node.position.distance_to(school.position))
	for unit in pupils.slice(0, 3):
		main.order_enter(unit, school)
		if unit.gather_state == "enter":
			workers.erase(unit)
			return


func _train(workers: Array) -> void:
	var queue: Array = main.town_queue.get(town, [])
	var kind := _wanted_unit(workers)
	if kind != "human" or not queue.is_empty() or main.pop_used(player) >= main.pop_cap(player):
		return
	if main.pay(player, main.UNITS[kind].cost_res):
		queue.append({"kind": kind, "progress": 0.0})
		main.town_queue[town] = queue


func _my_sites() -> Array:
	var list: Array = []
	for cell in main.sites:
		var site: Dictionary = main.sites[cell]
		if site.player == player and site.cell == cell:
			list.append(site)
	return list


func _my_shop() -> Sprite2D:
	return _my("shop")


func _my(kind: String) -> Sprite2D:
	for b in main.building_hp:
		if main.building_hp[b].player == player and main.building_hp[b].kind == kind:
			return b
	return null


# The first thing in PLAN it is still missing ("" = everything is there).
func _next_goal() -> String:
	var have := {}
	for b in main.building_hp:
		if main.building_hp[b].player == player:
			var kind: String = main.building_hp[b].kind
			have[kind] = have.get(kind, 0) + 1
	for site in _my_sites():
		have[site.kind] = have.get(site.kind, 0) + 1
	for farm in main.farms:   # a farm is a deposit, not a building
		if farm.player == player:
			have["farm"] = have.get("farm", 0) + 1
	for step in plan:
		if have.get(step[0], 0) < step[1] and main.clock >= no_room.get(step[0], 0.0):
			return step[0]
	if attacks >= level.backup_after and have.get("town", 0) < 2 and main.clock >= no_room.get("town", 0.0):
		return "town"   # a spare, in case the first one is destroyed
	return ""


func _build(kind: String, workers: Array) -> void:
	# somebody has to be free right now, or a good spot would look like one nobody can reach
	if not workers.any(func(u) -> bool: return main.can_build(u, kind) and not main._is_building(u)):
		return
	if _my_sites().size() >= 2 or main.is_locked(player, kind) or not main.can_afford(player, main.cost_of(kind)):
		return
	var spot := _find_spot(kind)
	if spot == main.NO_CELL:   # no room: get on with the rest of the plan and look again in a minute
		no_room[kind] = main.clock + 60.0
		bad_spots.clear()
	elif main.place(kind, spot, player):
		_staff_sites(workers)
		var site: Dictionary = main.sites[spot]
		if not workers.any(func(u) -> bool: return main._is_building(u) and is_same(u.build_site, site)):
			bad_spots[spot] = true   # nobody can get there: take it back and try elsewhere
			main.refund(player, main.cost_of(kind), 1.0)
			main._release_site(site)


# Free ground near the town center. Solar panels go right against the machine shop or each other, so they need no cables.
func _find_spot(kind: String) -> Vector2i:
	if kind == "solar":
		var shop := _my_shop()
		if shop == null:
			return main.NO_CELL
		var touching: Array = main.building_cells[shop].duplicate()
		for b in main.building_hp:   # panels pass power on, so next to another panel is fine too
			if main.building_hp[b].player == player and main.building_hp[b].kind == "solar":
				touching.append_array(main.building_cells[b])
		for cell in touching:
			for side in main.NEIGHBORS:
				if not bad_spots.has(cell + side) and main.can_place("solar", cell + side):
					return cell + side
		return main.NO_CELL
	var size: int = main.BUILDINGS[kind].size
	var gap := 2 if kind in ["shop", "university"] else 1   # room to walk around it
	for radius in range(12 if kind == "town" else 4, 26):   # a spare town center goes a bit further away
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var spot := home + Vector2i(dx, dy)
				if not bad_spots.has(spot) and _is_clear(spot, size, gap) and main.can_place(kind, spot):
					return spot
	return main.NO_CELL


func _is_clear(spot: Vector2i, size: int, gap: int) -> bool:
	for x in range(-gap, size + gap):
		for y in range(-gap, size + gap):
			var c := spot + Vector2i(x, y)
			if not main.in_map(c) or main.grid.is_point_solid(c):
				return false
	return true


# Every building site gets its workers, the closest free ones first.
func _staff_sites(workers: Array) -> void:
	for site in _my_sites():
		var on_it := 0
		var free: Array = []
		for unit in workers:
			if main._is_building(unit):
				if is_same(unit.build_site, site):
					on_it += 1
			elif main.can_build(unit, site.kind):
				free.append(unit)
		var where: Vector2 = site.sprite.position
		free.sort_custom(func(a, b) -> bool: return a.node.position.distance_to(where) < b.node.position.distance_to(where))
		for unit in free.slice(0, maxi(0, BUILDERS - on_it)):
			main.order_build(unit, site)


# --- gathering ---

# How much of each raw resource it is short of right now.
func _shopping_list(goal: String, workers: Array) -> Dictionary:
	var want := {"wood": 40, "food": 0, "water": 20}
	var recruit := _wanted_unit(workers)
	if recruit != "":
		want.food = main.UNITS[recruit].cost_res.food
	var cost: Dictionary = main.cost_of(goal) if goal != "" else main.UNITS[_drone_kind()].cost_res
	for key in cost:
		want[key] = want.get(key, 0) + cost[key] * (1 if goal != "" else level.save_up)   # save up for a few drones at a time
	var have: Dictionary = main.stock[player]
	var short := {}
	for key in want:
		var missing: int = want[key] - have[key]
		var raw: String = key
		if key in main.METALS:   # metal comes from ore, through the foundry
			raw = key + "_ore"
			missing -= have[raw]
		if missing > 0:
			short[raw] = short.get(raw, 0) + missing
	return short


func _gather(workers: Array, short: Dictionary) -> void:
	var busy := {}   # resource -> workers on it
	var free: Array = []
	for unit in workers:
		if main._is_building(unit) or not unit.info.get("gatherer", false):
			continue
		if unit.gather_state == "":
			free.append(unit)
		elif unit.gather_state != "back" and unit.carry < 1.0 and not short.is_empty() and not short.has(unit.gather_kind):
			free.append(unit)   # it is fetching something there is already enough of
		else:
			busy[unit.gather_kind] = busy.get(unit.gather_kind, 0) + 1
	for key in short.keys():
		if _deposit(key) == main.NO_CELL:
			if key != "food":   # food waits for a farm
				main.stock[player][key] += 1   # none left on its land: a small trickle, so it never gets stuck
			short.erase(key)
	for unit in free:
		var best := ""
		var best_score := 0.0
		for key in short:   # the most seconds of work left per worker already on it
			if level.split_up and busy.get(key, 0) * main.CARRY_MAX >= short[key]:
				continue   # the ones already on it will bring enough
			var score: float = short[key] / float(main.GATHER_RATE[key]) / (1.0 + busy.get(key, 0))
			if score > best_score:
				best_score = score
				best = key
		if best == "":
			if unit.gather_state != "":
				continue
			best = "wood"   # nothing is short: wood is always useful
			if level.split_up and main.metal_unlocked[player] and main.stock[player].iron_ore < 100 and _deposit("iron_ore") != main.NO_CELL:
				best = "iron_ore"   # and so is iron
		var cell := _deposit(best)
		if cell == main.NO_CELL:
			continue
		main.order_gather(unit, cell)
		if unit.gather_state == "":
			unreachable[cell] = true
			found.erase(best)
		else:
			busy[best] = busy.get(best, 0) + 1


# The closest deposit on its own land, remembered until it runs out.
func _deposit(key: String) -> Vector2i:
	if found.has(key) and (found[key] == main.NO_CELL or main._has_stuff(found[key], key)):
		if found[key] != main.NO_CELL or key != "food":
			return found[key]
	found[key] = main.NO_CELL
	for radius in range(1, 80):
		for i in range(-radius, radius + 1):
			for cell in [home + Vector2i(i, -radius), home + Vector2i(i, radius), home + Vector2i(-radius, i), home + Vector2i(radius, i)]:
				if main._has_stuff(cell, key) and not unreachable.has(cell) and main.region_of(cell) == player:
					found[key] = cell
					return cell
	return main.NO_CELL
