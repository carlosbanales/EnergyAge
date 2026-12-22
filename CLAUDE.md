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
  - `scripts/enemy_ai.gd` computer players (difficulty constants at the top), `team_color.gdshader` recolours blue art per player
  - `scripts/bridges.gd` timber and steel bridges: planning, building, walking height, collapse
  - `assets/{buildings,units,cables,effects,resources}` are the only art the game loads (`res://assets/...`)
  - `tests/worker_jam.gd` headless simulation: do crowded workers keep gathering? Run it after changing
    movement or gathering code (command and settings in its header); copy it as a base for other simulations
  - `tests/enemy_game.gd` headless full game: do the computer players build up and attack? Run it after changing
    `enemy_ai.gd`, costs or combat (8 players need SECS=840, starts with poor ore land are slow)
  - `tests/engineer.gd` headless: who may build what (`ENGINEER_KINDS`), and that engineers do not gather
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
- University: a building you send workers to, where they become engineers and eventually doctors.
  - Engineers are in the game already, trained at the town center or a house for now: move that to the university.
  - Doctors / scientists: the step after engineer, in a white lab coat (design C in `art_source/models/engineer_options.blend`).
    Can design nuclear plants, AI and other more advanced stuff.
- Energy income from powered panels, unit training, combat, EMP blast.
- Hacking mini-game: data center produces compute; breaching an enemy server opens an in-game
  terminal with a fake filesystem (`ls`, `cd`, `cat`, `pwd`, `help`, later `grep`/`find`).
  Beginner friendly, data-driven (JSON filesystems), flags reward gameplay (enemy locations,
  disabling turrets, stolen energy). Goal: teach electricity, signal loss, and command-line basics.

## Design decisions (from the user)
- Workers (humans) build only: storage depot, house, farm, foundry, timber bridge. There are no lumber or mining huts (removed): a nearby storage depot speeds up all gathering instead. Houses hold people and train new workers.
- Power buildings (solar, cable, station, data center, repeater, machine shop, EMP) unlock only after a player's foundry smelts its first metal (iron, copper or silver).
- Two bridges: timber is quick and cheap but easily torn down; steel takes longer, needs metal, and withstands much more damage.
- Engineers (2x the cost of a worker) are required for advanced things: machine shop, solar panels, wires, etc.
- Looks: worker as is, engineer dressed up (button-up shirt and slacks), scientist in a white lab coat.
- The machine shop makes robots and tech, paid with gathered resources (iron, food, wood) once enough are collected.
- Cyborgs should be able to do everything humans do (build, gather) but faster, since they are half robot. Not built yet.
