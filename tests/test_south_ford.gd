extends SceneTree
## Puente de Plata's south ford, its sentry, and the pole out in the dark:
##   setup  - the shallows below the company's row wade and are open to paths, the
##            water either side of them deep; a way over down there wades them. The
##            sentry's on the company's bank by them, sober, his lantern lit, out of
##            the party; the pole's out past the yard's lanterns, in the dark.
##   far    - the stranger wading the miners' half of it: the sentry's none the wiser.
##   near   - wading the company's half: he hears him.
##   wreck  - the bridge blown: the sentry walks up the bank to look at the wreck and
##            keeps his watch there (looking into what stirs by it), the ford left open.
##   godot --headless --path . --fixed-fps 60 -s tests/test_south_ford.gd

var game: Node
var sentry: Enemy
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var stage := 0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_downed", true)
	Engine.set_meta("no_gasp", true)
	_fresh()


func _fresh() -> void:
	if game:
		game.queue_free()
	seed(29)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	frame = 0
	t = 0.0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func at(x: float, y: float) -> Vector2:
	return Iso.to_screen(Vector2(x, y))


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
		game.player.in_coffin = true   # (unseen, till he's put in the water)
		queue = [_steps, _wreck][stage].call()
	if frame <= 3:
		return false
	t += delta
	if queue.is_empty():
		Input.action_release("move_right")
		stage += 1
		if stage < 2:
			_fresh()
			return false
		print("south ford test: ", "OK" if failures == 0 else "%d failures" % failures)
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


## The stranger put in the shallows at (x, 75.4), wading east, the sentry calm.
func _wade(x: float) -> void:
	sentry.suspicion = 0.0
	sentry.st = Enemy.St.GUARD
	sentry.global_position = sentry.home
	sentry.facing = sentry.home_facing
	game.player.in_coffin = false
	game.player.global_position = at(x, 75.4)
	game.player.velocity = Vector2.ZERO
	Input.action_press("move_right")


func _steps() -> Array:
	return [
		[0.0, func(): return game.state == "play", 15.0],
		[0.5, func():
			step = "setup"
			var river: River = game.river
			check(river.wading(at(39.5, 75.0)) and not river.deep(at(39.5, 75.0)), "the south ford's not a ford")
			check(river.deep(at(39.5, 71.0)) and river.deep(at(39.5, 79.5)), "the water either side of it isn't deep")
			check(not game.astar.is_point_solid(game._cell(at(39.5, 75.0))), "the south ford's shut to paths")
			var path: PackedVector2Array = game.find_path(at(30.6, 74.6), at(48.8, 74.8))
			path.insert(0, at(30.6, 74.6))   # (from where he starts: a way walked straight is its end alone)
			var wades := false
			var deep := false
			for i in path.size() - 1:
				for k in 11:
					var p: Vector2 = path[i].lerp(path[i + 1], k / 10.0)
					wades = wades or river.wading(p)
					deep = deep or river.deep(p)
			check(path.size() > 1 and wades and not deep, "no way over by the south ford")
			for e: Enemy in game.enemies:
				if e.tdata.has("wreck"):
					sentry = e
			check(sentry != null, "no sentry at the south ford")
			if sentry == null:
				queue.clear()
				return
			check(Iso.to_grid(sentry.home).distance_to(Vector2(44.9, 75.1)) < 0.5, "the sentry's at %s" % Iso.to_grid(sentry.home))
			check(not sentry.lamp.is_empty() and not sentry.is_drunk() and not sentry.at_party(), "the sentry's no sober man with a lantern")
			check(game.enemies.size() == 34, "%d company men" % game.enemies.size())
			var pole: Vector2 = game.captive.pole
			check(Iso.to_grid(pole).distance_to(Vector2(70.8, 63.0)) < 0.6, "the pole's at %s" % Iso.to_grid(pole))
			check(game.night.lamplight(pole) < Night.DIM, "the pole's lit (%.2f)" % game.night.lamplight(pole))
			check(game.captive.guard != null and game.captive.guard.global_position.distance_to(pole) < 40.0, "nobody's guarding the pole")],
		[0.0, func():
			step = "far"
			_wade(35.4)],
		[1.5, func():
			check(game.river.wading(game.player.global_position), "he's out of the water at %s" % Iso.to_grid(game.player.global_position))
			check(sentry.suspicion < 0.25 and sentry.st == Enemy.St.GUARD, "the sentry hears him from %.0f px" % sentry.global_position.distance_to(game.player.global_position))
			Input.action_release("move_right")],
		[0.0, func():
			step = "near"
			_wade(41.2)],
		[0.0, func(): return sentry.suspicion >= 0.25 or sentry.st != Enemy.St.GUARD, 2.0],
		[0.0, func(): Input.action_release("move_right")],
	]


## A fresh night (nobody's seen him), and the bridge blown.
func _wreck() -> Array:
	return [
		[0.0, func(): return game.state == "play", 15.0],
		[0.5, func():
			for e: Enemy in game.enemies:
				if e.tdata.has("wreck"):
					sentry = e],
		[0.0, func():
			step = "wreck"
			game.bridge._blow(game.player)
			check(game.stats.get("to the wreck", 0) == 1, "nobody sent to look at the wreck")],
		[0.0, func(): return Iso.to_grid(sentry.global_position).distance_to(Vector2(46.4, 42.8)) < 0.8 and sentry.st == Enemy.St.GUARD, 70.0],
		[3.0, func():
			check(sentry.alive, "the sentry's dead")
			check(Iso.to_grid(sentry.home).distance_to(Vector2(46.4, 42.8)) < 0.5, "the sentry's post isn't the wreck")
			check(Iso.to_grid(sentry.global_position).distance_to(Vector2(46.4, 42.8)) < 4.0, "the sentry's gone off from the wreck: %s" % Iso.to_grid(sentry.global_position))
			check(sentry.home_facing.dot(Vector2.from_angle(deg_to_rad(270.0))) > 0.9, "the sentry's not looking at the wreck")
			check(game.river.wading(at(39.5, 75.0)), "the south ford's gone")],
	]
