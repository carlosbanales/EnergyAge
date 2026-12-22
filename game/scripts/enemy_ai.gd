# A computer player. main.gd makes one per enemy and calls tick() every frame.
# It plays by the same rules as you: its workers really gather, build and carry things home.
#
# Once a second it asks itself, in this order:
#   1. Am I being attacked?   -> robots at home fight back
#   2. Need more workers, or an engineer for what comes next? -> train one
#   3. What do I build next?  -> the first thing in PLAN it does not have yet
#   4. What am I short of?    -> idle workers go and gather that
#   5. Is my squad big enough? -> send it to attack someone
# Only drones can cross the rivers, so drones are all it makes.
extends RefCounted

# --- difficulty: change these to make the enemies easier or harder ---
const THINK_TIME := 1.0        # seconds between decisions
const WORKERS_WANTED := 12
const ENGINEERS_WANTED := 2    # they build the machine shop and solar panels
const FIRST_ATTACK := 420.0    # nobody attacks before this many seconds (7 minutes)
const ATTACK_GAP := 100.0      # at least this long between two attacks by the same enemy
const FIRST_SQUAD := 2         # drones in the first attack; each later one brings one more
const BIGGEST_SQUAD := 8
const HOME_RANGE := 600.0      # pixels around the town center it defends

# What to build, in order: [kind, how many]. Anything that gets destroyed is built again.
const PLAN := [["house", 1], ["farm", 1], ["foundry", 1], ["depot", 1], ["house", 2], ["farm", 2], ["shop", 1], ["solar", 5]]
const BUILDERS := 3            # workers sent to each building site

var main
var player := 1
var town: Sprite2D
var home := Vector2i.ZERO
var timer := 0.0
var next_attack := FIRST_ATTACK
var squad_size := FIRST_SQUAD
var attacks := 0
var attackers: Array = []      # the units out on an attack
var victim := -1               # the player they are attacking
var found := {}                # resource -> cell of the deposit it is using
var unreachable := {}          # deposit cells its workers could not walk to
var bad_spots := {}            # building spots they could not walk to


func setup(game, number: int) -> void:
	main = game
	player = number
	timer = THINK_TIME * number / 8.0   # so the enemies do not all think in the same frame


func tick(delta: float) -> void:
	timer -= delta
	if timer > 0.0:
		return
	timer += THINK_TIME
	town = main.town_of(player)
	if town == null:
		return
	home = main.world_to_cell(town.position)
	var workers: Array = []
	var army: Array = []
	for unit in main.units:
		if unit.player == player:
			if unit.info.get("builder", false):
				workers.append(unit)
			elif unit.info.damage > 0:
				army.append(unit)
	_defend(army)
	var goal := _next_goal()
	_train(workers, goal)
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
	attackers = attackers.filter(func(u) -> bool: return not u.dead)
	if attackers.is_empty() and army.size() >= squad_size and main.clock >= next_attack:
		var rivals: Array = []
		for p in main.starts.size():
			if p != player and not main.defeated[p]:
				rivals.append(p)
		if rivals.is_empty():
			return
		victim = rivals.pick_random()
		attackers = army.slice(0, squad_size)   # the rest stay home as guards
		attacks += 1
		squad_size = mini(squad_size + 1, BIGGEST_SQUAD)
		next_attack = main.clock + ATTACK_GAP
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
	return "drone1" if attacks < 3 else ("drone2" if attacks < 6 else "drone3")


func _make_drone(army: Array) -> void:
	var shop := _my_shop()
	if shop == null or army.size() >= BIGGEST_SQUAD + 2:
		return
	var queue: Array = main.shop_queue.get(shop, [])
	var kind := _drone_kind()
	if queue.is_empty() and main.pay(player, main.UNITS[kind].cost_res):
		queue.append({"kind": kind, "progress": 0.0})
		main.shop_queue[shop] = queue


# --- building ---

func _engineers(workers: Array) -> int:
	return workers.filter(func(u) -> bool: return u.info.get("engineer", false)).size()


# What to train next: engineers as soon as something needs them, workers otherwise ("" = nobody).
func _wanted_unit(workers: Array, goal: String) -> String:
	var engineers := _engineers(workers)
	if engineers < ENGINEERS_WANTED and (goal in main.ENGINEER_KINDS or main.metal_unlocked[player]):
		return "engineer"
	return "human" if workers.size() - engineers < WORKERS_WANTED else ""


func _train(workers: Array, goal: String) -> void:
	var queue: Array = main.town_queue.get(town, [])
	var kind := _wanted_unit(workers, goal)
	if kind == "" or not queue.is_empty() or main.pop_used(player) >= main.pop_cap(player):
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
	for b in main.building_hp:
		if main.building_hp[b].player == player and main.building_hp[b].kind == "shop":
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
	for step in PLAN:
		if have.get(step[0], 0) < step[1]:
			return step[0]
	return ""


func _build(kind: String, workers: Array) -> void:
	if not workers.any(func(u) -> bool: return main.can_build(u, kind)):
		return
	if _my_sites().size() >= 2 or main.is_locked(player, kind) or not main.can_afford(player, main.cost_of(kind)):
		return
	var spot := _find_spot(kind)
	if spot != main.NO_CELL and main.place(kind, spot, player):
		_staff_sites(workers)
		var site: Dictionary = main.sites[spot]
		if not workers.any(func(u) -> bool: return main._is_building(u) and is_same(u.build_site, site)):
			bad_spots[spot] = true   # nobody can get there: take it back and try elsewhere
			main.refund(player, main.cost_of(kind), 1.0)
			main._release_site(site)


# Free ground near the town center. Solar panels go right against the machine shop, so they need no cables.
func _find_spot(kind: String) -> Vector2i:
	if kind == "solar":
		var shop := _my_shop()
		if shop == null:
			return main.NO_CELL
		for cell in main.building_cells[shop]:
			for side in main.NEIGHBORS:
				if not bad_spots.has(cell + side) and main.can_place("solar", cell + side):
					return cell + side
		return main.NO_CELL
	var size: int = main.BUILDINGS[kind].size
	var gap := 2 if kind == "shop" else 1   # room to walk around it
	for radius in range(4, 26):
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
	var recruit := _wanted_unit(workers, goal)
	if recruit != "":
		want.food = main.UNITS[recruit].cost_res.food
	var cost: Dictionary = main.cost_of(goal) if goal != "" else main.UNITS[_drone_kind()].cost_res
	for key in cost:
		want[key] = want.get(key, 0) + cost[key] * (1 if goal != "" else 2)   # save up for two drones at a time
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
			var score: float = short[key] / float(main.GATHER_RATE[key]) / (1.0 + busy.get(key, 0))
			if score > best_score:
				best_score = score
				best = key
		if best == "":
			if unit.gather_state != "":
				continue
			best = "wood"   # nothing is short: wood is always useful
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
