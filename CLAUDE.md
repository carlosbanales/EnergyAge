# Energy Age

Isometric 2D base-building / RTS game about electricity. Godot 4.8, GDScript.
Player gathers resources, builds a base (solar panels, cables, batteries, machine shop), trains engineers and robots,
and fights computer enemies: destroy every town center to win. See `README.md` for controls, power rules and unit costs.

## Main direction (decided by the user, 2026-12-23)
**You win by building a smarter base, not by clicking faster.** Age of Empires was the inspiration; what makes this game its own
is that the base is a machine you wire up and program. Gathering and building stay simple, they pay for the machine.
- Cables are the nerves (sensors, gates and machines wired together), the terminal is the brain (see, control and later program
  what is wired up), hacking is the attack (enemy bases run on wires too).
- The terminal should control your own base: `devices` lists what is wired up, `turret1 off` switches one thing,
  `when sensor1 then turret1 on` is a rule. Wires with gates and typed rules are two ways to do the same thing.
- Test for every new idea: does it make electricity (or computing) more interesting? If not, it can wait.
- First slice, in one small demo map: a sensor, a switch, an AND gate and a powered turret (weaker when its voltage drops).
  Only grow it if wiring up an automatic turret is fun.
- Later: power early in the game, sounds, starting goals, enemy ground attacks. Much later: multiplayer, scientists, nuclear, server hacking.

## Where we left off (2026-12-23)
- The first slice is built as the "Smart defense" demo: laser turret, radar sensor, switch, AND gate, signal wire (the user picked the turret and sensor
  looks; the switch and gate are Claude's). Waiting for the user to say if it is fun. If so: put the parts in the normal game (menu, save file,
  enemies), and terminal commands (`devices`, `turret1 off`).
- The user chose the parts: AND, OR, NOT, XOR, plus a lamp and a wire crossing. All built, shown in the "Adding machine" demo (4-bit adder from `data/circuits.json`).
  Gates, lamps and switches need a powered circuit board (the user's idea: a "charging mat" for logic): one cable at its edge feeds all of it, without loss.
  Sensors and turrets are not fed by a board, they need their own cable. A switch makes no power itself, so no board power means no signal.
  Ideas for next: a delay, custom chips (save a circuit as one tile), a "Logic lab" with puzzles. Sounds were discussed (Claude can generate effects), not started.
- Goal: finish the game at its most basic soon, extra details later. The full loop works: gather, build, train, fight, win or lose.
- v0.4.0 is built from the commit "Add circuit boards" (check `gh release list` to see if it is published): saving, new interface, hacking terminal, EMP,
  signals and circuit boards in the demos, and much faster drawing. A "Blackout" demo (battery sensor and power switch) was suggested next, not decided.
- Nobody has reported a full playthrough of either difficulty mode yet, so the balance is a guess. The Windows build and
  the Victory and Defeat screens have not been checked on a real screen.
- Also open: play both modes and tune `LEVELS`; enemies only send drones, since nothing else crosses rivers (they could build bridges).
- `STATS.md` counts the messages the user has sent and the tokens used, over all sessions. Update it with `python3 tools/chat_stats.py`
  before each commit and at the end of a session.
- Multiplayer is only a "not built yet" page in the menu.

## Layout
- `game/` Godot project (run `godot -e --path game` to edit, `godot --path game` to play)
  - `scripts/` all game code; `main.tscn` is a minimal scene
  - `scripts/main.gd` (~3800 lines) holds nearly all game logic. Find your way with `grep -n "^func \|^# ---"`. Main parts:
    `BUILDINGS`, `UNITS`, `BUILD_MENU` (all stats and costs, near the top), `_right_click` and `_left_release` (orders),
    `update_gather`, `update_build`, `_guard` (automatic defense), `update_attack`, `tick_universities`, `_rebuild_panel` (bottom menu)
  - `scripts/title_screen.gd` menu and night scene, `demos.gd` playable demo scenes, `settings.gd` saved settings,
    `pause_menu.gd` Esc menu (settings, controls, save), `hud.gd` the bar at the top, `ui_style.gd` shared look of panels and buttons, `pixel_text.gd` block letters (A-Z only)
  - `scripts/enemy_ai.gd` computer players (`LEVELS` at the top sets the difficulty modes), `team_color.gdshader` recolours blue art per player
  - `scripts/logic.gd` signals: wires, circuit boards, sensor, switch, gates, turret. Not saved by `save_game.gd` yet. `sandbox` in `main.gd` is the free build menu of a demo
  - `scripts/bridges.gd` timber and steel bridges: planning, building, walking height, collapse
  - `assets/{buildings,units,cables,effects,resources}` are the only art the game loads (`res://assets/...`)
  - `tests/worker_jam.gd` headless simulation: do crowded workers keep gathering? Run it after changing
    movement or gathering code (command and settings in its header); copy it as a base for other simulations
  - `tests/enemy_game.gd` headless full game: do the computer players build up and attack? Run it after changing
    `enemy_ai.gd`, costs or combat (MODE=hard for hard mode; 8 players need SECS=1000, starts with poor ore land are slow)
  - `tests/engineer.gd` headless: the university (send in, train, cancel, destroy), who may build what (`ENGINEER_KINDS`), and that engineers gather too
  - `tests/clicking.gd` headless: near misses still hit drones, and clicks on the ground, trees and own units still work
  - `scripts/terminal.gd` the mock terminal (the button that opens it is called "Command prompt"), its files are in `data/data_center_files.json`
  - `tests/terminal.gd` headless: the terminal's size and typing line, the Tab key, scanning for, hijacking and ddosing enemy robots, recharging
  - `scripts/save_game.gd` saving and loading. New state in `main.gd`, `Unit` or `enemy_ai.gd` that matters later must be added to its lists
  - `tests/save.gd` headless: plays 5 minutes, saves, loads, compares everything and plays on; also the top bar and Esc menu. Run it after adding state
  - `tests/turncoat.gd` headless: a hijacked robot attacks its old side in a normal game
  - `tests/logic.gd` headless: gates in every direction, the turret, and the smart defense demo step by step
  - `tests/adder.gd` headless: the adding machine demo gets all 256 sums right
  - `tests/demos.gd` headless: every demo starts, and hacking works in the terminal demo
  - `tests/emp.gd` headless: EMP freeze and power cut, and the data center's terminal commands
  - `tests/panel.gd` headless: the bottom menu never changes size or moves its buttons. Run it after adding buttons or text there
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
- One player number per unit and building (0 = the human); blue in the art becomes the owner's colour.
- A unit's job is its `gather_state`: "" idle, "go"/"work"/"back" gathering, "bgo"/"build" building, "enter" walking into a university.
- New building: add it to `BUILDINGS`, `BUILD_NAMES`, `BUILD_ICONS`, `BUILD_MENU`, `describe_building`.
  The first 10 in `BUILD_MENU` have number keys, so add new ones after those.
- Game clock runs 120x for battery charging so players can watch it.
- Keep README.md in sync when changing controls, costs, or power rules.

## Working notes
- Git repo; commit when the user asks, then they push (the SSH key needs a passphrase, so pushing from here fails). Before deleting or overwriting files, check they are really duplicates.
- Blender is installed (`blender`), as is Godot 4.8 (`godot`).
- For new buildings, units or bridges: first design a few options in Blender and show them (open the `.blend`), make the game assets
  after the user picks one.
- Tests: `godot --headless --fixed-fps 30 --path game --script res://tests/<name>.gd` (`enemy_game` uses `--fixed-fps 15`). They end with
  PASS or FAIL. Run them at the same time to save waiting. After adding files, run `godot --headless --path game --import` once.
- The user tests by playing, so tell them to restart the game after a change.
- Release (only when asked, after the user has pushed and GitHub's `main` matches the local commit):
  `godot --headless --path game --export-release "Linux" ../build/linux/EnergyAge.x86_64` and
  `... "Windows Desktop" ../build/windows/EnergyAge.exe`, pack them as `build/EnergyAge-linux.tar.gz` and `build/EnergyAge-windows.zip`
  (the program at the top level, same names every time: the README links to `releases/latest/download/`), then `gh release create vX.Y.Z`.
  `build/` and `game/export_presets.cfg` are not in git.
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
- EMP placement: an engineer only has to be selected, so it can be dropped anywhere on the map, even on an enemy base. Maybe limit it. Enemies do not use EMPs.
- Energy income from powered panels.
- Hacking mini-game (started: the data center has a mock terminal with its own files, `terminal.gd`, and can scan for and hijack enemy robots; breaching enemy servers is not built): data center produces compute; breaching an enemy server opens an in-game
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
- The user's robots defend the base automatically, so the user does not have to notice an attack. Orders always come first.
- Hacking stays simple for now: `wireshark` lists enemy robots by type only, pick one and press Enter (no addresses or passwords). Cyborgs cannot be hacked, they are half human. A hijacked robot attacks its old side at once.
- Hacking tools recharge after use, but the terminal can always be opened. A ddos makes robots go in circles for a few seconds.
- EMP: at most 30 seconds, hits both sides, people are immune.
- Workers should never just stop: they look for another drop-off or deposit, and gather on their own after building a depot or farm.
