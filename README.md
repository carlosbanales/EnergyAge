# Energy Age

Godot 4.8 project in `game/`. The game loads its sprites from `game/assets/`.

## Layout
- `game/` Godot project (`assets/{buildings,units,cables,effects}` are the only art the game uses)
- `art_source/` Blender files and render scripts
  - `previews/` contact sheets and preview renders
  - `renders/` large reference renders

## Controls
| Input | Action |
|---|---|
| Click cyborg, then click ground (or right-click) | Move |
| 1 / 2 / 3 / 4 | Solar panel / cable (drag) / energy station / data center |
| 6 | Repeater |
| 7 | Machine shop (1.2 kW) |
| X | Remove |
| Esc or right-click | Back to select |
| WASD, arrows, middle drag | Scroll |
| Mouse wheel | Zoom |

## Sprite ground points (pixels from top left)
cyborg, dog, drone, EMP bomb (32, 53); solar panel, cables (32, 40);
energy station, data center, machine shop (64, 83); tank hull (48, 59), tank turret (80, 91); EMP waves: center (128, 64).

## Next ideas
Energy income from powered panels, training units, combat, EMP blast.

## Power
Solar panels make 300 W. Everything that touches (cables, buildings) is one network.
Each cable tile drops the voltage 5%; machines draw extra watts to make up for it and stop
under 50%. A repeater that can still read the signal sends out a fresh 100%.
Energy stations are batteries (10 kWh; the clock runs 120x so you can watch them fill).
Not enough generation means a brownout: machines run slowly. Hover over anything to see its numbers.
Repeater art: `art_source/repeater.blend`.

## Machine shop
Left-click a machine shop to open its menu. Each robot costs watt-hours out of the batteries on the
shop's network and takes time to build (slower in a brownout, stopped with no power):
cyborg 600 Wh / 12 s, robot dog 500 Wh / 10 s, tank 2.4 kWh / 30 s, drones 400 / 700 / 1000 Wh.
New robots appear beside the shop. Queue up to 5; "Cancel last" refunds the energy.
