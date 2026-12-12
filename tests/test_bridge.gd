extends SceneTree
## Puente de Plata's job (scripts/bridge.gd, scripts/powder.gd):
##   setup   - the powder by the hut, the plunger in the rocks, the wire, the deck whole.
##   lift    - E by the crate: up in his arms, the powder carry; slower than walking.
##   early   - E held in the ford by the pier, let go before it's done: still in his arms.
##   pier    - E held there long enough: set and wired, out of his arms, at the pier.
##   push    - E on the plunger: a moment, and the bang. The span's gone: the man on it
##             into the river with it, its water deep and shut to paths and to a body,
##             the stubs still deck, the way over now by the ford; the party turned out,
##             and the man at the pole's guard counting. Splinters fly out all round
##             past the blast's reach and find some of a ring of men standing out
##             there; a man far beyond them is untouched.
##   count   - he shoots the strike leader when the count's out (about 25 s).
##   camp    - back among the miners' tents, and the level's won.
##   godot --headless --path . --fixed-fps 60 -s tests/test_bridge.gd

var game: Node
var frame := 0
var failures := 0
var step := "setup"
var t := 0.0
var mark := 0.0
var walker: Enemy
var cap_from := 0.0
var ring: Array[Enemy] = []
var far: Enemy
const SAFE := Vector2(-2000, 2000)


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_alarm", true)
	Engine.set_meta("no_fireworks", true)
	seed(29)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _finish() -> bool:
	Input.action_release("knife")
	print("bridge test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


func at(x: float, y: float) -> Vector2:
	return Iso.to_screen(Vector2(x, y))


func _put(p: Vector2) -> void:
	game.player.global_position = p
	game.player.velocity = Vector2.ZERO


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
	if t > 75.0:
		check(false, "stuck in %s" % step)
		return _finish()
	var b: Bridge = game.bridge
	var pw: Powder = b.powder if b else null
	if game.captive and game.captive.state == "guard" and cap_from == 0.0:
		cap_from = t
		check(game.captive.seconds_left() > 24.0, "the count's only %.1f s" % game.captive.seconds_left())
	match step:
		"setup":
			check(b != null and pw != null, "no bridge or no powder in Puente de Plata")
			if b == null:
				return _finish()
			check(game.strongbox == pw, "the powder isn't what he carries")
			check(pw.at_home() and Iso.to_grid(pw.global_position).distance_to(Vector2(45.2, 31.6)) < 1.0, "the powder isn't by the hut: %s" % Iso.to_grid(pw.global_position))
			for l in game.night.lights:   # (round the side, in the dark: no porch lamp on it)
				if l["kind"] == "porch":
					check(game.night.where(l).distance_to(pw.global_position) > Night.PORCH + 8.0, "the powder's under a porch lamp")
			check(b.state == "" and not b.can_push(b.at), "the plunger works before anything's set")
			check(game.river.on_bridge(at(38.6, 38.5)), "the deck isn't there")
			check(game.captive != null and game.captive.state == "tied", "no strike leader at the pole")
			check(b.marks().size() == 1 and b.marks()[0][1] == "THE POWDER", "the HUD isn't pointing at the powder: %s" % [b.marks()])
			for e in game.enemies:   # (nobody about but the man walking the deck and the one at the pole)
				if e.captor:
					continue
				if e.patrol.size() > 1 and Iso.to_grid(e.home).distance_to(Vector2(33.0, 38.5)) < 1.0:
					walker = e
					walker.process_mode = Node.PROCESS_MODE_DISABLED
					walker.global_position = at(38.6, 38.5)
					continue
				e.process_mode = Node.PROCESS_MODE_DISABLED
				e.global_position = SAFE + Vector2(e.get_index() * 30, 0)
			check(walker != null, "no man walking the deck")
			_put(pw.global_position + Vector2(-8, 6))
			Input.action_press("knife")
			mark = t
			step = "lift"
		"lift":
			if t - mark > 0.1:
				Input.action_release("knife")
			if game.player.box == pw and t - mark > 1.3:
				check(game.player.anim_gun == "powder", "not the powder carry: %s" % game.player.anim_gun)
				check(pw.holder == game.player, "the powder isn't his")
				check(b.marks()[0][1] == "THE MIDDLE PIER", "the HUD isn't pointing at the pier")
				_put(b.pier + Vector2(0, -10))
				check(game.river.wading(game.player.global_position), "not in the ford by the pier")
				Input.action_press("knife")
				mark = t
				step = "early"
			elif t - mark > 3.0:
				check(false, "never took it up")
				return _finish()
		"early":
			if t - mark > 1.0:
				Input.action_release("knife")
				step = "early2"
				mark = t
		"early2":
			if t - mark > 0.3:
				check(game.player.box == pw and b.state == "", "let go of E early, and it's out of his arms anyway")
				check(pw.set_t == 0.0, "the setting doesn't start again")
				Input.action_press("knife")
				mark = t
				step = "pier"
		"pier":
			if b.state == "set":
				check(t - mark > Powder.SET_T - 0.2, "set in %.1f s" % (t - mark))
				check(game.player.box == null and game.player.anim_gun == "", "still carrying it once it's set")
				check(pw.placed and pw.global_position == b.pier, "the powder isn't at the pier")
				check(b.marks()[0][1] == "THE PLUNGER", "the HUD isn't pointing at the plunger")
				Input.action_release("knife")
				_put(b.at + Vector2(10, 4))
				var mid: Vector2 = (b.stubs[0] + b.stubs[1]) * 0.5
				for e in game.enemies:   # (out past the blast, all round the span: for the splinters)
					if e.captor or e == walker or e.tdata.get("boss", false) or not e.alive:
						continue
					if ring.size() < 10:
						ring.append(e)
						e.process_mode = Node.PROCESS_MODE_INHERIT   # (a switched-off man's out of the physics: nothing could hit him)
						e.global_position = mid + Vector2.from_angle(TAU * ring.size() / 10.0) * 250.0
					elif far == null:
						far = e
						e.process_mode = Node.PROCESS_MODE_INHERIT
						e.global_position = mid + Vector2(700.0, 0.0)
				mark = t
				step = "push"
			elif t - mark > Powder.SET_T + 2.0:
				check(false, "never set")
				return _finish()
		"push":
			if t - mark > 0.2 and t - mark < 0.4:
				Input.action_press("knife")
			elif t - mark >= 0.4 and b.state == "set":
				Input.action_release("knife")
				check(false, "the plunger didn't go down")
				return _finish()
			if b.is_down():
				Input.action_release("knife")
				var r: River = game.river
				check(not walker.alive and not walker.visible, "the man on the deck lived through it, or lies there")
				check(r.deep(at(38.6, 38.5)) and not r.on_bridge(at(38.6, 38.5)), "the span's still there")
				check(r.on_bridge(at(34.6, 38.5)) and r.on_bridge(at(42.6, 38.5)), "the stubs went too")
				check(game.astar.is_point_solid(game._cell(at(38.6, 38.5))), "the span's open to paths")
				var xf := Transform2D(0.0, at(35.0, 38.5))
				check(game.player.test_move(xf, at(40.0, 38.5) - at(35.0, 38.5)), "a man walks off the stub and over the water")
				var path: PackedVector2Array = game.find_path(at(31.0, 38.5), at(46.0, 38.5))
				var waded := false
				var deep := false
				for i in path.size() - 1:
					for k in 11:
						var p: Vector2 = path[i].lerp(path[i + 1], k / 10.0)
						waded = waded or r.wading(p)
						deep = deep or r.deep(p)
				check(path.size() > 0 and waded and not deep, "the way over isn't by the ford now")
				check(game.turnout != null and game.turnout.out, "the party didn't turn out at the bang")
				check(b.marks()[0][1] == "THE MINERS' CAMP", "the HUD isn't pointing at the camp")
				check(b.patch == null or b.patch.visible, "the river's still painted with the deck in it")
				check(game.stats.get("splinters", 0) > 0, "no splinters")
				for e: Enemy in game.enemies:
					check(not (e.st == Enemy.St.PATROL and e.patrol.size() < 2), "%s left on a round with nothing to walk" % e.name)
				step = "splinters"
				mark = t
		"splinters":
			if t - mark > 1.2:   # (they've all landed)
				var hit := 0
				for e in ring:
					if not e.alive or e.hp < e.max_hp:
						hit += 1
				check(hit >= 2, "only %d of 10 men out past the blast caught a splinter" % hit)
				check(hit <= 9, "every one of the ring caught one: a blast, not splinters")
				check(far.alive and far.hp == far.max_hp, "a man 700 px off caught one")
				print("splinters: %d of 10 hit" % hit)
				check(game.state == "play", "the level ended at the bang: %s" % game.state)
				mark = t
				step = "count"
		"count":
			var cap: Captive = game.captive
			if cap.state == "dead":
				check(cap_from > 0.0 and absf(t - cap_from - 25.0) < 1.0, "shot %.1f s into the count" % (t - cap_from))
				check(game.state == "play", "his death ended the level")
				_put(at(14.0, 60.0))
				mark = t
				step = "camp"
			elif t - mark > 32.0:
				check(false, "never shot him (count %s)" % cap.state)
				return _finish()
		"camp":
			if game.state == "won":
				check(game.stats.has("back at the camp"), "won, but not for being back at the camp")
				return _finish()
			elif t - mark > 2.0:
				check(false, "back at the camp, and not won: %s" % game.state)
				return _finish()
	return false
