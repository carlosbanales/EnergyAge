# Energy Age

Godot 4.8 project in `game/`. The game loads its sprites from `game/assets/`.

## Download and play

No Godot needed. These are 64-bit (x86_64) builds.

- **Windows:** [EnergyAge-windows.zip](https://github.com/carlosbanales/EnergyAge/releases/latest/download/EnergyAge-windows.zip). Unzip and double-click `EnergyAge.exe`. If SmartScreen warns about an unknown publisher, click "More info", then "Run anyway".
- **Linux:** [EnergyAge-linux.tar.gz](https://github.com/carlosbanales/EnergyAge/releases/latest/download/EnergyAge-linux.tar.gz). Extract with `tar -xzf EnergyAge-linux.tar.gz`, then run `./EnergyAge.x86_64`.

## Layout
- `game/` Godot project
  - `scripts/` all the game code (`main.gd` is the game itself)
  - `assets/{buildings,units,cables,effects,resources}` the only art the game uses
  - `tests/` simulations that play parts of the game without a window
- `art_source/` where the art is made
  - `models/` Blender files
  - `scripts/` Python scripts that build the models and render the sprites
  - `previews/` contact sheets and preview renders
  - `renders/` large reference renders

## Title screen
The game opens on a menu (`title_screen.gd`): single player (pick 1-8 players), multiplayer (not built yet),
demos, settings and quit. With a saved game there is also Continue. Use the mouse, or arrow keys and Enter; Esc goes back.
- Demos (`demos.gd`): smart defense (wire up an automatic turret), adding machine (a 4-bit adder made of 20 gates), robot battle, signal loss (why long cables need a repeater) and the terminal (hack enemy robots from a data center).
- Settings (`settings.gd`): fullscreen, VSync, map scroll speed. Also in the Esc menu. Saved between runs.

## Controls
| Input | Action |
|---|---|
| Click a unit, then click ground (or right-click) | Move |
| Select workers, then 1-9 or the buttons at the bottom | Build: 1 storage depot, 2 house, 3 farm, 4 foundry, 5 solar panel, 6 cable (drag), 7 energy station, 8 data center, 9 repeater, 0 machine shop; charging station, EMP, university, town center and the two bridges are buttons only |
| Right-click an order | A ring confirms it: green move, yellow gather, drop off or build, red attack |
| Right-click an enemy unit or building | Attack it (a near miss, within 32 pixels, counts too: `CLICK_SLACK`). There is no friendly fire: right-clicking your own side just moves there |
| Right-click a tree or water with workers selected | Gather it, carry it to the nearest town center or depot, repeat |
| Right-click an unfinished building with workers selected | Go build it, or help the workers already there |
| Right-click your university with workers selected | Send them inside |
| Click the university, then E | Train a worker inside to be an engineer (100 food, 25 s). Cancel gives the food back and lets the worker out |
| Click a town center or house, then H | Train a worker (50 food, 8 s). Press it again to queue more, as long as you have food and housing |
| X | Remove a building (refunds half its cost) |
| Esc or right-click | Stop placing something |
| Esc, or the Menu button | Pause menu: settings, controls, save and go to the main menu |
| WASD, arrows, middle drag | Scroll |
| Mouse wheel | Zoom, from 0.58x (three times the area) to 4x (`ZOOMS` in `main.gd`) |

## Screen and saving
The bar at the top (`hud.gd`) shows resources, people and your power; point at anything in it for an explanation.
The Esc menu is `pause_menu.gd` (its Controls page is the `CONTROLS` list there), and `ui_style.gd` holds the shared look.

"Save and go to main menu" writes one save (`save_game.gd`, in Godot's user folder as `save.dat`), replacing the one before it.
Demos cannot be saved. Shots in the air when you save are lost, everything else carries on.

## Sprite ground points (pixels from top left)
human, cyborg, dog, drone, EMP bomb, silicon deposit, charging station, cargo rover, sensor, switch, lamp, all gates, laser turret (and their sheets, 64 px frames) (32, 53); human_chop, human_hammer, human_bucket and the same three engineer sheets (96 px frames, 8 frames x 8 directions) (48, 69); solar panel, cables (32, 40);
energy station, data center, machine shop, trees (32, 53); cargo_rover_walk sheet (64 px frames, 9 columns x 8 directions) (32, 53); town center and university (96, 115); storage depot and foundry (64, 83); tank hull (48, 59), tank turret (80, 91); EMP waves: center (128, 64).

## Next ideas
See "Planned ideas" in `CLAUDE.md`.

## Power
Solar panels make 300 W. Everything that touches (cables, buildings) is one network.
Each cable tile drops the voltage 5%; machines draw extra watts to make up for it and stop
under 50%. A repeater that can still read the signal sends out a fresh 100%.
Energy stations are batteries (10 kWh; the clock runs 120x so you can watch them fill).
A charged station pushes 100% out of every side. It only charges if at least 50% signal
reaches it from a solar panel (through cables and repeaters).
Not enough generation means a brownout: machines run slowly. Hover over anything to see its numbers.
Repeater art: `art_source/models/repeater.blend`.

Charging station (20 wood, 20 iron, 15 copper; draws 300 W): while powered it repairs your robots within about 2 tiles,
10 health per second, slower in a brownout. Workers are human and are not affected. Art: `art_source/scripts/charging_station.py`.

## Signals (only in the demos so far)
Gates and lamps (5 W each) and switches only work on a **circuit board** (green floor, drag out a rectangle). One power cable at its edge feeds the whole board without loss.
Sensors and turrets stand next to a board and need their own cable. Without power, nothing on the board gives a signal.

Signal wires (yellow) carry on or off, and are separate from power cables. `logic.gd` runs them in fixed steps, ten a second.

| Part | What it does |
|---|---|
| Sensor | On while an enemy is within about 6 tiles. Needs power (100 W) |
| Switch | Click it to flip it |
| AND gate | On when all its inputs are (at least 2). The signal leaves where the arrow points; R turns it before placing |
| OR gate | On when at least one input is |
| XOR gate | On when one input is, but not both |
| NOT gate | Flips the signal that comes in at the back |
| Lamp | Lights up while it gets a signal |
| Wire crossing | Two wires pass without touching. Can be put on a wire that is already there |
| Laser turret | Shoots while it gets a signal AND has power (500 W). 30 damage per second at full voltage, less when the voltage drops |

Whole circuits can be written as text in `game/data/circuits.json` (`load_circuit` in `logic.gd`).

Art: `art_source/scripts/logic_parts.py`, the other designs are in `turret_sensor_options.py`.

## EMP
Placed by an engineer, goes off after 1.5 seconds. It hits everything in range, yours too: robots freeze and power (cables, panels, batteries,
machines) goes out. Workers and engineers are not affected. Robots wake up before the power returns. U switches the level (`EMP_LEVELS`):

| Level | Robots frozen | Power out | Reach | Cost |
|---|---|---|---|---|
| 1 | 10 s | 15 s | about 2 tiles | 20 iron, 20 copper |
| 2 | 20 s | 30 s | about 4 tiles | 60 iron, 60 copper |

## Data center
Click it and pick "Command prompt" to open a mock terminal (`terminal.gd`). It needs power, and the game waits while it is open.
Commands: `help`, `ls`, `cd`, `pwd`, `cat`, `wireshark`, `ddos`, `tools`, `clear`, `exit`; Tab finishes the word you are typing, the up arrow brings back earlier commands. The files are in `game/data/data_center_files.json`.

Hacking robots: `wireshark` lists the types of the enemy robots within 30 tiles of the data center. Choose one with the up and down arrows
and press Enter to make it yours for good (Esc cancels). It attacks its old friends nearby right away. You do not see which one on the map it is.
That takes as many Wh as building the robot does (500 for a rover), out of the batteries on the data center's network.
`ddos` makes every enemy robot within 30 tiles go in circles for 5 seconds, unable to shoot.
Workers and engineers are people and cyborgs are half human, so neither tool works on them.

Each tool recharges after use, while the terminal itself always opens: wireshark 40 s (after taking a robot, looking is free), ddos 60 s (`TOOL_RECHARGE`).
All your data centers share these timers, and they stand still while the terminal is open.

## Machine shop
Left-click a machine shop to open its menu. Each robot costs watt-hours out of the batteries on the
shop's network and takes time to build (slower in a brownout, stopped with no power):
cyborg 600 Wh / 12 s, robot dog 500 Wh / 10 s, tank 2.4 kWh / 30 s, drones 400 / 700 / 1000 Wh.
New robots appear beside the shop. Queue up to 5; "Cancel last" refunds the energy.

## Human worker art
`art_source/models/human.blend` is built by `art_source/scripts/human_build.py`; the walk sheet
`game/assets/units/human_walk.png` (same 9x8 layout as the cyborg) comes from
`UNIT=human blender -b --factory-startup --python art_source/scripts/walk_cycle.py`.

## Cargo rover
A battery on wheels, built at the machine shop (40 iron, 40 copper). Park it on or beside a cable or building
and it acts as a small energy station (3 kWh, up to 1 kW). It charges by the same rule as a station, keeps its charge
while driving, and can then power machines somewhere else. It has no weapon. Art: `art_source/scripts/cargo_rover.py`.

## Economy
Resources: wood (trees), water (lakes), food (farms), three ores (rock veins): iron (dark boulders with rusty tops), copper (sharp copper rocks with green tops) and silver (cracked blue-grey boulder with bright crystals), and silicon (purple quartz in sand). Each player starts with 300 wood, 100 water,
150 food, a town center and 4 workers.

Workers can always build the storage depot, house, farm and foundry (keys 1-4), and the university once there is metal. Placing one pays its cost,
leaves a see-through building site with a progress bar, and the selected workers walk over and hammer until it is
done (3 seconds per tile of width for one worker, so a 2x2 house takes 6 s; more workers are faster). X on a site cancels it
and refunds everything. Power buildings (solar, cable, station, data center, repeater, machine shop, EMP)
unlock after a foundry makes your first metal. Costs are the `cost` entries in `BUILDINGS` in `main.gd`.

Workers and engineers can build more town centers (300 wood, 100 water). You are only out of the game when your last finished one
is destroyed, so a second one is a backup; it also houses 6 people, trains workers and takes everything they gather.

The university (150 wood, 50 iron, built by workers after your first metal) is the only place engineers come from. Workers walk inside,
and each one costs 100 food and 25 seconds to train, one after another. They keep their place in the housing. If the building is destroyed
everyone inside gets out. Art: `art_source/scripts/university.py`.

Only engineers can build solar panels, cables, energy stations, data centers, repeaters,
machine shops, charging stations, EMPs and steel bridges (`ENGINEER_KINDS`). They can also do everything a worker can, gathering included.

Place several sites in a row and the workers build them all, oldest first. A move, gather or attack order interrupts them,
and the next building placed starts a new list. Right-click an unfinished site to send workers back to it; they then carry on
with any other sites they had left. When a deposit runs out, a worker looks for another of the same kind within 14 tiles of it.

Workers who finish a storage depot start gathering the closest resource to it (within 15 tiles), unless they have more to build.
Workers who finish a farm stay and harvest it once it is ripe.

Farms start as seeds and take 10 seconds to ripen (`FARM_GROW_SECONDS`); workers sent there early wait beside the field. The rows are
cut one by one as the 300 food is taken, then the farm is gone.

Gathering: right-click a tree, water, ore vein or farm. A worker carries 10 (`CARRY_MAX`) and walks it to the nearest
town center or depot (foundries take only ore). Workers within about 10 tiles of a storage depot gather everything 50% faster.
If the building they are walking to is destroyed or removed, they turn to the nearest one left.
Houses hold 4 people and the town center 6; click one and press H to train a worker (50 food, paid when queued). Queue as many as
you have food and housing for; queued workers count towards the population limit. New workers wait beside the building. The machine shop builds
robots, paid in iron, food and wood.

Foundry (60 wood, 20 iron ore): each one turns 1 ore per second from your stock into metal, choosing the metal you have
least of, and burns 1 wood per 4 ore. It needs no power. Cables cost copper; solar panels silicon, silver and copper (silicon needs no smelting); repeaters,
stations, data centers and EMPs iron and copper; the machine shop and robots iron.
Workers swing an axe at trees, a hammer (also for ore) when building, and scoop water with a bucket (`art_source/scripts/work_cycle.py` renders the sheets).
Art: `art_source/scripts/town_buildings.py` (town center, depot, house, farm), `art_source/scripts/farm_growth.py` (the growing farm, 10 frames of 128 px), `art_source/scripts/resource_options.py` (iron, copper and silver ore, silicon, plus unused alternatives),
`art_source/scripts/ore_deposit.py` (old ore veins; other scripts reuse its camera and helpers),
`art_source/scripts/foundry.py` (foundry), `art_source/scripts/engineer.py` (engineer; the header has the commands for its sprites).

## Players and regions
In single player you pick 1-8 players (you plus computer enemies). Each gets a start point on a ring
around the map centre and a region of the map: borders are the lines halfway between neighbouring starts
(`make_starts`, `make_channels` in `main.gd`), and each border becomes a winding river 8-15 tiles wide. The map
is bent by slow noise (`warp`, `RIVER_WANDER`, `RIVER_FREQ`) so the borders curve; fewer players means bigger bends.
Without a bridge nobody can walk, build or shoot across a river (the widest unit range, a tank at 220 px, is about 5 tiles), so
players are separated until somebody builds one. Pick 1 for a sandbox with no straits.
Lakes, ponds and trees are shared out evenly between regions, and every start leans meadow so each player
has wood. Every player starts with 4 workers; you control player 0 (blue), the others are computer enemies.
Drones fly over water; everything else needs a bridge. The computer enemies do not build bridges yet, they only send drones.
Planned next: enemies that use bridges, docks and boats, teams.

## Bridges
Pick one with workers selected and point at the river: green tiles show where it goes (the shorter way across, up to 30 tiles).
It is 2 tiles wide with a ramp on each bank, and everybody can use it, enemies too. Cost and time are per tile of river.

| Bridge | Cost per tile | Build time per tile (1 worker) | Health | Needs |
|---|---|---|---|---|
| Timber | 6 wood | 0.6 s | 200 | nothing |
| Steel | 8 iron, 2 wood | 3 s | 1200 | first smelted metal, an engineer |

Right-click an enemy bridge to shoot it, or X to remove your own (half the cost back). Ground units on it when it goes are lost.
Code: `game/scripts/bridges.gd`. Art: `art_source/scripts/bridge_pieces.py` renders the repeating pieces (4 columns x 2 directions, 128 px, ground point (64, 83));
`art_source/scripts/bridge_options.py` has the four original designs.

## Enemies, winning and losing
Two modes, picked on the menu after the number of players: "Eehh" (regular) and "Alright chill" (hard: enemies think faster, train more workers,
attack sooner and more often, with bigger squads and better drones). The numbers are in `LEVELS` at the top of `enemy_ai.gd`.

Each enemy (`enemy_ai.gd`) plays by the same rules as you: its workers gather and build houses, farms, a foundry, a
machine shop and solar panels, then it makes drones and attacks a random rival (you or another enemy). In Eehh the first attack comes after
10 minutes at the earliest with a single drone, each later one is a drone bigger (5 at most), and they fly home after 75 seconds. In Alright chill
it usually comes after 6 to 11 minutes, depending on how rich their land is, with up to 3 drones, grows by 2 each time (up to 14), and they do not give up. After an attack or two they also build a second town center as a backup. The one cheat: if a resource runs out on its land it gets
a small trickle of it. 
Lose your last town center and you are out; the last player standing wins. Robots with nothing to do shoot enemies that come close.
Yours also defend the base: when an enemy robot comes near your buildings or workers, idle robots within `HELP_RANGE` (900 pixels) go and fight it,
then return to where they stood. Anything you order comes first. Ground robots cannot reach enemies across a river.
Enemies are red, yellow, green, purple, orange, pink and white (`PLAYER_COLORS`): `team_color.gdshader` swaps the blue in every sprite
for the owner's colour, so draw team-coloured parts of new art in blue.

## Biomes, lakes and trees
Two biomes, picked by noise in `biome_at` (`main.gd`): meadow (green ground, trees grow here) and bare dirt
(brown ground, no trees). The start is always meadow. Both show on the minimap.

Water is terrain, like Age of Empires (`make_lakes`): ragged lakes drawn into the ground, light shallows at the
edge, darker toward the middle, sandy shore. You cannot walk or build on water. Three classes, set in `LAKES`:
great lakes (3, radius 17-24 tiles), lakes (9, 7-12) and ponds (16, 3-5). Each water tile holds 10 L, so a
lake's amount depends on its size (shown when you hover it). Same layout every game.

Trees (`DEPOSITS`, `_scatter_deposits`) are sprites in groves plus loners, about 750, 30 wood each, all the same
resource. They block building and walking. Art: `game/assets/resources/tree_{1,2,3}_64.png` (oak, pine, poplar),
ground point (32, 53), built by `art_source/scripts/tree_deposit.py` (`art_source/models/trees.blend`). Autumn-coloured
variants exist in that script but are switched off for now.
`art_source/scripts/water_deposit.py` made the old pond sprites; it is no longer used by the game.
Gathering is not built yet. Planned: iron, copper, silicon, lithium, coal and more, plus a gather action.
