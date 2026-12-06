extends SceneTree
## The river (scripts/river.gd), Puente de Plata's:
##   setup   - the deep water, the ford and the deck where the map says; the deep
##             water shut to paths, the ford and the deck open.
##   cross   - a way from bank to bank goes by the bridge or the ford, never through the
##             deep water; walking into it he's stopped, but a look (and a round) goes
##             straight over it.
##   wade    - in the ford he goes at a wader's pace, slower than on dry ground.
##   heard   - a step in the ford is heard further off than a step on dry ground: a man
##             who'd never hear him walk hears him wade, crouched or not.
##   godot --headless --path . --fixed-fps 60 -s tests/test_river.gd

var game: Node
var frame := 0
var failures := 0
var step := "setup"
var t := 0.0
var mark := 0.0
var from := Vector2.ZERO
var land_speed := 0.0
var ear: Enemy
const SAFE := Vector2(-2000, 2000)


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_alarm", true)
	seed(23)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _finish() -> bool:
	Input.action_release("move_right")
	Input.action_release("crouch")
	print("river test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


func at(x: float, y: float) -> Vector2:
	return Iso.to_screen(Vector2(x, y))


## He walks screen-right a while (held down like a key); where he got to.
func _walk_from(p: Vector2) -> void:
	game.player.global_position = p
	game.player.velocity = Vector2.ZERO
	from = p
	mark = t
	Input.action_press("move_right")


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
	if frame <= 3:
		return false
	t += delta
	if t < 5.0:
		return false   # (the opening)
	if t > 60.0:
		check(false, "stuck in %s" % step)
		return _finish()
	var river: River = game.river
	match step:
		"setup":
			check(river != null, "no river in Puente de Plata")
			if river == null:
				return _finish()
			check(river.deep(at(38.5, 20.0)), "midstream, upstream of the ford, isn't deep")
			check(river.deep(at(39.0, 60.0)), "midstream, below the bridge, isn't deep")
			check(not river.deep(at(20.0, 20.0)) and not river.deep(at(60.0, 20.0)), "dry ground counted deep")
			check(river.wading(at(38.5, 33.0)) and not river.deep(at(38.5, 33.0)), "the ford's not a ford")
			check(river.on_bridge(at(38.5, 38.5)) and not river.wading(at(38.5, 38.5)), "the deck's not the deck")
			check(game.astar.is_point_solid(game._cell(at(38.5, 20.0))), "the deep water's open to paths")
			check(not game.astar.is_point_solid(game._cell(at(38.5, 33.0))), "the ford's shut to paths")
			check(not game.astar.is_point_solid(game._cell(at(38.5, 38.5))), "the deck's shut to paths")
			for e in game.enemies:   # (out of the way, and nobody thinks unless he's asked to)
				e.process_mode = Node.PROCESS_MODE_DISABLED
				e.global_position = SAFE + Vector2(e.get_index() * 30, 0)
			step = "cross"
		"cross":
			var path: PackedVector2Array = game.find_path(at(30.0, 14.0), at(47.0, 14.0))
			check(path.size() > 0, "no way across the river at all")
			var over := false
			var deep_at := Vector2.INF
			for i in path.size() - 1:   # (its corners, and every step between them)
				for k in 11:
					var p: Vector2 = path[i].lerp(path[i + 1], k / 10.0)
					if river.deep(p) and deep_at == Vector2.INF:
						deep_at = Iso.to_grid(p)
					over = over or river.wading(p) or river.on_bridge(p)
			check(deep_at == Vector2.INF, "the way across goes through the deep water at %s" % deep_at)
			check(over, "the way across neither wades nor takes the bridge")
			var xf := Transform2D(0.0, at(32.2, 20.0))
			check(game.player.test_move(xf, at(36.0, 20.0) - at(32.2, 20.0)), "he walks into the deep water")
			xf = Transform2D(0.0, at(34.6, 33.6))
			check(not game.player.test_move(xf, at(42.0, 33.6) - at(34.6, 33.6)), "he can't wade the ford")
			check(game.line_of_sight(at(31.6, 20.0), at(45.6, 20.0), false), "a look doesn't carry over the water")
			_walk_from(at(10.0, 44.0))   # (open ground, south of the road)
			step = "land"
		"land":
			if t - mark >= 1.0:
				land_speed = game.player.global_position.distance_to(from) / (t - mark)
				Input.action_release("move_right")
				_walk_from(at(35.2, 35.6))   # (in the ford, wading upstream along it)
				step = "wade"
		"wade":
			check(river.wading(game.player.global_position), "out of the ford, wading at %s" % Iso.to_grid(game.player.global_position))
			if t - mark >= 1.0:
				var speed: float = game.player.global_position.distance_to(from) / (t - mark)
				Input.action_release("move_right")
				check(land_speed > 30.0, "on dry ground he hardly moved: %.1f px/s" % land_speed)
				check(absf(speed / land_speed - River.WADE) < 0.08, "wading at %.2f of his pace" % (speed / land_speed))
				ear = game.enemies[0]
				ear.process_mode = Node.PROCESS_MODE_INHERIT
				_listen(at(10.0, 44.0))
				step = "dry"
		"dry":
			if t - mark >= 1.2:
				check(ear.suspicion < 0.25, "a step on dry ground heard %.0f px off" % ear.global_position.distance_to(game.player.global_position))
				Input.action_release("move_right")
				_listen(at(35.2, 35.6))
				step = "heard"
		"heard":
			if t - mark >= 1.2:
				check(ear.suspicion >= 0.25 or ear.st == Enemy.St.INVESTIGATE, "wading %.0f px off, not heard" % ear.global_position.distance_to(game.player.global_position))
				Input.action_release("move_right")
				Input.action_press("crouch")
				_listen(at(35.2, 35.6), 50.0)
				step = "crouched"
		"crouched":
			if t - mark >= 1.6:
				check(game.player.crouched, "not crouched")
				check(ear.suspicion >= 0.25 or ear.st == Enemy.St.INVESTIGATE, "wading crouched %.0f px off, not heard" % ear.global_position.distance_to(game.player.global_position))
				return _finish()
	return false


## The stranger walks from `p`, a man standing `d` px away (beyond a dry step's
## reach) with his back to him, his suspicion clear: does he hear?
func _listen(p: Vector2, d := 75.0) -> void:
	_walk_from(p)
	ear.st = Enemy.St.GUARD
	ear.suspicion = 0.0
	ear.global_position = p + Vector2(0, -d)
	ear.facing = Vector2.UP   # (looking away: the night hides him from a man looking anyway)
	ear.velocity = Vector2.ZERO
