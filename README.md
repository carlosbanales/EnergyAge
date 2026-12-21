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

## Controls
| Input | Action |
|---|---|
| Click a unit, then click ground (or right-click) | Move |
| Select workers, then 1-9 or the buttons at the bottom | Build: 1 storage depot, 2 house, 3 farm, 4 lumber hut, 5 mining hut, 6 foundry, 7 solar panel, 8 cable (drag), 9 energy station, 0 data center; repeater, machine shop, charging station and EMP are buttons only |
| Right-click an order | A ring confirms it: green move, yellow gather or drop off, red attack |
| Right-click a tree or water with workers selected | Gather it, carry it to the nearest town center or depot, repeat |
| Click a town center, then H | Train a worker (50 wood, 8 s) |
| X | Remove a building (refunds half its cost) |
| Esc or right-click | Back to select |
| WASD, arrows, middle drag | Scroll |
| Mouse wheel | Zoom |

## Sprite ground points (pixels from top left)
human, cyborg, dog, drone, EMP bomb, silicon deposit, charging station, cargo rover (32, 53); human_chop and human_hammer sheets (96 px frames, 8 frames x 8 directions) (48, 69); solar panel, cables (32, 40);
energy station, data center, machine shop, trees (32, 53); town center (96, 115); storage depot and foundry (64, 83); tank hull (48, 59), tank turret (80, 91); EMP waves: center (128, 64).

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

## Economy
Resources: wood (trees), water (lakes), food (farms), three ores (rock veins): iron (rust), copper (green) and silver (grey), and silicon (sand mounds with quartz). Each player starts with 300 wood, 100 water,
150 food, a town center and 4 workers.

Workers can always build the storage depot, house, farm, lumber hut, mining hut and foundry (keys 1-6). Placing one pays its cost,
leaves a see-through building site with a progress bar, and the selected workers walk over and hammer until it is
done (3 seconds per tile of width for one worker, so a 2x2 hut takes 6 s; more workers are faster). X on a site cancels it
and refunds everything. Power buildings (solar, cable, station, data center, repeater, machine shop, EMP)
unlock after a foundry makes your first metal. Costs are the `cost` entries in `BUILDINGS` in `main.gd`.

Place several sites in a row and the workers build them all, oldest first. A move, gather or attack order interrupts them,
and the next building placed starts a new list. When a deposit runs out, a worker looks for another of the same kind within 14 tiles of it.

Gathering: right-click a tree, water, ore vein or farm. A worker carries 10 (`CARRY_MAX`) and walks it to the nearest
town center or depot (lumber huts take only wood, mining huts take ore and silicon, foundries only ore). Workers near a lumber or mining hut gather 50% faster.
Houses hold 4 people and the town center 6; click one and press H to train a worker (50 food). The machine shop builds
robots, paid in iron, food and wood.

Foundry (60 wood, 20 iron ore): each one turns 1 ore per second from your stock into metal, choosing the metal you have
least of, and burns 1 wood per 4 ore. It needs no power. Cables cost copper; solar panels silicon, silver and copper (silicon needs no smelting); repeaters,
stations, data centers and EMPs iron and copper; the machine shop and robots iron.
Workers swing an axe at trees and a hammer (also for ore) when building (`art_source/work_cycle.py` renders the sheets).
Art: `art_source/town_buildings.py` (town center, depot, house, farm, huts), `art_source/ore_deposit.py` (ore veins),
`art_source/silicon_deposit.py` (silicon),
`art_source/foundry.py` (foundry).

## Players and regions
When the game starts you pick 1-8 players (you plus AI or other humans). Each gets a start point on a ring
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
