# Plays a game by itself, without a window, and reports what the computer enemies got done.
# Fails if an enemy never builds a machine shop or never attacks. You (player 0) just stand there.
#
#   godot --headless --fixed-fps 15 --path game --script res://tests/enemy_game.gd
#
# Optional settings, put in front of the command:  SECS=900 (game seconds)  PLAYERS=2  MODE=hard
extends SceneTree

const FPS := 15   # must match --fixed-fps

var main
var frame := 0
var secs := int(_setting("SECS", "900"))
var players := int(_setting("PLAYERS", "2"))
var shop_at := {}     # player -> when its machine shop was ready
var attack_at := {}   # player -> when it first attacked
var out_at := {}
var backup_at := {}   # player -> when it had a second town center


func _setting(key: String, default: String) -> String:
	var value := OS.get_environment(key)
	return default if value == "" else value


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		main.start_game(players, _setting("MODE", "regular"))
		main.minimap.visible = false   # drawing it is most of the work, and nobody is looking
	if frame <= 3:
		return false
	paused = false   # the victory and defeat screens pause the game
	for ai in main.enemies:
		if not shop_at.has(ai.player) and ai._my_shop() != null:
			shop_at[ai.player] = int(main.clock)
		if not attack_at.has(ai.player) and ai.attacks > 0:
			attack_at[ai.player] = int(main.clock)
		if not backup_at.has(ai.player):
			var towns := 0
			for b in main.building_hp:
				if main.building_hp[b].player == ai.player and main.building_hp[b].kind == "town":
					towns += 1
			if towns > 1:
				backup_at[ai.player] = int(main.clock)
	for p in players:
		if main.defeated[p] and not out_at.has(p):
			out_at[p] = int(main.clock)
	if frame % (FPS * 120) == 0:
		for ai in main.enemies:
			var kinds := {}
			for u in main.units:
				if u.player == ai.player:
					kinds[u.info.name] = kinds.get(u.info.name, 0) + 1
			print("%4ds player %d  next: %-8s %s %s" % [main.clock, ai.player, ai._next_goal(), kinds, main.stock[ai.player]])
	if frame < secs * FPS:
		return false
	print("machine shops ready: ", shop_at, "\nfirst attacks: ", attack_at, "\nbackup town centers: ", backup_at, "\ndefeated: ", out_at)
	var ok := true
	for ai in main.enemies:
		if not out_at.has(ai.player) and not (shop_at.has(ai.player) and attack_at.has(ai.player)):
			ok = false
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
	return true
