# Energy Age

Godot 4.8 project in `game/`. The game loads its sprites from `game/assets/`.

## Download and play

No Godot needed. These are 64-bit (x86_64) builds.

- **Windows:** [EnergyAge-windows.zip](https://github.com/carlosbanales/EnergyAge/releases/latest/download/EnergyAge-windows.zip). Unzip and double-click `EnergyAge.exe`. If SmartScreen warns about an unknown publisher, click "More info", then "Run anyway".
- **Linux:** [EnergyAge-linux.tar.gz](https://github.com/carlosbanales/EnergyAge/releases/latest/download/EnergyAge-linux.tar.gz). Extract with `tar -xzf EnergyAge-linux.tar.gz`, then run `./EnergyAge.x86_64`.

## Layout
- `game/` Godot project (`assets/{buildings,units,cables,effects,resources}` are the only art the game uses)
- `art_source/` Blender files and render scripts
  - `previews/` contact sheets and preview renders
  - `renders/` large reference renders

## Title screen
The game opens on a menu (`title_screen.gd`): single player (pick 1-8 players), multiplayer (not built yet),
demos, settings and quit. Use the mouse, or arrow keys and Enter; Esc goes back.
- Demos (`demos.gd`): robot battle, signal loss (why long cables need a repeater) and lumber rush.
- Settings (`settings.gd`): fullscreen, VSync, on-screen controls text, map scroll speed. Saved between runs.

## Controls
| Input | Action |
|---|---|
| Click a unit, then click ground (or right-click) | Move |
| Select workers, then 1-9 or the buttons at the bottom | Build: 1 storage depot, 2 house, 3 farm, 4 foundry, 5 solar panel, 6 cable (drag), 7 energy station, 8 data center, 9 repeater, 0 machine shop; charging station and EMP are buttons only |
| Right-click an order | A ring confirms it: green move, yellow gather or drop off, red attack |
| Right-click an enemy unit or building | Attack it. There is no friendly fire: right-clicking your own side just moves there |
| Right-click a tree or water with workers selected | Gather it, carry it to the nearest town center or depot, repeat |
| Click a town center or house, then H | Train a worker (50 food, 8 s). Press it again to queue more, as long as you have food and housing |
| X | Remove a building (refunds half its cost) |
| Esc or right-click | Back to select. Esc again with nothing selected pauses, with a way back to the main menu |
| WASD, arrows, middle drag | Scroll |
| Mouse wheel | Zoom |

## Sprite ground points (pixels from top left)
human, cyborg, dog, drone, EMP bomb, silicon deposit, charging station, cargo rover (32, 53); human_chop and human_hammer sheets (96 px frames, 8 frames x 8 directions) (48, 69); solar panel, cables (32, 40);
energy station, data center, machine shop, trees (32, 53); cargo_rover_walk sheet (64 px frames, 9 columns x 8 directions) (32, 53); town center (96, 115); storage depot and foundry (64, 83); tank hull (48, 59), tank turret (80, 91); EMP waves: center (128, 64).

## Next ideas
Energy income from powered panels, training units, combat, EMP blast.

## Power
Solar panels make 300 W. Everything that touches (cables, buildings) is one network.
Each cable tile drops the voltage 5%; machines draw extra watts to make up for it and stop
under 50%. A repeater that can still read the signal sends out a fresh 100%.
Energy stations are batteries (10 kWh; the clock runs 120x so you can watch them fill).
A charged station pushes 100% out of every side. It only charges if at least 50% signal
reaches it from a solar panel (through cables and repeaters).
Not enough generation means a brownout: machines run slowly. Hover over anything to see its numbers.
Repeater art: `art_source/repeater.blend`.

Charging station (20 wood, 20 iron, 15 copper; draws 300 W): while powered it repairs your robots within about 2 tiles,
10 health per second, slower in a brownout. Workers are human and are not affected. Art: `art_source/charging_station.py`.

## Machine shop
Left-click a machine shop to open its menu. Each robot costs watt-hours out of the batteries on the
shop's network and takes time to build (slower in a brownout, stopped with no power):
cyborg 600 Wh / 12 s, robot dog 500 Wh / 10 s, tank 2.4 kWh / 30 s, drones 400 / 700 / 1000 Wh.
New robots appear beside the shop. Queue up to 5; "Cancel last" refunds the energy.

## Human worker (art only so far)
`art_source/human.blend` is built by `art_source/human_build.py`; the walk sheet
`game/assets/units/human_walk.png` (same 9x8 layout as the cyborg) comes from
`UNIT=human blender -b --factory-startup --python art_source/walk_cycle.py`.
Not wired into the game yet.

## Cargo rover
A battery on wheels, built at the machine shop (40 iron, 40 copper). Park it on or beside a cable or building
and it acts as a small energy station (3 kWh, up to 1 kW). It charges by the same rule as a station, keeps its charge
while driving, and can then power machines somewhere else. It has no weapon. Art: `art_source/cargo_rover.py`.

## Economy
Resources: wood (trees), water (lakes), food (farms), three ores (rock veins): iron (dark boulders with rusty tops), copper (sharp copper rocks with green tops) and silver (cracked blue-grey boulder with bright crystals), and silicon (purple quartz in sand). Each player starts with 300 wood, 100 water,
150 food, a town center and 4 workers.

Workers can always build the storage depot, house, farm and foundry (keys 1-4). Placing one pays its cost,
leaves a see-through building site with a progress bar, and the selected workers walk over and hammer until it is
done (3 seconds per tile of width for one worker, so a 2x2 house takes 6 s; more workers are faster). X on a site cancels it
and refunds everything. Power buildings (solar, cable, station, data center, repeater, machine shop, EMP)
unlock after a foundry makes your first metal. Costs are the `cost` entries in `BUILDINGS` in `main.gd`.

Place several sites in a row and the workers build them all, oldest first. A move, gather or attack order interrupts them,
and the next building placed starts a new list. When a deposit runs out, a worker looks for another of the same kind within 14 tiles of it.

Gathering: right-click a tree, water, ore vein or farm. A worker carries 10 (`CARRY_MAX`) and walks it to the nearest
town center or depot (foundries take only ore). Workers within about 10 tiles of a storage depot gather everything 50% faster.
Houses hold 4 people and the town center 6; click one and press H to train a worker (50 food, paid when queued). Queue as many as
you have food and housing for; queued workers count towards the population limit. New workers wait beside the building. The machine shop builds
robots, paid in iron, food and wood.

Foundry (60 wood, 20 iron ore): each one turns 1 ore per second from your stock into metal, choosing the metal you have
least of, and burns 1 wood per 4 ore. It needs no power. Cables cost copper; solar panels silicon, silver and copper (silicon needs no smelting); repeaters,
stations, data centers and EMPs iron and copper; the machine shop and robots iron.
Workers swing an axe at trees and a hammer (also for ore) when building (`art_source/work_cycle.py` renders the sheets).
Art: `art_source/town_buildings.py` (town center, depot, house, farm), `art_source/resource_options.py` (iron, copper and silver ore, silicon, plus unused alternatives),
`art_source/ore_deposit.py` (old ore veins; other scripts reuse its camera and helpers),
`art_source/foundry.py` (foundry).

## Players and regions
In single player you pick 1-8 players (you plus AI or other humans). Each gets a start point on a ring
around the map centre and a region of the map: borders are the lines halfway between neighbouring starts
(`make_starts`, `make_channels` in `main.gd`), and each border becomes a winding river 8-15 tiles wide. The map
is bent by slow noise (`warp`, `RIVER_WANDER`, `RIVER_FREQ`) so the borders curve; fewer players means bigger bends.
Nobody can walk, build or shoot across a river (the widest unit range, a tank at 220 px, is about 5 tiles), so
players are separated until bridges and boats exist. Pick 1 for a sandbox with no straits.
Lakes, ponds and trees are shared out evenly between regions, and every start leans meadow so each player
has wood. Every player starts with 4 workers; you control player 0 only, the others get a coloured ring
and do nothing yet (no AI or teams yet). Drones still fly over water.
Planned next: bridges (cost wood), docks and boats, AI players.

## Biomes, lakes and trees
Two biomes, picked by noise in `biome_at` (`main.gd`): meadow (green ground, trees grow here) and bare dirt
(brown ground, no trees). The start is always meadow. Both show on the minimap.

Water is terrain, like Age of Empires (`make_lakes`): ragged lakes drawn into the ground, light shallows at the
edge, darker toward the middle, sandy shore. You cannot walk or build on water. Three classes, set in `LAKES`:
great lakes (3, radius 17-24 tiles), lakes (9, 7-12) and ponds (16, 3-5). Each water tile holds 10 L, so a
lake's amount depends on its size (shown when you hover it). Same layout every game.

Trees (`DEPOSITS`, `_scatter_deposits`) are sprites in groves plus loners, about 750, 30 wood each, all the same
resource. They block building and walking. Art: `game/assets/resources/tree_{1,2,3}_64.png` (oak, pine, poplar),
ground point (32, 53), built by `art_source/tree_deposit.py` (`art_source/trees.blend`). Autumn-coloured
variants exist in that script but are switched off for now.
`art_source/water_deposit.py` made the old pond sprites; it is no longer used by the game.
Gathering is not built yet. Planned: iron, copper, silicon, lithium, coal and more, plus a gather action.
