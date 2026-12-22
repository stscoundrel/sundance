extends SceneTree
## Puente de Plata's detective following things up (Turnout's follow-up), the
## stranger unseen throughout:
##   keen     - he notices a light gone out from further off than a guard does.
##   lamp     - a lantern put out by his round: he walks over and lights it, and his
##              round takes it in after; the party carries on.
##   missing  - a man he's seen at his post, killed and hauled off: coming by again
##              he walks over (no running, no light) and looks about where the man
##              stood, finds nothing, and goes back to his round, wary; the party
##              carries on.
##   found    - the same, with the body left by the post: he finds it, and takes the
##              word back to the party at a hurry (no whistle: nothing turns out until
##              he's there), and the party turns out on his word.
##   silenced - the same, and the detective cut down on his way back with it: the
##              party never hears.
##   killed   - the same, and the detective cut down on his way: nothing comes of it.
##   crossing - every third time by the bridge he goes over it to the toll and back,
##              and knows the man at the ore shed after, seen from the toll.
##   godot --headless --path . --fixed-fps 60 -s tests/test_detective.gd

var game: Node
var turnout: Turnout
var det: Enemy
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var stage := 0
var gone: Enemy           # the man killed off his post
var lamp: Dictionary
var round_was := 0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_downed", true)
	Engine.set_meta("no_gasp", true)
	_fresh()


func _fresh() -> void:
	if game:
		game.queue_free()
	seed(47)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	frame = 0
	t = 0.0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
		game.player.in_coffin = true   # (unseen throughout)
		queue = [_lamp, _nothing_found, _found, _killed, _crossing, _silenced][stage].call()
	if frame <= 3:
		return false
	t += delta
	if queue.is_empty():
		stage += 1
		if stage < 6:
			_fresh()
			return false
		print("detective test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	if t >= queue[0][0]:
		var c: Callable = queue[0][1]
		var limit: float = queue[0][2] if queue[0].size() > 2 else INF
		var r = c.call()
		if r == false and t < limit:
			return false   # (not yet: ask again next frame)
		if r == false:
			check(false, "timed out (%d steps left)" % queue.size())
			queue.clear()
			return false
		queue.pop_front()
		t = 0.0
	return false


func _start() -> Array:
	return [
		[0.0, func(): return game.state == "play", 15.0],
		[0.5, func():
			turnout = game.turnout
			check(turnout != null, "no turn-out at Puente de Plata")
			if turnout == null:
				queue.clear()
				return
			check(turnout.detectives.size() == 1, "%d detectives" % turnout.detectives.size())
			det = turnout.detectives[0] if not turnout.detectives.is_empty() else null
			if det == null:
				queue.clear()],
	]


## Out of everyone's sight first, and killed there with nobody the wiser.
func _kill_away(e: Enemy) -> void:
	e.global_position = Iso.to_screen(Vector2(4.0, 4.0))
	e.silent_death = true
	e.die(Vector2.RIGHT, game.player)


## A man he's come to know at his post (not the foreman: his whistle's another test's).
func _known_man() -> bool:
	for o: Enemy in turnout.known[det]:
		if o.alive and not o.tdata.get("whistle", false):
			gone = o
			return true
	return false


## The man he knows killed and hauled off; and the detective coming by again to look.
func _missing() -> Array:
	return [
		[0.0, func(): step = "missing"],
		[0.0, func(): return _known_man(), 40.0],
		[0.0, func(): _kill_away(gone)],
		[0.0, func(): return det.errand == "follow", 45.0],
		[0.0, func():
			check(game.stats.get("followed up", 0) == 1, "followed up %d times" % game.stats.get("followed up", 0))
			check(det.errand_at.distance_to(turnout.known[det][gone]) < 1.0, "he's not gone to where the man stood")
			check(not det.running, "he hurries")
			check(det.lamp.is_empty(), "he's taken a light")
			check(not turnout.out, "the party's turned out at a man missing")],
	]


## The same out by the bridge, away from the party: a man at his post there he's
## seen (as if on his round), killed and hauled off; and him coming by again.
func _missing_far() -> Array:
	return [
		[0.0, func():
			step = "missing far"
			var corner := Iso.to_screen(Vector2(47.8, 41.6))
			var bd := INF
			for o: Enemy in turnout.watch:
				if o.alive and o.patrol.size() <= 1 and not turnout.in_party(o.home) and o.home.distance_to(corner) < bd \
						and not o.tdata.get("fireworks", false):   # (not the man at the fireworks' stand, by the yard)
					bd = o.home.distance_to(corner)
					gone = o
			check(gone != null, "nobody posted by the bridge")
			if gone == null:
				queue.clear()
				return
			turnout.known[det][gone] = gone.home
			_kill_away(gone)],
		[0.0, func(): return det.errand == "follow", 60.0],
		[0.0, func(): return det.errand_t > 0.0, 30.0],   # (there: out of the yard's sight)
	]


func _lamp() -> Array:
	return _start() + [
		[0.0, func():
			step = "keen"
			var guard: Enemy = null
			for e: Enemy in game.enemies:
				if e.kind == "guard" and e.alive:
					guard = e
					break
			lamp = {}
			var bd := INF
			for l in game.night.lights:
				if l["kind"] == "porch" and not l["out"] and not Night.smashed(l):
					var d: float = game.night.where(l).distance_to(det.global_position)
					if d < bd:
						bd = d
						lamp = l
			check(not lamp.is_empty(), "no porch lantern")
			if lamp.is_empty() or guard == null:
				queue.clear()
				return
			# both stood the same way, at the same distance: further than a guard notices it
			var p: Vector2 = game.night.where(lamp)
			var d := det.view_range() * Night.NOTICE * 1.25
			lamp["out"] = true
			for e: Enemy in [det, guard]:
				var was := e.global_position
				e.global_position = p + Vector2(d, 0.0)
				e.facing = Vector2.LEFT
				var seen: bool = not game.night.out_light_seen_by(e).is_empty()
				e.global_position = was
				if e == det:
					check(seen, "the detective doesn't see the light out")
				else:
					check(not seen, "a guard sees it as far")
			lamp["out"] = false],
		[0.0, func():
			step = "lamp"
			round_was = det.patrol.size()
			lamp["out"] = true
			lamp["out_at"] = game.clock],
		[0.0, func(): return lamp["relighter"] == det or not lamp["out"], 40.0],
		[0.0, func():
			check(lamp["relighter"] == det, "somebody else went to light it")
			check(det.errand == "relight", "the detective isn't off to light it")],
		[0.0, func(): return not lamp["out"], 40.0],
		[0.5, func():
			var p: Vector2 = game.night.where(lamp)
			var near := Array(det.patrol).any(func(q: Vector2): return q.distance_to(p) < 40.0)
			check(near, "his round doesn't take in the lantern")
			check(det.wary, "he's not wary")
			check(not turnout.out, "the party's turned out at a light out")
			check(game.band.playing, "the band's stopped")],
	]


func _nothing_found() -> Array:
	return _start() + _missing() + [
		[0.0, func(): return det.errand_t > 0.0, 30.0],   # (the walk over from his round)
		[0.0, func(): det.errand_len = det.errand_t + 2.0],   # (and a moment about the post, not his 14-20 s)
		[0.0, func(): return det.errand != "follow", 10.0],
		[0.0, func():
			step = "nothing"
			check(det.wary, "he's not wary after")
			check(det.st in [Enemy.St.RETURN, Enemy.St.PATROL, Enemy.St.GUARD], "he's not gone back to his round")
			check(not turnout.out, "the party's turned out at nothing found")
			check(game.band.playing, "the band's stopped")],
		[3.0, func():
			check(game.stats.get("followed up", 0) == 1, "he follows the same man up twice")],
	]


func _found() -> Array:
	return _start() + _missing_far() + [
		[0.0, func():
			step = "found"
			gone.global_position = game.free_point_near(det.errand_at + Vector2(14.0, 6.0), 20.0)],
		[0.0, func(): return game.stats.has("detective found") or turnout.out, 30.0],
		[0.0, func():
			check(not turnout.out, "turned out the moment he found it (%s)" % turnout.cause)
			check(det.errand == "tell" and det.running, "he's not hurrying back with it")
			check(not turnout.in_party(det.global_position), "he found it in the yard")],
		[0.0, func(): return turnout.out, 60.0],
		[0.0, func():
			check(turnout.cause == "detective", "turned out by %s" % turnout.cause)
			check(game.stats.has("detective told"), "not on the detective's word")
			check(turnout.in_party(det.global_position), "he never got to the party")
			check(game.stats["detective told"] - game.stats["detective found"] > 3.0, "the word got there too soon (%.1f s)" % (game.stats["detective told"] - game.stats["detective found"]))
			check(not game.band.playing, "the band plays on")],
	]


func _killed() -> Array:
	return _start() + _missing() + [
		[0.5, func():
			step = "killed"
			_kill_away(det)],
		[10.0, func():
			check(not turnout.out, "the party turned out with the detective dead (%s)" % turnout.cause)
			check(not game.stats.has("detective found"), "he found it dead")],
	]


func _crossing() -> Array:
	var toll := Iso.to_screen(Vector2(30.0, 38.0))
	return _start() + [
		[0.0, func():
			step = "crossing"
			check(det.detour.size() >= 2 and det.detour_every == 3, "no crossing on his round")
			check(det.detour_i < 0, "he starts out on his crossing")
			det.detour_n = det.detour_every - 1   # (the next time by the bridge's the third)
			det.patrol_i = det.detour_after   # (and he's nearly there)
			det.global_position = game.free_point_near(det.patrol[det.detour_after], 24.0)],
		[0.0, func(): return game.stats.get("crossings", 0) == 1, 40.0],
		[0.0, func(): return det.global_position.distance_to(toll) < 24.0, 60.0],
		[0.0, func(): return det.detour_i < 0, 60.0],
		[0.0, func():
			check(det.patrol_i == (det.detour_after + 1) % det.patrol.size(), "he's not gone on with his round")
			var knows := false
			for o: Enemy in turnout.known[det]:
				if Iso.to_grid(o.home).distance_to(Vector2(12.6, 27.0)) < 1.0:
					knows = true
			check(knows, "he doesn't know the man at the ore shed")
			check(not turnout.out, "the party's turned out")],
	]


func _silenced() -> Array:
	return _start() + _missing_far() + [
		[0.0, func():
			step = "silenced"
			gone.global_position = game.free_point_near(det.errand_at + Vector2(14.0, 6.0), 20.0)],
		[0.0, func(): return det.errand == "tell", 30.0],
		[0.5, func(): _kill_away(det)],
		[10.0, func():
			check(not turnout.out, "the party turned out with the word lost (%s)" % turnout.cause)
			check(game.stats.has("word lost"), "the word's not lost")],
	]
