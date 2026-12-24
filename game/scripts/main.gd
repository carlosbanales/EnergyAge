extends Node2D
## Energy Age: a map with all the units and buildings. Select and move units,
## place solar panels, cables, buildings and EMP bombs.

const MAP_MIN := -120
const MAP_SIZE := 240
const Settings := preload("res://scripts/settings.gd")
const Demos := preload("res://scripts/demos.gd")
const TitleScreen := preload("res://scripts/title_screen.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")
const Bridges := preload("res://scripts/bridges.gd")
const EnemyAI := preload("res://scripts/enemy_ai.gd")
const TeamColor := preload("res://scripts/team_color.gd")
const Terminal := preload("res://scripts/terminal.gd")
const Logic := preload("res://scripts/logic.gd")
const Hud := preload("res://scripts/hud.gd")
const Style := preload("res://scripts/ui_style.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const STUNNED_COLOR := Color(0.5, 0.55, 0.75)
const PAN_SPEED := 500.0
const ZOOMS := [0.58, 0.75, 1.0, 2.0, 3.0, 4.0]   # mouse wheel steps. 0.58 shows 3 times the area of 1.0. Whole numbers keep the pixel art sharpest
const WALK_FPS := 12.0
const THREAT_RANGE := 320.0  # pixels: an enemy robot this close to your buildings or workers is a threat
const HELP_RANGE := 900.0    # idle robots this close to a threat go and fight it
const CHASE_RANGE := 1100.0  # how far from its spot a robot follows before turning back
const CLICK_SLACK := 32.0   # you can miss a unit by this many screen pixels and still click it
const DRONE_HEIGHT := 3.0   # size of the hover bob, in pixels
const FUSE_TIME := 1.5      # seconds before a placed EMP goes off
const SCAN_TILES := 30      # how far a data center's wireshark hears robots
const TOOL_RECHARGE := {"wireshark": 40.0, "ddos": 60.0}   # seconds before a hacking tool works again
const DDOS_TIME := 5.0      # seconds the robots go in circles
const DDOS_TURNS := 3       # whole circles, so they end up where they started
const DDOS_RADIUS := 16.0
const RING_TIME := 0.11     # seconds per EMP ring
# The two EMP levels (U switches). range is in pixels and matches the biggest ring; stun and outage are seconds.
const EMP_LEVELS := {
	1: {"rings": 3, "range": 76.0, "stun": 10.0, "outage": 15.0, "cost": {"iron": 20, "copper": 20}},
	2: {"rings": 5, "range": 124.0, "stun": 20.0, "outage": 30.0, "cost": {"iron": 60, "copper": 60}},
}
const UNIT_GAP := 30.0      # ground units keep at least this far apart (iso-corrected pixels)
const MINIMAP_SIZE := Vector2(240, 120)
const PROJECTILE_SPEED := 320.0
const SHOP_UNITS := ["cyborg", "dog", "tank", "drone1", "drone2", "drone3", "rover"]
const QUEUE_MAX := 5
const MARK_TIME := 0.6        # seconds the ring confirming a right-click stays on screen
const MARK_MOVE := Color("7dff7a")
const MARK_GATHER := Color("ffe14a")   # gather or drop off
const MARK_ATTACK := Color("ff4a3d")
const CHARGE_RANGE := 100.0  # a charging station reaches robots this close (about 2 tiles)
const CHARGE_RATE := 10.0    # health per second it gives each of them at full power

# Biomes: big regions of the map with their own ground colour (two checker shades).
# The start is always meadow. Noise decides the rest (see biome_at).
const BIOMES := {
	"meadow": {"name": "Meadow", "ground": [Color("5c7344"), Color("586f41")], "mini": Color("4a5e38")},
	"dirt": {"name": "Bare dirt", "ground": [Color("7b5d3c"), Color("745637")], "mini": Color("684c30")},
}
const BIOME_SCALE := 0.012        # smaller = bigger regions
const BIOME_DIRT_ABOVE := 0.12    # noise value (-1..1) above which the ground turns to bare dirt
const BIOME_START_RADIUS := 55.0  # the area around each start leans meadow
const BIOME_SEED := 77

# Water is terrain, like Age of Empires: lakes are drawn into the ground, light and shallow at
# the edge, darker toward the middle, with a sandy shore. Units and buildings cannot enter it.
# Each lake holds LITRES_PER_TILE for every tile of water, so big lakes hold much more.
const LITRES_PER_TILE := 10
const LAKE_SEED := 4242
const LAKE_CLEAR := 14.0          # no water this close to the start
const LAKE_GAP := 3               # tiles of land kept between two lakes
const LAKE_WOBBLE := 0.35         # how ragged the shoreline is

# Players: each one gets a region of the map, split from the others by a wide strait of water
# (no walking, building or shooting across until bridges and boats exist). Region borders are the
# lines halfway between neighbouring start points (a Voronoi diagram), so any player count works.
# Economy. Workers gather wood and water and carry it to a town center or depot.
const RESOURCES := {
	"wood": {"name": "Wood", "color": Color("c98a4b")},
	"water": {"name": "Water", "color": Color("4aa8ff")},
	"food": {"name": "Food", "color": Color("e8d04a")},
	"iron_ore": {"name": "Iron ore", "color": Color("a5552a")},
	"copper_ore": {"name": "Copper ore", "color": Color("3f9c82")},
	"silver_ore": {"name": "Silver ore", "color": Color("b8c4d8")},
	"silicon": {"name": "Silicon", "color": Color("ffb860")},
	"iron": {"name": "Iron", "color": Color("6c7686")},
	"copper": {"name": "Copper", "color": Color("d9774a")},
	"silver": {"name": "Silver", "color": Color("e4ecf8")},
}
const METALS := ["iron", "copper", "silver"]   # in the order of the ore_1..3 textures
const SMELT_RATE := 1.0      # ore per second each foundry turns into metal
const ORE_PER_WOOD := 4      # the furnace burns 1 wood for this much ore
const START_STOCK := {"wood": 300, "water": 100, "food": 150, "iron_ore": 0, "copper_ore": 0, "silver_ore": 0, "iron": 0, "copper": 0, "silver": 0, "silicon": 0}
const CARRY_MAX := 10.0                      # what one worker carries before walking back
const GATHER_RATE := {"wood": 1.5, "water": 2.5, "food": 1.2, "iron_ore": 1.0, "copper_ore": 1.0, "silver_ore": 1.0, "silicon": 1.0}   # units per second
const DEPOT_BOOST := 1.5                     # a storage depot speeds up gathering nearby
const DEPOT_RANGE := 450.0                   # ... within this many pixels (about 10 tiles)
const EXTRA_COSTS := {"cable": {"copper": 1}, "wire": {"copper": 1}, "cross": {"copper": 2}, "board": {"copper": 1}}   # things that are not in BUILDINGS (EMP costs are in EMP_LEVELS)
const LOCKED_KINDS := ["cable", "wire", "cross", "board", "emp"]       # besides BUILDINGS entries with "needs_metal"
# What workers can build. The first four are always open; the rest unlock once a foundry has made some metal.
# Hotkeys are 1-9, then 0.
const WORK_FPS := 9.0                 # swings per second x 8 frames
const SCOOP_FPS := 6.0                # the same for the water bucket, a slower movement
const FARM_GROW_SECONDS := 10.0       # from seed to ripe; nobody can harvest before that
const FARM_FRAMES := 10               # farm_growth.png: 0-6 seed to ripe, 7-9 rows harvested one by one
const FARM_RIPE_FRAME := 6
const GATHER_AROUND := 15              # tiles around a new depot that its builders look for something to gather
const BUILD_SECONDS_PER_SIZE := 3.0   # one worker needs this long per tile of width (a 2x2 house takes 6 s)
const BUILD_MENU := ["depot", "house", "farm", "foundry", "solar", "cable", "station", "data", "repeater", "shop", "charger", "emp", "university", "town", "bridge", "steel_bridge"]
# Only an engineer can build these. Engineers can also do everything a worker can.
const ENGINEER_KINDS := ["solar", "cable", "station", "data", "repeater", "shop", "charger", "emp", "steel_bridge", "wire", "sensor", "switch", "and", "turret", "cross", "or", "xor", "not", "lamp", "board"]
const BUILD_NAMES := {"bridge": "Timber bridge", "steel_bridge": "Steel bridge", "solar": "Solar panel", "cable": "Cable", "station": "Energy station", "data": "Data center", "emp": "EMP bomb",
	"repeater": "Repeater", "shop": "Machine shop", "charger": "Charging station", "town": "Town center", "depot": "Storage depot",
	"house": "House", "farm": "Farm", "foundry": "Foundry", "university": "University",
	"wire": "Signal wire", "sensor": "Sensor", "switch": "Switch", "and": "AND gate", "turret": "Laser turret",
	"cross": "Wire crossing", "or": "OR gate", "xor": "XOR gate", "not": "NOT gate", "lamp": "Lamp", "board": "Circuit board"}
const NEEDS_ENGINEER := "%s needs an engineer: build a university and send a worker there"
const BUILD_ICONS := {"bridge": "res://assets/buildings/bridge_timber_icon.png", "steel_bridge": "res://assets/buildings/bridge_steel_icon.png",
	"solar": "res://assets/buildings/solar_panel_64.png", "cable": "res://assets/cables/cable_NE_SW.png",
	"station": "res://assets/buildings/energy_station_128.png", "data": "res://assets/buildings/data_center_128.png",
	"emp": "res://assets/buildings/emp_bomb_64.png", "charger": "res://assets/buildings/charger_64.png", "repeater": "res://assets/buildings/repeater_64.png",
	"shop": "res://assets/buildings/machine_shop_128.png", "town": "res://assets/buildings/town_center_192.png",
	"depot": "res://assets/buildings/depot_128.png", "house": "res://assets/buildings/house_128.png",
	"farm": "res://assets/buildings/farm_128.png",
	"foundry": "res://assets/buildings/foundry_128.png", "university": "res://assets/buildings/university_192.png",
	"wire": "res://assets/buildings/signal_wire_64.png", "sensor": "res://assets/buildings/sensor_64.png", "switch": "res://assets/buildings/switch_sheet.png",
	"and": "res://assets/buildings/and_gate_sheet.png", "turret": "res://assets/buildings/turret_64.png",
	"cross": "res://assets/buildings/wire_crossing_64.png", "or": "res://assets/buildings/or_gate_sheet.png", "xor": "res://assets/buildings/xor_gate_sheet.png",
	"not": "res://assets/buildings/not_gate_sheet.png", "lamp": "res://assets/buildings/lamp_sheet.png", "board": "res://assets/buildings/circuit_board_64.png"}

const MAX_PLAYERS := 8
const CHANNEL_HALF := 6.5         # half the width of a strait, in tiles. Tank range is about 5 tiles.
const RIVER_WANDER := 18.0        # how far (tiles) the straits bend away from a straight line (for 2 players)
const RIVER_FREQ := 0.014         # smaller = longer, lazier bends
const CHANNEL_VARY := 1.2         # the strait gets wider and narrower along its length
const RING_SMALL := 62.0          # start points sit on a ring this far from the centre (up to 4 players)
const RING_LARGE := 74.0          # ... and this far for 5 or more
const START_WORKERS := [Vector2i(0, 0), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(-2, -2)]
const PLAYER_COLORS := [Color("4fd0ff"), Color("ff5a4f"), Color("ffd03a"), Color("5fe36a"), Color("c070ff"), Color("ff9a3a"), Color("f070c0"), Color("e8e8e8")]
# radius range in tiles; "count" is for the whole map and is shared out evenly between the players' regions
const LAKES := [
	{"name": "Great lake", "count": 3, "rmin": 17.0, "rmax": 24.0},
	{"name": "Lake", "count": 9, "rmin": 7.0, "rmax": 12.0},
	{"name": "Pond", "count": 16, "rmin": 3.0, "rmax": 5.0},
]
const SHALLOW_COLORS := [
	[Color("6cc3cc"), Color("64bcc6")],   # depth 1: the shallows, next to the shore
	[Color("48a2d2"), Color("449bcb")],
	[Color("3282c4"), Color("2f7cbe")],
	[Color("2569ad"), Color("2264a6")],
	[Color("1d5896"), Color("1b5290")],   # the deep middle
]
const SAND_COLORS := [Color("cdb98a"), Color("c5b182")]

# Other resource deposits (sprites) scattered on the map. They block building and walking.
# size = tiles per side, gap = free tiles kept around each one, resource/amount = what a
# worker can take from it, biomes = where it may appear (default: anywhere),
# groves = clumps (each has "per" deposits within "radius" tiles), count = loners dropped anywhere.
const DEPOSITS := {
	"water": {"name": "Water", "resource": "Water", "key": "water", "unit": "L", "color": Color("2f7cc4")},   # terrain, see make_lakes
	"farm": {"name": "Farm", "resource": "Food", "key": "food", "unit": "", "color": Color("d8c24a")},   # made by workers, see _place_farm
	"ore": {"name": "Ore vein", "resource": "Ore", "key": "ore", "unit": "", "amount": 150, "size": 1, "anchor": Vector2(32, 53), "gap": 0, "clear": 10.0, "count": 14, "groves": 10, "per": 6, "radius": 3.5, "color": Color("b8c4d8"),
		"textures": ["res://assets/resources/ore_1_64.png", "res://assets/resources/ore_2_64.png", "res://assets/resources/ore_3_64.png"]},
	"tree": {"name": "Tree", "resource": "Wood", "key": "wood", "unit": "", "amount": 30, "size": 1, "anchor": Vector2(32, 53), "gap": 0, "clear": 8.0, "count": 100, "groves": 55, "per": 16, "radius": 6.0, "color": Color("1f6b2a"), "biomes": ["meadow"],
		"textures": ["res://assets/resources/tree_1_64.png", "res://assets/resources/tree_2_64.png", "res://assets/resources/tree_3_64.png"]},
	# listed last so adding it did not move the trees and ore veins
	"silicon": {"name": "Silicon deposit", "resource": "Silicon", "key": "silicon", "unit": "", "amount": 150, "size": 1, "anchor": Vector2(32, 53), "gap": 0, "clear": 10.0, "count": 8, "groves": 8, "per": 5, "radius": 3.0, "color": Color("ffb860"),
		"textures": ["res://assets/resources/silicon_64.png"]},
}
const DEPOSIT_SEED := 20261219

# Power. Watts are real; the battery clock runs fast so you can watch it fill.
const LOSS_PER_TILE := 0.05   # each cable tile drops the voltage by this much
const MIN_VOLTAGE := 0.5      # below this a machine will not run, and a repeater cannot read the signal
const TIME_SCALE := 120.0     # 1 real second = 2 minutes of battery charging
const NEIGHBORS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const BLOCK_GIVE_UP := 1.0  # seconds blocked by a moving unit before stopping
const WORKER_PATIENCE := 0.4  # a busy worker waits this long in a jam, then squeezes past instead of stopping
const SQUEEZE_TIME := 1.0     # how long it may walk through its own side to get clear

# Neighbour order matters: it matches the cable file names.
const SIDES := {
	"NE": Vector2i(1, 0),
	"NW": Vector2i(0, 1),
	"SW": Vector2i(-1, 0),
	"SE": Vector2i(0, -1),
}

# anchor = the pixel in the image that sits on the ground point
const BUILDINGS := {
	"solar": {"texture": "res://assets/buildings/solar_panel_64.png", "anchor": Vector2(32, 40), "size": 1, "hp": 80, "gen": 300.0, "cost": {"wood": 20, "silicon": 10, "silver": 10, "copper": 10}, "needs_metal": true},
	"station": {"texture": "res://assets/buildings/energy_station_128.png", "anchor": Vector2(64, 83), "size": 2, "hp": 250, "battery_wh": 10000.0, "max_w": 2000.0, "cost": {"wood": 40, "iron": 30, "copper": 30}, "needs_metal": true},
	"data": {"texture": "res://assets/buildings/data_center_128.png", "anchor": Vector2(64, 83), "size": 2, "hp": 250, "terminal": true, "load": 800.0, "cost": {"wood": 60, "iron": 40, "copper": 40}, "needs_metal": true},
	"shop": {"texture": "res://assets/buildings/machine_shop_128.png", "anchor": Vector2(64, 83), "size": 2, "hp": 250, "load": 1200.0, "cost": {"wood": 60, "iron": 60}, "needs_metal": true},
	"repeater": {"texture": "res://assets/buildings/repeater_64.png", "anchor": Vector2(32, 40), "size": 1, "hp": 60, "load": 20.0, "relay": true, "cost": {"iron": 10, "copper": 15}, "needs_metal": true},
	"charger": {"texture": "res://assets/buildings/charger_64.png", "anchor": Vector2(32, 53), "size": 1, "hp": 120, "load": 300.0, "cost": {"wood": 20, "iron": 20, "copper": 15}, "needs_metal": true},
	"town": {"texture": "res://assets/buildings/town_center_192.png", "anchor": Vector2(96, 115), "size": 3, "hp": 600, "cost": {"wood": 300, "water": 100}, "dropoff": true, "trains": ["human"], "pop": 6},
	"depot": {"texture": "res://assets/buildings/depot_128.png", "anchor": Vector2(64, 83), "size": 2, "hp": 200, "cost": {"wood": 60}, "dropoff": true, "boost": true},
	"house": {"texture": "res://assets/buildings/house_128.png", "anchor": Vector2(64, 83), "size": 2, "hp": 150, "cost": {"wood": 40}, "trains": ["human"], "pop": 4},
	# school: it trains the workers you send inside, instead of making new people
	"university": {"texture": "res://assets/buildings/university_192.png", "anchor": Vector2(96, 115), "size": 3, "hp": 350, "cost": {"wood": 150, "iron": 50}, "trains": ["engineer"], "school": true, "needs_metal": true},
	"farm": {"texture": "res://assets/buildings/farm_128.png", "growth": "res://assets/buildings/farm_growth.png", "anchor": Vector2(64, 83), "size": 2, "hp": 1, "cost": {"wood": 50, "water": 20}, "farm": true, "food": 300},
	# the wiring parts, see logic.gd. on_board = only works on a powered circuit board. Only in the demos so far. frames = pictures side by side, whole = with its turning head
	"sensor": {"texture": "res://assets/buildings/sensor_base_64.png", "whole": "res://assets/buildings/sensor_64.png", "head": "res://assets/buildings/sensor_head_sheet.png", "anchor": Vector2(32, 53), "size": 1, "hp": 80, "load": 100.0, "logic": true, "cost": {"copper": 15, "silicon": 5}, "needs_metal": true},
	"switch": {"texture": "res://assets/buildings/switch_sheet.png", "frames": 2, "anchor": Vector2(32, 53), "size": 1, "hp": 60, "logic": true, "cost": {"copper": 5}, "needs_metal": true},
	"and": {"texture": "res://assets/buildings/and_gate_sheet.png", "frames": 8, "anchor": Vector2(32, 53), "size": 1, "hp": 60, "load": 5.0, "on_board": true, "logic": true, "cost": {"copper": 5, "silicon": 5}, "needs_metal": true},
	"or": {"texture": "res://assets/buildings/or_gate_sheet.png", "frames": 8, "anchor": Vector2(32, 53), "size": 1, "hp": 60, "load": 5.0, "on_board": true, "logic": true, "cost": {"copper": 5, "silicon": 5}, "needs_metal": true},
	"xor": {"texture": "res://assets/buildings/xor_gate_sheet.png", "frames": 8, "anchor": Vector2(32, 53), "size": 1, "hp": 60, "load": 5.0, "on_board": true, "logic": true, "cost": {"copper": 5, "silicon": 5}, "needs_metal": true},
	"not": {"texture": "res://assets/buildings/not_gate_sheet.png", "frames": 8, "anchor": Vector2(32, 53), "size": 1, "hp": 60, "load": 5.0, "on_board": true, "logic": true, "cost": {"copper": 5, "silicon": 5}, "needs_metal": true},
	"lamp": {"texture": "res://assets/buildings/lamp_sheet.png", "frames": 2, "anchor": Vector2(32, 53), "size": 1, "hp": 40, "load": 5.0, "on_board": true, "logic": true, "cost": {"copper": 5}, "needs_metal": true},
	"turret": {"texture": "res://assets/buildings/turret_base_64.png", "whole": "res://assets/buildings/turret_64.png", "head": "res://assets/buildings/turret_head_sheet.png", "anchor": Vector2(32, 53), "size": 1, "hp": 200, "load": 500.0, "logic": true, "cost": {"iron": 40, "copper": 20, "silicon": 10}, "needs_metal": true},
	# cost and seconds_per_tile are for each tile of river crossed, see bridges.gd
	"bridge": {"texture": "res://assets/buildings/bridge_timber_icon.png", "pieces": "res://assets/buildings/bridge_timber.png", "anchor": Vector2(80, 80), "size": 2, "hp": 200, "cost": {"wood": 6}, "bridge": true, "seconds_per_tile": 0.6},
	"steel_bridge": {"texture": "res://assets/buildings/bridge_steel_icon.png", "pieces": "res://assets/buildings/bridge_steel.png", "anchor": Vector2(80, 80), "size": 2, "hp": 1200, "cost": {"wood": 2, "iron": 8}, "bridge": true, "seconds_per_tile": 3.0, "needs_metal": true},
	"foundry": {"texture": "res://assets/buildings/foundry_128.png", "anchor": Vector2(64, 83), "size": 2, "hp": 250, "cost": {"wood": 60, "iron_ore": 20}, "dropoff": true, "accepts": ["iron_ore", "copper_ore", "silver_ore"], "smelts": true},
}
const CABLE_ANCHOR := Vector2(32, 40)

# walks = has an 8-direction walk sheet; flies = ignores buildings
const UNITS := {
	"human": {"name": "Worker", "key": "H", "icon": "res://assets/units/human_64.png", "cost_res": {"food": 50}, "build_time": 8.0, "builder": true, "gatherer": true, "texture": "res://assets/units/human_walk.png", "anchor": Vector2(32, 53),
		"work": {"chop": "res://assets/units/human_chop.png", "hammer": "res://assets/units/human_hammer.png", "bucket": "res://assets/units/human_bucket.png"}, "work_anchor": Vector2(48, 69), "speed": 110.0, "walk_fps": WALK_FPS * 2.0, "walks": true, "hp": 60, "damage": 3, "range": 90.0, "cooldown": 0.8},
	"engineer": {"name": "Engineer", "key": "E", "icon": "res://assets/units/engineer_64.png", "cost_res": {"food": 100}, "build_time": 25.0, "builder": true, "gatherer": true, "engineer": true, "texture": "res://assets/units/engineer_walk.png", "anchor": Vector2(32, 53),
		"work": {"chop": "res://assets/units/engineer_chop.png", "hammer": "res://assets/units/engineer_hammer.png", "bucket": "res://assets/units/engineer_bucket.png"}, "work_anchor": Vector2(48, 69), "speed": 110.0, "walk_fps": WALK_FPS * 2.0, "walks": true, "hp": 60, "damage": 3, "range": 90.0, "cooldown": 0.8},
	"cyborg": {"name": "Cyborg", "half_human": true, "cost_res": {"iron": 60, "food": 30}, "icon": "res://assets/units/cyborg_64.png", "cost": 600.0, "build_time": 12.0, "texture": "res://assets/units/cyborg_walk.png", "anchor": Vector2(32, 53), "speed": 60.0, "walks": true, "hp": 100, "damage": 10, "range": 150.0, "cooldown": 0.6},
	"dog": {"name": "Robot dog", "cost_res": {"iron": 50, "food": 30}, "icon": "res://assets/units/robot_dog_v2_64.png", "cost": 500.0, "build_time": 10.0, "texture": "res://assets/units/robot_dog_walk.png", "anchor": Vector2(32, 53), "speed": 75.0, "walks": true, "hp": 80, "damage": 6, "range": 120.0, "cooldown": 0.5},
	"tank": {"name": "Tank", "cost_res": {"iron": 220, "wood": 60}, "icon": "res://assets/units/tank_96.png", "cost": 2400.0, "build_time": 30.0, "texture": "res://assets/units/tank_hull_sheet.png", "anchor": Vector2(48, 59), "speed": 40.0,
		"turret": {"texture": "res://assets/units/tank_turret_sheet.png", "anchor": Vector2(80, 91)}, "turn_speed": 7.0,
		"muzzles": [Vector2(0.0, 0.9), Vector2(20.7, -1.2), Vector2(38.2, -7.1), Vector2(50.0, -15.8), Vector2(54.1, -26.2), Vector2(50.0, -36.5), Vector2(38.2, -45.3), Vector2(20.7, -51.1), Vector2(-0.0, -53.2), Vector2(-20.7, -51.1), Vector2(-38.2, -45.3), Vector2(-50.0, -36.5), Vector2(-54.1, -26.2), Vector2(-50.0, -15.8), Vector2(-38.2, -7.1), Vector2(-20.7, -1.2)],
		 "shadow": "res://assets/units/tank_shadow_96.png", "hp": 300, "damage": 25, "range": 220.0, "cooldown": 1.4},
	# a battery on wheels: parked against the network it works like a small energy station
	"rover": {"name": "Cargo rover", "cost_res": {"iron": 40, "copper": 40}, "icon": "res://assets/units/cargo_rover_64.png", "build_time": 14.0, "texture": "res://assets/units/cargo_rover_walk.png", "anchor": Vector2(32, 53), "speed": 50.0, "walks": true, "hp": 120, "damage": 0, "range": 0.0, "cooldown": 1.0, "battery_wh": 3000.0, "max_w": 1000.0},
	"drone1": {"name": "Drone Mk I", "cost_res": {"iron": 40, "wood": 20}, "icon": "res://assets/units/drone_level1_64.png", "cost": 400.0, "build_time": 8.0, "texture": "res://assets/units/drone_level1_64.png", "anchor": Vector2(32, 53), "speed": 80.0, "shadow": "res://assets/units/drone_shadow_64.png", "flies": true, "hp": 60, "damage": 5, "range": 140.0, "cooldown": 0.5},
	"drone2": {"name": "Drone Mk II", "cost_res": {"iron": 70, "wood": 30}, "icon": "res://assets/units/drone_level2_64.png", "cost": 700.0, "build_time": 12.0, "texture": "res://assets/units/drone_level2_64.png", "anchor": Vector2(32, 53), "speed": 80.0, "shadow": "res://assets/units/drone_shadow_64.png", "flies": true, "hp": 80, "damage": 8, "range": 140.0, "cooldown": 0.5},
	"drone3": {"name": "Drone Mk III", "cost_res": {"iron": 110, "wood": 40}, "icon": "res://assets/units/drone_level3_64.png", "cost": 1000.0, "build_time": 16.0, "texture": "res://assets/units/drone_level3_64.png", "anchor": Vector2(32, 53), "speed": 80.0, "shadow": "res://assets/units/drone_shadow_64.png", "flies": true, "hp": 100, "damage": 12, "range": 140.0, "cooldown": 0.5},
}


class StatusLight extends Node2D:
	var color := Color.GRAY:
		set(value):
			color = value
			queue_redraw()
	var fill := -1.0:  # 0..1 draws a battery gauge instead of a lamp
		set(value):
			fill = value
			queue_redraw()

	func _draw() -> void:
		if fill < 0.0:
			draw_circle(Vector2.ZERO, 3.2, Color(0.05, 0.06, 0.09))
			draw_circle(Vector2.ZERO, 2.2, color)
		else:
			draw_rect(Rect2(-13, -3, 26, 6), Color(0.05, 0.06, 0.09))
			draw_rect(Rect2(-12, -2, 24.0 * fill, 4), Color("3fd8ff"))


class HealthBar extends Node2D:
	var width := 24.0
	var ratio := 1.0:
		set(value):
			ratio = value
			queue_redraw()

	func _draw() -> void:
		if ratio >= 1.0:
			return  # only show once something has been hit
		var back := Rect2(-width / 2.0, 0.0, width, 4.0)
		draw_rect(back, Color(0, 0, 0, 0.8))
		var fill := Rect2(back.position + Vector2(1, 1), Vector2((width - 2.0) * ratio, 2.0))
		draw_rect(fill, Color.RED.lerp(Color.LIME, ratio))


# The bar over a building while workers are putting it up.
class ConstructionBar extends Node2D:
	var width := 40.0
	var ratio := 0.0:
		set(value):
			ratio = value
			queue_redraw()

	func _draw() -> void:
		var back := Rect2(-width / 2.0, 0.0, width, 6.0)
		draw_rect(back, Color(0, 0, 0, 0.85))
		draw_rect(Rect2(back.position + Vector2(1, 1), Vector2((width - 2.0) * ratio, 4.0)), Color("ffb02e"))


class Unit:
	var kind := ""            # its entry in UNITS
	var info: Dictionary
	var node: Node2D          # sits on the ground point
	var body: Sprite2D
	var path: Array[Vector2] = []
	var patrol: Array = []    # cells to loop through until you give an order
	var patrol_index := 0
	var walk_time := 0.0
	var goal := Vector2i.ZERO # where the last order was heading
	var blocked := 0.0        # seconds spent stuck behind another unit
	var squeeze := 0.0        # seconds left of walking through its own side (busy workers in a jam)
	var player := 0:          # which player owns it (0 = you)
		set(value):
			player = value
			body.material = TeamColor.material(value, PLAYER_COLORS)
			if turret != null:
				turret.material = body.material
	var lift := 0.0           # pixels it is raised while on a bridge
	var auto_target = null    # a target it picked by itself (see tick_auto_target)
	var dizzy := 0.0          # seconds left of going in circles (a ddos)
	var stunned := 0.0        # frozen by an EMP until this moment on the clock
	var guard := ""           # defending by itself: "fight", "return" (going back to its post) or "" (not)
	var post := Vector2i.ZERO # where it stood before it went to defend
	var ignored = null        # an enemy it could not get to...
	var ignore_until := 0.0   # ...and until when it leaves that one alone
	var gather_state := ""    # "", "go" (walking to a deposit), "work", "back" (walking to drop off), "enter" (walking into a university)
	var gather_kind := ""     # "wood" or "water"
	var gather_cell := Vector2i.ZERO
	var gather_tries := 0
	var carry := 0.0
	var carry_kind := ""
	var drop_target = null    # the building it is walking to
	var work_tool := ""       # which work sheet is showing ("" = the normal walk sheet)
	var build_site = null     # the construction site it is working on (gather_state "bgo" or "build")
	var build_queue: Array = []  # sites to build after this one, oldest first
	var hp := 100.0
	var max_hp := 100.0
	var dead := false
	var target = null         # a Unit or a building Sprite2D to shoot at
	var cooldown := 0.0
	var repath := 0.0
	var bar: HealthBar
	var turret: Sprite2D      # tanks: the part that swivels on top of the hull
	var turret_angle := 0.0   # in 16ths of a full turn, 0 = facing the camera
	var turret_aligned := true
	var dock := Vector2i(-9999, -9999)  # rovers: the cell it is parked on (-9999 = driving)
	var gauge: StatusLight              # rovers: how full the battery is


var units: Array[Unit] = []
var tool_ready := {}        # hacking tool -> the clock time it has recharged
var selection: Array[Unit] = []
var board_start := NO_CELL   # where you started dragging out a circuit board
var dragging := false       # left button is down in select mode
var drag_start := Vector2.ZERO         # world position where the drag began
var drag_start_screen := Vector2.ZERO  # same, in window pixels
var sites := {}     # cell -> construction site dictionary (one shared per site, for each cell it covers)
var occupied := {}  # cell -> building Sprite2D (every cell it covers)
var deposits := {}  # cell -> {"kind", "amount", "max"} for every cell a deposit covers (one shared dictionary per deposit)
var bridges := Bridges.new()
var logic := Logic.new()   # signals: sensors, switches, gates, turrets
var sandbox: Array = []     # demos: what you can build for free, at once and without workers
var bridge_plan := {}   # where the bridge under the mouse would go, see _update_ghost
var farms: Array = []   # the deposits above that are farms
var biome_noise := FastNoiseLite.new()
var water_depth := {}   # cell -> 1 (shallows) .. n (deep) for every water tile
var player_count := 1
var difficulty := "regular"
var stock: Array[Dictionary] = []      # resources per player
var smelt := {}                        # foundry -> {"progress": ore worked so far, "fuel": ore left per wood}
var metal_unlocked: Array[bool] = []     # per player: has smelted metal, so the power and machine buildings are open
var building_cells := {}               # building Sprite2D -> Array of the cells it covers
var town_queue := {}                   # town center Sprite2D -> Array of {kind, progress}
var students := {}                     # university Sprite2D -> how many workers are inside (waiting or in training)
var selected_building: Sprite2D = null
var command_panel: PanelContainer
var panel_title: Label
var panel_detail: Label
var panel_buttons: GridContainer
var panel_build_buttons := {}
var panel_train_buttons := {}
var panel_cancel: Button = null
var panel_prompt: Button          # data centers: opens the terminal
var panel_key := ""
var panel_timer := 0.0
var notice: Label
var notice_timer := 0.0
var river_wander := RIVER_WANDER   # shrinks as more players squeeze into the map
var enemies: Array = []           # an EnemyAI per computer player
var defeated: Array[bool] = []    # per player: lost their town center
var watch_timer := 0.0
var alarm_timer := 0.0            # seconds until "under attack" may show again
var starts: Array[Vector2i] = []   # one start cell per player; player 0 is you
var game_started := false
var ground_node: Node2D
var title_screen: Node
var demo = null   # the running demo (demos.gd), or null in a normal game
var lake_noise := FastNoiseLite.new()
var river_noise := FastNoiseLite.new()
var mini_land: Control     # minimap: the terrain, drawn once
var mini_things: Control   # minimap: buildings, trees and so on, drawn once a second
var mini_timer := 0.0
var cables := {}    # cell -> cable Sprite2D
var bombs: Array[Dictionary] = []   # {sprite, time}
var blasts: Array[Dictionary] = []  # {position, time, count, rings}
var mode := "select"
var emp_level := 1
var outages := {}                   # cell -> the clock time its power comes back after an EMP
var clock := 0.0
var last_cable_cell := Vector2i.ZERO
var grid := AStarGrid2D.new()

var cable_layer: Node2D
var wave_layer: Node2D
var overlay: Node2D
var object_layer: Node2D
var air_layer: Node2D
var ghost: Sprite2D
var camera: Camera2D
var hud: Hud                      # the bar at the top
var minimap: Control
var fx_layer: Node2D
var order_marks: Array[Dictionary] = []  # rings that confirm a right-click: {pos, follow, radius, color, age}
var projectiles: Array[Dictionary] = []  # {pos, target, damage, color, size}
var building_hp := {}  # building Sprite2D -> {hp, max, bar, aim, kind, light}
var battery := {}      # energy station Sprite2D or rover Unit -> stored watt-hours
var power_dirty := true
var cell_voltage := {} # cell -> 0..1 for every cable and building cell
var power_info := {}   # building Sprite2D -> what the tooltip needs
var grids: Array = []  # one entry per connected network
var tooltip: Label
var hud_timer := 0.0
var shop_queue := {}   # machine shop Sprite2D -> Array of {kind, progress}
var shop_menu: PanelContainer
var menu_shop: Sprite2D = null
var menu_status: Label
var menu_queue: Label
var menu_cancel: Button
var menu_buttons := {}  # unit kind -> Button
var menu_timer := 0.0


func _ready() -> void:
	biome_noise.seed = BIOME_SEED
	biome_noise.frequency = BIOME_SCALE
	lake_noise.seed = LAKE_SEED
	river_noise.seed = LAKE_SEED + 5
	river_noise.frequency = RIVER_FREQ
	river_noise.fractal_octaves = 2
	lake_noise.frequency = 0.09
	grid.region = Rect2i(MAP_MIN, MAP_MIN, MAP_SIZE, MAP_SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()

	ground_node = Node2D.new()   # added to the scene in start_game, once the map exists
	ground_node.draw.connect(_draw_ground.bind(ground_node))
	cable_layer = _add_layer()
	wave_layer = _add_layer()
	overlay = _add_layer()
	overlay.draw.connect(_draw_overlay)
	object_layer = _add_layer()
	object_layer.y_sort_enabled = true
	bridges.setup(self)
	air_layer = _add_layer()
	fx_layer = _add_layer()
	fx_layer.draw.connect(_draw_projectiles)
	fx_layer.draw.connect(_draw_sparks)
	logic.setup(self)
	move_child(logic.board_layer, overlay.get_index())
	move_child(logic.layer, overlay.get_index())   # on the ground, under everything that stands on it

	ghost = _make_sprite(null, Vector2.ZERO)
	ghost.visible = false
	add_child(ghost)

	camera = Camera2D.new()
	camera.zoom = Vector2(2, 2)
	add_child(camera)

	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	hud.visible = false
	hud.menu_pressed.connect(func() -> void: open_pause_menu())
	ui.add_child(hud)
	tooltip = Label.new()
	tooltip.visible = false
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.07, 0.1, 0.88)
	box.set_content_margin_all(8)
	box.set_corner_radius_all(4)
	tooltip.add_theme_stylebox_override("normal", box)
	ui.add_child(tooltip)
	_build_shop_menu(ui)
	minimap = Control.new()
	minimap.custom_minimum_size = MINIMAP_SIZE
	minimap.anchor_left = 0.0
	minimap.anchor_right = 0.0
	minimap.anchor_top = 1.0
	minimap.anchor_bottom = 1.0
	minimap.offset_left = 12
	minimap.offset_right = MINIMAP_SIZE.x + 12
	minimap.offset_top = -MINIMAP_SIZE.y - 12
	minimap.offset_bottom = -12
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP  # clicks stop here, not in the world
	minimap.draw.connect(_draw_minimap)
	mini_land = _minimap_layer(_draw_mini_land)
	mini_things = _minimap_layer(_draw_mini_things)
	minimap.gui_input.connect(_minimap_input)
	ui.add_child(minimap)
	minimap.visible = false
	notice = Label.new()
	notice.visible = false
	notice.anchor_left = 0.5
	notice.anchor_right = 0.5
	notice.offset_left = -320
	notice.offset_right = 320
	notice.offset_top = 116
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_font_size_override("font_size", 20)
	notice.add_theme_color_override("font_color", Color("ff8a6a"))
	notice.add_theme_color_override("font_outline_color", Color.BLACK)
	notice.add_theme_constant_override("outline_size", 6)
	ui.add_child(notice)
	_build_command_panel(ui)
	set_mode("select")
	Settings.load_file()
	Settings.apply()
	title_screen = TitleScreen.new()
	title_screen.play.connect(start_game)
	title_screen.demo.connect(start_demo)
	title_screen.resume.connect(load_game)
	add_child(title_screen)


func biome_at(cell: Vector2i) -> String:
	var v := biome_noise.get_noise_2d(cell.x, cell.y)
	v -= clampf(1.0 - start_distance(cell) / BIOME_START_RADIUS, 0.0, 1.0) * 1.2
	return "dirt" if v > BIOME_DIRT_ABOVE else "meadow"


func start_distance(cell: Vector2i) -> float:
	var best := INF
	for st in starts:
		best = minf(best, Vector2(cell).distance_to(Vector2(st)))
	return best


# A cell pushed sideways by slow noise. Regions and straits are worked out on these bent
# positions, which is what makes the borders curve like rivers instead of running straight.
func warp(a: float, b: float) -> Vector2:
	return Vector2(a + river_noise.get_noise_2d(a, b) * river_wander, b + river_noise.get_noise_2d(a + 300.0, b + 300.0) * river_wander)


# Which player's region a cell is in (the nearest start point, measured on the bent map).
func region_of(cell: Vector2i) -> int:
	var p := warp(cell.x, cell.y)
	var best := 0
	var best_d := INF
	for i in starts.size():
		var d := p.distance_squared_to(Vector2(starts[i]))
		if d < best_d:
			best_d = d
			best = i
	return best


func make_starts(count: int) -> void:
	starts.clear()
	river_wander = RIVER_WANDER if count <= 2 else (RIVER_WANDER * 0.75 if count <= 4 else RIVER_WANDER * 0.5)
	if count <= 1:
		starts.append(Vector2i(0, 0))
		return
	var ring := RING_SMALL if count <= 4 else RING_LARGE
	for i in count:
		var angle := -PI / 4.0 + TAU * i / count
		starts.append(Vector2i((Vector2.from_angle(angle) * ring).round()))


# The straits between regions: water wherever a tile is close to the halfway line between its two
# nearest start points. That line closes up all the way round each region, so they are islands.
func make_channels() -> void:
	if starts.size() < 2:
		return
	var cells: Array[Vector2i] = []
	for a in range(MAP_MIN, MAP_MIN + MAP_SIZE):
		for b in range(MAP_MIN, MAP_MIN + MAP_SIZE):
			var p := warp(a, b)
			var d1 := INF
			var d2 := INF
			var s1 := Vector2.ZERO
			var s2 := Vector2.ZERO
			for st in starts:
				var d := p.distance_to(Vector2(st))
				if d < d1:
					d2 = d1
					s2 = s1
					d1 = d
					s1 = Vector2(st)
				elif d < d2:
					d2 = d
					s2 = Vector2(st)
			var border := (d2 * d2 - d1 * d1) / (2.0 * s1.distance_to(s2))   # distance to the halfway line
			var half := CHANNEL_HALF + lake_noise.get_noise_2d(a, b) * CHANNEL_VARY + lake_noise.get_noise_2d(a + 500, b + 500) * 0.8
			if border < half:
				cells.append(Vector2i(a, b))
	var data := {"kind": "water", "name": "Strait", "amount": cells.size() * LITRES_PER_TILE, "max": cells.size() * LITRES_PER_TILE}
	for c in cells:
		deposits[c] = data
		grid.set_point_solid(c, true)
	_measure_depth(cells)


func _scatter_deposits() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = DEPOSIT_SEED
	make_lakes(rng)
	var regions := starts.size()
	for kind in DEPOSITS:
		var info: Dictionary = DEPOSITS[kind]
		if not info.has("textures"):
			continue
		# every region gets the same share, so no player starts with more wood than the others
		for region in regions:
			var groves := 0
			var grove_tries := 0
			# ore veins take turns between the metals, so every region gets all three
			var least := 3 if kind == "ore" else 0
			while groves < maxi(least, roundi(float(info.get("groves", 0)) / regions)) and grove_tries < 600:
				grove_tries += 1
				var center := Vector2(rng.randi_range(MAP_MIN + 8, MAP_MIN + MAP_SIZE - 9), rng.randi_range(MAP_MIN + 8, MAP_MIN + MAP_SIZE - 9))
				var center_cell := Vector2i(center.round())
				if region_of(center_cell) != region or not _biome_allows(info, center_cell):
					continue
				groves += 1
				for k in int(info.per):
					var spot: Vector2 = center + Vector2.from_angle(rng.randf() * TAU) * float(info.radius) * sqrt(rng.randf())
					_try_deposit(kind, Vector2i(spot.round()), rng, (groves - 1) % 3 if kind == "ore" else -1)
			var placed := 0
			var tries := 0
			while placed < maxi(least, roundi(float(info.count) / regions)) and tries < 4000:
				tries += 1
				var cell := Vector2i(rng.randi_range(MAP_MIN + 2, MAP_MIN + MAP_SIZE - 6), rng.randi_range(MAP_MIN + 2, MAP_MIN + MAP_SIZE - 6))
				if region_of(cell) == region and _try_deposit(kind, cell, rng, placed % 3 if kind == "ore" else -1):
					placed += 1
	# plus one small silicon patch just outside every base, so it is easy to find
	for region in regions:
		var angle := rng.randf() * TAU
		for tries in 200:
			var center: Vector2 = Vector2(starts[region]) + Vector2.from_angle(angle + tries * 0.4) * (float(DEPOSITS.silicon.clear) + 3.0)
			if _try_deposit("silicon", Vector2i(center.round()), rng):
				for offset in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]:
					_try_deposit("silicon", Vector2i(center.round()) + offset, rng)
				break


func make_lakes(rng: RandomNumberGenerator) -> void:
	var regions := starts.size()
	for region in regions:
		for kind in LAKES:
			var made := 0
			var tries := 0
			while made < roundi(float(kind.count) / regions) and tries < 300:
				tries += 1
				var radius: float = rng.randf_range(kind.rmin, kind.rmax)
				var rx := radius
				var ry := radius * rng.randf_range(0.6, 1.0)
				var angle := rng.randf() * PI
				var margin := int(radius * 1.5) + 3
				var center := Vector2i(rng.randi_range(MAP_MIN + margin, MAP_MIN + MAP_SIZE - margin), rng.randi_range(MAP_MIN + margin, MAP_MIN + MAP_SIZE - margin))
				if region_of(center) != region:
					continue
				var cells: Array[Vector2i] = []
				var reach := int(radius * 1.4) + 1
				for dx in range(-reach, reach + 1):
					for dy in range(-reach, reach + 1):
						var off := Vector2(dx, dy).rotated(-angle)
						var cell := center + Vector2i(dx, dy)
						var edge := Vector2(off.x / rx, off.y / ry).length() + lake_noise.get_noise_2d(cell.x, cell.y) * LAKE_WOBBLE
						if edge < 1.0:
							cells.append(cell)
				if cells.size() < 6 or _lake_blocked(cells):
					continue
				var data := {"kind": "water", "name": kind.name, "amount": cells.size() * LITRES_PER_TILE, "max": cells.size() * LITRES_PER_TILE}
				for c in cells:
					deposits[c] = data
					grid.set_point_solid(c, true)
				_measure_depth(cells)
				made += 1


# True if a candidate lake touches the map edge, the start area or another lake.
func _lake_blocked(cells: Array[Vector2i]) -> bool:
	for c in cells:
		if not grid.region.grow(-2).has_point(c) or start_distance(c) < LAKE_CLEAR:
			return true
		for dx in range(-LAKE_GAP, LAKE_GAP + 1):
			for dy in range(-LAKE_GAP, LAKE_GAP + 1):
				if deposits.has(c + Vector2i(dx, dy)):
					return true
	return false


# Depth 1 = a water tile touching land; each step inwards adds one.
func _measure_depth(cells: Array[Vector2i]) -> void:
	var inside := {}
	for c in cells:
		inside[c] = true
	var frontier: Array[Vector2i] = []
	for c in cells:
		for n in NEIGHBORS:
			if not inside.has(c + n):
				water_depth[c] = 1
				frontier.append(c)
				break
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		for c in frontier:
			for n in NEIGHBORS:
				var o: Vector2i = c + n
				if inside.has(o) and not water_depth.has(o):
					water_depth[o] = water_depth[c] + 1
					next.append(o)
		frontier = next


func is_water(cell: Vector2i) -> bool:
	return water_depth.has(cell)


func _biome_allows(info: Dictionary, cell: Vector2i) -> bool:
	return not info.has("biomes") or info.biomes.has(biome_at(cell))


func _try_deposit(kind: String, cell: Vector2i, rng: RandomNumberGenerator, metal := -1) -> bool:
	var info: Dictionary = DEPOSITS[kind]
	if start_distance(cell) < info.clear or not _biome_allows(info, cell):
		return false
	for c in footprint(cell - Vector2i(info.gap, info.gap), info.size + 2 * info.gap):
		if not in_map(c) or deposits.has(c) or occupied.has(c):
			return false
	var variant: int = rng.randi_range(0, info.textures.size() - 1) if metal < 0 else metal
	var texture: String = info.textures[variant]
	var sprite := _make_sprite(load(texture), info.anchor)
	var shift: float = (info.size - 1) / 2.0
	sprite.position = cell_to_world(Vector2(cell) + Vector2(shift, shift))
	object_layer.add_child(sprite)
	var data := {"kind": kind, "amount": info.amount, "max": info.amount, "sprite": sprite}   # shared by every cell of this deposit
	if kind == "ore":
		data.metal = METALS[variant]
		data.name = "%s vein" % METALS[variant].capitalize()
		data.resource = "%s ore" % METALS[variant].capitalize()
	for c in footprint(cell, info.size):
		deposits[c] = data
		grid.set_point_solid(c, true)
	return true


func start_demo(id: String) -> void:
	start_game(1)
	hud.show_caption(Demos.info(id).caption)
	demo = Demos.new()
	demo.setup(self, id)


func open_pause_menu(title := "Paused", resume := "Resume") -> void:
	var menu := PauseMenu.new()
	menu.title_text = title
	menu.resume_text = resume
	menu.can_save = demo == null and defeated.count(false) > 0 and not defeated[0]
	menu.quit_to_title.connect(_to_title)
	menu.save_and_quit.connect(func() -> void:
		if SaveGame.write(self):
			_to_title()
		else:
			menu.message = "Saving failed. Is the disk full?"
			menu.show_page("main"))
	add_child(menu)


func _to_title() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


# Go on with the saved game.
func load_game() -> void:
	var data := SaveGame.read()
	if not data.is_empty():
		start_game(data.players, data.difficulty, data)


func start_game(count: int, level := "regular", saved := {}) -> void:
	player_count = count
	difficulty = level
	make_starts(count)
	add_child(ground_node)
	move_child(ground_node, 0)
	make_channels()
	_scatter_deposits()
	stock.clear()
	metal_unlocked.clear()
	for p in starts.size():
		stock.append(START_STOCK.duplicate())
		metal_unlocked.append(false)
	# everyone starts with a town center and a few human workers, and builds the rest
	for p in starts.size():
		defeated.append(false)
		if p > 0:
			var ai := EnemyAI.new()
			ai.setup(self, p, difficulty)
			enemies.append(ai)
		if not saved.is_empty():
			continue
		for offset in [Vector2i(2, 2), Vector2i(-5, 2), Vector2i(2, -5), Vector2i(-5, -5), Vector2i(5, 0), Vector2i(0, 5)]:
			if place("town", starts[p] + offset, p, true):
				break
		for offset in START_WORKERS:
			var unit := spawn("human", [starts[p] + offset])
			unit.player = p
	camera.position = cell_to_world(Vector2(starts[0]))
	if not saved.is_empty():
		SaveGame.restore(self, saved)
	mini_land.queue_redraw()
	minimap.visible = true
	hud.visible = true
	title_screen.queue_free()
	game_started = true


# --- players: colours, winning and losing -------------------------------------

func town_of(player: int) -> Sprite2D:
	for b in building_hp:
		if building_hp[b].player == player and building_hp[b].kind == "town":
			return b
	return null


# Lose your last town center and you are out. The last player standing wins.
func check_defeats() -> void:
	for p in starts.size():
		if defeated[p] or town_of(p) != null:
			continue
		defeated[p] = true
		for unit in units.duplicate():
			if unit.player == p:
				kill_unit(unit)
		for b in building_hp.keys():
			if building_hp[b].player == p:
				destroy_building(b, true)
		for cell in sites.keys():
			if sites.has(cell) and sites[cell].player == p:
				_release_site(sites[cell])
		if p == 0:
			open_pause_menu("Defeat", "Keep watching")
		elif not defeated[0]:
			if defeated.count(false) == 1:
				open_pause_menu("Victory!", "Keep playing")
			else:
				show_notice("An enemy has been defeated! %d left" % (defeated.count(false) - 1))


# Robots with nothing to do shoot at enemies that come close, and give up if those get away.
# Yours also defend your buildings and workers (see _guard).
func tick_auto_target() -> void:
	var threats := _threats()
	for unit in units:
		if unit.info.damage <= 0 or unit.info.get("builder", false) or unit.stunned > clock or unit.dizzy > 0.0:
			continue
		if unit.player == 0:
			_guard(unit, threats)
			continue
		var reach: float = unit.info.range + 120.0
		if unit.target != null:
			if is_same(unit.target, unit.auto_target) and target_valid(unit.target) \
					and target_pos(unit.target).distance_to(unit.node.position) > reach * 1.5:
				unit.target = null
				unit.path.clear()
			continue
		if not unit.path.is_empty():
			continue
		for other in units:
			var d: float = other.node.position.distance_to(unit.node.position)
			if other.player != unit.player and d < reach:
				reach = d
				unit.target = other
				unit.auto_target = other


# Enemy robots close to your buildings or workers.
func _threats() -> Array[Unit]:
	var mine: Array[Vector2] = []
	for b in building_hp:
		if building_hp[b].player == 0:
			mine.append(b.position)
	for unit in units:
		if unit.player == 0 and unit.info.get("builder", false):
			mine.append(unit.node.position)
	var list: Array[Unit] = []
	for unit in units:
		if unit.player == 0 or unit.info.damage <= 0 or unit.info.get("builder", false):
			continue
		for pos in mine:
			if pos.distance_to(unit.node.position) < THREAT_RANGE:
				list.append(unit)
				break
	return list


# One of your robots looks after itself: fight what comes close, help defend the base, then go back to its post.
# Orders from you always come first.
func _guard(unit: Unit, threats: Array[Unit]) -> void:
	if unit.target != null and target_valid(unit.target):
		if not is_same(unit.target, unit.auto_target):
			unit.guard = ""   # you told it to attack this one
			return
		var offset := target_pos(unit.target) - unit.node.position
		offset.y *= 2.0
		var stuck: bool = unit.path.is_empty() and offset.length() > unit.info.range
		if not stuck and target_pos(unit.target).distance_to(cell_to_world(Vector2(unit.post))) < CHASE_RANGE:
			return
		unit.ignored = unit.target
		unit.ignore_until = clock + 6.0
		unit.target = null
		unit.path.clear()
	elif unit.guard == "" and not unit.path.is_empty():
		return   # on its way somewhere you sent it
	var from := unit.node.position
	var best: Unit = null
	var best_d: float = unit.info.range + 120.0
	for list in [units, threats]:   # first whoever is close, then whoever is bothering the base
		for other in list:
			if other.player == 0 or (is_same(other, unit.ignored) and clock < unit.ignore_until):
				continue
			var d: float = other.node.position.distance_to(from)
			if d < best_d:
				best_d = d
				best = other
		if best != null:
			break
		best_d = HELP_RANGE
	if best != null:
		if unit.guard == "":
			unit.post = world_to_cell(from)
		unit.guard = "fight"
		unit.target = best
		unit.auto_target = best
		unit.repath = 0.0
		unit.path.clear()
	elif unit.guard == "fight":
		unit.guard = "return" if order_move(unit, unit.post) else ""
	elif unit.guard == "return" and unit.path.is_empty():
		unit.guard = ""


func _add_layer() -> Node2D:
	var layer := Node2D.new()
	add_child(layer)
	return layer


# First row of the image that has anything drawn in it.
func sprite_top(path: String) -> float:
	var image: Image = load(path).get_image()
	if image == null:
		return 0.0
	return float(image.get_used_rect().position.y)


func _make_sprite(texture: Texture2D, anchor: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -anchor
	return sprite


# --- grid maths ---------------------------------------------------------------

func cell_to_world(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * 32.0, -(cell.x + cell.y) * 16.0)


func world_to_cellf(point: Vector2) -> Vector2:
	var u := point.x / 32.0
	var v := -point.y / 16.0
	return Vector2((u + v) / 2.0, (v - u) / 2.0)


func world_to_cell(point: Vector2) -> Vector2i:
	return Vector2i(world_to_cellf(point).round())


func in_map(cell: Vector2i) -> bool:
	return grid.region.has_point(cell)


func footprint(cell: Vector2i, size: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in size:
		for y in size:
			cells.append(cell + Vector2i(x, y))
	return cells


# For a building, the cell whose footprint is centred under the mouse.
func build_cell(point: Vector2, size: int) -> Vector2i:
	var shift := (size - 1) / 2.0
	return Vector2i((world_to_cellf(point) - Vector2(shift, shift)).round())


# --- building -----------------------------------------------------------------

func can_place(kind: String, cell: Vector2i) -> bool:
	if kind == "board":   # also slides in under wires and gates that are already there
		return in_map(cell) and not logic.boards.has(cell) and not bridges.cells.has(cell) and not cables.has(cell) and not deposits.has(cell) \
			and not sites.has(cell) and (not occupied.has(cell) or logic.fits_on_board(building_hp[occupied[cell]].kind))
	if logic.boards.has(cell) and kind == "cable":
		return false   # the board itself carries the power
	if logic.wires.has(cell) and kind != "emp":
		return kind == "cross" and not logic.crossings.has(cell)   # turns a piece of wire into a crossing
	if kind in ["cable", "wire", "cross"]:
		return in_map(cell) and not bridges.cells.has(cell) and not occupied.has(cell) and not cables.has(cell) and not deposits.has(cell) and not sites.has(cell)
	if kind == "emp":
		return in_map(cell) and not occupied.has(cell) and not deposits.has(cell) and not sites.has(cell)
	for c in footprint(cell, BUILDINGS[kind].size):
		if not in_map(c) or occupied.has(c) or cables.has(c) or logic.wires.has(c) or (logic.boards.has(c) and not logic.fits_on_board(kind)) or deposits.has(c) or sites.has(c) or bridges.cells.has(c):
			return false
		for unit in units:
			if not unit.info.get("flies", false) and world_to_cell(unit.node.position) == c:
				return false
	return true


func place(kind: String, cell: Vector2i, player := 0, free := false) -> bool:
	free = free or (player == 0 and not sandbox.is_empty())
	if player == 0 and not free and not has_builder_for(kind):
		show_notice(NEEDS_ENGINEER % BUILD_NAMES[kind])
		return false
	if is_bridge(kind):
		if is_locked(player, kind):
			show_notice("%s is locked: smelt some metal first (build a foundry)" % BUILD_NAMES[kind])
			return false
		return bridges.start(kind, cell, player)
	if not can_place(kind, cell):
		return false
	if not free and is_locked(player, kind):
		show_notice("%s is locked: smelt some metal first (build a foundry)" % BUILD_NAMES[kind])
		return false
	if not free:
		var cost := cost_of(kind)
		if not pay(player, cost):
			show_notice("Not enough resources: %s needs %s" % [BUILD_NAMES[kind], cost_text(cost)])
			return false
	if kind == "emp":
		arm_bomb(cell)
		return true
	if not free and BUILDINGS.has(kind):   # workers have to walk over and build it
		_start_site(kind, cell, player)
		return true
	if BUILDINGS.has(kind) and BUILDINGS[kind].get("farm", false):
		_place_farm(kind, cell, player)
		return true
	if kind == "wire":
		logic.add_wire(cell)
		return true
	if kind == "cross":
		logic.add_crossing(cell)
		return true
	if kind == "board":
		logic.boards[cell] = true
		refresh_cables()
		return true
	if kind == "cable":
		var cable := _make_sprite(null, CABLE_ANCHOR)
		cable.position = cell_to_world(Vector2(cell))
		cable_layer.add_child(cable)
		cables[cell] = cable
	else:
		var info: Dictionary = BUILDINGS[kind]
		var building := _make_sprite(load(info.texture), info.anchor)
		building.hframes = info.get("frames", 1)
		var shift: float = (info.size - 1) / 2.0
		building.position = cell_to_world(Vector2(cell) + Vector2(shift, shift))
		building.material = TeamColor.material(player, PLAYER_COLORS)
		object_layer.add_child(building)
		var top: float = info.anchor.y - sprite_top(info.get("whole", info.texture))  # height of the artwork above the ground point
		var bar := HealthBar.new()
		bar.position = Vector2(0, -top - 5)
		bar.width = 40.0 if info.size > 1 else 24.0
		building.add_child(bar)
		building_hp[building] = {"hp": float(info.hp), "max": float(info.hp), "bar": bar, "aim": info.anchor.y * 0.4, "kind": kind, "player": player}
		building_cells[building] = footprint(cell, info.size)
		if (info.has("load") and not info.has("on_board")) or info.has("battery_wh"):
			var light := StatusLight.new()
			light.position = Vector2(0, -top - 13)
			if info.has("battery_wh"):
				light.fill = 0.0
				battery[building] = 0.0
			building.add_child(light)
			building_hp[building].light = light
		for c in footprint(cell, info.size):
			occupied[c] = building
			grid.set_point_solid(c, true)
		logic.added(building, kind, cell, player)
		for unit in units:  # old routes may now be blocked
			if not unit.info.get("flies", false):
				unit.path.clear()
	refresh_cables()
	return true


# --- construction ----------------------------------------------------------

func _start_site(kind: String, cell: Vector2i, player: int) -> void:
	var info: Dictionary = BUILDINGS[kind]
	var sprite := _make_sprite(load(info.texture), info.anchor)
	if info.has("growth"):   # a farm site shows the seeded field, not a grown one
		sprite.texture = load(info.growth)
		sprite.hframes = FARM_FRAMES
	var shift: float = (info.size - 1) / 2.0
	sprite.position = cell_to_world(Vector2(cell) + Vector2(shift, shift))
	sprite.modulate = Color(1, 1, 1, 0.35)
	sprite.material = TeamColor.material(player, PLAYER_COLORS)
	object_layer.add_child(sprite)
	var top: float = info.anchor.y - sprite_top(info.texture)
	var bar := ConstructionBar.new()
	bar.position = Vector2(0, -top - 8)
	bar.width = 48.0 if info.size > 1 else 30.0
	sprite.add_child(bar)
	var cells := footprint(cell, info.size)
	var site := {"kind": kind, "cell": cell, "player": player, "progress": 0.0, "time": BUILD_SECONDS_PER_SIZE * info.size,
		"sprite": sprite, "bar": bar, "cells": cells, "size": info.size, "done": false}
	add_site(site)


func is_bridge(kind: String) -> bool:
	return BUILDINGS.has(kind) and BUILDINGS[kind].get("bridge", false)


# Put a new building site on the map and send the selected workers to it.
func add_site(site: Dictionary) -> void:
	for c in site.cells:
		sites[c] = site
		grid.set_point_solid(c, true)
	for unit in units:   # old routes may now be blocked
		if not unit.info.get("flies", false):
			unit.path.clear()
	if site.player == 0:
		for unit in selected_workers():
			if not can_build(unit, site.kind):
				continue
			if _is_building(unit):
				unit.build_queue.append(site)   # finish the earlier ones first
				unit.gather_tries = 0           # its route was just cleared, so start counting again
			else:
				order_build(unit, site)


func _is_building(unit: Unit) -> bool:
	return (unit.gather_state == "bgo" or unit.gather_state == "build") and unit.build_site != null and not unit.build_site.done


# Move on to the oldest queued site that still needs work and can be reached.
func _next_build(unit: Unit) -> void:
	var last = unit.build_site
	unit.gather_state = ""
	unit.build_site = null
	while unit.gather_state == "" and not unit.build_queue.is_empty():
		var site: Dictionary = unit.build_queue.pop_front()
		if not site.done:
			_head_to_site(unit, site)
	# nothing else to build: start filling the depot, or working the farm, that was just finished
	if unit.gather_state == "" and unit.player == 0 and last != null and last.progress >= 1.0:
		if last.kind == "depot":
			_gather_around(unit, last.sprite_position)
		elif last.kind == "farm" and deposits.has(last.cell):
			order_gather(unit, last.cell)   # waits beside it until the crop is ripe


# Gather whatever resource is closest to a position (skipping any it cannot walk to).
func _gather_around(unit: Unit, pos: Vector2) -> void:
	var centre := world_to_cellf(pos)
	var middle := world_to_cell(pos)
	var options: Array[Vector2i] = []
	for dx in range(-GATHER_AROUND, GATHER_AROUND + 1):
		for dy in range(-GATHER_AROUND, GATHER_AROUND + 1):
			var c := middle + Vector2i(dx, dy)
			if deposits.has(c) and float(deposits[c].amount) > 0.0 and deposits[c].get("player", unit.player) == unit.player:
				options.append(c)
	options.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(centre) < Vector2(b).distance_squared_to(centre))
	for c in options.slice(0, 8):
		order_gather(unit, c)
		if unit.gather_state != "":
			return


# A fresh build order, replacing whatever was queued.
func order_build(unit: Unit, site: Dictionary) -> void:
	unit.build_queue.clear()
	_head_to_site(unit, site)


# Go (back) to a site that is already on the map, then carry on with the unit's other unfinished sites.
func resume_build(unit: Unit, site: Dictionary) -> void:
	var rest: Array = []
	if unit.build_site != null:
		rest.append(unit.build_site)   # the one it was on when it got interrupted
	rest.append_array(unit.build_queue)
	unit.build_queue = rest.filter(func(s: Dictionary) -> bool: return not s.done and not is_same(s, site))
	_head_to_site(unit, site)


# The player's unfinished site under the cursor, or null. Buildings are tall, so look "up" the sprite too.
func site_at(point: Vector2):
	for lift in [0.0, 16.0, 32.0, 48.0]:
		var cell := world_to_cell(point + Vector2(0, lift))
		if sites.has(cell) and sites[cell].player == 0 and (lift == 0.0 or not BUILDINGS[sites[cell].kind].get("farm", false)):
			return sites[cell]
		if occupied.has(cell) or deposits.has(cell):
			return null   # something else is in front
	return null


func _head_to_site(unit: Unit, site: Dictionary) -> void:
	unit.target = null
	unit.gather_kind = ""
	unit.build_site = site
	unit.gather_tries = 0
	unit.gather_state = "bgo"
	if _beside_site(unit, site):
		unit.path.clear()   # already there, so forget any earlier move
	elif not _approach_site(unit, site):
		unit.gather_state = ""
		unit.build_site = null


func _beside_site(unit: Unit, site: Dictionary) -> bool:
	var here := world_to_cell(unit.node.position)
	for c in site.cells:
		if maxi(absi(c.x - here.x), absi(c.y - here.y)) <= 1:
			return true
	return false


# Walk to a free cell touching the site.
func _approach_site(unit: Unit, site: Dictionary) -> bool:
	var here := world_to_cell(unit.node.position)
	var cands: Array[Vector2i] = []
	var seen := {}
	for part in site.cells:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var c: Vector2i = part + Vector2i(dx, dy)
				if not seen.has(c) and in_map(c) and not grid.is_point_solid(c):
					cands.append(c)
				seen[c] = true
	cands.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_to(Vector2(here)) < Vector2(b).distance_to(Vector2(here)))
	for i in mini(cands.size(), 10):
		if cands[i] == here or order_move(unit, cands[i]):
			return true
	return false


func _release_site(site: Dictionary) -> void:
	site.sprite_position = site.sprite.position   # still needed once the sprite is gone
	site.done = true
	for c in site.cells:
		sites.erase(c)
		grid.set_point_solid(c, water_depth.has(c))   # a cancelled bridge leaves water behind
	if is_instance_valid(site.sprite):
		site.sprite.queue_free()


func _finish_site(site: Dictionary) -> void:
	_release_site(site)
	if site.has("plan"):
		bridges.finish(site.kind, site.plan, site.player)
	else:
		place(site.kind, site.cell, site.player, true)   # the real building (already paid for)
	if site.player == 0:
		show_notice("%s finished" % BUILD_NAMES[site.kind])


# Swing an axe at trees and a hammer while building, scoop water with a bucket; otherwise show the normal walk sheet.
func _animate_work(unit: Unit) -> void:
	if not unit.info.has("work"):
		return
	var tool := ""
	if unit.gather_state == "build" and unit.path.is_empty():
		tool = "hammer"
	elif unit.gather_state == "work" and unit.path.is_empty():
		if unit.gather_kind == "wood":
			tool = "chop"
		elif unit.gather_kind == "water":
			tool = "bucket"
		elif unit.gather_kind.ends_with("_ore") or unit.gather_kind == "silicon":
			tool = "hammer"
	if tool == unit.work_tool and tool == "":
		return
	if tool != unit.work_tool:
		var row := unit.body.frame_coords.y
		if tool == "":
			unit.body.texture = load(unit.info.texture)
			unit.body.hframes = 9
			unit.body.offset = -unit.info.anchor
		else:
			unit.body.texture = load(unit.info.work[tool])
			unit.body.hframes = 8
			unit.body.offset = -unit.info.work_anchor
		unit.body.frame_coords = Vector2i(0, row)
		unit.work_tool = tool
	if tool != "":
		unit.body.frame_coords.x = int(clock * (SCOOP_FPS if tool == "bucket" else WORK_FPS)) % 8


func update_build(unit: Unit, delta: float) -> void:
	var site = unit.build_site
	if site == null or site.done:
		_next_build(unit)
		return
	if unit.gather_state == "bgo":
		if not unit.path.is_empty():
			return
		if _beside_site(unit, site):
			unit.gather_state = "build"
			if unit.info.get("walks", false):
				unit.body.frame_coords.y = direction_row(site.sprite.position - unit.node.position)
		else:
			unit.gather_tries += 1
			if unit.gather_tries > 4 or not _approach_site(unit, site):
				_next_build(unit)
		return
	# "build": swing the hammer
	if not _beside_site(unit, site):
		unit.gather_state = "bgo"
		return
	site.progress += delta / float(site.time)
	show_site_progress(site)
	if site.progress >= 1.0:
		_finish_site(site)


func show_site_progress(site: Dictionary) -> void:
	var ratio := clampf(site.progress, 0.0, 1.0)
	site.bar.ratio = ratio
	if site.has("plan"):
		bridges.show_progress(site, ratio)
	else:
		site.sprite.modulate = Color(1, 1, 1, 0.35 + 0.6 * ratio)


func remove_at(cell: Vector2i) -> void:
	if sites.has(cell):   # cancel a building site and get everything back
		var site: Dictionary = sites[cell]
		if site.player != 0:
			return   # not yours
		refund(0, site.get("cost", cost_of(site.kind)), 1.0)
		_release_site(site)
		return
	if deposits.has(cell) and deposits[cell].kind == "farm":
		if deposits[cell].player == 0:
			refund(0, cost_of("farm"), 0.5)
			_deplete(cell)
		return
	var bridge := bridges.at(cell)
	if bridge != null:
		if building_hp[bridge].player == 0:
			destroy_building(bridge, false)
		return
	if logic.wires.has(cell):
		logic.remove_wire(cell)
		return
	if cables.has(cell):
		cables[cell].queue_free()
		cables.erase(cell)
	elif occupied.has(cell) and building_hp[occupied[cell]].player == 0:   # only your own
		destroy_building(occupied[cell], false)
	else:
		logic.boards.erase(cell)   # last, so you first take away what stands on it
	refresh_cables()


func cable_name(cell: Vector2i) -> String:
	var parts: PackedStringArray = []
	for side in SIDES:
		var next: Vector2i = cell + SIDES[side]
		if cables.has(next) or logic.boards.has(next) or (occupied.has(next) and logic.carries_power(next)):
			parts.append(side)
	if parts.is_empty():
		return "cable_NE_SW"
	return "cable_" + "_".join(parts)


func refresh_cables() -> void:
	power_dirty = true  # anything that changes the wiring changes the power
	for cell in cables:
		cables[cell].texture = load("res://assets/cables/%s.png" % cable_name(cell))


# Fill a rectangle with circuit board, as far as there is room.
func place_board(from: Vector2i, to: Vector2i) -> void:
	var area := Rect2i(from, Vector2i.ZERO).expand(to)
	for x in area.size.x + 1:
		for y in area.size.y + 1:
			var cell := area.position + Vector2i(x, y)
			if can_place("board", cell) and not place("board", cell):
				return   # cannot pay for more


# Lay cable or signal wire from one cell to another without leaving diagonal gaps.
func drag_cable(from: Vector2i, to: Vector2i) -> void:
	var c := from
	while c != to:
		var d := to - c
		if absi(d.x) >= absi(d.y):
			c.x += signi(d.x)
		else:
			c.y += signi(d.y)
		place(mode, c)


# --- units --------------------------------------------------------------------

func spawn(kind: String, patrol: Array) -> Unit:
	var unit := Unit.new()
	unit.kind = kind
	unit.info = UNITS[kind]
	unit.patrol = []  # no default patrol: units stay put until ordered
	unit.patrol_index = 1
	unit.node = Node2D.new()
	unit.node.position = cell_to_world(Vector2(patrol[0]))
	if unit.info.has("shadow"):
		unit.node.add_child(_make_sprite(load(unit.info.shadow), unit.info.anchor))
	unit.body = _make_sprite(load(unit.info.texture), unit.info.anchor)
	if unit.info.get("walks", false):
		unit.body.hframes = 9
		unit.body.vframes = 8
		unit.body.frame_coords = Vector2i(0, 1)
	unit.node.add_child(unit.body)
	if unit.info.has("turret"):
		unit.body.hframes = 8  # hull faces one of 8 directions
		unit.body.frame = 1
		unit.turret = _make_sprite(load(unit.info.turret.texture), unit.info.turret.anchor)
		unit.turret.hframes = 16  # turret can point 16 ways
		unit.turret.frame = 2
		unit.turret_angle = 2.0
		unit.node.add_child(unit.turret)
	unit.hp = float(unit.info.hp)
	unit.max_hp = unit.hp
	unit.bar = HealthBar.new()
	unit.bar.position = Vector2(0, -unit.info.anchor.y - 4)
	unit.node.add_child(unit.bar)
	if unit.info.has("battery_wh"):
		battery[unit] = 0.0
		unit.gauge = StatusLight.new()
		unit.gauge.fill = 0.0
		unit.gauge.position = Vector2(0, -unit.info.anchor.y + 4)
		unit.node.add_child(unit.gauge)
	var layer: Node2D = air_layer if unit.info.get("flies", false) else object_layer
	layer.add_child(unit.node)
	units.append(unit)
	return unit


func order_move(unit: Unit, target: Vector2i) -> bool:
	if not in_map(target):
		return false
	if unit.info.get("flies", false):
		unit.path = [cell_to_world(Vector2(target))]
		return true
	if grid.is_point_solid(target):
		return false
	var ids := grid.get_id_path(world_to_cell(unit.node.position), target)
	unit.goal = target
	unit.path.clear()
	for i in range(1, ids.size()):
		unit.path.append(cell_to_world(Vector2(ids[i])))
	return not ids.is_empty()


# Sheet rows: S, SE, E, NE, N, NW, W, SW. Screen y is doubled to undo the isometric squash.
func direction_row(heading: Vector2) -> int:
	return posmod(roundi(atan2(heading.x, heading.y * 2.0) / (PI / 4.0)), 8)


func move_unit(unit: Unit, delta: float) -> void:
	if unit.path.is_empty() and not unit.patrol.is_empty():
		var goal: Vector2i = unit.patrol[unit.patrol_index]
		unit.patrol_index = (unit.patrol_index + 1) % unit.patrol.size()
		order_move(unit, goal)
	var walks: bool = unit.info.get("walks", false)
	if unit.path.is_empty():
		if walks:
			unit.body.frame_coords.x = 0  # stand still
		return
	var next := unit.path[0]
	var heading := next - unit.node.position
	if heading.length() > 0.5:
		if unit.turret != null:
			unit.body.frame = direction_row(heading)
		elif walks:
			unit.body.frame_coords.y = direction_row(heading)
		elif absf(heading.x) > 1.0:
			unit.body.flip_h = heading.x < 0
	if walks:
		unit.walk_time += delta * unit.info.get("walk_fps", WALK_FPS)   # faster legs for faster units
		unit.body.frame_coords.x = 1 + int(unit.walk_time) % 8
	var step := unit.node.position.move_toward(next, unit.info.speed * delta)
	unit.squeeze = maxf(0.0, unit.squeeze - delta)
	if not unit.info.get("flies", false):
		var blocker := blocking_unit(unit, step)
		if blocker != null:
			if walks:
				unit.body.frame_coords.x = 0
			unit.blocked += delta
			if unit.gather_state != "" and unit.blocked > WORKER_PATIENCE and blocker.player == unit.player:
				unit.squeeze = SQUEEZE_TIME   # keep the job going: slip past rather than give up
				unit.blocked = 0.0
			elif blocker.path.is_empty():
				nudge_aside(blocker, unit)
			elif unit.blocked > BLOCK_GIVE_UP and blocker.player == unit.player:
				unit.squeeze = SQUEEZE_TIME   # a crowd of your own, on a bridge for example: slip past
				unit.blocked = 0.0
			elif unit.blocked > BLOCK_GIVE_UP:
				unit.path.clear()  # head-on with a moving unit: stop here
				unit.blocked = 0.0
			return
	unit.blocked = 0.0
	unit.node.position = step
	if unit.node.position.is_equal_approx(next):
		unit.path.remove_at(0)


# The ground unit that would be overlapped if `unit` stood at `pos`, if any.
# Units that are already overlapping may still move apart.
func blocking_unit(unit: Unit, pos: Vector2) -> Unit:
	for other in units:
		if other == unit or other.info.get("flies", false):
			continue
		if unit.squeeze > 0.0 and other.player == unit.player:
			continue
		if absf(pos.x - other.node.position.x) >= UNIT_GAP:
			continue   # quick check first: most units are nowhere near
		var now := unit.node.position - other.node.position
		var then := pos - other.node.position
		now.y *= 2.0
		then.y *= 2.0
		if then.length() < UNIT_GAP and then.length() < now.length():
			return other
	return null


# Ask an idle unit to step to a free neighbouring cell so `pusher` can pass.
func nudge_aside(idle: Unit, pusher: Unit) -> void:
	var here := world_to_cell(idle.node.position)
	var away := idle.node.position - pusher.node.position
	var best := Vector2i.ZERO
	var best_score := -INF
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cell: Vector2i = here + d
		if not in_map(cell) or grid.is_point_solid(cell):
			continue
		var spot := cell_to_world(Vector2(cell))
		var taken := false
		for other in units:
			if other != idle and not other.info.get("flies", false):
				var gap := spot - other.node.position
				gap.y *= 2.0
				if gap.length() < UNIT_GAP:
					taken = true
		if taken:
			continue
		var score := (spot - idle.node.position).normalized().dot(away.normalized())
		if score > best_score:
			best_score = score
			best = cell
	if best_score > -INF:
		order_move(idle, best)


# --- power --------------------------------------------------------------------
# Everything that touches (cables, buildings) forms a network. Solar panels and
# charged batteries put out 100% voltage. Every cable tile loses a bit, so far away
# machines get a weak signal and draw extra watts to make up for it. Below
# MIN_VOLTAGE they stop. A repeater that can still read the signal sends out a
# fresh 100% and revives the dead stretch beyond it.

func is_relay_cell(cell: Vector2i) -> bool:
	return occupied.has(cell) and BUILDINGS[building_hp[occupied[cell]].kind].get("relay", false)


func recompute_power() -> void:
	power_dirty = false
	cell_voltage.clear()
	power_info.clear()
	grids.clear()
	var cells := {}
	for c in cables:
		cells[c] = true
	for c in occupied:
		if logic.carries_power(c):
			cells[c] = true
	for c in logic.boards:
		cells[c] = true
	for unit in units:   # parked rovers join the network they are touching
		if unit.dock != NO_CELL and ([Vector2i.ZERO] + NEIGHBORS).any(func(d): return cables.has(unit.dock + d) or occupied.has(unit.dock + d)):
			cells[unit.dock] = true
	var seen := {}
	for start in cells:
		if seen.has(start) or outages.has(start):   # cells hit by an EMP carry nothing
			continue
		var comp: Array[Vector2i] = []
		var stack: Array[Vector2i] = [start]
		seen[start] = true
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			comp.append(c)
			for d in NEIGHBORS:
				var n: Vector2i = c + d
				if cells.has(n) and not seen.has(n) and not outages.has(n) and not logic.keeps_apart(c, n):
					seen[n] = true
					stack.append(n)
		solve_grid(comp)
	apply_power_visuals()


func solve_grid(comp: Array[Vector2i]) -> void:
	var inside := {}
	var bcells := {}  # building -> its cells in this network
	for c in comp:
		inside[c] = true
		if occupied.has(c):
			var b: Sprite2D = occupied[c]
			if not bcells.has(b):
				bcells[b] = []
			bcells[b].append(c)
	for unit in units:
		if inside.has(unit.dock):
			bcells[unit] = [unit.dock]

	var volt := {}
	var queue: Array[Vector2i] = []
	var relay_input := {}
	var active := {}
	var gen := 0.0
	for b in bcells:
		var info := _power_specs(b)
		var is_source := false
		if info.has("gen"):
			gen += info.gen
			is_source = true
		elif info.has("battery_wh") and battery.get(b, 0.0) > 0.0:
			is_source = true
		if is_source:
			for c in bcells[b]:
				volt[c] = 1.0
				queue.append(c)
	spread(volt, queue, inside, relay_input, active, false)
	queue.clear()
	var changed := true
	while changed:
		changed = false
		for rb in relay_input:
			if active.has(rb) or relay_input[rb] < MIN_VOLTAGE:
				continue
			active[rb] = true
			changed = true
			for c in bcells[rb]:
				volt[c] = 1.0
				queue.append(c)
		if changed:
			spread(volt, queue, inside, relay_input, active, true)
			queue.clear()

	var fed := panel_signal(bcells, inside)

	# what each machine draws, including the watts lost on the way to it
	var draw := 0.0
	var useful := 0.0
	var loads: Array = []
	var room: Array = []
	var avail: Array = []
	var stations: Array = []
	var room_w := 0.0
	var avail_w := 0.0
	for b in bcells:
		var info := _power_specs(b)
		if info.has("battery_wh"):
			stations.append(b)
			var stored: float = battery.get(b, 0.0)
			if fed.has(b) and stored < info.battery_wh - 0.01:
				room.append(b)
				room_w += info.max_w
			if stored > 0.0:
				avail.append(b)
				avail_w += info.max_w
		if not info.has("load"):
			continue
		var v := 0.0
		if info.get("relay", false):
			v = relay_input.get(b, 0.0) if active.has(b) else 0.0
		else:
			for c in bcells[b]:
				v = maxf(v, volt.get(c, 0.0))
		if v >= MIN_VOLTAGE:
			draw += info.load / v
			useful += info.load
			loads.append([b, v, info.load])
		else:
			power_info[b] = {"state": "dead", "voltage": v, "load": info.load}

	var ratio := 1.0
	var charge := 0.0
	var discharge := 0.0
	if gen >= draw:
		charge = minf(gen - draw, room_w)
	elif draw > 0.0:
		discharge = minf(draw - gen, avail_w)
		ratio = clampf((gen + discharge) / draw, 0.0, 1.0)
	var player := 0   # whose network it is
	for b in bcells:
		player = target_player(b)
		break
	var grid := {"player": player, "gen": gen, "draw": draw, "useful": useful, "loss": draw - useful,
		"ratio": ratio, "charge": charge, "discharge": discharge, "room": room, "avail": avail, "stations": stations}
	grids.append(grid)
	for e in loads:
		power_info[e[0]] = {"state": "ok" if ratio >= 0.99 else "brownout", "voltage": e[1],
			"load": e[2], "draw": e[2] / e[1], "ratio": ratio}
	for b in bcells:
		if not power_info.has(b):
			power_info[b] = {"state": "grid"}
		power_info[b].grid = grid
		if _power_specs(b).has("battery_wh"):
			power_info[b].fed = fed.has(b)
	for c in comp:
		cell_voltage[c] = volt.get(c, 0.0)


# Which energy stations get a usable signal that started at a solar panel. Only those
# can charge. Repeaters pass it on, and so does a fed station that has charge in it,
# but a station can never feed itself.
func panel_signal(bcells: Dictionary, inside: Dictionary) -> Dictionary:
	var volt := {}
	var queue: Array[Vector2i] = []
	for b in bcells:
		if _power_specs(b).has("gen"):
			for c in bcells[b]:
				volt[c] = 1.0
				queue.append(c)
	var relay_input := {}
	var active := {}
	var fed := {}
	spread(volt, queue, inside, relay_input, active, false)
	var changed := true
	while changed:
		changed = false
		queue.clear()
		for rb in relay_input:
			if not active.has(rb) and relay_input[rb] >= MIN_VOLTAGE:
				active[rb] = true
				changed = true
				for c in bcells[rb]:
					volt[c] = 1.0
					queue.append(c)
		for b in bcells:
			if fed.has(b) or not _power_specs(b).has("battery_wh"):
				continue
			if not bcells[b].any(func(c): return volt.get(c, 0.0) >= MIN_VOLTAGE):
				continue
			fed[b] = true
			changed = true
			if battery.get(b, 0.0) > 0.0:
				for c in bcells[b]:
					volt[c] = 1.0
					queue.append(c)
		spread(volt, queue, inside, relay_input, active, true)
	return fed


# Push the signal out from the cells already in the queue. When revive_only is set
# only dead cells may be rewritten, so a repeater cannot boost the wire behind it.
func spread(volt: Dictionary, queue: Array[Vector2i], inside: Dictionary,
		relay_input: Dictionary, active: Dictionary, revive_only: bool) -> void:
	var head := 0
	while head < queue.size():
		var a: Vector2i = queue[head]
		head += 1
		var v: float = volt[a]
		if v < MIN_VOLTAGE:
			continue
		for d in NEIGHBORS:
			var b: Vector2i = a + d
			if not inside.has(b) or logic.keeps_apart(a, b):
				continue
			var nv := v
			if cables.has(b):
				nv = v * (1.0 - LOSS_PER_TILE)
			elif is_relay_cell(b):
				var rb: Sprite2D = occupied[b]
				if not active.has(rb):
					relay_input[rb] = maxf(relay_input.get(rb, 0.0), v)
				continue
			var old: float = volt.get(b, 0.0)
			if revive_only and old >= MIN_VOLTAGE:
				continue
			if nv > old + 0.0001:
				volt[b] = nv
				queue.append(b)


func apply_power_visuals() -> void:
	logic.board_layer.queue_redraw()
	for cell in cables:
		var v: float = cell_voltage.get(cell, 0.0)
		if v >= MIN_VOLTAGE:
			var t := (v - MIN_VOLTAGE) / (1.0 - MIN_VOLTAGE)
			cables[cell].modulate = Color(0.62, 0.64, 0.7).lerp(Color(1.12, 1.1, 1.0), t)
		else:
			cables[cell].modulate = Color(0.32, 0.32, 0.38)
	for b in building_hp:
		var data: Dictionary = building_hp[b]
		if not data.has("light") or BUILDINGS[data.kind].has("battery_wh"):
			continue
		var info: Dictionary = power_info.get(b, {"state": "dead"})
		if info.state == "dead":
			data.light.color = Color("ff4d4d")
		elif info.state == "brownout" or info.voltage < 0.7:
			data.light.color = Color("ffd23f")
		else:
			data.light.color = Color("3ddc6b")


# The power numbers of something in a network: a building, or a parked rover.
func _power_specs(b) -> Dictionary:
	return b.info if b is Unit else BUILDINGS[building_hp[b].kind]


func battery_cap(b) -> float:
	return _power_specs(b).battery_wh


func tick_power(delta: float) -> void:
	for g in grids:
		var step := delta * TIME_SCALE / 3600.0  # hours of game time this frame
		if g.charge > 0.0 and not g.room.is_empty():
			var wh: float = g.charge / g.room.size() * step
			for b in g.room:
				if battery.has(b):
					if battery[b] <= 0.0 and wh > 0.0:
						power_dirty = true  # has charge now: becomes a source
					battery[b] = minf(battery_cap(b), battery[b] + wh)
					if battery[b] >= battery_cap(b) - 0.01:
						power_dirty = true  # full: stop charging
		if g.discharge > 0.0 and not g.avail.is_empty():
			var wh: float = g.discharge / g.avail.size() * step
			for b in g.avail:
				if battery.has(b):
					battery[b] = maxf(0.0, battery[b] - wh)
					if battery[b] <= 0.0:
						power_dirty = true  # empty: no longer a source
	for b in battery:
		if b is Unit:
			b.gauge.fill = battery[b] / battery_cap(b)
		elif building_hp.has(b) and building_hp[b].has("light"):
			building_hp[b].light.fill = battery[b] / battery_cap(b)


# Powered charging stations repair their owner's robots nearby. A brownout slows them.
func tick_chargers(delta: float) -> void:
	for b in building_hp:
		var data: Dictionary = building_hp[b]
		if data.kind != "charger":
			continue
		var pi: Dictionary = power_info.get(b, {"state": "dead"})
		if pi.state == "dead":
			continue
		for unit in units:
			if unit.info.get("builder", false) or unit.player != data.player or unit.hp >= unit.max_hp:
				continue   # workers are human, so they do not charge
			var offset: Vector2 = unit.node.position - b.position
			if Vector2(offset.x, offset.y * 2.0).length() > CHARGE_RANGE:
				continue
			unit.hp = minf(unit.max_hp, unit.hp + CHARGE_RATE * pi.ratio * delta)
			unit.bar.ratio = unit.hp / unit.max_hp


func fmt_w(w: float) -> String:
	return "%.2f kW" % (w / 1000.0) if absf(w) >= 1000.0 else "%d W" % roundi(w)


func fmt_wh(wh: float) -> String:
	return "%.1f kWh" % (wh / 1000.0)


func update_hud(delta: float) -> void:
	hud_timer -= delta
	if hud_timer <= 0.0:
		hud_timer = 0.2
		var gen := 0.0
		var used := 0.0
		var lost := 0.0
		var short := false
		for g in grids:
			if g.player != 0:
				continue   # an enemy's
			gen += g.gen
			used += g.useful
			lost += g.loss
			short = short or g.ratio < 0.99
		var stored := 0.0
		var cap := 0.0
		for b in battery:
			if (b.player if b is Unit else building_hp[b].player) == 0:
				stored += battery[b]
				cap += battery_cap(b)
		hud.update_power(gen, used, lost, short, stored, cap)
	update_tooltip()


func update_tooltip() -> void:
	var mouse := get_viewport().get_mouse_position()
	var text := ""
	if mode == "select" and not hud.covers(mouse) and not minimap.get_global_rect().has_point(mouse) \
			and not (shop_menu.visible and shop_menu.get_global_rect().has_point(mouse)) \
			and not (command_panel.visible and command_panel.get_global_rect().has_point(mouse)):
		text = describe_at(get_global_mouse_position())
	tooltip.visible = text != ""
	if tooltip.visible:
		tooltip.text = text
		tooltip.position = (mouse + Vector2(18, 18)).min(get_viewport_rect().size - tooltip.size - Vector2(4, 4))


func describe_at(point: Vector2) -> String:
	if is_bridge(mode) and bridge_plan.has("length"):
		return "%d tiles long\nCosts %s" % [bridge_plan.length, cost_text(bridges.cost(mode, bridge_plan.length))]
	var over := bridges.at(world_to_cell(point))
	if over != null and unit_at(point) == null:
		return "%s\nHealth %d / %d" % [BUILD_NAMES[building_hp[over].kind], building_hp[over].hp, building_hp[over].max]
	var unit := unit_at(point)
	if unit != null:
		return describe_rover(unit) if unit.info.has("battery_wh") else ""
	for lift in [0.0, 16.0, 32.0, 48.0]:
		var cell := world_to_cell(point + Vector2(0, lift))
		if occupied.has(cell):
			return describe_building(occupied[cell])
		if lift == 0.0 and sites.has(cell):
			var site: Dictionary = sites[cell]
			return "%s (under construction)\n%d%% built" % [BUILD_NAMES[site.kind], roundi(clampf(site.progress, 0.0, 1.0) * 100.0)]
		if lift == 0.0 and cables.has(cell):
			return describe_cable(cell)
		if lift == 0.0 and deposits.has(cell):
			var d: Dictionary = deposits[cell]
			var info: Dictionary = DEPOSITS[d.kind]
			if d.get("growth", 1.0) < 1.0:
				return "Farm\nGrowing: %d%%" % roundi(d.growth * 100.0)
			return "%s\n%s: %d %s" % [d.get("name", info.name), d.get("resource", info.resource), d.amount, info.unit] + ("\n" + BIOMES[biome_at(cell)].name if d.kind == "tree" or d.kind == "ore" else "")
	return ""


func describe_cable(cell: Vector2i) -> String:
	var v: float = cell_voltage.get(cell, 0.0)
	if v < MIN_VOLTAGE:
		return "Cable\nNo signal: not linked to a power source,\nor too far from one. Add a repeater."
	return "Cable\nVoltage %d%%\nEvery tile loses %d%%. Under %d%% machines stop,\nso place a repeater before then." % [roundi(v * 100.0), roundi(LOSS_PER_TILE * 100.0), roundi(MIN_VOLTAGE * 100.0)]


func describe_building(b: Sprite2D) -> String:
	var data: Dictionary = building_hp[b]
	var info: Dictionary = BUILDINGS[data.kind]
	var pi: Dictionary = power_info.get(b, {"state": "dead"})
	var health := "Health %d / %d" % [roundi(data.hp), roundi(data.max)]
	if _uses_power(data.kind) and outage_left(b) > 0.0:
		return "%s\nKnocked out by an EMP: back in %d s\n%s" % [BUILD_NAMES[data.kind], ceili(outage_left(b)), health]
	if logic.devices.has(b):
		return logic.describe(b) + "\n" + health
	match data.kind:
		"solar":
			return "Solar panel\nMakes %s\n%s" % [fmt_w(info.gen), health]
		"station":
			var line := "Idle"
			if pi.has("grid"):
				if pi.grid.charge > 0.0 and pi.grid.room.has(b):
					line = "Charging"
				elif pi.grid.discharge > 0.0 and pi.grid.avail.has(b):
					line = "Discharging"
			var full: float = battery.get(b, 0.0)
			if full >= info.battery_wh - 0.01:
				line = "Full"
			elif full <= 0.0:
				line = "Empty"
			if full < info.battery_wh - 0.01 and not pi.get("fed", false):
				line += "\nNot charging: needs %d%% signal from a solar panel" % roundi(MIN_VOLTAGE * 100.0)
			return "Energy station (battery)\nStored %s / %s  (%s)\nCan give or take up to %s\n%s" % [fmt_wh(full), fmt_wh(info.battery_wh), line, fmt_w(info.max_w), health]
		"data":
			return "Data center\n" + load_text(info, pi) + "\nClick it to open the command prompt\n" + health
		"charger":
			return "Charging station\n" + load_text(info, pi) + "\nRepairs your robots standing next to it\n" + health
		"shop":
			return "Machine shop\n" + load_text(info, pi) + "\nClick it to build robots\n" + health
		"foundry":
			return "Foundry\nTurns your ore into metal, burning 1 wood per %d ore\nWorkers can drop ore off here\n" % ORE_PER_WOOD + health
		"town":
			return "Town center\nWorkers drop everything off here (houses %d)\nClick it to train workers\n" % info.pop + health
		"house":
			return "House\nHouses %d people\nClick it to train workers\n" % info.pop + health
		"university":
			return "University\nWorkers inside: %d\nRight-click it with workers selected to send them in,\nthen click it to train them as engineers\n" % int(students.get(b, 0)) + health
		"depot":
			return "Storage depot\nWorkers drop everything off here; gathering nearby is %d%% faster\n" % roundi((DEPOT_BOOST - 1.0) * 100.0) + health
		"repeater":
			if pi.state == "dead":
				return "Repeater\nNo readable signal (it needs at least %d%%)\nUses %s\n%s" % [roundi(MIN_VOLTAGE * 100.0), fmt_w(info.load), health]
			return "Repeater\nInput signal %d%%, sends out 100%%\nUses %s\n%s" % [roundi(pi.voltage * 100.0), fmt_w(info.load), health]
	return health


func describe_rover(unit: Unit) -> String:
	var stored: float = battery.get(unit, 0.0)
	var pi: Dictionary = power_info.get(unit, {})
	var line := "Driving: not connected"
	if unit.path.is_empty():
		line = "Parked: not touching a network"
		if pi.has("grid"):
			line = "Connected"
			if stored < unit.info.battery_wh - 0.01 and not pi.get("fed", false):
				line += "\nNot charging: needs %d%% signal from a solar panel" % roundi(MIN_VOLTAGE * 100.0)
	return "Cargo rover (mobile battery)\nStored %s / %s\nCan give or take up to %s\n%s\nHealth %d / %d" % [fmt_wh(stored), fmt_wh(unit.info.battery_wh), fmt_w(unit.info.max_w), line, roundi(unit.hp), roundi(unit.max_hp)]


func load_text(info: Dictionary, pi: Dictionary) -> String:
	if pi.state == "dead":
		return "Needs %s\nNO POWER: signal %d%% is below %d%%" % [fmt_w(info.load), roundi(pi.voltage * 100.0), roundi(MIN_VOLTAGE * 100.0)]
	var text := "Needs %s\nSignal %d%%, so it pulls %s\n(%s lost in the wires)" % [fmt_w(info.load), roundi(pi.voltage * 100.0), fmt_w(pi.draw), fmt_w(pi.draw - pi.load)]
	if pi.state == "brownout":
		text += "\nBROWNOUT: running at %d%% speed" % roundi(pi.ratio * 100.0)
	else:
		text += "\nRunning normally"
	return text


# --- machine shop -------------------------------------------------------------
# Click a machine shop to open its menu. Each robot costs watt-hours out of the
# batteries on the shop's network and takes time to build; a brownout slows it.

func shop_at(point: Vector2) -> Sprite2D:
	for lift in [0.0, 16.0, 32.0, 48.0]:
		var cell := world_to_cell(point + Vector2(0, lift))
		if occupied.has(cell):
			var b: Sprite2D = occupied[cell]
			return b if building_hp[b].kind == "shop" and building_hp[b].player == 0 else null
	return null


func _build_shop_menu(ui: CanvasLayer) -> void:
	shop_menu = PanelContainer.new()
	shop_menu.visible = false
	shop_menu.theme = Style.theme()
	shop_menu.add_theme_stylebox_override("panel", Style.box())
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	shop_menu.add_child(col)
	var title := Label.new()
	title.text = "Machine shop: build robots (paid in resources)"
	col.add_child(title)
	menu_status = Label.new()
	col.add_child(menu_status)
	for kind in SHOP_UNITS:
		var info: Dictionary = UNITS[kind]
		var button := Button.new()
		button.icon = load(info.icon)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 40)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(420, 48)
		button.text = "%s     %s   |   %d s" % [info.name, cost_text(info.cost_res), roundi(info.build_time)]
		button.pressed.connect(queue_unit.bind(kind))
		col.add_child(button)
		menu_buttons[kind] = button
	menu_queue = Label.new()
	col.add_child(menu_queue)
	var row := HBoxContainer.new()
	col.add_child(row)
	menu_cancel = Button.new()
	menu_cancel.text = "Cancel last (refund)"
	menu_cancel.pressed.connect(cancel_last)
	row.add_child(menu_cancel)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(close_shop_menu)
	row.add_child(close)
	ui.add_child(shop_menu)


func fmt_wh_short(wh: float) -> String:
	return "%.1f kWh" % (wh / 1000.0) if wh >= 1000.0 else "%d Wh" % roundi(wh)


func open_shop_menu(shop: Sprite2D) -> void:
	menu_shop = shop
	shop_menu.visible = true
	refresh_shop_menu()
	shop_menu.reset_size()
	var screen: Vector2 = get_viewport().get_canvas_transform() * shop.global_position
	var limit := get_viewport_rect().size - shop_menu.size - Vector2(8, 8)
	shop_menu.position = (screen + Vector2(60.0 * camera.zoom.x + 20.0, -170)).clamp(Vector2(8, 100), limit.max(Vector2(8, 100)))


func close_shop_menu() -> void:
	menu_shop = null
	shop_menu.visible = false


func shop_energy(shop: Sprite2D) -> float:
	var total := 0.0
	var pi: Dictionary = power_info.get(shop, {})
	if pi.has("grid"):
		for b in pi.grid.stations:
			total += battery.get(b, 0.0)
	return total


func refresh_shop_menu() -> void:
	if menu_shop == null or not building_hp.has(menu_shop):
		return
	var pi: Dictionary = power_info.get(menu_shop, {"state": "dead"})
	var queue: Array = shop_queue.get(menu_shop, [])
	var stored := shop_energy(menu_shop)
	match pi.state:
		"dead":
			menu_status.text = "NO POWER: production stopped"
		"brownout":
			menu_status.text = "BROWNOUT: building at %d%% speed" % roundi(pi.ratio * 100.0)
		_:
			menu_status.text = "Powered"
	menu_status.text += "     Stored energy: " + fmt_wh(stored)
	for kind in SHOP_UNITS:
		var info: Dictionary = UNITS[kind]
		var button: Button = menu_buttons[kind]
		var owner: int = building_hp[menu_shop].player
		var affordable := can_afford(owner, info.cost_res)
		button.disabled = queue.size() >= QUEUE_MAX or not affordable
		button.tooltip_text = "Queue is full" if queue.size() >= QUEUE_MAX else ("Needs %s" % cost_text(info.cost_res) if not affordable else "Costs %s" % cost_text(info.cost_res))
	var lines: PackedStringArray = []
	for i in queue.size():
		var e: Dictionary = queue[i]
		var uname: String = UNITS[e.kind].name
		if i == 0:
			lines.append("Building %s  %d%%" % [uname, roundi(e.progress / UNITS[e.kind].build_time * 100.0)])
		else:
			lines.append("Waiting: " + uname)
	menu_queue.text = "\n".join(lines) if not lines.is_empty() else "Nothing queued"
	menu_cancel.disabled = queue.is_empty()
	keep_menu_on_screen()


# The menu grows and shrinks with the queue, so keep all of it inside the window.
func keep_menu_on_screen() -> void:
	shop_menu.reset_size()
	var limit := (get_viewport_rect().size - shop_menu.size - Vector2(8, 8)).max(Vector2(8, 100))
	shop_menu.position = shop_menu.position.clamp(Vector2(8, 100), limit)


# Take watt-hours out of the batteries on a network, split by how full each is.
func pay_energy(grid: Dictionary, wh: float) -> bool:
	var total := 0.0
	for b in grid.stations:
		total += battery.get(b, 0.0)
	if total < wh:
		return false
	for b in grid.stations:
		if battery.has(b):
			battery[b] -= wh * battery[b] / total
	power_dirty = true
	return true


func refund_energy(grid: Dictionary, wh: float) -> void:
	var live: Array = grid.stations.filter(func(b): return battery.has(b))
	for b in live:
		battery[b] = minf(battery_cap(b), battery[b] + wh / live.size())
	power_dirty = true


func queue_unit(kind: String) -> void:
	if menu_shop == null or not building_hp.has(menu_shop):
		return
	var queue: Array = shop_queue.get(menu_shop, [])
	if queue.size() >= QUEUE_MAX:
		return
	var cost: Dictionary = UNITS[kind].cost_res
	if not pay(building_hp[menu_shop].player, cost):
		show_notice("Not enough resources: needs " + cost_text(cost))
		return
	queue.append({"kind": kind, "progress": 0.0})
	shop_queue[menu_shop] = queue
	refresh_shop_menu()


func cancel_last() -> void:
	if menu_shop == null or not shop_queue.has(menu_shop) or shop_queue[menu_shop].is_empty():
		return
	var entry: Dictionary = shop_queue[menu_shop].pop_back()
	refund(building_hp[menu_shop].player, UNITS[entry.kind].cost_res, 1.0)
	refresh_shop_menu()


func update_production(delta: float) -> void:
	for shop in shop_queue.keys():
		if not building_hp.has(shop):
			shop_queue.erase(shop)
			continue
		var queue: Array = shop_queue[shop]
		if queue.is_empty():
			continue
		var pi: Dictionary = power_info.get(shop, {"state": "dead"})
		var speed: float = 0.0 if pi.state == "dead" else pi.ratio
		queue[0].progress += delta * speed
		if queue[0].progress >= UNITS[queue[0].kind].build_time:
			spawn_from_shop(shop, queue[0].kind)
			queue.pop_front()
	if shop_menu.visible:
		menu_timer -= delta
		if menu_timer <= 0.0:
			menu_timer = 0.2
			refresh_shop_menu()


# The new robot appears on the first free spot beside the shop.
func spawn_from_shop(shop: Sprite2D, kind: String) -> Unit:
	var flies: bool = UNITS[kind].get("flies", false)
	var spots := spread_cells(world_to_cell(shop.position), 80)
	if is_school(shop):   # come out of the front, where you can see them (the first 16 spots are the ring around it)
		var ring := spots.slice(0, 16)
		ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y < b.x + b.y)
		ring.append_array(spots.slice(16))
		spots.assign(ring)
	var chosen: Vector2i = spots[0] if not spots.is_empty() else world_to_cell(shop.position)
	for c in spots:
		var free := true
		if not flies:
			for other in units:
				if not other.info.get("flies", false) and other.node.position.distance_to(cell_to_world(Vector2(c))) < UNIT_GAP * 1.5:
					free = false
		if free:
			chosen = c
			break
	var unit := spawn(kind, [chosen])
	unit.player = building_hp[shop].get("player", 0)
	return unit


# --- economy: stockpile, gathering, town center -----------------------------------
# Resources live in `stock` (one dictionary per player). Workers right-click a tree or water,
# fill up (CARRY_MAX), walk to the nearest town center or depot of theirs, drop it off and
# go back for more. The town center also trains new workers for resources.

const NO_CELL := Vector2i(-9999, -9999)


func cost_of(kind: String) -> Dictionary:
	if BUILDINGS.has(kind):
		return BUILDINGS[kind].get("cost", {})
	if kind == "emp":
		return EMP_LEVELS[emp_level].cost
	return EXTRA_COSTS.get(kind, {})


func can_afford(player: int, cost: Dictionary) -> bool:
	if player >= stock.size():
		return false
	for key in cost:
		if int(stock[player].get(key, 0)) < int(cost[key]):
			return false
	return true


func pay(player: int, cost: Dictionary) -> bool:
	if not can_afford(player, cost):
		return false
	for key in cost:
		stock[player][key] = int(stock[player][key]) - int(cost[key])
	return true


func refund(player: int, cost: Dictionary, share: float) -> void:
	for key in cost:
		stock[player][key] = int(stock[player].get(key, 0)) + int(floor(float(cost[key]) * share))


func cost_text(cost: Dictionary) -> String:
	if cost.is_empty():
		return "free"
	var parts: PackedStringArray = []
	for key in cost:
		parts.append("%d %s" % [cost[key], String(RESOURCES[key].name).to_lower()])
	return ", ".join(parts)


func show_notice(text: String) -> void:
	notice.text = text
	notice.visible = true
	notice_timer = 2.2


func is_locked(player: int, kind: String) -> bool:
	var needs: bool = kind in LOCKED_KINDS or (BUILDINGS.has(kind) and BUILDINGS[kind].get("needs_metal", false))
	return needs and not (player < metal_unlocked.size() and metal_unlocked[player])


func pop_cap(player: int) -> int:
	var total := 0
	for b in building_hp:
		if building_hp[b].player == player:
			total += int(BUILDINGS[building_hp[b].kind].get("pop", 0))
	return total


func workers_alive(player: int) -> int:
	var total := 0
	for u in units:
		if u.player == player and u.info.get("builder", false):
			total += 1
	for b in students:   # the ones inside a university still live here
		if building_hp.has(b) and building_hp[b].player == player:
			total += students[b]
	return total


# Workers alive plus workers waiting in a training queue (each one has a bed reserved).
func pop_used(player: int) -> int:
	var total := workers_alive(player)
	for b in town_queue:
		if building_hp.has(b) and building_hp[b].player == player and not is_school(b):
			total += town_queue[b].size()
	return total


func _choose_build(kind: String) -> void:
	if is_locked(0, kind):
		show_notice("%s is locked: smelt some metal first (build a foundry)" % BUILD_NAMES[kind])
		return
	if not has_builder_for(kind):
		show_notice(NEEDS_ENGINEER % BUILD_NAMES[kind])
		return
	set_mode(kind)


# A farm is a field workers harvest for food. It is a deposit (not a building): it runs out and disappears.
func _place_farm(kind: String, cell: Vector2i, player: int) -> void:
	var info: Dictionary = BUILDINGS[kind]
	var sprite := _make_sprite(load(info.growth), info.anchor)
	sprite.hframes = FARM_FRAMES
	sprite.material = TeamColor.material(player, PLAYER_COLORS)
	var shift: float = (info.size - 1) / 2.0
	sprite.position = cell_to_world(Vector2(cell) + Vector2(shift, shift))
	cable_layer.add_child(sprite)   # flat, so units always draw on top of it
	var cells := footprint(cell, info.size)
	var data := {"kind": "farm", "amount": float(info.food), "max": float(info.food), "sprite": sprite, "player": player, "cells": cells, "name": "Farm", "growth": 0.0}
	farms.append(data)
	for c in cells:
		deposits[c] = data
		grid.set_point_solid(c, true)
	for unit in units:
		if not unit.info.get("flies", false):
			unit.path.clear()


# Crops grow from seed; once ripe, a row disappears for every quarter of the food taken.
func tick_farms(delta: float) -> void:
	for farm in farms:
		if farm.growth < 1.0:
			farm.growth = minf(1.0, farm.growth + delta / FARM_GROW_SECONDS)
			farm.sprite.frame = int(farm.growth * FARM_RIPE_FRAME)
		else:
			var rows_cut := int((1.0 - farm.amount / farm.max) * 4.0)
			farm.sprite.frame = FARM_RIPE_FRAME + clampi(rows_cut, 0, 3)


func selected_workers() -> Array[Unit]:
	var list: Array[Unit] = []
	for unit in selection:
		if unit.info.get("builder", false):
			list.append(unit)
	return list


func can_build(unit: Unit, kind: String) -> bool:
	return unit.info.get("builder", false) and (unit.info.get("engineer", false) or not kind in ENGINEER_KINDS)


func has_engineer_selected() -> bool:
	return selected_workers().any(func(u: Unit) -> bool: return u.info.get("engineer", false))


# Is somebody selected who can build this? (Things only an engineer can do need one in the selection.)
func has_builder_for(kind: String) -> bool:
	return not sandbox.is_empty() or not kind in ENGINEER_KINDS or has_engineer_selected()


func has_worker_selected() -> bool:
	return not selected_workers().is_empty()


# What the bottom menu offers.
func build_list() -> Array:
	return BUILD_MENU if sandbox.is_empty() else sandbox


func _hotkey_build(index: int) -> void:
	if index < build_list().size() and (has_worker_selected() or not sandbox.is_empty()):
		_choose_build(build_list()[index])


# Its picture in the menu (the first one, if it has several).
func build_icon(kind: String) -> Texture2D:
	if not BUILDINGS.get(kind, {}).has("frames"):
		return load(BUILD_ICONS[kind])
	var first := AtlasTexture.new()
	first.atlas = load(BUILD_ICONS[kind])
	first.region = Rect2(0, 0, 64, 64)
	return first


# --- gathering ---

# The deposit under the cursor, or NO_CELL. Trees are tall, so look "up" the sprite for them.
func deposit_cell_at(point: Vector2) -> Vector2i:
	for lift in [0.0, 16.0, 32.0, 48.0]:
		var cell := world_to_cell(point + Vector2(0, lift))
		if deposits.has(cell) and (lift == 0.0 or deposits[cell].kind == "tree"):
			return cell
	return NO_CELL


func deposit_key(cell: Vector2i) -> String:
	var d: Dictionary = deposits[cell]
	return d.metal + "_ore" if d.has("metal") else DEPOSITS[d.kind].key


func _has_stuff(cell: Vector2i, key: String) -> bool:
	return deposits.has(cell) and deposit_key(cell) == key and float(deposits[cell].amount) > 0.0


func order_gather(unit: Unit, cell: Vector2i) -> void:
	var key := deposit_key(cell)
	unit.target = null
	if unit.carry > 0.0 and unit.carry_kind != key:
		unit.carry = 0.0   # it drops whatever else it was holding
	unit.gather_kind = key
	unit.gather_cell = cell
	unit.gather_tries = 0
	unit.gather_state = "go"
	if _adjacent_deposit(unit) == NO_CELL and not _approach_deposit(unit):
		unit.gather_state = ""


func _adjacent_deposit(unit: Unit) -> Vector2i:
	if unit.gather_kind == "":
		return NO_CELL
	var here := world_to_cell(unit.node.position)
	if maxi(absi(unit.gather_cell.x - here.x), absi(unit.gather_cell.y - here.y)) <= 1 and _has_stuff(unit.gather_cell, unit.gather_kind):
		return unit.gather_cell
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var c := here + Vector2i(dx, dy)
			if _has_stuff(c, unit.gather_kind):
				return c
	return NO_CELL


# Does a free cell touch the kind of deposit we want?
func _touches_kind(cell: Vector2i, key: String) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if (dx != 0 or dy != 0) and _has_stuff(cell + Vector2i(dx, dy), key):
				return true
	return false


# Walk to a free cell right beside the deposit (the shore, for water).
func _approach_deposit(unit: Unit) -> bool:
	var tc := unit.gather_cell
	var here := world_to_cell(unit.node.position)
	var radius := 9 if (deposits.has(tc) and deposits[tc].kind == "water") else 2
	var cands: Array[Vector2i] = []
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := tc + Vector2i(dx, dy)
			if in_map(c) and not grid.is_point_solid(c) and _touches_kind(c, unit.gather_kind):
				cands.append(c)
	cands.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_to(Vector2(tc)) + Vector2(a).distance_to(Vector2(here)) * 0.05 \
			< Vector2(b).distance_to(Vector2(tc)) + Vector2(b).distance_to(Vector2(here)) * 0.05)
	for i in mini(cands.size(), 10):
		if cands[i] == here or order_move(unit, cands[i]):
			return true
	return false


func _find_deposit_near(key: String, from: Vector2i, radius: int) -> Vector2i:
	var best := NO_CELL
	var best_d := INF
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := from + Vector2i(dx, dy)
			if not _has_stuff(c, key):
				continue
			var d := Vector2(dx, dy).length()
			if d >= best_d:
				continue
			var reachable := false   # a free cell must touch it
			for ax in range(-1, 2):
				for ay in range(-1, 2):
					var n := c + Vector2i(ax, ay)
					if in_map(n) and not grid.is_point_solid(n):
						reachable = true
			if reachable:
				best = c
				best_d = d
	return best


func _resume_gather(unit: Unit) -> void:
	unit.gather_tries = 0
	if unit.gather_kind == "":
		unit.gather_state = ""
		return
	if not _has_stuff(unit.gather_cell, unit.gather_kind):
		var next := _find_deposit_near(unit.gather_kind, unit.gather_cell, 14)   # near the last one, not the depot
		if next == NO_CELL:
			unit.gather_state = ""
			return
		unit.gather_cell = next
	unit.gather_state = "go"
	if _adjacent_deposit(unit) == NO_CELL and not _approach_deposit(unit):
		unit.gather_state = ""


func _deplete(cell: Vector2i) -> void:
	var d: Dictionary = deposits[cell]
	d.amount = 0.0
	if d.kind == "farm":
		farms = farms.filter(func(f: Dictionary) -> bool: return not is_same(f, d))
	if d.kind != "water":   # trees, ore veins and farms disappear when used up
		if d.has("sprite") and is_instance_valid(d.sprite):
			d.sprite.queue_free()
		for c in d.get("cells", [cell]):
			deposits.erase(c)
			grid.set_point_solid(c, false)


func _nearest_dropoff(unit: Unit) -> Sprite2D:
	var best: Sprite2D = null
	var best_d := INF
	for b in building_hp:
		var data: Dictionary = building_hp[b]
		if data.player != unit.player or not _accepts(data.kind, unit.carry_kind if unit.carry_kind != "" else unit.gather_kind):
			continue
		var d: float = b.position.distance_to(unit.node.position)
		if d < best_d:
			best_d = d
			best = b
	return best


# Does this building take that resource? Town center and depot take everything, a foundry only ore.
func _accepts(kind: String, resource: String) -> bool:
	var info: Dictionary = BUILDINGS[kind]
	if not info.get("dropoff", false):
		return false
	var list: Array = info.get("accepts", [])
	return list.is_empty() or list.has(resource)


# Gathering anything is faster near one of your storage depots.
func _boost(unit: Unit) -> float:
	for b in building_hp:
		var data: Dictionary = building_hp[b]
		if data.player == unit.player and BUILDINGS[data.kind].get("boost", false) and b.position.distance_to(unit.node.position) < DEPOT_RANGE:
			return DEPOT_BOOST
	return 1.0


func _go_dropoff(unit: Unit, building: Sprite2D = null) -> void:
	var b := building if building != null else _nearest_dropoff(unit)
	if b == null:
		unit.gather_state = ""
		if unit.player == 0:
			show_notice("Build a town center or depot to drop resources off")
		return
	unit.drop_target = b
	unit.gather_state = "back"
	unit.gather_tries = 0
	if not _adjacent_dropoff(unit) and not _approach_dropoff(unit):
		unit.gather_state = ""


func _adjacent_dropoff(unit: Unit) -> bool:
	if unit.drop_target == null or not is_instance_valid(unit.drop_target) or not building_hp.has(unit.drop_target):
		return false
	var here := world_to_cell(unit.node.position)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if occupied.get(here + Vector2i(dx, dy)) == unit.drop_target:
				return true
	return false


func _approach_dropoff(unit: Unit) -> bool:
	if unit.drop_target == null or not is_instance_valid(unit.drop_target) or not building_hp.has(unit.drop_target):
		return false
	var here := world_to_cell(unit.node.position)
	var seen := {}
	var cands: Array[Vector2i] = []
	for c in building_cells.get(unit.drop_target, []):
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var n: Vector2i = c + Vector2i(dx, dy)
				if not seen.has(n) and in_map(n) and not grid.is_point_solid(n):
					seen[n] = true
					cands.append(n)
	cands.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_to(Vector2(here)) < Vector2(b).distance_to(Vector2(here)))
	for i in mini(cands.size(), 8):
		if cands[i] == here or order_move(unit, cands[i]):
			return true
	return false


func order_dropoff(unit: Unit, building: Sprite2D) -> void:
	unit.target = null
	_go_dropoff(unit, building)


func update_gather(unit: Unit, delta: float) -> void:
	match unit.gather_state:
		"go":
			if not unit.path.is_empty():
				return
			var adj := _adjacent_deposit(unit)
			if adj != NO_CELL:
				unit.gather_cell = adj
				unit.gather_state = "work"
				if unit.info.get("walks", false):
					unit.body.frame_coords.y = direction_row(cell_to_world(Vector2(adj)) - unit.node.position)
			else:
				unit.gather_tries += 1
				if unit.gather_tries > 4 or not _approach_deposit(unit):
					_resume_gather(unit)   # someone else used it up: look for another nearby
		"work":
			var adj := _adjacent_deposit(unit)
			if adj == NO_CELL:   # used up, or something moved us
				if unit.carry > 0.0:
					_go_dropoff(unit)
				else:
					_resume_gather(unit)
				return
			unit.gather_cell = adj
			var d: Dictionary = deposits[adj]
			if d.get("growth", 1.0) < 1.0:
				return   # still growing: wait beside it
			var take := minf(float(GATHER_RATE[unit.gather_kind]) * _boost(unit) * delta, minf(float(d.amount), CARRY_MAX - unit.carry))
			unit.carry += take
			unit.carry_kind = unit.gather_kind
			d.amount = float(d.amount) - take
			if float(d.amount) <= 0.01:
				_deplete(adj)
			if unit.carry >= CARRY_MAX - 0.01 or (unit.carry > 0.0 and not _has_stuff(adj, unit.gather_kind)):
				_go_dropoff(unit)
		"back":
			if not is_instance_valid(unit.drop_target) or not building_hp.has(unit.drop_target):
				_go_dropoff(unit)   # it was destroyed or removed: turn around to the nearest one left
				return
			if not unit.path.is_empty():
				return
			if _adjacent_dropoff(unit):
				stock[unit.player][unit.carry_kind] = int(stock[unit.player].get(unit.carry_kind, 0)) + int(roundf(unit.carry))
				unit.carry = 0.0
				_resume_gather(unit)
			else:
				unit.gather_tries += 1
				if unit.gather_tries > 4 or not _approach_dropoff(unit):
					unit.gather_state = ""


# --- foundry: ore into metal ---

# Every foundry works through its owner's ore stock, making whichever metal is scarcest.
func tick_foundries(delta: float) -> void:
	for b in building_hp:
		var data: Dictionary = building_hp[b]
		if not BUILDINGS[data.kind].get("smelts", false):
			continue
		var have: Dictionary = stock[data.player]
		var metal := ""
		for m in METALS:
			if have[m + "_ore"] > 0 and (metal == "" or have[m] < have[metal]):
				metal = m
		var work: Dictionary = smelt.get(b, {"progress": 0.0, "fuel": 0})
		smelt[b] = work
		if metal == "" or (work.fuel <= 0 and have["wood"] <= 0):
			work.progress = 0.0
			continue
		work.progress += SMELT_RATE * delta
		if work.progress < 1.0:
			continue
		work.progress -= 1.0
		if work.fuel <= 0:
			have["wood"] -= 1
			work.fuel = ORE_PER_WOOD
		work.fuel -= 1
		have[metal + "_ore"] -= 1
		have[metal] += 1
		if not metal_unlocked[data.player]:
			metal_unlocked[data.player] = true
			if data.player == 0:
				show_notice("First metal smelted! Power buildings and the machine shop are unlocked")


# --- town center: training workers ---

func queue_town_unit(kind: String) -> void:
	var b := selected_building
	if b == null or not building_hp.has(b) or not BUILDINGS[building_hp[b].kind].has("trains"):
		return
	if not kind in BUILDINGS[building_hp[b].kind].trains:
		if kind == "engineer":
			show_notice("Engineers come from the university: build one and send workers inside")
		return
	var queue: Array = town_queue.get(b, [])
	# no fixed queue length: housing and resources are the only limits
	if is_school(b):
		if idle_students(b) <= 0:
			show_notice("Send a worker inside first: select workers and right-click the university")
			return
	elif pop_used(building_hp[b].player) >= pop_cap(building_hp[b].player):
		show_notice("Population full: build more houses")
		return
	var cost: Dictionary = UNITS[kind].cost_res
	if not pay(building_hp[b].player, cost):
		show_notice("Not enough resources: needs " + cost_text(cost))
		return
	queue.append({"kind": kind, "progress": 0.0})
	town_queue[b] = queue


func cancel_town_unit() -> void:
	var b := selected_building
	if b != null and is_school(b) and town_queue.get(b, []).is_empty():
		_let_out(b, 1)   # nobody is in training: just let a waiting worker out
		return
	if b == null or not town_queue.has(b) or town_queue[b].is_empty():
		return
	var entry: Dictionary = town_queue[b].pop_back()
	refund(building_hp[b].player, UNITS[entry.kind].cost_res, 1.0)
	if is_school(b):
		_let_out(b, 1)


# --- university: workers go in, engineers come out ---

func is_school(b) -> bool:
	return building_hp.has(b) and BUILDINGS[building_hp[b].kind].get("school", false)


# Workers inside who are not learning anything yet.
func idle_students(b: Sprite2D) -> int:
	return int(students.get(b, 0)) - town_queue.get(b, []).size()


# Send a worker to a university. They stay inside until they are trained (or you press Cancel).
func order_enter(unit: Unit, school: Sprite2D) -> void:
	unit.target = null
	unit.build_site = null
	unit.build_queue.clear()
	unit.gather_kind = ""
	unit.gather_tries = 0
	unit.drop_target = school
	unit.gather_state = "enter"
	if _adjacent_dropoff(unit):
		unit.path.clear()
	elif not _approach_dropoff(unit):
		unit.gather_state = ""


func tick_universities() -> void:
	for unit in units.duplicate():
		if unit.gather_state != "enter":
			continue
		if _adjacent_dropoff(unit):
			_go_inside(unit)
		elif unit.path.is_empty():
			unit.gather_tries += 1
			if unit.gather_tries > 4 or not _approach_dropoff(unit):
				unit.gather_state = ""


func _go_inside(unit: Unit) -> void:
	var school: Sprite2D = unit.drop_target
	students[school] = int(students.get(school, 0)) + 1
	if unit.carry > 0.0:   # hand in whatever they were carrying
		stock[unit.player][unit.carry_kind] = int(stock[unit.player].get(unit.carry_kind, 0)) + int(roundf(unit.carry))
	if unit.player == 0 and selected_building != school:
		show_notice("A worker is in the university: click it and pick Engineer (E)")
	unit.dead = true   # anyone shooting at them loses their target
	unit.gather_state = ""
	unit.path.clear()
	units.erase(unit)
	selection.erase(unit)
	unit.node.queue_free()


# Some of the people inside come back out as the workers they were.
func _let_out(school: Sprite2D, count: int) -> void:
	for i in mini(count, int(students.get(school, 0))):
		students[school] -= 1
		spawn_from_shop(school, "human")


func update_town_production(delta: float) -> void:
	for b in town_queue.keys():
		if not building_hp.has(b):
			town_queue.erase(b)
			continue
		var queue: Array = town_queue[b]
		if queue.is_empty():
			continue
		if not is_school(b) and workers_alive(building_hp[b].player) >= pop_cap(building_hp[b].player):
			continue   # a house was lost after queueing: pause until there is room again
		queue[0].progress += delta
		if queue[0].progress >= UNITS[queue[0].kind].build_time:
			if is_school(b):
				students[b] -= 1
				if building_hp[b].player == 0:
					show_notice("Training complete: a new %s is ready" % String(UNITS[queue[0].kind].name).to_lower())
			spawn_from_shop(b, queue[0].kind)
			queue.pop_front()


# The building under the cursor, looking "up" the sprite (buildings are tall).
func building_at(point: Vector2) -> Sprite2D:
	for lift in [0.0, 16.0, 32.0, 48.0]:
		var cell := world_to_cell(point + Vector2(0, lift))
		if occupied.has(cell):
			return occupied[cell]
	return null


# --- the command panel (bottom of the screen, like Age of Empires) ---

func _build_command_panel(ui: CanvasLayer) -> void:
	command_panel = PanelContainer.new()
	command_panel.visible = false
	command_panel.anchor_left = 0.0
	command_panel.anchor_right = 1.0
	command_panel.anchor_top = 1.0
	command_panel.anchor_bottom = 1.0
	command_panel.offset_left = MINIMAP_SIZE.x + 28
	command_panel.offset_right = -12
	command_panel.offset_top = -216   # tall enough for the longest text, so the box never changes size
	command_panel.offset_bottom = -12
	command_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN  # extra text pushes the top up, never off the screen
	command_panel.add_theme_stylebox_override("panel", Style.box())
	command_panel.theme = Style.theme()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	command_panel.add_child(row)
	var info_col := VBoxContainer.new()
	info_col.custom_minimum_size = Vector2(340, 0)
	row.add_child(info_col)
	panel_title = Label.new()
	panel_title.add_theme_font_size_override("font_size", 18)
	info_col.add_child(panel_title)
	panel_detail = Label.new()
	panel_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_detail.custom_minimum_size = Vector2(340, 0)
	info_col.add_child(panel_detail)
	panel_buttons = GridContainer.new()
	panel_buttons.columns = 8
	panel_buttons.add_theme_constant_override("h_separation", 6)
	panel_buttons.add_theme_constant_override("v_separation", 6)
	row.add_child(panel_buttons)
	ui.add_child(command_panel)


func _panel_button(text: String, icon: Texture2D, hover: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", 44)
	button.custom_minimum_size = Vector2(68, 78)
	button.tooltip_text = hover
	button.pressed.connect(callback)
	panel_buttons.add_child(button)
	return button


func _rebuild_panel(key: String) -> void:
	for c in panel_buttons.get_children():
		panel_buttons.remove_child(c)
		c.queue_free()
	panel_build_buttons.clear()
	panel_train_buttons.clear()
	panel_cancel = null
	panel_prompt = null
	if key.begins_with("w") or key == "s":
		for i in build_list().size():
			var kind: String = build_list()[i]
			var hover := "%s%s\nCosts %s" % [BUILD_NAMES[kind], ("  [%d]" % ((i + 1) % 10)) if i < 10 else "", cost_text(cost_of(kind)) + (" per tile of river\nPoint at the river to place it" if is_bridge(kind) else "")]
			if kind == "emp":
				var level: Dictionary = EMP_LEVELS[emp_level]
				hover += "\nLevel %d (U switches): freezes robots %d s,\ncuts power %d s. Yours too!" % [emp_level, level.stun, level.outage]
			if is_locked(0, kind):
				hover += "\nLOCKED: smelt some metal first (build a foundry)"
			if not sandbox.is_empty():
				hover = "%s%s\nFree in this demo" % [BUILD_NAMES[kind], ("  [%d]" % ((i + 1) % 10)) if i < 10 else ""]
			elif kind in ENGINEER_KINDS and not has_engineer_selected():
				hover += "\nNeeds an engineer (send a worker to a university)"
			var label := str(i + 1) if i < 9 else ("0" if i == 9 else "")
			panel_build_buttons[kind] = _panel_button(label, build_icon(kind), hover, _choose_build.bind(kind))
	elif key.begins_with("b") and selected_building != null and building_hp.has(selected_building):
		var school := is_school(selected_building)
		var kind: String = building_hp[selected_building].kind
		for unit_kind in BUILDINGS[kind].get("trains", []):
			var info: Dictionary = UNITS[unit_kind]
			var hover := "Train %s  [%s]\nCosts %s, takes %d s" % ["an engineer" if info.get("engineer", false) else "a worker", info.key, cost_text(info.cost_res), roundi(info.build_time)]
			if info.get("engineer", false):
				hover += "\nBuilds power and machines, and\ndoes everything a worker can"
			panel_train_buttons[unit_kind] = _panel_button(info.key, load(info.icon), hover, queue_town_unit.bind(unit_kind))
		if BUILDINGS[kind].has("trains"):
			panel_cancel = _panel_button("Cancel", null, "Cancel the last one in the queue\nand get the resources back" + ("\nThe worker comes back out" if school else ""), cancel_town_unit)
		if BUILDINGS[kind].get("terminal", false):
			panel_prompt = _panel_button("Command\nprompt", null, "Type commands on this computer\nThe game waits while it is open", open_terminal)
			panel_prompt.custom_minimum_size.x = 110


# The data center's computer. It needs power to switch on.
func open_terminal() -> void:
	var b := selected_building
	if b == null or not building_hp.has(b) or not terminal_works(b):
		return
	var terminal := Terminal.new()
	terminal.game = self
	terminal.computer = b
	terminal.facts = {"power": "BROWNOUT" if power_info[b].state == "brownout" else "OK", "signal": roundi(power_info[b].voltage * 100.0),
		"people": pop_used(0), "beds": pop_cap(0), "robots": units.filter(func(u: Unit) -> bool: return u.player == 0 and not u.info.get("builder", false)).size(),
		"wood": stock[0].wood, "food": stock[0].food, "water": stock[0].water, "iron": stock[0].iron, "copper": stock[0].copper,
		"silver": stock[0].silver, "silicon": stock[0].silicon}
	add_child(terminal)


func terminal_works(b: Sprite2D) -> bool:
	return power_info.get(b, {"state": "dead"}).state != "dead"


# --- hacking: the data center's "wireshark" and "ddos" (terminal.gd) ---

func tiles_between(b: Sprite2D, unit: Unit) -> int:
	return roundi(_iso_distance(b.position, unit.node.position) / 45.0)   # a tile is 45 pixels along the ground


# The enemy robots this data center can hack, sorted by type. People have nothing to hack, and cyborgs are half human.
func robots_in_reach(b: Sprite2D) -> Array[Unit]:
	var list: Array[Unit] = units.filter(func(u: Unit) -> bool: return u.player != 0 and not u.info.get("builder", false) \
		and not u.info.get("half_human", false) and tiles_between(b, u) <= SCAN_TILES)
	list.sort_custom(func(x: Unit, y: Unit) -> bool: return x.info.name < y.info.name)
	return list


# Seconds until a hacking tool works again (0 = ready). All your data centers share them.
func tool_wait(tool: String) -> float:
	return maxf(0.0, tool_ready.get(tool, 0.0) - clock)


func use_tool(tool: String) -> void:
	tool_ready[tool] = clock + TOOL_RECHARGE[tool]


func tools_text() -> String:
	var parts: PackedStringArray = []
	for tool in TOOL_RECHARGE:
		parts.append("%s %s" % [tool, "ready" if tool_wait(tool) <= 0.0 else "%d s" % ceili(tool_wait(tool))])
	return "   ".join(parts)


# Flood the enemy robots in reach with messages: they go in circles and cannot shoot. Returns how many.
func ddos(b: Sprite2D) -> int:
	var victims := robots_in_reach(b)
	for unit in victims:
		unit.dizzy = DDOS_TIME
	if not victims.is_empty():
		use_tool("ddos")
	return victims.size()


func _go_in_circles(unit: Unit, delta: float) -> void:
	var turn := TAU * DDOS_TURNS / DDOS_TIME
	var before := unit.dizzy * turn
	unit.dizzy = maxf(0.0, unit.dizzy - delta)
	var step := (Vector2.from_angle(unit.dizzy * turn) - Vector2.from_angle(before)) * DDOS_RADIUS
	step.y /= 2.0   # a circle on the ground looks flat
	unit.node.position += step
	if unit.turret != null:
		unit.body.frame = direction_row(step)
		unit.turret_angle = unit.body.frame * 2.0
		unit.turret.frame = unit.body.frame * 2
	elif unit.info.get("walks", false):
		unit.walk_time += delta * WALK_FPS
		unit.body.frame_coords = Vector2i(1 + int(unit.walk_time) % 8, direction_row(step))
	else:
		unit.body.flip_h = step.x < 0


# As much energy as building one takes.
func hijack_cost(unit: Unit) -> float:
	return unit.info.get("cost", 500.0)


# Make an enemy robot yours. False if the batteries on the data center's network cannot pay for it.
func hijack(unit: Unit, b: Sprite2D) -> bool:
	var pi: Dictionary = power_info.get(b, {})
	if not pi.has("grid") or not pay_energy(pi.grid, hijack_cost(unit)):
		return false
	use_tool("wireshark")
	unit.player = 0
	unit.target = null
	unit.auto_target = null
	unit.guard = ""
	unit.path.clear()
	unit.patrol = []
	for other in units:   # your own robots stop shooting at it
		if other.player == 0 and other.target is Unit and is_same(other.target, unit):
			other.target = null
			other.path.clear()
	projectiles = projectiles.filter(func(p: Dictionary) -> bool: return not is_same(p.target, unit))
	power_dirty = true
	mark_order(unit.node.position, 30.0, MARK_MOVE, unit)
	attack_nearby(unit)
	return true


# A hijacked robot turns on its old friends right away: the closest armed enemy, or else anything of theirs.
# After that it behaves like your other robots (see _guard). False if there is nothing close enough.
func attack_nearby(unit: Unit) -> bool:
	if unit.info.damage <= 0:
		return false
	var best = null
	var best_d := INF
	for other in units + building_hp.keys():
		if target_player(other) == 0:
			continue
		var d: float = target_pos(other).distance_to(unit.node.position)
		if d > HELP_RANGE:
			continue
		if not (other is Unit and other.info.damage > 0 and not other.info.get("builder", false)):
			d += HELP_RANGE   # armed robots go first
		if d < best_d:
			best_d = d
			best = other
	if best == null:
		return false
	unit.post = world_to_cell(unit.node.position)
	unit.guard = "fight"
	unit.target = best
	unit.auto_target = best
	unit.repath = 0.0
	return true


func update_command_panel(delta: float) -> void:
	if notice_timer > 0.0:
		notice_timer -= delta
		if notice_timer <= 0.0:
			notice.visible = false
	panel_timer -= delta
	if panel_timer > 0.0:
		return
	panel_timer = 0.12
	var have: Dictionary = stock[0]
	hud.update_stock(have, pop_used(0), pop_cap(0))
	var workers := selected_workers()
	var key := ""
	if selected_building != null and building_hp.has(selected_building):
		key = "b%d" % selected_building.get_instance_id()
	elif not sandbox.is_empty():
		key = "s"
	elif not workers.is_empty():
		key = ("w1" if metal_unlocked[0] else "w0") + ("e" if has_engineer_selected() else "")
	if key != panel_key:
		panel_key = key
		_rebuild_panel(key)
	command_panel.visible = key != ""
	if key == "s":
		panel_title.text = "Build"
		panel_detail.text = "Pick a part, then click the map. Drag to lay wires and cables.\nX removes things. Point at a part to see what it does."
		for kind in panel_build_buttons:
			panel_build_buttons[kind].modulate = Color(1.0, 0.9, 0.4) if mode == kind else Color.WHITE
	elif key.begins_with("w"):
		var engineers := workers.filter(func(u: Unit) -> bool: return u.info.get("engineer", false)).size()
		var names: PackedStringArray = []
		if workers.size() > engineers:
			names.append("Workers (%d)" % (workers.size() - engineers))
		if engineers > 0:
			names.append("Engineers (%d)" % engineers)
		panel_title.text = ", ".join(names)
		var carrying := {}
		var gathering := 0
		for u in workers:
			if u.carry > 0.5:
				carrying[u.carry_kind] = float(carrying.get(u.carry_kind, 0.0)) + u.carry
			if u.gather_state != "" and u.gather_state != "enter":
				gathering += 1
		var text := "Pick a building (or press 1-9), then click the map. Right-click a tree or water to gather."
		if gathering > 0:
			text += "\nGathering: %d" % gathering
		for k in carrying:
			text += "\nCarrying %d %s" % [roundi(carrying[k]), String(RESOURCES[k].name).to_lower()]
		panel_detail.text = text
		for kind in panel_build_buttons:
			var button: Button = panel_build_buttons[kind]
			button.disabled = is_locked(0, kind) or not has_builder_for(kind) or not can_afford(0, cost_of(kind))
			button.modulate = Color(1.0, 0.9, 0.4) if mode == kind else Color.WHITE
	elif key != "":
		var data: Dictionary = building_hp[selected_building]
		var info: Dictionary = BUILDINGS[data.kind]
		panel_title.text = BUILD_NAMES[data.kind]
		var text := "Health %d / %d" % [roundi(data.hp), roundi(data.max)]
		if info.get("dropoff", false):
			var acc: Array = info.get("accepts", [])
			text += "\nWorkers drop %s off here." % ("everything" if acc.is_empty() else "ore")
		if info.has("pop"):
			text += "\nHouses %d people (population %d / %d)" % [info.pop, pop_used(data.player), pop_cap(data.player)]
		var queue: Array = town_queue.get(selected_building, [])
		if info.has("trains"):
			if info.get("school", false):
				text += "\nWorkers inside: %d   (waiting for training: %d)" % [int(students.get(selected_building, 0)), idle_students(selected_building)]
				if int(students.get(selected_building, 0)) == 0:
					text += "\nSelect workers and right-click here to send them in."
				elif queue.is_empty():
					text += "\nPick Engineer (E) to train one."
			if queue.is_empty():
				text += "" if info.get("school", false) else "\nNothing queued"
			else:
				var e: Dictionary = queue[0]
				text += "\nTraining %s  %d%%   (%d in queue)" % [UNITS[e.kind].name, roundi(e.progress / UNITS[e.kind].build_time * 100.0), queue.size()]
				if not info.get("school", false) and workers_alive(data.player) >= pop_cap(data.player):
					text += "\nPaused: build a house to make room"
		if info.get("terminal", false):
			if outage_left(selected_building) > 0.0:
				text += "\nKnocked out by an EMP: back in %d s" % ceili(outage_left(selected_building))
			elif terminal_works(selected_building):
				text += "\nThe computer is running. Hacking tools:\n" + tools_text()
			else:
				text += "\nNo power: connect it to a solar panel or a charged\nenergy station to use the command prompt."
		if panel_prompt != null:
			panel_prompt.disabled = not terminal_works(selected_building)
		panel_detail.text = text  # keep the queue in view; button help shows in the mouse tooltip
		for unit_kind in panel_train_buttons:
			var button: Button = panel_train_buttons[unit_kind]
			button.disabled = not can_afford(data.player, UNITS[unit_kind].cost_res) \
				or (idle_students(selected_building) <= 0 if info.get("school", false) else pop_used(data.player) >= pop_cap(data.player))
		if panel_cancel != null:
			panel_cancel.disabled = queue.is_empty() and int(students.get(selected_building, 0)) == 0


# --- combat -------------------------------------------------------------------

# Whatever can be shot under the cursor: a unit first, then a building.
func target_at(point: Vector2):
	var unit := unit_near(point, true, 0.0)
	if unit != null:
		return unit
	for lift in [0.0, 16.0, 32.0, 48.0]:  # buildings are tall, so look "up" the sprite
		var cell := world_to_cell(point + Vector2(0, lift))
		if occupied.has(cell):
			if building_hp[occupied[cell]].player != 0:
				return occupied[cell]
			break
	unit = unit_near(point, true, CLICK_SLACK)   # a near miss
	if unit != null:
		return unit
	return bridges.at(world_to_cell(point))


func target_valid(t) -> bool:
	if not is_instance_valid(t):
		return false
	if t is Unit:
		return not t.dead
	return building_hp.has(t)


# Which player owns a unit or building (-1 if it is neither).
func target_player(t) -> int:
	if t is Unit:
		return t.player
	return building_hp[t].player if building_hp.has(t) else -1


func target_pos(t) -> Vector2:
	return t.node.position if t is Unit else t.position


func aim_point(t) -> Vector2:
	if t is Unit:
		return t.node.position + Vector2(0, -38 if t.info.get("flies", false) else -18)
	return t.position + Vector2(0, -building_hp[t].aim)


func update_attack(unit: Unit, delta: float) -> void:
	unit.cooldown -= delta
	if unit.target == null:
		return
	if not target_valid(unit.target):
		unit.target = null
		return
	var tpos := target_pos(unit.target)
	var bridge: bool = not unit.target is Unit and is_bridge(building_hp[unit.target].kind)
	if bridge:
		tpos = bridges.closest_spot(unit.target, unit.node.position)
	var offset := tpos - unit.node.position
	offset.y *= 2.0  # undo the isometric squash
	if offset.length() <= unit.info.range:
		unit.path.clear()
		var heading := tpos - unit.node.position
		if unit.turret != null:
			pass  # only the turret turns, see update_turret
		elif unit.info.get("walks", false):
			unit.body.frame_coords.y = direction_row(heading)
		elif absf(heading.x) > 1.0:
			unit.body.flip_h = heading.x < 0
		if unit.cooldown <= 0.0 and unit.turret_aligned:
			unit.cooldown = unit.info.cooldown
			fire(unit)
			if bridge:
				projectiles[-1].spot = tpos + Vector2(0, -Bridges.DECK_HEIGHT)
	else:
		unit.repath -= delta
		if unit.path.is_empty() or unit.repath <= 0.0:
			unit.repath = 0.5
			approach(unit, tpos)


# Walk (or fly) to somewhere within range of the target.
func approach(unit: Unit, tpos: Vector2) -> void:
	var stand: float = unit.info.range * 0.85
	var away := unit.node.position - tpos
	away.y *= 2.0
	if unit.info.get("flies", false):
		var spot := away.normalized() * stand
		spot.y /= 2.0
		unit.path = [tpos + spot]
		return
	var centre := world_to_cell(tpos)
	var best := Vector2i.ZERO
	var best_dist := INF
	for dx in range(-8, 9):
		for dy in range(-8, 9):
			var c := centre + Vector2i(dx, dy)
			if not in_map(c) or grid.is_point_solid(c):
				continue
			var w := cell_to_world(Vector2(c))
			var off := w - tpos
			off.y *= 2.0
			if off.length() > stand:
				continue
			var d := w.distance_squared_to(unit.node.position)
			if d < best_dist:
				best_dist = d
				best = c
	if best_dist < INF:
		order_move(unit, best)


# Swing the turret towards the target (or back in line with the hull) a little each frame.
func update_turret(unit: Unit, delta: float) -> void:
	if unit.turret == null:
		return
	var desired := unit.body.frame * 2.0
	if unit.target != null and target_valid(unit.target):
		var to_target := target_pos(unit.target) - unit.node.position
		desired = atan2(to_target.x, to_target.y * 2.0) / (PI / 8.0)
	var diff := wrapf(desired - unit.turret_angle + 8.0, 0.0, 16.0) - 8.0
	var step := clampf(diff, -unit.info.turn_speed * delta, unit.info.turn_speed * delta)
	unit.turret_angle = wrapf(unit.turret_angle + step, 0.0, 16.0)
	unit.turret.frame = posmod(roundi(unit.turret_angle), 16)
	unit.turret_aligned = absf(diff - step) < 0.6  # close enough to the aim to fire


func fire(unit: Unit) -> void:
	var flies: bool = unit.info.get("flies", false)
	var muzzle := Vector2(0, -38 if flies else -20)
	if unit.turret != null:
		muzzle = unit.info.muzzles[unit.turret.frame]  # the tip of the cannon
	projectiles.append({
		"pos": unit.node.position + muzzle,
		"target": unit.target,
		"damage": float(unit.info.damage),
		"color": Color("ff2020"),
		"size": 3.0 if unit.info.damage >= 20 else 2.0,  # thickness
		"dir": Vector2.RIGHT,
	})


func update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[i]
		if not target_valid(shot.target):
			projectiles.remove_at(i)
			continue
		var aim: Vector2 = shot.get("spot", aim_point(shot.target))
		if shot.pos.distance_to(aim) > 0.5:
			shot.dir = (aim - shot.pos).normalized()
		shot.pos = shot.pos.move_toward(aim, PROJECTILE_SPEED * delta)
		if shot.pos.distance_to(aim) < 2.0:
			projectiles.remove_at(i)
			hit(shot.target, shot.damage)


func hit(t, amount: float) -> void:
	if alarm_timer <= 0.0 and starts.size() > 1 and target_player(t) == 0:
		alarm_timer = 12.0
		show_notice("You are under attack!")
	if t is Unit:
		t.hp = maxf(0.0, t.hp - amount)
		t.bar.ratio = t.hp / t.max_hp
		if t.hp <= 0.0:
			kill_unit(t)
		else:
			flash(t.body)
	else:
		var data: Dictionary = building_hp[t]
		data.hp = maxf(0.0, data.hp - amount)
		data.bar.ratio = data.hp / data.max
		if data.hp <= 0.0:
			destroy_building(t, true)
		else:
			flash(t)


func flash(node: Node2D) -> void:
	node.modulate = Color(1.0, 0.45, 0.45)
	create_tween().tween_property(node, "modulate", Color.WHITE, 0.15)


func fade_out(node: Node2D) -> void:
	var tween := create_tween()
	tween.tween_property(node, "modulate:a", 0.0, 0.6)
	tween.tween_callback(node.queue_free)


func kill_unit(unit: Unit) -> void:
	unit.dead = true
	if battery.erase(unit):
		power_dirty = true
	unit.path.clear()
	units.erase(unit)
	selection.erase(unit)
	explode(aim_point(unit), 0.7)
	unit.node.visible = false
	unit.node.queue_free()


func destroy_building(building: Sprite2D, fade: bool) -> void:
	if fade:
		explode(aim_point(building), 1.5)
	else:   # removed on purpose: get half the cost back
		var bdata: Dictionary = building_hp.get(building, {})
		if not bdata.is_empty() and bdata.player < stock.size():
			refund(bdata.player, bdata.get("cost", cost_of(bdata.kind)), 0.5)
			if is_school(building):   # training that was paid for but not finished
				for entry in town_queue.get(building, []):
					refund(bdata.player, UNITS[entry.kind].cost_res, 1.0)
	if building_hp.has(building) and is_bridge(building_hp[building].kind):
		bridges.remove(building)
	building_cells.erase(building)
	town_queue.erase(building)
	if selected_building == building:
		selected_building = null
	for c in occupied.keys():
		if occupied[c] == building:
			occupied.erase(c)
			grid.set_point_solid(c, false)
	if is_school(building):   # everyone inside gets out, unless their side has just lost
		var side: int = building_hp[building].player
		if side >= defeated.size() or not defeated[side]:
			_let_out(building, int(students.get(building, 0)))
		students.erase(building)
	building_hp.erase(building)
	logic.removed(building)
	battery.erase(building)
	shop_queue.erase(building)
	if menu_shop == building:
		close_shop_menu()
	if fade:
		# let the blast cover it, then remove it a moment later
		building.get_tree().create_timer(0.12).timeout.connect(building.queue_free)
	else:
		building.queue_free()
	refresh_cables()


# Particle explosion at a world position. size 1.0 is a medium blast.
func explode(pos: Vector2, size: float = 1.0) -> void:
	# fireball: orange/yellow puffs that grow, then fade to dark smoke
	var fire_colors := Gradient.new()
	fire_colors.colors = PackedColorArray([Color("fff2a0"), Color("ff8a1f"), Color("5a2a18", 0.7), Color("2a2a2a", 0.0)])
	fire_colors.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	var fire := _make_burst(pos, int(44 * size), 0.7, 30.0 * size, 90.0 * size, 5.0 * size, fire_colors)
	fire.gravity = Vector2(0, -25)   # hot gas drifts upward
	# sparks: small bright bits that fly further and fall
	var spark_colors := Gradient.new()
	spark_colors.colors = PackedColorArray([Color("ffffff"), Color("ffc040"), Color("ff6010", 0.0)])
	spark_colors.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var sparks := _make_burst(pos, int(28 * size), 0.8, 70.0 * size, 160.0 * size, 1.8, spark_colors)
	sparks.gravity = Vector2(0, 220)


func _make_burst(pos: Vector2, count: int, life: float, v_min: float, v_max: float, scale: float, colors: Gradient) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0          # all particles at once = a burst
	p.amount = count
	p.lifetime = life
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.damping_min = 40.0
	p.damping_max = 80.0
	p.scale_amount_min = scale * 0.6
	p.scale_amount_max = scale
	p.color_ramp = colors
	fx_layer.add_child(p)
	p.finished.connect(p.queue_free)
	return p


func _draw_projectiles() -> void:
	for shot in projectiles:
		# a short red bar pointing the way it is travelling, with a bright core
		var length: float = 14.0 if shot.size > 2.0 else 10.0
		var thick: float = shot.size
		fx_layer.draw_set_transform(shot.pos, shot.dir.angle(), Vector2.ONE)
		fx_layer.draw_rect(Rect2(-length / 2.0, -thick / 2.0, length, thick), shot.color)
		fx_layer.draw_rect(Rect2(-length / 2.0 + 1.0, -0.5, length - 2.0, 1.0), Color("ffb0b0"))
	fx_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_order_marks()


# The area of the screen a unit takes up, for clicking and box selecting.
func unit_rect(unit: Unit) -> Rect2:
	var top := 58.0 if unit.info.get("flies", false) else 40.0
	var bottom := -20.0 if unit.info.get("flies", false) else 6.0
	return Rect2(unit.node.position + Vector2(-20, -top), Vector2(40, top + bottom))


func unit_at(point: Vector2) -> Unit:
	# drones are drawn on top, so look at the newest units first
	for i in range(units.size() - 1, -1, -1):
		if unit_rect(units[i]).has_point(point):
			return units[i]
	return null


# The closest unit within "slack" screen pixels of a point: an enemy, or one of yours. Zooming out does not make it harder.
func unit_near(point: Vector2, enemy: bool, slack: float) -> Unit:
	var best: Unit = null
	var best_d := slack / camera.zoom.x + 0.01
	for i in range(units.size() - 1, -1, -1):
		if (units[i].player != 0) != enemy:
			continue
		var rect := unit_rect(units[i])
		var d := point.distance_to(point.clamp(rect.position, rect.end))
		if d < best_d:
			best_d = d
			best = units[i]
	return best


# --- EMP ----------------------------------------------------------------------

func arm_bomb(cell: Vector2i) -> void:
	var sprite := _make_sprite(load("res://assets/buildings/emp_bomb_64.png"), Vector2(32, 53))
	sprite.position = cell_to_world(Vector2(cell))
	object_layer.add_child(sprite)
	bombs.append({"sprite": sprite, "time": FUSE_TIME, "level": emp_level})


func _explode(at: Vector2, level: int) -> void:
	_knock_out(at, EMP_LEVELS[level])
	var count: int = EMP_LEVELS[level].rings
	var rings: Array[Sprite2D] = []
	for i in count:
		var ring := _make_sprite(load("res://assets/effects/emp_wave_%d.png" % (i + 1)), Vector2(128, 64))
		ring.position = at
		ring.visible = false
		wave_layer.add_child(ring)
		rings.append(ring)
	blasts.append({"time": 0.0, "count": count, "rings": rings})


# Robots freeze and the power goes out, whoever owns them. People do not notice a thing.
func _knock_out(at: Vector2, level: Dictionary) -> void:
	for unit in units:
		if not unit.info.get("builder", false) and _iso_distance(unit.node.position, at) <= level.range:
			unit.stunned = maxf(unit.stunned, clock + level.stun)
			unit.node.modulate = STUNNED_COLOR
	for group in [cables.keys(), occupied.keys(), logic.boards.keys()]:
		for cell in group:
			if _iso_distance(cell_to_world(Vector2(cell)), at) > level.range:
				continue
			for c in building_cells[occupied[cell]] if occupied.has(cell) else [cell]:   # a building goes out as a whole
				outages[c] = maxf(outages.get(c, 0.0), clock + level.outage)
	power_dirty = true


# Distance along the ground: the isometric view squashes it to half in y.
func _iso_distance(a: Vector2, b: Vector2) -> float:
	return Vector2(a.x - b.x, (a.y - b.y) * 2.0).length()


# Seconds until a building works again after an EMP (0 = it is fine).
func outage_left(b: Sprite2D) -> float:
	var left := 0.0
	for c in building_cells.get(b, []):
		left = maxf(left, outages.get(c, 0.0) - clock)
	return left


# Little sparks on everything an EMP switched off.
func _draw_sparks() -> void:
	var spots: Array[Vector2] = []
	for unit in units:
		if unit.stunned > clock:
			spots.append(aim_point(unit))
	for b in building_hp:
		if _uses_power(building_hp[b].kind) and outage_left(b) > 0.0:
			spots.append(aim_point(b))
	for cell in outages:
		if cables.has(cell):
			spots.append(cell_to_world(Vector2(cell)))
	var beat := int(clock * 10.0)
	for i in spots.size():
		if (beat + i * 7) % 5 > 1:
			continue   # they flicker
		var at := spots[i] + Vector2((beat * 13 + i * 29) % 21 - 10, (beat * 17 + i * 11) % 13 - 6)
		fx_layer.draw_polyline(PackedVector2Array([at + Vector2(-5, -4), at + Vector2(1, -1), at + Vector2(-2, 1), at + Vector2(5, 5)]), Color("8fe9ff"), 1.5)


func _uses_power(kind: String) -> bool:
	var info: Dictionary = BUILDINGS[kind]
	return info.has("load") or info.has("gen") or info.has("battery_wh")


func _update_emp(delta: float) -> void:
	for cell in outages.keys():
		if clock >= outages[cell]:
			outages.erase(cell)
			power_dirty = true
	for i in range(bombs.size() - 1, -1, -1):
		bombs[i].time -= delta
		if bombs[i].time <= 0.0:
			_explode(bombs[i].sprite.position, bombs[i].level)
			bombs[i].sprite.queue_free()
			bombs.remove_at(i)
	for i in range(blasts.size() - 1, -1, -1):
		var blast := blasts[i]
		blast.time += delta
		var step := int(blast.time / RING_TIME)
		for k in blast.count:
			var ring: Sprite2D = blast.rings[k]
			var alpha := 0.0
			if step < blast.count:
				alpha = 1.0 if k == step else (0.45 if k == step - 1 else 0.0)
			elif k == blast.count - 1:
				alpha = 0.55 if step == blast.count else 0.25
			ring.visible = alpha > 0.0
			ring.modulate.a = alpha
		if step > blast.count + 1:
			for ring in blast.rings:
				ring.queue_free()
			blasts.remove_at(i)


# --- input and drawing --------------------------------------------------------

func set_mode(new_mode: String) -> void:
	mode = new_mode
	board_start = NO_CELL
	dragging = false
	ghost.visible = false
	ghost.frame = 0
	ghost.hframes = BUILDINGS.get(mode, {}).get("frames", 1)
	if mode in Logic.GATES:
		ghost.frame = logic.facing
	if mode == "cable":
		ghost.texture = load("res://assets/cables/cable_NE_SW.png")
		ghost.offset = -CABLE_ANCHOR
	elif mode == "emp":
		ghost.texture = load("res://assets/buildings/emp_bomb_64.png")
		ghost.offset = Vector2(-32, -53)
	elif BUILDINGS.has(mode) and not is_bridge(mode):
		ghost.texture = load(BUILDINGS[mode].get("whole", BUILDINGS[mode].texture))
		ghost.offset = -BUILDINGS[mode].anchor
	_update_help()


# Explains what a click does while you are placing or removing something.
func _update_help() -> void:
	var text := ""
	if mode == "remove":
		text = "Remove: click a building or cable. Hold to wipe away empty circuit board. Half the cost comes back"
	elif mode == "emp":
		text = "Placing: EMP bomb, level %d (U switches)" % emp_level
	elif is_bridge(mode):
		text = "Placing: %s. Point at a river" % BUILD_NAMES[mode]
	elif mode == "cable":
		text = "Placing: Cable. Drag to lay a line"
	elif mode == "wire":
		text = "Placing: Signal wire. Drag to lay a line"
	elif mode == "board":
		text = "Placing: Circuit board. Drag out a rectangle, then connect one power cable to its edge"
	elif mode == "cross":
		text = "Placing: Wire crossing. Two wires pass without touching"
	elif mode in Logic.GATES:
		text = "Placing: " + BUILD_NAMES[mode] + ". The signal leaves at the arrow (R turns it)"
	elif mode != "select":
		text = "Placing: %s" % BUILD_NAMES[mode]
	hud.show_hint(text + "     (Esc or right click: stop)" if text != "" else "")


# Esc is handled here, or a help popup that happens to be showing would swallow it.
func _input(event: InputEvent) -> void:
	if not game_started or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if shop_menu.visible:
		close_shop_menu()
	elif mode == "select":
		open_pause_menu()
	else:
		set_mode("select")   # stop placing


func _unhandled_input(event: InputEvent) -> void:
	if not game_started:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				_hotkey_build(posmod(event.physical_keycode - KEY_1, 10))
			KEY_R:
				if mode in Logic.GATES:   # turn the gate
					logic.facing = (logic.facing + 1) % 4
					ghost.frame = logic.facing
			KEY_H:
				if selected_building != null:
					queue_town_unit("human")
			KEY_E:
				if selected_building != null:
					queue_town_unit("engineer")
			KEY_X: set_mode("remove")
			KEY_U:
				emp_level = 3 - emp_level  # toggles 1 and 2
				panel_key = ""   # the EMP button shows the new cost
				_update_help()
	elif event is InputEventMouseButton:
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP: _zoom(1)
				MOUSE_BUTTON_WHEEL_DOWN: _zoom(-1)
				MOUSE_BUTTON_LEFT: _left_press(get_global_mouse_position())
				MOUSE_BUTTON_RIGHT: _right_click(get_global_mouse_position())
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_left_release(get_global_mouse_position())
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			camera.position -= event.relative / camera.zoom
		elif event.button_mask & MOUSE_BUTTON_MASK_LEFT and mode in ["cable", "wire"]:
			var cell := world_to_cell(get_global_mouse_position())
			drag_cable(last_cable_cell, cell)
			last_cable_cell = cell
		elif event.button_mask & MOUSE_BUTTON_MASK_LEFT and mode == "remove":   # wipes away board, but never what stands on it
			var cell := world_to_cell(get_global_mouse_position())
			if logic.boards.has(cell) and not occupied.has(cell) and not logic.wires.has(cell):
				remove_at(cell)


func _zoom(step: int) -> void:
	var at := 0   # the level closest to the zoom right now
	for i in ZOOMS.size():
		if absf(ZOOMS[i] - camera.zoom.x) < absf(ZOOMS[at] - camera.zoom.x):
			at = i
	var z: float = ZOOMS[clampi(at + step, 0, ZOOMS.size() - 1)]
	camera.zoom = Vector2(z, z)


func _left_click(point: Vector2) -> void:
	if is_bridge(mode):
		place(mode, world_to_cell(point))
	elif BUILDINGS.has(mode):
		place(mode, build_cell(point, BUILDINGS[mode].size))
	elif mode == "emp":
		place("emp", world_to_cell(point))
	elif mode == "board":
		board_start = world_to_cell(point)   # placed when you let go
	elif mode == "cross":
		place("cross", world_to_cell(point))
	elif mode in ["cable", "wire"]:
		last_cable_cell = world_to_cell(point)
		place(mode, last_cable_cell)
	elif mode == "remove":
		remove_at(world_to_cell(point))


# Left button: build in the build modes, otherwise start a click or a drag-box.
func _left_press(point: Vector2) -> void:
	if mode == "select":
		dragging = true
		drag_start = point
		drag_start_screen = get_viewport().get_mouse_position()
	else:
		_left_click(point)


func is_box_drag() -> bool:
	return get_viewport().get_mouse_position().distance_to(drag_start_screen) > 6.0


func _left_release(point: Vector2) -> void:
	if board_start != NO_CELL:
		place_board(board_start, world_to_cell(point))
		board_start = NO_CELL
		return
	if not dragging:
		return
	var box_drag := is_box_drag()
	dragging = false
	var add := Input.is_key_pressed(KEY_SHIFT)
	close_shop_menu()
	selected_building = null
	if box_drag:
		var box := Rect2(drag_start, point - drag_start).abs()
		if not add:
			selection.clear()
		for unit in units:
			if unit.player == 0 and unit_rect(unit).intersects(box) and not selection.has(unit):
				selection.append(unit)
		return
	var clicked := unit_at(point)
	if clicked != null and clicked.player != 0:
		clicked = null   # you can only select your own units
	if clicked == null:
		clicked = unit_near(point, false, 0.0)   # yours, with an enemy in front of it
	if clicked == null and building_at(point) == null:
		clicked = unit_near(point, false, CLICK_SLACK / 2.0)
	if clicked == null:
		var shop := shop_at(point)
		if shop != null:
			selection.clear()
			open_shop_menu(shop)
			return
		var own := building_at(point)
		if own != null and building_hp[own].player == 0 and building_hp[own].kind == "switch":
			logic.toggle(own)
			logic.clicked = true
			return
		if own != null and building_hp[own].player == 0 and (BUILDINGS[building_hp[own].kind].get("dropoff", false) or BUILDINGS[building_hp[own].kind].has("trains") or BUILDINGS[building_hp[own].kind].get("terminal", false)):
			selection.clear()
			selected_building = own
			return
		if not add:
			selection.clear()
	elif add and selection.has(clicked):
		selection.erase(clicked)
	elif add:
		selection.append(clicked)
	else:
		selection = [clicked]


# Right button: tell the selected units where to go, or what to shoot.
func _right_click(point: Vector2) -> void:
	if mode != "select":
		set_mode("select")
		return
	if selection.is_empty():
		return
	for unit in selection:   # your orders replace whatever it was defending
		unit.guard = ""
		unit.auto_target = null
	# an enemy right under the cursor comes before the tree or building behind it
	var enemy := unit_near(point, true, 0.0)
	if enemy != null and _order_attack(enemy):
		return
	var site = site_at(point)
	var builders := selected_workers()
	if site != null and not builders.is_empty():
		builders = builders.filter(func(u: Unit) -> bool: return can_build(u, site.kind))
		if builders.is_empty():
			show_notice(NEEDS_ENGINEER % BUILD_NAMES[site.kind])
			return
	if site != null and not builders.is_empty():
		var building := false
		for unit in builders:
			resume_build(unit, site)
			building = building or unit.gather_state != ""
		if building:
			mark_order(site.sprite.position, 32.0 * site.size, MARK_GATHER)
		else:
			show_notice("Workers can't reach that building site")
		return
	var spot := deposit_cell_at(point)
	if spot != NO_CELL:
		var sent := false
		var going := false
		for unit in selection:
			if unit.info.get("gatherer", false):
				order_gather(unit, spot)
				sent = true
				going = going or unit.gather_state != ""
		if going:
			mark_order(cell_to_world(Vector2(spot)), 22.0, MARK_GATHER)
		if sent:
			return
	var depot := building_at(point)
	if depot != null and building_hp[depot].player == 0 and BUILDINGS[building_hp[depot].kind].get("dropoff", false):
		var dropped := false
		for unit in selection:
			if unit.carry > 0.0 and _accepts(building_hp[depot].kind, unit.carry_kind):
				order_dropoff(unit, depot)
				dropped = true
		if dropped:
			mark_order(depot.position, 32.0 * BUILDINGS[building_hp[depot].kind].size, MARK_GATHER)
			return
	if depot != null and building_hp[depot].player == 0 and is_school(depot):
		var pupils := selection.filter(func(u: Unit) -> bool: return u.info.get("gatherer", false) and not u.info.get("engineer", false))
		if not pupils.is_empty():
			var walking := false
			for unit in pupils:
				order_enter(unit, depot)
				walking = walking or unit.gather_state != ""
			if walking:
				mark_order(depot.position, 32.0 * BUILDINGS.university.size, MARK_GATHER)
			else:
				show_notice("Workers can't reach the university")
			return
	var victim = target_at(point)
	# no friendly fire: a click on your own side is just a move order
	if victim != null and target_player(victim) != selection[0].player:
		_order_attack(victim)
		return
	# several units get their own spot, so they do not all pile onto one cell
	var order: Array[Unit] = selection.duplicate()
	order.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.node.position.distance_to(point) < b.node.position.distance_to(point))
	var spots := spread_cells(world_to_cell(point), order.size())
	var moving := false
	for i in order.size():
		order[i].target = null
		order[i].gather_state = ""
		if not spots.is_empty() and order_move(order[i], spots[mini(i, spots.size() - 1)]):
			moving = true
	if moving:
		mark_order(point, 14.0, MARK_MOVE)


# Everyone selected who can shoot goes for the victim. False if nobody can.
func _order_attack(victim) -> bool:
	var aimed := false
	for unit in selection:
		if unit != victim and unit.info.damage > 0:
			unit.gather_state = ""
			unit.target = victim
			unit.repath = 0.0
			aimed = true
	if aimed:
		if victim is Unit:
			mark_order(victim.node.position, 20.0, MARK_ATTACK, victim)
		else:
			mark_order(victim.position, 32.0 * BUILDINGS[building_hp[victim].kind].size, MARK_ATTACK)
	return aimed


# A ring that closes in on whatever was ordered. "follow" keeps it on a moving unit.
func mark_order(pos: Vector2, radius: float, color: Color, follow: Unit = null) -> void:
	order_marks.append({"pos": pos, "follow": follow, "radius": radius, "color": color, "age": 0.0})


func update_order_marks(delta: float) -> void:
	for i in range(order_marks.size() - 1, -1, -1):
		var mark := order_marks[i]
		mark.age += delta
		if mark.follow != null and not mark.follow.dead:
			mark.pos = mark.follow.node.position
		if mark.age >= MARK_TIME:
			order_marks.remove_at(i)


func _draw_order_marks() -> void:
	for mark in order_marks:
		var t: float = mark.age / MARK_TIME
		var radius: float = mark.radius * (1.0 + maxf(0.0, 1.0 - t * 2.5))   # shrinks onto the spot, then holds
		var color: Color = mark.color
		color.a = clampf((1.0 - t) * 2.0, 0.0, 1.0)   # fades out in the second half
		var ring := PackedVector2Array()
		for i in 25:
			var angle := TAU * i / 24.0
			ring.append(mark.pos + Vector2(cos(angle), sin(angle) * 0.5) * radius)
		fx_layer.draw_polyline(ring, Color(0, 0, 0, color.a * 0.7), 3.5)
		fx_layer.draw_polyline(ring, color, 1.5)


# The cell itself and then rings of free cells around it.
func spread_cells(centre: Vector2i, count: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var radius := 0
	while cells.size() < count and radius < 12:
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var c := centre + Vector2i(dx, dy)
				if in_map(c) and not grid.is_point_solid(c):
					cells.append(c)
		radius += 1
	return cells


func _process(delta: float) -> void:
	if not game_started:
		return
	var pan := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		pan.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		pan.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		pan.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		pan.y += 1
	camera.position += pan * PAN_SPEED * Settings.scroll_speed * delta / camera.zoom.x
	clamp_camera()
	minimap.queue_redraw()
	mini_timer -= delta
	if mini_timer <= 0.0:
		mini_timer = 1.0
		mini_things.queue_redraw()
	if power_dirty:
		recompute_power()
	tick_power(delta)
	tick_chargers(delta)
	tick_foundries(delta)
	tick_farms(delta)
	update_production(delta)
	tick_universities()
	update_town_production(delta)
	update_command_panel(delta)
	update_hud(delta)
	if sandbox.is_empty() and (BUILDINGS.has(mode) or mode in ["cable", "wire", "cross", "board", "emp"]) and not (has_worker_selected() and has_builder_for(mode)):
		set_mode("select")   # no worker, no building

	clock += delta
	if demo != null:
		demo.tick()
	elif starts.size() > 1:
		alarm_timer -= delta
		for ai in enemies:
			ai.tick(delta)
		watch_timer -= delta
		if watch_timer <= 0.0:
			watch_timer = 0.4
			tick_auto_target()
			check_defeats()
	for i in units.size():
		var unit := units[i]
		if unit.stunned > clock:
			continue
		if unit.stunned > 0.0:   # just woke up
			unit.stunned = 0.0
			unit.node.modulate = Color.WHITE
		if unit.dizzy > 0.0:
			_go_in_circles(unit, delta)
			continue
		update_turret(unit, delta)
		update_attack(unit, delta)
		if unit.gather_state == "bgo" or unit.gather_state == "build":
			update_build(unit, delta)
		elif unit.gather_state != "":
			update_gather(unit, delta)
		_animate_work(unit)   # first, so the walk sheet is back before move_unit writes walk frames
		move_unit(unit, delta)
		var lift: float = 0.0 if unit.info.get("flies", false) else bridges.lift_at(unit.node.position)
		if lift != unit.lift:
			for part in unit.node.get_children():
				part.position.y -= lift - unit.lift
			unit.lift = lift
		_animate_work(unit)
		if unit.info.has("battery_wh"):
			var dock := world_to_cell(unit.node.position) if unit.path.is_empty() else NO_CELL
			if dock != unit.dock:
				unit.dock = dock
				power_dirty = true
		if unit.info.get("flies", false):
			unit.body.position.y = roundf(sin(clock * 3.0 + i) * DRONE_HEIGHT)

	logic.tick(delta)
	update_projectiles(delta)
	update_order_marks(delta)
	fx_layer.queue_redraw()

	_update_emp(delta)

	_update_ghost()
	overlay.queue_redraw()


func _update_ghost() -> void:
	bridge_plan = {}
	if is_bridge(mode):   # drawn as marked tiles, see _draw_overlay
		bridge_plan = bridges.plan(world_to_cell(get_global_mouse_position()))
		return
	if mode != "cable" and mode != "emp" and not BUILDINGS.has(mode):
		return
	var size: int = BUILDINGS[mode].size if BUILDINGS.has(mode) else 1
	var cell := build_cell(get_global_mouse_position(), size)
	var shift := (size - 1) / 2.0
	ghost.position = cell_to_world(Vector2(cell) + Vector2(shift, shift))
	ghost.modulate = Color(1, 1, 1, 0.6) if can_place(mode, cell) and can_afford(0, cost_of(mode)) else Color(1, 0.3, 0.3, 0.6)
	ghost.visible = true


func _diamond(center: Vector2) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(0, -16), center + Vector2(32, 0),
		center + Vector2(0, 16), center + Vector2(-32, 0)])


# The world-space rectangle that holds the whole map.
func map_bounds() -> Rect2:
	var lo := MAP_MIN
	var hi := MAP_MIN + MAP_SIZE - 1
	var left := cell_to_world(Vector2(lo, hi))
	var right := cell_to_world(Vector2(hi, lo))
	var bottom := cell_to_world(Vector2(lo, lo))
	var top := cell_to_world(Vector2(hi, hi))
	return Rect2(left.x, top.y, right.x - left.x, bottom.y - top.y)


func clamp_camera() -> void:
	var b := map_bounds()
	camera.position = camera.position.clamp(b.position, b.end)


func world_to_mini(point: Vector2) -> Vector2:
	var b := map_bounds()
	return (point - b.position) / b.size * minimap.size


func mini_to_world(point: Vector2) -> Vector2:
	var b := map_bounds()
	return b.position + point / minimap.size * b.size


func _minimap_input(event: InputEvent) -> void:
	var pressed: bool = event is InputEventMouseButton and event.pressed \
		and event.button_index == MOUSE_BUTTON_LEFT
	var dragging: bool = event is InputEventMouseMotion \
		and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if pressed or dragging:
		camera.position = mini_to_world(event.position)
		clamp_camera()


# Drawing everything every frame made the game slow, so the parts that hardly change are layers of their own.
func _minimap_layer(draw: Callable) -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.show_behind_parent = true
	layer.draw.connect(draw)
	minimap.add_child(layer)
	return layer


# Many four-sided shapes in one go, which is far quicker than one at a time.
# points has 4 corners per shape, colors one colour per shape.
func _draw_shapes(item: CanvasItem, points: PackedVector2Array, colors: PackedColorArray) -> void:
	if colors.is_empty():
		return
	var corner_colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in colors.size():
		for k in 4:
			corner_colors.append(colors[i])
		for k in [0, 1, 2, 0, 2, 3]:
			indices.append(i * 4 + k)
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), indices, points, corner_colors)


func _draw_mini_land() -> void:
	mini_land.draw_rect(Rect2(Vector2.ZERO, minimap.size), Color(0.05, 0.07, 0.1, 0.94))
	var lo := MAP_MIN
	var hi := MAP_MIN + MAP_SIZE - 1
	var corners := PackedVector2Array()
	for c in [Vector2(lo, lo), Vector2(hi, lo), Vector2(hi, hi), Vector2(lo, hi)]:
		corners.append(world_to_mini(cell_to_world(c)))
	mini_land.draw_colored_polygon(corners, BIOMES.meadow.mini)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for a in range(MAP_MIN, MAP_MIN + MAP_SIZE, 4):   # coarse blocks of 4x4 cells are enough for the minimap
		for b in range(MAP_MIN, MAP_MIN + MAP_SIZE, 4):
			var biome := biome_at(Vector2i(a + 2, b + 2))
			if water_depth.has(Vector2i(a + 2, b + 2)):
				colors.append(DEPOSITS.water.color)
			elif biome == "meadow":
				continue
			else:
				colors.append(BIOMES[biome].mini)
			for c in [Vector2(a - 0.5, b - 0.5), Vector2(a + 3.5, b - 0.5), Vector2(a + 3.5, b + 3.5), Vector2(a - 0.5, b + 3.5)]:
				points.append(world_to_mini(cell_to_world(c)))
	_draw_shapes(mini_land, points, colors)


func _draw_mini_things() -> void:
	for cell in cables:
		mini_things.draw_rect(Rect2(world_to_mini(cell_to_world(Vector2(cell))) - Vector2(1, 0.5), Vector2(2, 1)), Color("c9a227"))
	for cell in bridges.cells:
		mini_things.draw_rect(Rect2(world_to_mini(cell_to_world(Vector2(cell))) - Vector2(1.5, 1), Vector2(3, 2)), Color("c98a4b"))
	for cell in occupied:
		var owner: int = building_hp[occupied[cell]].player
		mini_things.draw_rect(Rect2(world_to_mini(cell_to_world(Vector2(cell))) - Vector2(1.5, 1), Vector2(3, 2)), Color("d8d8d8") if owner == 0 else PLAYER_COLORS[owner])
	for cell in deposits:
		if deposits[cell].kind != "water":
			mini_things.draw_rect(Rect2(world_to_mini(cell_to_world(Vector2(cell))) - Vector2(1, 0.5), Vector2(2, 1)), DEPOSITS[deposits[cell].kind].color)


# The part that moves: units and the box that shows where you are looking.
func _draw_minimap() -> void:
	for unit in units:
		var color: Color = Color.WHITE if selection.has(unit) else PLAYER_COLORS[unit.player]
		minimap.draw_circle(world_to_mini(unit.node.position), 2.0, color)
	var view := Rect2(camera.position - get_viewport_rect().size / camera.zoom / 2.0, get_viewport_rect().size / camera.zoom)
	var corner := world_to_mini(view.position)
	minimap.draw_rect(Rect2(corner, view.size / map_bounds().size * minimap.size), Color.WHITE, false, 1.0)
	minimap.draw_rect(Rect2(Vector2.ZERO, minimap.size), Style.EDGE, false, 2.0)


func _next_to_water(cell: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if water_depth.has(cell + Vector2i(dx, dy)):
				return true
	return false


func _draw_ground(ground: Node2D) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for a in range(MAP_MIN, MAP_MIN + MAP_SIZE):
		for b in range(MAP_MIN, MAP_MIN + MAP_SIZE):
			var here := Vector2i(a, b)
			var shade: Color
			if water_depth.has(here):
				var tones: Array = SHALLOW_COLORS[mini(water_depth[here], SHALLOW_COLORS.size()) - 1]
				shade = tones[posmod(a + b, 2)]
			elif _next_to_water(here):
				shade = SAND_COLORS[posmod(a + b, 2)]
			else:
				var shades: Array = BIOMES[biome_at(here)].ground
				shade = shades[posmod(a + b, 2)]
			points.append_array(_diamond(cell_to_world(Vector2(a, b))))
			colors.append(shade)
	_draw_shapes(ground, points, colors)


func _draw_overlay() -> void:
	if mode in ["wire", "cross"]:
		var here := world_to_cell(get_global_mouse_position())
		overlay.draw_colored_polygon(_diamond(cell_to_world(Vector2(here))), Color(1.0, 0.85, 0.3, 0.45) if can_place(mode, here) else Color(1.0, 0.3, 0.3, 0.45))
	elif mode == "board":
		var here := world_to_cell(get_global_mouse_position())
		var area := Rect2i(here if board_start == NO_CELL else board_start, Vector2i.ZERO).expand(here)
		for x in area.size.x + 1:
			for y in area.size.y + 1:
				var cell := area.position + Vector2i(x, y)
				if not logic.boards.has(cell):
					overlay.draw_colored_polygon(_diamond(cell_to_world(Vector2(cell))), Color(0.2, 1.0, 0.7, 0.45) if can_place("board", cell) else Color(1.0, 0.3, 0.3, 0.45))
	elif mode in ["sensor", "turret"]:
		logic.draw_reach(overlay, mode, ghost.position)
	elif mode == "select":
		var pointed := building_at(get_global_mouse_position())
		if pointed != null and logic.devices.has(pointed):
			logic.draw_reach(overlay, logic.devices[pointed].kind, pointed.position)
	if is_bridge(mode):
		var fits := not bridge_plan.has("error") and can_afford(0, bridges.cost(mode, bridge_plan.length))
		var color := Color(0.5, 1.0, 0.5, 0.45) if fits else Color(1.0, 0.3, 0.3, 0.45)
		for c in bridge_plan.get("cells", [world_to_cell(get_global_mouse_position())]):
			overlay.draw_colored_polygon(_diamond(cell_to_world(Vector2(c))), color)
	for unit in units:   # a little coloured block over a worker who is carrying something
		if unit.carry > 0.5:
			var color: Color = RESOURCES[unit.carry_kind].color
			var top := unit.node.position + Vector2(-4, -unit.info.anchor.y - 12)
			overlay.draw_rect(Rect2(top, Vector2(8, 5)), Color.BLACK)
			overlay.draw_rect(Rect2(top + Vector2(1, 1), Vector2(6.0 * unit.carry / CARRY_MAX, 3)), color)
	if selected_building != null and building_cells.has(selected_building):
		var cells: Array = building_cells[selected_building]
		var lo := Vector2(cells[0])
		var hi := Vector2(cells[0])
		for c in cells:
			lo = lo.min(Vector2(c))
			hi = hi.max(Vector2(c))
		var outline := PackedVector2Array([cell_to_world(lo - Vector2(0.5, 0.5)), cell_to_world(Vector2(hi.x + 0.5, lo.y - 0.5)),
			cell_to_world(hi + Vector2(0.5, 0.5)), cell_to_world(Vector2(lo.x - 0.5, hi.y + 0.5)), cell_to_world(lo - Vector2(0.5, 0.5))])
		overlay.draw_polyline(outline, Color.WHITE, 1.5)
	for unit in units:   # a coloured ring under every unit that is not yours
		if unit.player != 0:
			var ring := PackedVector2Array()
			for i in 25:
				var t := TAU * i / 24.0
				ring.append(unit.node.position + Vector2(cos(t) * 12.0, sin(t) * 6.0 - unit.lift))
			overlay.draw_polyline(ring, PLAYER_COLORS[unit.player], 1.5)
	for unit in selection:
		var ring := PackedVector2Array()
		for i in 25:
			var t := TAU * i / 24.0
			ring.append(unit.node.position + Vector2(cos(t) * 16.0, sin(t) * 8.0 - unit.lift))
		overlay.draw_polyline(ring, Color.WHITE, 1.0)
	if dragging and is_box_drag():
		var box := Rect2(drag_start, get_global_mouse_position() - drag_start).abs()
		overlay.draw_rect(box, Color(1, 1, 1, 0.12))
		overlay.draw_rect(box, Color(1, 1, 1, 0.9), false, 1.0)
