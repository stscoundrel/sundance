extends SceneTree
## A body or a scream doesn't bring the whole gang down on the one spot (Enemy's
## BODY_LOOKERS, BODY_ABOUT), and Silverhand sends a man rather than going himself
## (a type's "stays"), at Puente de Plata's party, the stranger unseen throughout:
##   sends    - a noise by the forecourt: Silverhand stays where he is and sends the
##              nearest of his own to look.
##   body     - a man finds a body in the yard: he and the two nearest go to it, the
##              next few go and look about the dark the other way, the rest stay put,
##              wary.
##   scream   - a scream over it heard by every man, and the body in plain sight of the
##              yard: still no more than three go to it.
##   godot --headless --path . --fixed-fps 60 -s tests/test_crowd.gd

var game: Node
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var body: Enemy
var spot := Iso.to_screen(Vector2(62.0, 50.0))
var busy: Array = []   # men already looking into something before: not counted


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_downed", true)
	Engine.set_meta("no_gasp", true)
	seed(47)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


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
		queue = _steps()
	if frame <= 3:
		return false
	t += delta
	if queue.is_empty():
		print("crowd test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	if t >= queue[0][0]:
		var c: Callable = queue[0][1]
		var limit: float = queue[0][2] if queue[0].size() > 2 else INF
		var r = c.call()
		if r == false and t < limit:
			return false
		if r == false:
			check(false, "timed out (%d steps left)" % queue.size())
			queue.clear()
			return false
		queue.pop_front()
		t = 0.0
	return false


## Off to the body (or there), and off elsewhere looking about.
func _going(to: Vector2) -> Array:
	return game.enemies.filter(func(e: Enemy) -> bool:
		return e.alive and e.st in [Enemy.St.INVESTIGATE, Enemy.St.SEARCH] \
			and (e.global_position.distance_to(to) < 50.0 or (not e.path.is_empty() and e.path[e.path.size() - 1].distance_to(to) < 50.0)))


func _steps() -> Array:
	return [
		[0.0, func(): return game.state == "play", 15.0],
		[0.5, func():
			step = "sends"
			var boss: Enemy = null
			for e: Enemy in game.enemies:
				if e.kind == "silverhand":
					boss = e
			var noise := boss.global_position + Vector2(-90.0, 20.0)
			var before := _going(noise)
			boss.start_investigate(noise, false)
			check(boss.st != Enemy.St.INVESTIGATE, "Silverhand goes to look himself")
			check(boss.wary, "Silverhand not wary")
			var sent := _going(noise).filter(func(e: Enemy) -> bool: return not e in before)
			check(sent.size() == 1, "%d sent to look, not one" % sent.size())
			check(not _going(noise).has(boss), "Silverhand among those going")],
		[3.0, func():
			for e: Enemy in game.enemies:
				if e.kind == "silverhand":
					check(e.global_position.distance_to(e.home) < 40.0, "Silverhand's left the forecourt")],
		[0.0, func():
			step = "body"
			for e: Enemy in game.enemies:
				if e.alive and e.kind == "drunkard":
					body = e
					break
			body.global_position = Iso.to_screen(Vector2(4.0, 4.0))   # (killed out of everyone's sight)
			body.silent_death = true
			body.die(Vector2.RIGHT, game.player)],
		[0.5, func():
			body.global_position = spot
			busy = game.enemies.filter(func(e: Enemy) -> bool: return e.st in [Enemy.St.INVESTIGATE, Enemy.St.SEARCH])
			var finder: Enemy = null
			for e: Enemy in game.turnout.men:
				if e.alive and e != body and (finder == null or e.global_position.distance_to(spot) < finder.global_position.distance_to(spot)):
					finder = e
			finder.known_corpses.append(body)
			finder._found_corpse(body)
			var going := _going(spot)
			check(going.size() <= Enemy.BODY_LOOKERS, "%d men off to the one body" % going.size())
			check(going.size() >= 2, "only %d off to the body" % going.size())
			var about: Array = game.enemies.filter(func(e: Enemy) -> bool:
				return e.alive and e.st == Enemy.St.INVESTIGATE and not e in going and not e in busy)
			check(about.size() >= 1 and about.size() <= Enemy.BODY_ABOUT, "%d looking about elsewhere" % about.size())
			var near: Array = game.turnout.men.filter(func(e: Enemy) -> bool:
				return e.alive and e.global_position.distance_to(finder.global_position) < 220.0)
			check(near.size() > Enemy.BODY_LOOKERS + Enemy.BODY_ABOUT, "too few near to prove the rest stay put")
			check(near.all(func(e: Enemy) -> bool: return e.wary), "a man near it not wary")],
		[0.0, func():
			step = "scream"
			for e: Enemy in game.enemies:
				e.hear(spot, 600.0, "scream", game.civilians[0])
			var going := _going(spot)
			check(going.size() <= Enemy.BODY_LOOKERS, "%d men off to the scream" % going.size())],
		[2.0, func():
			var going := _going(spot)
			check(going.size() <= Enemy.BODY_LOOKERS, "%d men gone to the body, once the yard's seen it" % going.size())],
	]
