extends SceneTree
## Puente de Plata's alarm in two steps (Turnout), the stranger unseen throughout:
##   who      - the party's men are who turn out; the forecourt's stay by the house,
##              the detective goes his own way, the bridge's are the night's watch.
##              Falling back, the company's men are called in English.
##   missing  - a bridge man killed and hauled off out of sight: after a while his mate
##              misses him and goes to look where he stood; the party carries on (the
##              band playing, nobody turned out).
##   whistle  - a body in the yard: the party turns out. The music stops, the foreman
##              whistles, the guests look a moment, then go in and stay in; the men stop
##              to be sure of it (the drunk ones longer), then light torches (the
##              drunk ones still drunk) and go out in parties of two or three, nobody
##              from the forecourt among them; a man runs to the rocket and it goes up,
##              its light over the yard from the sky (a man caught at a call of nature
##              cut short by it); every torch on the screen is
##              drawn, within the shader's 48; and the parties go on round the bridge.
##   piecemeal- the foreman dead first: no whistle, the torches come slowly, Silverhand
##              shouts the rest out, and the man sent late to the rocket, cut down on
##              the way, means no rocket that night.
##   godot --headless --path . --fixed-fps 60 -s tests/test_turnout.gd

var game: Node
var turnout: Turnout
var night: Night
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var stage := 0
var dead_mate: Enemy
var yard_spot := Iso.to_screen(Vector2(62.0, 50.0))
var t_out := 0.0
var caught_short: Enemy   # a torch-bearer at a call of nature when the whistle goes


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_captive", true)   # (the strike leader at the pole is test_prisoner's)
	Engine.set_meta("no_downed", true)
	Engine.set_meta("no_gasp", true)
	_fresh()


func _fresh() -> void:
	if game:
		game.queue_free()
	seed(43)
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
		queue = _with_foreman() if stage == 0 else _without_foreman()
	if frame <= 3:
		return false
	t += delta
	if queue.is_empty():
		stage += 1
		if stage < 2:
			_fresh()
			return false
		print("turnout test: ", "OK" if failures == 0 else "%d failures" % failures)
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
		queue.pop_front()
		t = 0.0
	return false


## Out of everyone's sight first, and killed there with nobody the wiser.
func _kill_away(e: Enemy) -> void:
	e.global_position = Iso.to_screen(Vector2(4.0, 4.0))
	e.silent_death = true
	e.die(Vector2.RIGHT, game.player)


## One of the yard's drinkers, dead, and left lying in the middle of the party.
func _body_in_the_yard() -> void:
	for e: Enemy in turnout.men:
		if e.alive and e.kind == "drunkard":
			_kill_away(e)
			e.global_position = yard_spot
			return


func _torches() -> Array:
	return night.lights.filter(func(l): return l["torch"] and l["kind"] == "carried")


func _with_foreman() -> Array:
	return [
		[0.0, func(): return game.state == "play", 15.0],
		[0.5, func():
			step = "who"
			turnout = game.turnout
			night = game.night
			check(turnout != null and night != null, "no turn-out at Puente de Plata")
			if turnout == null or night == null:
				queue.clear()
				return
			check(turnout.men.size() >= 10, "only %d men at the party" % turnout.men.size())
			check(turnout.men.any(func(e): return e.kind == "foreman"), "the foreman isn't the party's")
			check(not turnout.men.any(func(e): return e.kind in ["silverhand", "rural", "teniente", "detective"]),
				"the forecourt or the detective among the party's men")
			check(turnout.watch.any(func(e): return e.kind == "marksman"), "the marksman isn't the night's watch")
			check(turnout.stand != Vector2.INF and turnout.spots.size() >= 4, "no rocket stand, or no spots to search")
			check(game.band != null and game.band.playing, "no band playing")
			check(not turnout.out, "turned out already")
			game.gang_alarm._pick_holdout("", {}, game.level["holdouts"])   # (the call alone: nobody sent)
			game.stats.erase("holdout")
			check(game.hud.banner_text.begins_with("To the ") and not "muchachos" in game.hud.banner_text,
				"the company calls its men back in Spanish: '%s'" % game.hud.banner_text)],
		[0.0, func():
			step = "missing"
			for m: Enemy in turnout.watch:
				if not turnout.mates[m].is_empty():
					dead_mate = turnout.mates[m][0]
					break
			check(dead_mate != null, "nobody on the watch with a mate")
			if dead_mate:
				_kill_away(dead_mate)],
		[0.0, func(): return turnout.missed.has(dead_mate), 3.0],   # (his mate's noticed him gone...)
		[0.0, func(): turnout.missed[dead_mate] = game.clock],   # (...and it's been a while: not his 20-30 s)
		[0.0, func(): return game.stats.get("missed", 0) >= 1, 15.0],
		[0.0, func():
			var lookers: Array = turnout.mates[dead_mate].filter(func(e): return e.alive and e.st == Enemy.St.INVESTIGATE)
			check(not lookers.is_empty(), "nobody went to look for the missing man")
			for e: Enemy in lookers:
				check(e.path.size() > 0 and e.path[e.path.size() - 1].distance_to(dead_mate.home) < 40.0,
					"not off to where the missing man stood")
			check(not turnout.out, "a man missing at the bridge turned the party out")
			check(game.band.playing, "the band stopped for a man missing at the bridge")],
		[0.0, func():
			step = "whistle"
			game.player.global_position = Iso.to_screen(Vector2(57.0, 40.0))   # (to have the yard on the screen)
			_body_in_the_yard()],
		[0.0, func(): return turnout.out, 10.0],
		[0.0, func():
			t_out = game.clock
			for e: Enemy in turnout.men:   # (one not yet turned out, caught at it as the whistle goes: the torch set has no pose for that)
				if e.alive and e.tdata.get("torches", false) and turnout.due.has(e) and e.st != Enemy.St.COMBAT:
					caught_short = e
					e.st = Enemy.St.ERRAND
					e.errand = "nature"
					e.errand_at = e.global_position
					e.errand_face = e.facing
					e.errand_t = 0.5
					e.errand_len = 30.0
					turnout._turn_out(e)   # (his turn, as he's at it)
					break
			check(caught_short != null, "nobody to catch at a call of nature")
			check(caught_short != null and not (caught_short.st == Enemy.St.ERRAND and caught_short.errand == "nature"),
				"a man at a call of nature still at it, torch and all")
			check(turnout.cause in ["body", "scream"], "turned out for %s" % turnout.cause)
			check(not game.band.playing, "the music still going")
			check(game.stats.has("whistle") and turnout.whistled, "no whistle with the foreman alive")],
		[Turnout.GAUGE.x - 0.3, func():
			check(_torches().size() <= 2, "%d torches lit before anyone's sure of the whistle" % _torches().size())   # (the shed's, and the man caught short)
			check(game.civilians.any(func(c: Civilian) -> bool: return c.alive and c.kept_in and c.wonder_until > game.clock \
				and c.velocity.length() < 1.0), "no guest stopped to look before running in")],
		[0.0, func(): return _torches().size() >= 7, Turnout.GAUGE_DRUNK.y + 1.0],
		[0.0, func():
			check(game.clock - t_out < Turnout.GAUGE_DRUNK.y + 0.5, "torches slow with the whistle: %.1f s" % (game.clock - t_out))],
		[0.0, func(): return game.clock - t_out >= Turnout.GAUGE_DRUNK.y + 0.3, Turnout.GAUGE_DRUNK.y + 1.0],
		[0.0, func():
			var folk: Array = game.civilians.filter(func(c): return c.alive and turnout.in_party(c.home))
			check(not folk.is_empty() and folk.all(func(c): return c.kept_in), "the party's folk not sent in for good")
			check(not game.civilians.any(func(c): return c.kept_in and c.st in [Civilian.St.IDLE, Civilian.St.WALK]),
				"a guest standing about")
			var out: Array = turnout.men.filter(func(e): return e.alive and e.alarm_role == "turnout")
			check(out.size() >= 9, "only %d turned out" % out.size())
			check(out.any(func(e): return e.is_drunk()), "nobody drunk among them")
			check(out.all(func(e): return not e.tdata.get("torches", false) or (not e.lamp.is_empty() and e.lamp["torch"])),
				"a torch-bearer without his torch")
			check(not game.enemies.any(func(e): return e.alive and e.alarm_role == "turnout" and not e in turnout.men),
				"a man not of the party turned out")
			check(turnout.parties.size() >= 3, "only %d parties" % turnout.parties.size())
			for p in turnout.parties:
				check(p["men"].size() >= 1 and p["men"].size() <= 3, "a party of %d" % p["men"].size())
				check(p["men"][0].tdata.get("torches", false), "a party with no torch")
			var view: Rect2 = game.view_rect(140.0)
			var drawn: Array = night._to_draw(view)
			check(drawn.size() <= Night.MAX_LIGHTS, "%d lights drawn" % drawn.size())
			for l in _torches():
				if view.grow(l["r"]).has_point(night.where(l)):
					check(l in drawn, "a torch on the screen not drawn")],
		[0.0, func(): return game.stats.has("rocket"), 8.0],
		[0.0, func():
			check(turnout.rocket == "up", "the rocket's %s" % turnout.rocket)
			var sky: Array = night.lights.filter(func(l): return l["kind"] == "sky")
			check(sky.size() == 1, "no light from the rocket")],
		[0.0, func(): return game.clock >= game.stats["rocket"] + Night.Rocket.RISE + 0.5, Night.Rocket.RISE + 1.0],   # (just after the burst)
		[0.0, func():
			var centre := Iso.to_screen(turnout.party_at)
			check(night.lamplight(centre + Vector2(150.0, 30.0)) > 0.9, "the yard not lit by the rocket")
			var drawn: Array = night._to_draw(game.view_rect(140.0))
			check(drawn.any(func(l): return l["kind"] == "sky"), "the rocket's light not drawn")],
		[0.0, func(): return turnout.parties.any(func(p): return p["leg"] >= 1), 40.0],
		[0.0, func():
			var bridge := Iso.to_screen(Vector2(40.0, 38.5))
			var yard := Iso.to_screen(turnout.party_at)
			check(turnout.men.any(func(e): return e.alive and e.home.distance_to(bridge) < e.home.distance_to(yard) * 0.6),
				"nobody gone out toward the bridge")
			check(night.lights.all(func(l): return l["kind"] != "sky"), "the rocket's light still up")],
	]


func _without_foreman() -> Array:
	return [
		[0.0, func(): return game.state == "play", 15.0],
		[0.5, func():
			step = "piecemeal"
			turnout = game.turnout
			night = game.night
			for e: Enemy in turnout.men:
				if e.kind == "foreman":
					_kill_away(e)
			game.player.global_position = Iso.to_screen(Vector2(57.0, 40.0))
			_body_in_the_yard()],
		[0.0, func(): return turnout.out, 10.0],
		[0.0, func(): t_out = game.clock],
		[2.5, func():
			check(not turnout.whistled and not game.stats.has("whistle"), "a whistle with the foreman dead")
			check(_torches().size() <= 2, "%d torches lit at once, with no foreman" % _torches().size())
			check(not game.band.playing, "the music still going")],
		[0.0, func(): return game.stats.has("rocket runner"), 32.0],
		[0.0, func():
			check(game.clock - t_out > 15.0, "the rocket sent for early: %.1f s" % (game.clock - t_out))
			check(turnout.runner != null and turnout.runner.errand == "rocket", "nobody running to the rocket")
			if turnout.runner:
				turnout.runner.die(Vector2.RIGHT, game.player)],
		[0.5, func():
			check(turnout.rocket == "stopped", "the rocket's %s with its man cut down" % turnout.rocket)],
		[0.0, func(): return game.stats.has("silverhand shout"), 32.0],
		[0.0, func():   # (lit, in a hand or dropped in the fight his runner's death started)
			return turnout.due.is_empty() and night.lights.filter(func(l): return l["torch"] and night.is_on(l)).size() >= 6, 6.0],
		[0.0, func():
			check(turnout.due.is_empty(), "%d still not turned out after Silverhand's shout" % turnout.due.size())],
		[1.0, func():
			check(not game.stats.has("rocket"), "a rocket up with its man dead")
			check(night.lights.all(func(l): return l["kind"] != "sky"), "a rocket's light, with its man dead")],
	]
