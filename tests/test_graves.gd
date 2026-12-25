extends SceneTree
## Puente de Plata's watchman at the miners' graves (a placement's "visits"), the
## stranger unseen throughout:
##   visits  - at his post with his lantern; now and then he walks over to the man at
##             the ore shed or the man on his rounds by the ford (both, in time), and
##             the two stand and talk, the man on his rounds stopped for it; then back.
##   body    - the man at the ore shed knifed and left lying at his post: the watchman
##             come to see him finds him.
##   rocks   - the man by the ford knifed up in the rocks at the top of his round, and
##             left lying: the watchman walks his round from there and finds him.
##   missing - the man knifed and hauled off out of the way: the watchman come to
##             see him finds nobody, asks after him and looks about where he stood.
##   godot --headless --path . --fixed-fps 60 -s tests/test_graves.gd

var game: Node
var w: Enemy              # the watchman
var shed: Enemy           # the man at the ore shed, with his torch
var ford: Enemy           # the man walking the ford's west bank into the rocks
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var stage := 0
var seen := {}            # the mates he's talked with
var mate: Enemy


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_downed", true)
	Engine.set_meta("no_gasp", true)
	_fresh()


func _fresh() -> void:
	if game:
		game.queue_free()
	seed(53)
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
		queue = [_visits, _body, _rocks, _missing][stage].call()
	if frame <= 3:
		return false
	t += delta
	if queue.is_empty():
		stage += 1
		if stage < 4:
			_fresh()
			return false
		print("graves test: ", "OK" if failures == 0 else "%d failures" % failures)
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


## The level begun, and the three men found by their posts.
func _start() -> Array:
	return [
		[0.0, func(): return game.state == "play", 15.0],
		[0.5, func():
			for e: Enemy in game.enemies:
				var g := Iso.to_grid(e.home)
				if not e.habits.visit_posts.is_empty():
					w = e
				elif g.distance_to(Vector2(12.6, 27.0)) < 0.5:
					shed = e
				elif g.distance_to(Vector2(31.4, 35.6)) < 0.5:
					ford = e
			check(w != null and shed != null and ford != null, "the watchman or his mates aren't there")
			if w == null or shed == null or ford == null:
				queue.clear()
				return
			check(Iso.to_grid(w.home).distance_to(Vector2(17.0, 13.4)) < 0.5, "the watchman's not at the graves")
			check(not w.lamp.is_empty(), "the watchman has no lantern")
			check(not w.is_drunk() and not w.at_party(), "the watchman drinks")
			check(w.habits.visit_posts.size() == 2, "%d posts to visit" % w.habits.visit_posts.size())
			check(ford.st == Enemy.St.PATROL, "the ford's man isn't on his rounds")
			check(game.enemies.size() == 34, "%d company men" % game.enemies.size())],
	]


func _visits() -> Array:
	var home: Array = [Vector2.ZERO]
	var posts: Array = []
	var s: Array = [
		[0.0, func():
			step = "visits"
			home[0] = w.home
			posts.append_array(w.habits.visit_posts)],
	]
	# a visit at a time, one to each post
	for i in 2:
		s += [
			[0.0, func():
				w.habits.visit_posts = PackedVector2Array(posts)
				var to: Vector2 = posts[i % 2]
				w.global_position = game.free_point_near(to + (home[0] - to).normalized() * 90.0, 20.0)
				w.st = Enemy.St.GUARD
				w.home = w.global_position
				w.habits.visit_at = game.clock],
			[0.0, func(): return w.errand == "visit" and w.st == Enemy.St.ERRAND, 25.0],
			[0.0, func(): return w.habits.talk_with != null and w.habits.talk_with.habits.talk_with == w, 40.0],
			[0.5, func():
				var m: Enemy = w.habits.talk_with
				if m == null:
					check(false, "the talk's over at once")
					return
				seen[m] = true
				check(m == shed or m == ford, "he's talking with somebody else")
				check(m.get_real_velocity().length() < 1.0, "the man he's visiting doesn't stand still for it")
				check(m.eyes().x < 1.0, "the man he's visiting watches as ever, talking")
				check(w.global_position.distance_to(m.global_position) < 60.0, "they talk from %.0f px" % w.global_position.distance_to(m.global_position))],
			[0.0, func(): return w.habits.talk_with == null and w.st != Enemy.St.ERRAND, 25.0],
			[0.0, func():
				check(w.st == Enemy.St.RETURN or w.st == Enemy.St.GUARD, "he's not going back after (st %d)" % w.st)
				check(shed.alive and ford.alive and shed.habits.talk_with == null and ford.habits.talk_with == null, "the talk's left hanging")],
		]
	s += [
		[0.0, func():
			check(seen.has(shed), "he never talked with the man at the ore shed")
			check(seen.has(ford), "he never talked with the man by the ford")
			check(game.stats.get("visit talks", 0) >= 2, "%d visit talks" % game.stats.get("visit talks", 0))
			check(ford.st == Enemy.St.PATROL, "the ford's man doesn't go back to his rounds")
			check(not game.turnout.out, "the party's turned out")],
	]
	return _start() + s


## The man at the shed knifed where he stands, left lying.
func _body() -> Array:
	return _start() + [
		[0.0, func():
			step = "body"
			shed.silent_death = true
			shed.die(Vector2.RIGHT, game.player)
			w.habits.visit_posts = PackedVector2Array([shed.home])
			w.habits.visit_at = game.clock],
		[0.0, func(): return w.errand == "visit" and w.st == Enemy.St.ERRAND, 30.0],
		[0.0, func(): return w.known_corpses.has(shed) or game.stats.get("missed", 0) > 0, 60.0],
		[0.5, func():
			check(w.known_corpses.has(shed), "he never finds the body")
			check(w.st != Enemy.St.ERRAND, "he finds the body and goes on visiting")
			check(game.stats.get("missed", 0) == 0, "he misses a man lying in plain sight")],
	]


## The man by the ford knifed at the top of his round, up in the rocks, and left there.
func _rocks() -> Array:
	return _start() + [
		[0.0, func():
			step = "rocks"
			ford.global_position = game.free_point_near(Iso.to_screen(Vector2(30.6, 25.6)), 12.0)
			ford.silent_death = true
			ford.die(Vector2.RIGHT, game.player)
			w.habits.visit_posts = PackedVector2Array([ford.home])
			w.habits.visit_at = game.clock],
		[0.0, func(): return w.errand == "visit" and w.st == Enemy.St.ERRAND, 30.0],
		[0.0, func(): return w.known_corpses.has(ford) or game.stats.get("missed", 0) > 0, 60.0],
		[0.5, func():
			check(w.known_corpses.has(ford), "he never finds the body up in the rocks")
			check(game.stats.get("missed", 0) == 0, "he misses a man lying on his round")],
	]


## The man at the shed knifed and hauled off out of the way.
func _missing() -> Array:
	return _start() + [
		[0.0, func():
			step = "missing"
			shed.global_position = Iso.to_screen(Vector2(4.0, 70.0))
			shed.silent_death = true
			shed.die(Vector2.RIGHT, game.player)
			w.habits.visit_posts = PackedVector2Array([shed.home])
			w.habits.visit_at = game.clock],
		[0.0, func(): return w.errand == "visit" and w.st == Enemy.St.ERRAND, 30.0],
		[0.0, func(): return game.stats.get("missed", 0) > 0, 60.0],
		[0.0, func():
			check(w.st == Enemy.St.INVESTIGATE, "he doesn't look about (st %d)" % w.st)
			check(w.wary, "he isn't wary")
			check(not w.known_corpses.has(shed), "he found a body he couldn't see")
			check(not game.turnout.out, "the party's turned out at a man missing")],
	]
