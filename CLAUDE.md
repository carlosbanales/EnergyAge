# Energy Age

Isometric 2D base-building / RTS game about electricity. Godot 4.8, GDScript.
Player builds solar panels, cables, energy stations (batteries), data centers, and
machine shops, then trains robot units. See `README.md` for controls, power rules and unit costs.

## Layout
- `game/` Godot project (run `godot -e --path game` to edit, `godot --path game` to play)
  - `scripts/` all game code; `main.tscn` is a minimal scene
  - `scripts/main.gd` (~3500 lines) holds nearly all game logic
  - `scripts/title_screen.gd` menu and night scene, `demos.gd` playable demo scenes, `settings.gd` saved settings,
    `pause_menu.gd` Esc menu, `pixel_text.gd` block letters (A-Z only)
  - `scripts/enemy_ai.gd` computer players (`LEVELS` at the top sets the difficulty modes), `team_color.gdshader` recolours blue art per player
  - `scripts/bridges.gd` timber and steel bridges: planning, building, walking height, collapse
  - `assets/{buildings,units,cables,effects,resources}` are the only art the game loads (`res://assets/...`)
  - `tests/worker_jam.gd` headless simulation: do crowded workers keep gathering? Run it after changing
    movement or gathering code (command and settings in its header); copy it as a base for other simulations
  - `tests/enemy_game.gd` headless full game: do the computer players build up and attack? Run it after changing
    `enemy_ai.gd`, costs or combat (MODE=hard for hard mode; 8 players need SECS=840, starts with poor ore land are slow)
  - `tests/engineer.gd` headless: the university (send in, train, cancel, destroy), who may build what (`ENGINEER_KINDS`), and that engineers gather too
  - `tests/clicking.gd` headless: near misses still hit drones, and clicks on the ground, trees and own units still work
  - `tests/guard.gd` headless: idle robots defend the base and return to their post, and orders come first
  - `tests/dropoff.gd` headless: workers carrying things switch to another drop-off when theirs is destroyed or removed
  - `tests/town.gd` headless: a second town center keeps you in the game when the first is destroyed
  - `tests/bridges.gd` headless: build, cross and destroy both bridges. Run it after changing bridges, sites or movement
  - `.godot/` is generated, never edit or commit it
- `art_source/models/` Blender sources (`*.blend`), `art_source/scripts/` build and render scripts (`walk_cycle.py`, `work_cycle.py`, ...)
  - `previews/`, `renders/` reference images
- Run Blender headless: `blender -b art_source/models/<x>.blend --python art_source/scripts/<script>.py`
  (see header comments in each script for required env vars)

## Conventions
- Sprite ground points (pixel anchors) are listed in `README.md`. New sprites must match them.
  Update that list when adding art.
- Finished game sprites go in `game/assets/<category>/`; never leave PNGs in the project root.
  Previews and big renders go in `art_source/previews/` or `renders/`.
- After adding PNGs, Godot makes `.import` files; keep them alongside the images.
- Power model: each cable tile drops voltage 5%; machines stop under 50%; repeaters regenerate
  100%; networks are connected components (`recompute_power`, `solve_grid` in `main.gd`).
- Game clock runs 120x for battery charging so players can watch it.
- Keep README.md in sync when changing controls, costs, or power rules.

## Working notes
- Git repo; the user pushes (the SSH key needs a passphrase). Before deleting or overwriting files, check they are really duplicates.
- Blender is installed (`blender`), as is Godot 4.8 (`godot`).
- The user is learning; when running a command, mention what it does if it is a useful one to know.

## Planned ideas (not built yet)
- Doctors / scientists: trained at the university, the step after engineer, in a white lab coat (design C in `art_source/models/engineer_options.blend`).
  Can design nuclear plants, AI and other more advanced stuff.
- Cables as logic, like redstone (to figure out: what else can cables do that is interesting?). Open ended: players wire up
  their own AND, OR, NOT and XOR gates to automate things in their base. Fits the goal of teaching electricity and computing.
  - It should be powerful enough to build a whole computer, like people do in redstone. Put neat demos of what is possible
    in the Demos section of the menu (`demos.gd`).
  - What that needs (Claude's notes): signals that update in fixed steps with a small delay per gate, so loops work (memory, clocks);
    wires that can cross; fast enough for thousands of gates; circuits stored as data files, so demos and players can save and load them.
    Demo ideas, easy to hard: two-switch light, automatic base defense, memory cell, blinking clock, adding machine, number display, tiny computer.
  - Claude's suggestions, not decided: inputs (switch, enemy sensor, battery level, "stock below X"), outputs (gate or door, turret,
    lamp, machine on/off), a separate signal wire so logic does not mix with the power network and its voltage drop.
- Rename the town center (the user wants a different name, not chosen yet).
- Energy income from powered panels, unit training, combat, EMP blast.
- Hacking mini-game: data center produces compute; breaching an enemy server opens an in-game
  terminal with a fake filesystem (`ls`, `cd`, `cat`, `pwd`, `help`, later `grep`/`find`).
  Beginner friendly, data-driven (JSON filesystems), flags reward gameplay (enemy locations,
  disabling turrets, stolen energy). Goal: teach electricity, signal loss, and command-line basics.

## Design decisions (from the user)
- Workers (humans) build only: storage depot, house, farm, foundry, university, town center (a backup if one is destroyed), timber bridge. Engineers can do everything workers can, gathering included. There are no lumber or mining huts (removed): a nearby storage depot speeds up all gathering instead. Houses hold people and train new workers.
- Power buildings (solar, cable, station, data center, repeater, machine shop, EMP) unlock only after a player's foundry smelts its first metal (iron, copper or silver).
- Two bridges: timber is quick and cheap but easily torn down; steel takes longer, needs metal, and withstands much more damage.
- Engineers come ONLY from the university (workers build it; send workers in, pay 100 food each, wait 25 s). Not from the town center or houses.
- Engineers are required for advanced things: machine shop, solar panels, wires, etc.
- Looks: worker as is, engineer dressed up (button-up shirt and slacks), scientist in a white lab coat.
- The machine shop makes robots and tech, paid with gathered resources (iron, food, wood) once enough are collected.
- Cyborgs should be able to do everything humans do (build, gather) but faster, since they are half robot. Not built yet.
- Difficulty modes are named "Eehh" (regular) and "Alright chill" (hard). Eehh must be forgiving: a player who is not paying attention or makes a mistake can still catch up.
- Enemies build backup town centers too.
