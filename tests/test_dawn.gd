extends SceneTree
## Puente de Plata's dawn (Night's dawn, Captive's "dawn"), brought on early (the
## dawn meta: greying at 12 s, up by 32 s) rather than waited for at five minutes:
##   night    - dead of night: a man sees only his near band into the dark; the
##              strike leader tied, nobody counting, nothing said of first light.
##   warned   - the sky greying: the stranger told they'll shoot him at first light,
##              and the HUD counting down to it.
##   ramp     - all the way up, a man's reach into the dark grows smoothly, never a
##              step (nor the dark band his cone's drawn with, nor a lit man's dazzle).
##   light    - first light (halfway up): his guard counting him out, though nothing's
##              stirred, the HUD saying why; then he's shot.
##   sunup    - as good as day: each man with a lantern or a torch puts it out in his
##              own time, 5-60 s on, one by one; torches thrown down out in the dirt;
##              nobody goes to light anything again.
##   godot --headless --path . --fixed-fps 60 -s tests/test_dawn.gd

var game: Node
var frame := 0
var failures := 0
var step := "night"
var t := 0.0
var mark := 0.0
var last_reach := -1.0
var last_band := -1.0
var last_dazzle := -1.0
var lit_spot := Vector2.INF
var max_step := 0.0
var carriers := 0
var outs: Array[float] = []   # game s each light went out at sunup
var executed := false
var torch_men := {}   # each man carrying a torch by night: his guns before he took it up
const DAWN := [12.0, 20.0]
const SAFE := Vector2(-2000, 2000)   # (off the map: no lamp's light there)


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_alarm", true)
	Engine.set_meta("no_fireworks", true)
	Engine.set_meta("dawn", DAWN)
	seed(37)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _finish() -> bool:
	print("dawn test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


func _hud_says(what: String) -> String:
	for l in game.hud.status_lines():
		if str(l[0]).contains(what):
			return str(l[0])
	return ""


func _carried() -> Array:
	return game.night.lights.filter(func(l): return l["kind"] == "carried")


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
		game.player.in_coffin = true   # (unseen: nothing but the dawn stirs them)
	if frame <= 3:
		return false
	t += delta
	var n: Night = game.night
	var cap: Captive = game.captive
	if t > 100.0:
		check(false, "stuck in %s (clock %.1f)" % [step, game.clock])
		return _finish()
	if cap and not executed and not cap.man.alive:
		executed = true
	if n and n.sun_up():   # (each light put out, when)
		var c: int = game.stats.get("lights out at sunup", 0)
		while outs.size() < c:
			outs.append(game.clock)
	match step:
		"night":
			if t < 5.0:
				return false   # (the opening)
			check(n != null and n.dawn == Vector2(DAWN[0], DAWN[1]), "the dawn meta didn't bring the dawn on")
			check(cap != null and cap.dawn_at == 0.5, "the strike leader has no first light")
			if n == null or cap == null:
				return _finish()
			check(n.dark_now() == 1.0, "not dark yet at %.1f s" % game.clock)
			check(is_equal_approx(n.reach(Enemy.NEAR, SAFE, Enemy.VIEW), Enemy.NEAR), "in the dark a man sees past his near band")
			check(cap.state == "tied" and not cap.warned and cap.dawn_left() < 0.0, "first light spoken of before the sky's greying")
			check(_hud_says("FIRST LIGHT") == "", "the HUD speaks of first light already")
			carriers = _carried().size()
			check(carriers >= 2, "only %d men carrying a light" % carriers)
			for l in _carried():
				if l["torch"]:
					lit_spot = n.where(l)   # (in a torch's glare: dazzled, by night)
					var tm: Enemy = l["man"]
					if not tm._before_torch.is_empty():
						torch_men[tm] = tm._before_torch["loadout"]
			check(lit_spot != Vector2.INF and n.dazzle(lit_spot) < 1.0, "nobody stands dazzled in a torch's light")
			step = "warned"
		"warned":
			if game.clock >= DAWN[0] + 0.2:
				check(cap.warned and game.hud.banner_text == cap.dawn_told, "not told as the sky greys: '%s'" % game.hud.banner_text)
				var line := _hud_says("FIRST LIGHT")
				check(line.ends_with("0:%02d" % ceili(cap.first_light() - game.clock)), "the HUD's not counting to first light: '%s'" % line)
				check(cap.state == "tied", "counting already")
				step = "ramp"
		"ramp":
			var r: float = n.reach(Enemy.NEAR, SAFE, Enemy.VIEW)
			var b: float = n.dark_band(Enemy.NEAR, Enemy.VIEW)
			var z: float = n.dazzle(lit_spot)
			if last_reach >= 0.0:
				check(r >= last_reach - 0.001, "his reach shrank at %.2f s: %.2f -> %.2f" % [game.clock, last_reach, r])
				max_step = maxf(max_step, absf(r - last_reach))
				check(absf(b - last_band) < 1.5, "the cone's dark band jumped at %.2f s: %.2f -> %.2f" % [game.clock, last_band, b])
				check(absf(z - last_dazzle) < 0.02, "the dazzle jumped at %.2f s: %.3f -> %.3f" % [game.clock, last_dazzle, z])
			last_reach = r
			last_band = b
			last_dazzle = z
			if cap.state == "guard" and not cap.dawned:
				check(false, "counting before first light")
			if cap.dawned and mark == 0.0:
				mark = game.clock
				check(absf(game.clock - cap.first_light()) < 0.1 and cap.state == "guard" and cap.seconds_left() > 24.5,
					"first light, and no count: %s %.1f" % [cap.state, cap.seconds_left()])
				check(_hud_says("THE GUARD: FIRST LIGHT") != "", "the HUD doesn't say why he's counting")
			if game.clock >= DAWN[0] + DAWN[1] + 0.5:
				check(r == Enemy.VIEW and n.dark_now() == 0.0, "not day by the dawn's end: %.1f" % r)
				check(max_step < (Enemy.VIEW - Enemy.NEAR) * 0.004, "his reach grew in steps (%.2f px a frame)" % max_step)
				check(cap.dawned, "no first light")
				check(n.sun_up_at < game.clock and n.sun_up_at > DAWN[0] + DAWN[1] * 0.7, "the sun came up at %.1f" % n.sun_up_at)
				for l in _carried():
					check(l["douse_at"] >= n.sun_up_at + 5.0 and l["douse_at"] <= n.sun_up_at + 60.0, "a man's to put his out at %.1f" % l["douse_at"])
				step = "sunup"
		"sunup":
			if _carried().is_empty() and executed:
				check(game.stats.get("captive executed by", "") == cap.guard.kind, "his guard didn't shoot him")
				check(game.stats.get("captive dawn", false), "his death wasn't the dawn's")
				check(outs.size() == carriers, "%d lights put out of %d (%s)" % [outs.size(), carriers, game.stats])
				var times := {}
				for o in outs:
					times[snappedf(o, 0.5)] = true
				check(times.size() >= mini(carriers, 2), "the lights went out all at once")
				check(outs.min() >= n.sun_up_at + 5.0, "a light out sooner than 5 s after sunup")
				for l in n.lights:
					if l["kind"] == "dropped" and l.get("day", false):
						check(not n.is_on(l) and l["torch"], "a torch thrown down still burning")
				for e in game.enemies:
					check(not (e.st == Enemy.St.ERRAND and e.errand == "relight"), "%s off to light a lamp by day" % e.kind)
				check(not torch_men.is_empty(), "no torch-bearer with guns to give back")
				for tm in torch_men:
					check(tm.loadout == torch_men[tm] and tm._before_torch.is_empty() and tm.weapon.kind == tm.loadout[0],
						"%s's torch out, and his guns not given back: %s" % [tm.kind, tm.loadout])
				return _finish()
			if executed and cap.state != "dead":
				check(false, "dead, and the captive doesn't know it")
	return false
