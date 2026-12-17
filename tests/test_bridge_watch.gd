extends SceneTree
## Puente de Plata's man on the bridge (a placement's "linger"): he walks the deck
## with his lantern and stands a while at each end of it, looking out, 4-7 s, where
## any other man on a round stops only a moment (1-2.5 s; the powder hut's man).
##   godot --headless --path . --fixed-fps 60 -s tests/test_bridge_watch.gd

var game: Node
var deck: Enemy
var hut: Enemy
var frame := 0
var failures := 0
var t := 0.0
var stood := 0.0     # s he's stood at the end he's at, so far
var stops: Array[float] = []
var walked := false  # (the opening's stand where he starts isn't one of his stops)


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_alarm", true)
	seed(31)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: %s" % msg)


func _finish() -> bool:
	print("bridge stops: %s" % [stops.map(func(s): return snappedf(s, 0.1))])
	print("bridge watch test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
		game.player.in_coffin = true   # (unseen: his rounds left alone)
		for e in game.enemies:
			if e.tdata.has("linger"):
				deck = e
			elif e.kind == "guard" and e.patrol.size() == 2 and e != deck and hut == null \
					and e.patrol[0].distance_to(Iso.to_screen(Vector2(46.4, 36.9))) < 4.0:
				hut = e
		check(deck != null, "nobody on the bridge lingers")
		check(hut != null, "no man walking before the powder hut")
		if deck == null or hut == null:
			return _finish()
		check(deck.linger == Vector2(4.0, 7.0), "the bridge man lingers %s" % deck.linger)
		check(hut.linger == Vector2(1.0, 2.5), "the powder hut's man lingers %s, not a moment" % hut.linger)
	if frame <= 3:
		return false
	t += delta
	if t > 60.0:
		check(false, "only %d stops at the bridge's ends in a minute" % stops.size())
		return _finish()
	var at_end := false
	for p in deck.patrol:
		if deck.global_position.distance_to(p) < 8.0:
			at_end = true
	if not at_end:
		walked = true
	if not walked:
		return false
	if deck.st == Enemy.St.PATROL and at_end and deck.get_real_velocity().length() < 1.0:
		stood += delta
	elif stood > 0.0:
		if not at_end:   # (off again, along the deck)
			stops.append(stood)
			stood = 0.0
	if stops.size() >= 2:
		for s in stops:
			check(s >= 3.9 and s <= 7.3, "stood %.1f s at an end of the bridge" % s)
		return _finish()
	return false
