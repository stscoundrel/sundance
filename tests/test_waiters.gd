extends SceneTree
## The party's guests and waiters (Civilian: "reveller", "waiter", at Puente de Plata):
##   who     - ten guests in knots on the forecourt and in the yard, a glass in hand;
##             two waiters at the big house's door with a tray; bodies baked for it.
##   turn    - a guest turns to someone in his knot.
##   sip     - a sip: the glass up, and he sees less meanwhile.
##   mingle  - he moves on to another knot at his own end of the party.
##   man     - a waiter takes a glass to a man at his post; the man drinks it as a swig
##             of his own (his eyes cut down), and it can make him drunk.
##   guest   - a waiter takes one to a guest, who sips it.
##   pantry  - an empty tray: back to the door, and out again with a full one.
##   sober   - the detective and the marksman, and the bridge's men, are never served.
##   body    - a guest who comes on a body screams: the men near come to see, and the
##             guests run for the big house.
##   killing - a man knifed in front of the guests: they cry murder and run.
##   godot --headless --path . --fixed-fps 60 -s tests/test_waiters.gd

var game: Node
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var guest: Civilian       # the yard guest the test follows
var start := Vector2.ZERO
var man: Enemy
var waiter: Civilian
var waiter2: Civilian
var other: Civilian
var saw_pantry := false
var screams_was := 0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	seed(41)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _revellers() -> Array:
	return game.civilians.filter(func(c): return c.reveller)


func _waiters() -> Array:
	return game.civilians.filter(func(c): return c.waiter)


## Everyone's habits put off (the men's and the guests'), and the waiters kept at
## the door, bar what the test asks of one.
func _hush() -> void:
	for e in game.enemies:
		e.habits.drink_at = INF
		e.habits.talk_at = INF
		e.habits.sky_at = INF
		e.habits.smoke_at = INF
		e.habits.nature_at = INF
		e.warm_at = INF
	for c in _revellers():
		c.sip_at = INF
		c.mingle_at = INF
		c.turn_at = INF
	for w in _waiters():
		_park(w)


func _park(w: Civilian) -> void:
	w.st = Civilian.St.PANTRY
	w.work_t = 1.0e9
	w.global_position = w.home


## Nobody but `a` wants a glass just now (they've all just had one).
func _only(a: Actor) -> void:
	for x in game.enemies + game.civilians:
		x.set_meta("served", game.clock)
	a.set_meta("served", -1000.0)


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
		_plan()
	if frame <= 3:
		return false
	game._quiet = maxf(game._quiet, 30.0)   # (a long quiet: the men at their ease)
	t += delta
	if queue.is_empty():
		print("waiters test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	if t >= queue[0][0]:
		var c: Callable = queue[0][1]
		var limit: float = queue[0][2] if queue[0].size() > 2 else INF
		var r = c.call()
		if r == false and t < limit:
			return false   # (not yet: ask again next frame)
		if r == false:
			check(false, "timed out")
		queue.pop_front()
		t = 0.0
	return false


func _plan() -> void:
	queue = [
		[0.0, func():
			return game.state == "play", 15.0],
		[0.0, func():
			step = "who"
			var rv := _revellers()
			var ws := _waiters()
			check(rv.size() == 10, "%d guests" % rv.size())
			check(ws.size() == 2, "%d waiters" % ws.size())
			var yard := rv.filter(func(c): return Iso.to_grid(c.home).y > 42.0)
			check(yard.size() == 4, "%d guests in the yard" % yard.size())
			for c in rv:
				check(c.has_anim(c._upper_key("sip")) and c.has_anim(c._upper_key("talk")), "a %s isn't baked with a glass" % c.kind)
				check(c.refuge != Vector2.INF, "a guest with nowhere to run")
			for w in ws:
				check(w.has_anim(w._upper_key("offer")), "the waiter isn't baked with a tray")
				check(w.glasses == Civilian.TRAY, "a waiter out with %d glasses" % w.glasses)
				check(w.home.distance_to(w.refuge) < 40.0, "a waiter's pantry isn't by the big house's door")
				check(not w.snitch, "a waiter who snitches")
			_hush()
			guest = yard.filter(func(c): return Iso.to_grid(c.home).x < 62.0)[0]
			other = yard.filter(func(c): return Iso.to_grid(c.home).x > 66.0)[0]
			waiter = ws[0]
			waiter2 = ws[1]],
		[0.2, func():
			step = "turn"
			guest.turn_at = game.clock],
		[0.0, func():
			if guest.chat_with == null:
				return false
			check(guest.chat_with.global_position.distance_to(guest.global_position) < Civilian.KNOT, "turned to someone not in his knot")
			check(guest.desired.dot((guest.chat_with.global_position - guest.global_position).normalized()) > 0.9,
				"not turned to the one he's talking to"), 2.0],
		[0.0, func():
			step = "sip"
			guest.chat_with = null
			guest.turn_at = INF
			guest.sip_at = game.clock],
		[0.0, func():
			if guest.sip_t < 0.0:
				return false
			check(guest.sight() == Civilian.SIP_EYES, "sees as far with the glass up")
			check(game.stats.get("sips", 0) >= 1, "no sip counted"), 2.0],
		[0.0, func():
			step = "mingle"
			start = guest.global_position
			guest.mingle_at = game.clock],
		[0.0, func():
			return guest.st == Civilian.St.WALK, 5.0],   # (once the sip's done)
		[0.0, func():
			if guest.st != Civilian.St.IDLE:
				return false
			check(guest.global_position.distance_to(start) > Civilian.KNOT, "didn't go anywhere")
			var near := _revellers().filter(func(c): return c != guest and c.global_position.distance_to(guest.global_position) < Civilian.KNOT)
			check(not near.is_empty(), "not in another knot")
			check(guest.home.distance_to(start) < Civilian.MINGLE_REACH, "went off his end of the party")
			guest.mingle_at = INF, 15.0],
		[0.0, func():
			step = "man"
			var at_pole: Array = game.enemies.filter(func(e): return e.kind == "guard" and e.at_party() and not e.is_drunk())
			check(not at_pole.is_empty(), "no sober guard at the party")
			man = at_pole[0]
			check(man.would_drink(), "the guard by the pole won't take one")
			man.tdata["tipple"] = 1.0   # (this one does it)
			_only(man)
			waiter.global_position = man.global_position + Vector2(50.0, 10.0)
			waiter.glasses = Civilian.TRAY
			waiter.st = Civilian.St.IDLE],
		[0.0, func():
			if man.habits.drink_t < 0.0:
				return false
			check(waiter.st == Civilian.St.SERVE, "not at his elbow with the tray")
			check(waiter.glasses == Civilian.TRAY - 1, "the tray's not a glass down")
			check(man.eyes() == Vector2(0.4, 0.5), "his eyes not cut down with the glass up")
			check(game.stats.get("drinks served", 0) == 1, "no drink served counted"), 10.0],
		[0.0, func():
			return man.is_drunk(), 8.0],
		[0.0, func():
			step = "guest"
			_park(waiter)
			_only(other)
			waiter2.global_position = other.global_position + Vector2(-40.0, 20.0)
			waiter2.st = Civilian.St.IDLE],
		[0.0, func():
			if other.sip_t < 0.0:
				return false
			check(waiter2.glasses == Civilian.TRAY - 1, "the guest's glass not off the tray"), 10.0],
		[0.0, func():
			step = "pantry"
			_park(waiter2)
			_only(other)   # (nobody wants one: he goes back and waits)
			waiter.glasses = 0
			waiter.global_position = waiter.home + Vector2(40.0, 20.0)
			waiter.st = Civilian.St.IDLE],
		[0.0, func():
			if waiter.st == Civilian.St.PANTRY:
				saw_pantry = true
				check(waiter.global_position.distance_to(waiter.home) < 8.0, "filling up away from the door")
			return waiter.glasses == Civilian.TRAY, 15.0],
		[0.0, func():
			check(saw_pantry, "a full tray without going back for it")
			_park(waiter)],
		[0.0, func():
			step = "sober"
			for e in game.enemies:
				if e.kind in ["detective", "marksman"] or Iso.to_grid(e.home).x < 52.0:
					check(not e.would_drink(), "a %s would take a glass" % e.kind)],
		[0.0, func():
			step = "body"
			screams_was = game.stats.get("screams", 0)
			var miner: Civilian = game.civilians.filter(func(c): return c.kind == "peon")[0]
			miner.die(Vector2.RIGHT)
			var lady: Civilian = _revellers().filter(func(c): return Iso.to_grid(c.home).x > 72.0 and Iso.to_grid(c.home).y < 40.0)[0]
			miner.global_position = lady.global_position + lady.facing * 30.0
			other = lady],
		[0.0, func():
			if other.st != Civilian.St.FLEE:
				return false
			check(game.stats.get("screams", 0) > screams_was, "no scream")
			check(other.hid_at == other.refuge, "not running for the big house")
			var dead: Array = game.civilians.filter(func(c): return not c.alive)
			check(dead.any(func(c): return c.has_meta("cried_over")), "the body not marked cried over"), 3.0],
		[0.0, func():
			return game.enemies.any(func(e): return e.alive and e.st == Enemy.St.INVESTIGATE), 2.0],
		[0.0, func():
			step = "killing"
			screams_was = game.stats.get("screams", 0)
			var g: Enemy = game.enemies.filter(func(e): return e.kind == "gambler").reduce(func(a, b):
				return a if a.global_position.distance_to(guest.global_position) < b.global_position.distance_to(guest.global_position) else b)
			check(g.global_position.distance_to(guest.global_position) < 200.0, "no gambler near the guest")
			g.die(Vector2.RIGHT)],
		[0.0, func():
			if guest.st != Civilian.St.FLEE:
				return false
			check(game.stats.get("screams", 0) > screams_was, "nobody cried murder")
			check(guest.hid_at == guest.refuge, "not running for the big house"), 3.0],
	]
