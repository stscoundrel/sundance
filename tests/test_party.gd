extends SceneTree
## The party's habits (Habits: "party", at Puente de Plata's yard):
##   who      - the men posted at the party drink; the bridge's don't, nor the
##              detective or the marksman (sober types).
##   drink    - a swig: the bottle up, his eyes cut down while it is; and a drink can be
##              the one that makes him drunk (aim, reflex and pace all the worse).
##   talk     - two men at ease side by side turn to each other and talk, half
##              watching, and break off when one's called away; their "..." doesn't
##              tell the stranger he's been seen.
##   puff     - a man smoking his cigar after lighting it sees a little less.
##   nature   - a man at the party who has to go goes well off, into the dark, where
##              nobody is (not on the dinner table).
##   dawn     - by day there's still somewhere to go (only the lamps' light counts).
##   sky      - a drunk with a pistol lets one off at the sky: nobody comes running,
##              the alarm doesn't stir.
##   godot --headless --path . --fixed-fps 60 -s tests/test_party.gd

var game: Node
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var drinker: Enemy
var talker: Enemy
var mate: Enemy
var shooter: Enemy
var aim_was := 0.0
var walk_was := 0.0
var alarm_was := 0.0
var sky_was := 0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_civilians", true)
	seed(37)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _of(kind: String) -> Array:
	return game.enemies.filter(func(e): return e.kind == kind)


func _grid(e: Enemy) -> Vector2:
	return Iso.to_grid(e.home)


## Everyone's habits put off, bar what the test asks of a man.
func _hush() -> void:
	for e in game.enemies:
		e.habits.drink_at = INF
		e.habits.talk_at = INF
		e.habits.sky_at = INF
		e.habits.smoke_at = INF
		e.habits.nature_at = INF
		e.warm_at = INF


func _who() -> void:
	step = "who"
	var bridge: Array = game.enemies.filter(func(e): return _grid(e).x < 52.0 and _grid(e).y < 45.0)
	check(not bridge.is_empty(), "nobody at the bridge")
	for e in bridge:
		check(not e.at_party(), "a %s at %s drinks" % [e.kind, _grid(e)])
	for k in ["detective", "marksman"]:
		for e in _of(k):
			check(not e.at_party(), "the %s drinks" % k)
	var yard: Array = _of("guard").filter(func(e): return e.at_party())
	check(yard.size() >= 2, "%d guards drinking at the party" % yard.size())
	check(not _of("strikebreaker").filter(func(e): return e.at_party()).is_empty(), "no strikebreaker drinking")


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
		_who()
		_hush()
		_plan()
	if frame <= 3:
		return false
	game._quiet = maxf(game._quiet, 30.0)   # (a long quiet: they're at their ease)
	t += delta
	if queue.is_empty():
		print("party test: ", "OK" if failures == 0 else "%d failures" % failures)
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
		[0.5, func():
			step = "drink"
			drinker = _of("guard").filter(func(e): return e.at_party() and not e.tdata.get("drunk", false))[0]
			check(drinker.has_anim(drinker._upper_key("drink")), "a guard's body isn't baked with a swig")
			drinker.tdata["tipple"] = 1.0   # (this one does it)
			aim_was = float(drinker.tdata["aim"])
			walk_was = drinker.walk
			drinker.habits.drink_at = game.clock],
		[0.0, func():
			if drinker.habits.drink_t < 0.5:
				return false
			check(drinker.eyes().x < 0.5, "sees as well with the bottle up (%.2f)" % drinker.eyes().x)
			check(drinker.pose == "drink" or drinker.st != Enemy.St.GUARD, "the bottle's not up: %s" % drinker.pose), 3.0],
		[0.0, func():
			if not drinker.tdata.get("drunk", false):
				return false
			check(drinker.habits.drink_t < 0.0, "drunk before the swig's done")
			check(float(drinker.tdata["aim"]) > aim_was * 1.5, "aims as well drunk (%.2f)" % drinker.tdata["aim"])
			check(drinker.walk < walk_was, "walks as straight drunk")
			check(game.stats.get("got drunk", 0) >= 1, "not counted"), 8.0],
		[0.2, func():
			step = "talk"
			for a in game.enemies:
				for b in game.enemies:
					if talker == null and a != b and a.alive and b.alive and a.st == Enemy.St.GUARD and b.st == Enemy.St.GUARD \
							and a.revealed and b.revealed and a != drinker and b != drinker \
							and a.global_position.distance_to(b.global_position) < Habits.TALK_NEAR * 0.9:
						talker = a
						mate = b
			check(talker != null, "no two men near enough to talk")
			if talker:
				talker.habits.talk_at = game.clock],
		[0.0, func():
			if talker == null:
				return true
			if talker.habits.talk_with == null:
				return false
			check(talker.habits.talk_with.habits.talk_with == talker, "talking to a man who isn't talking back")
			check(talker.eyes().x < 1.0 and talker.eyes().x > 0.5, "sees %.2f talking" % talker.eyes().x)
			mate = talker.habits.talk_with
			return true, 3.0],
		[0.6, func():
			if talker == null:
				return true
			check(not "seen" in game.firsts.waiting and not game.firsts.told.has("seen"), "a word between mates told him he's seen")
			var to: Vector2 = (mate.global_position - talker.global_position).normalized()
			check(talker.facing.dot(to) > 0.7, "not turned to the man he's talking to")
			mate.start_investigate(game.player.global_position, false)   # (called away)
			],
		[0.1, func():
			if talker == null:
				return true
			check(talker.habits.talk_with == null and mate.habits.talk_with == null, "still talking after his mate's called away")],
		[0.1, func():
			step = "puff"
			var e: Enemy = _of("guard").filter(func(x): return x != drinker and x != talker and x != mate and x.st == Enemy.St.GUARD)[0]
			e.habits.puff_until = game.clock + 10.0
			check(e.eyes().x < 1.0, "sees as well with his cigar going")
			e.habits.puff_until = 0.0
			check(e.eyes().x == 1.0, "sees less with no cigar")],
		[0.1, func():
			step = "nature"
			var n := 0
			for e in game.enemies.filter(func(x): return x.at_party() and x.st == Enemy.St.GUARD and x != drinker and x != talker and x != mate):
				if n >= 4 or not e.habits._go_off_for_nature():
					continue
				n += 1
				var at: Vector2 = e.errand_at
				check(at.distance_to(e.home) >= Habits.NATURE_FAR_PARTY.x - 10.0, "a %s went %.0f px off, among the party" % [e.kind, at.distance_to(e.home)])
				check(game.night.light_at(at) <= Habits.NATURE_DARK, "a %s went where it's lit (%.2f)" % [e.kind, game.night.light_at(at)])
				for o in game.enemies:
					if o != e and o.alive and o.st == Enemy.St.GUARD:
						check(o.global_position.distance_to(at) >= Habits.NATURE_PRIVATE, "a %s went right by a %s" % [e.kind, o.kind])
				e.st = Enemy.St.GUARD   # (thought better of it: back to the party)
				e.errand = ""
				e.path_to(e.home)
			check(n >= 2, "only %d found somewhere to go" % n)],
		[0.1, func():
			step = "sky"
			var drunks: Array = game.enemies.filter(func(e): return e.at_party() and e.is_drunk() \
				and e.kind_of_gun() == "pistol" and e.st == Enemy.St.GUARD and e.has_anim(e._upper_key("salute")))
			check(not drunks.is_empty(), "no drunk with a pistol at the party")
			if drunks.is_empty():
				return true
			shooter = drunks[0]
			alarm_was = game.gang_alarm.alarm
			sky_was = game.stats.get("rounds at the sky", 0)
			shooter.habits.sky_at = game.clock
			],
		[0.0, func():
			if shooter == null:
				return true
			if game.stats.get("rounds at the sky", 0) == sky_was or shooter.rabble_shot >= 0.0:
				return false
			return true, 4.0],
		[1.0, func():
			if shooter == null:
				return true
			check(shooter.weapon.loaded() < 6 or shooter.weapon.kind == "colts", "no round gone")
			check(game.gang_alarm.alarm <= alarm_was + 0.01, "the alarm stirred (%.1f)" % game.gang_alarm.alarm)
			var roused: Array = game.enemies.filter(func(e): return e.alive and e.st in [Enemy.St.COMBAT, Enemy.St.INVESTIGATE] and e != mate)
			check(roused.is_empty(), "%d roused by a round at the sky" % roused.size())
			step = "sky"
			for d in _of("drunkard"):
				check(d.is_drunk(), "a drunkard's not in drink")
			# a round for the party's sake, and he's called off before it's let go: it's not
			# let go as the party's later, in a fight
			var other: Array = game.enemies.filter(func(e): return e != shooter and e.at_party() and e.is_drunk() \
				and e.kind_of_gun() == "pistol" and e.weapon.loaded() >= 3 and e.weapon.can_fire() and e.st == Enemy.St.GUARD)
			if not other.is_empty():
				var o: Enemy = other[0]
				check(o.habits._sky_shot(), "a %s wouldn't fire at the sky" % o.kind)
				o._break_off()
				check(not o.revelry and o.rabble_shot < 0.0, "the party's round still pending after he's called off")
			step = "dawn"
			game.night.dawn = Vector2(game.clock - 20.0, 10.0)   # (day, all at once)
			var n := 0
			for e in game.enemies.filter(func(x): return x.at_party() and x.st == Enemy.St.GUARD):
				if e.habits._go_off_for_nature():
					n += 1
					e.st = Enemy.St.GUARD
					e.errand = ""
					e.path_to(e.home)
			check(n >= 2, "only %d found somewhere to go by day" % n)],
	]
