extends SceneTree
## Blood on the ground as the gang reads it (game.trail_lead, game.blood_seen, and
## the drag's smear soaking away in Decals):
##   day    - at San Miguel by day, a man looking that way: the stranger's own blood
##            a lead from 120 px; a dragged body's smear only from nearer (80 px),
##            and only for ten seconds, where his own drop's still a lead.
##   soak   - a drag's smear fades into the dirt and is gone; eleven seconds on it's no
##            lead, where his own drop as old still is.
##   night  - at Puente de Plata by night: a drop out in the dark is no lead even right
##            in front of him; the same drop under a lamp is.
##   godot --headless --path . --fixed-fps 60 -s tests/test_smears.gd

var game: Node
var frame := 0
var failures := 0
var t := 0.0
var step := "day"
var mark := 0.0
var e: Enemy
var levels := ["", "puente"]


func _initialize() -> void:
	_load(0)


func _load(i: int) -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("no_hanging", true)
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_reserve", true)
	if levels[i] != "":
		Engine.set_meta("level", levels[i])
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	frame = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: [%s] %s" % [step, what])


func _finish() -> bool:
	print("smears test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


## One man held still, looking straight at `at` from `dist` px off.
func _stand(at: Vector2, dist: float) -> void:
	for o in game.enemies:
		o.process_mode = Node.PROCESS_MODE_DISABLED
	if e == null:
		for o: Enemy in game.enemies:
			if o.lamp.is_empty() and o.patrol.size() <= 1:   # (no light of his own in his hand)
				e = o
				break
	e.global_position = at + Vector2(-dist, 0.0)
	e.facing = Vector2.RIGHT
	e.st = Enemy.St.GUARD


func _drop(at: Vector2, drag: bool, ago := 0.0) -> Dictionary:
	var d := {"at": at, "t": game.clock - ago, "player": true}
	if drag:
		d["drag"] = true
	game.trails.clear()
	game.trails.append(d)
	return d


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.in_coffin = true
	if frame <= 3:
		return false
	t += delta
	if t > 60.0:
		check(false, "stuck")
		return _finish()
	match step:
		"day":
			if t < 3.0:
				return false
			var at: Vector2 = game.player.global_position + Vector2(200.0, 0.0)
			_stand(at, 120.0)
			if not game.line_of_sight(e.global_position, at, true):
				at = game.free_point_near(game.player.global_position, 30.0)
				_stand(at, 120.0)
			_drop(at, false)
			check(not game.trail_lead(e, -1.0).is_empty(), "his own blood 120 px off, in view: no lead")
			_drop(at, true)
			check(game.trail_lead(e, -1.0).is_empty(), "a drag's smear seen from 120 px")
			_stand(at, 60.0)
			check(not game.trail_lead(e, -1.0).is_empty(), "a drag's smear 60 px off, in view: no lead")
			game.trails.clear()
			game.trails.append({"at": at, "t": game.clock, "player": true, "drag": true})
			game.decals.add(at, 2.0, Color(0.4, 0.06, 0.04, 0.5), true, 2.0)
			mark = t
			step = "soak"
		"soak":
			if t - mark > 11.0:
				check(game.trail_lead(e, -1.0).is_empty(), "a drag's smear 11 s old still a lead")
				game.trails[0].erase("drag")
				check(not game.trail_lead(e, -1.0).is_empty(), "his own drop 11 s old no lead")
				var left := false
				for s in game.decals.splats:
					left = left or s[5] > 0.0
				check(not left, "the smear never soaked away")
				game.queue_free()
				game = null
				e = null
				_load(1)
				t = 0.0
				step = "night"
		"night":
			if t < 3.0 or game == null:
				return false
			check(game.night != null, "no night at Puente de Plata")
			if game.night == null:
				return _finish()
			var lit := Vector2.INF
			for l in game.night.lights:
				if l["kind"] == "porch" and game.night.is_on(l):
					lit = game.night.where(l) + Vector2(0.0, 6.0)
					break
			var dark: Vector2 = game.player.global_position + Vector2(60.0, 0.0)
			_stand(dark, 30.0)
			check(game.night.light_at(dark) <= Night.DIM, "the dark spot's lit")
			_drop(dark, false)
			check(game.trail_lead(e, -1.0).is_empty(), "his blood seen in the dark, 30 px off")
			check(lit != Vector2.INF, "no lamp lit")
			if lit != Vector2.INF:
				_stand(lit, 30.0)
				if game.line_of_sight(e.global_position, lit, true):
					_drop(lit, false)
					check(not game.trail_lead(e, -1.0).is_empty(), "his blood under a lamp, 30 px off: no lead")
			return _finish()
	return false
