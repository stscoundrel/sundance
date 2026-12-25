extends SceneTree
## Silencio's pond broken with dynamite (Pond):
##   hole    - a blast on the ice opens it: whoever's there is gone, his gun and his
##             body with him; it's shut to paths; a blast on the shore opens nothing.
##   ways    - a man who saw it go keeps off the ice, and takes his post on the bank;
##             one who didn't comes over it still, round the hole.
##   cracks  - the cracked ice round it goes a moment after it's stepped on, under a
##             man who stays or walks on over it, not one who's off it by then; and
##             nobody's blamed.
##   things  - the gold fetches up on the edge; a lit stick in the water is out.
##   him     - the stranger goes under like anyone, no last stand, and he's told why.
##   godot --headless --path . --fixed-fps 60 -s tests/test_pond.gd

const MID := Vector2(10.0, 8.6)   # the middle of the pond, tiles

var game: Node
var pond: Pond
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var waited := 0.0
var queue: Array = []
var men: Array = []
var stick: Dynamite


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "silencio")
	Engine.set_meta("no_alarm", true)
	seed(23)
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
		_plan()
	if frame <= 3:
		return false
	t += delta
	waited += delta
	if queue.is_empty():
		print("pond test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	if t >= queue[0][0]:
		t = 0.0
		var c: Callable = queue.pop_front()[1]
		if c.call() == false:   # (not yet: ask again next frame)
			queue.push_front([0.0, c])
		else:
			waited = 0.0
	return false


func _at(off: Vector2) -> Vector2:
	return Iso.to_screen(MID + off)


## Somewhere on the cracked ice, `turn` round from the hole's middle.
func _cracked(turn: float) -> Vector2:
	for d in range(10, 60):
		var p := _at(Vector2.from_angle(turn) * d * 0.1)
		if pond.on_cracks(p) and pond.on_cracks(_at(Vector2.from_angle(turn) * (d * 0.1 + 0.4))):
			return p
	check(false, "no cracked ice that way")
	return _at(Vector2.ZERO)


func _sinking() -> int:
	return game.world.get_children().filter(func(n): return n is Pond.Sinking).size()


func _over_ice(path: PackedVector2Array, from: Vector2) -> bool:
	for p in path:
		if pond.crosses(from, p):
			return true
		from = p
	return false


func _plan() -> void:
	queue = [
		[0.0, func():
			return game.state == "play" or waited > 15.0],   # (the level's opening first)
		[0.0, func():
			step = "hole"
			pond = game.pond
			check(pond != null, "Silencio has its pond")
			men = game.enemies.filter(func(e): return e.gang == "outlaws" and not e.tdata.get("boss", false))
			for e in game.enemies:
				e.process_mode = Node.PROCESS_MODE_DISABLED   # (stood where the test puts them)
				e.global_position = Iso.to_screen(Vector2(8.0 if e.gang == "outlaws" else 55.0, 55.0))   # (the rest out of it, each on his own ground)
			game.blast(Iso.to_screen(Vector2(20.0, 14.5)), game.player)
			check(pond.holes.is_empty(), "a blast on the shore opens nothing")
			men[0].global_position = _at(Vector2(0.3, 0.2))    # in the middle of it
			men[1].global_position = _at(Vector2(-1.0, -0.8))
			men[2].global_position = Iso.to_screen(Vector2(19.0, 12.0))   # on the bank, looking on
			men[2].home = _at(Vector2(2.0, 2.0))
			var before: int = game.guns.loose_guns.size()
			game.blast(_at(Vector2.ZERO), game.player)
			check(pond.holes.size() == 1 and pond.in_hole(_at(Vector2.ZERO)), "a hole where it went off")
			for i in 2:
				check(not men[i].alive and men[i].sunk and not men[i].visible and not men[i].downed, "man %d should be under the ice" % i)
				check(men[i].has_meta("buried"), "and no body to find")
			check(game.guns.loose_guns.size() == before, "their guns gone with them")
			check(pond.hats.size() == 2 and not pond.hats[0]["up"], "two hats still on two men going under, got %d" % pond.hats.size())
			check(_sinking() == 2, "two men seen going under, got %d" % _sinking())
			check(game.stats["drowned"] == 2 and game.stats["his kills"] == 2, "both his doing")
			check(not game.is_free(_at(Vector2.ZERO)), "the hole's shut to paths")
			return true],
		[0.0, func():
			step = "ways"
			check(men[2].ice_shy, "the man on the bank saw it go")
			check(not pond.on_ice(men[2].home) and game.is_free(men[2].home), "his post's on the bank now")
			check(not men[3].ice_shy, "the man across town didn't")
			var a := Iso.to_screen(Vector2(6.0, 1.2))
			var b := Iso.to_screen(Vector2(19.5, 16.0))
			men[2].global_position = a
			men[2].path_to(b)
			check(not _over_ice(men[2].path, a), "he goes round the pond")
			check(men[2].path[-1].distance_to(b) < 4.0, "and gets there")
			men[2].path_to(_at(Vector2(4.0, 0.0)))
			check(not pond.on_ice(men[2].path[-1]), "after a man out on it, he stops at the shore")
			men[3].global_position = a
			men[3].path_to(b)
			check(_over_ice(men[3].path, a), "the other comes over the ice")
			check(not pond._through(a, men[3].path, 0), "but round the hole")
			men[2].global_position = Iso.to_screen(Vector2(8.0, 56.0))
			step = "cracks"
			men[3].global_position = _cracked(0.0)
			men[4].global_position = _cracked(PI)
			men[5].global_position = _cracked(PI * 0.5)
			game.stats.erase("blamed")
			game.truce.war = false
			return true],
		[0.2, func():
			check(pond.going.size() == 3, "the ice groaning under all three, got %d" % pond.going.size())
			check(men[3].alive and men[4].alive, "not gone yet")
			men[4].global_position = Iso.to_screen(Vector2(8.0, 57.0))   # (over it, and away)
			men[5].global_position = _cracked(PI * 0.5 + 0.7)   # (walking on, still out on it)
			return true],
		[0.9, func():
			check(not men[3].alive and men[3].sunk, "a man who stood there is gone")
			check(men[4].alive, "one who's off it isn't")
			check(not men[5].alive and men[5].sunk, "it goes from under a man still walking on it")
			check(pond.holes.size() >= 4, "all three places open, got %d" % pond.holes.size())
			check(not game.truce.war, "nobody's blamed for the ice")
			step = "things"
			game.strongbox.global_position = _at(Vector2.ZERO)
			stick = Dynamite.new()
			game.world.add_child(stick)
			stick.setup(game, game.player)
			game.lit.append(stick)
			stick.st = Dynamite.S.GROUND
			stick.global_position = _at(Vector2.ZERO)
			return true],
		[0.9, func():
			check(pond.hats[0]["up"] and pond.hats[1]["up"], "the first two under, their hats afloat")
			check(not pond.in_hole(game.strongbox.global_position) and game.is_free(game.strongbox.global_position), "the gold on the edge")
			check(not is_instance_valid(stick) and game.lit.is_empty(), "the stick's out")
			step = "him"
			game.player.global_position = _cracked(PI * 1.5)
			return true],
		[0.15, func():
			check(game.player.alive, "he's a moment to get off it")
			return true],
		[0.0, func():
			if game.player.alive and waited < 2.0:
				return false
			check(game.state == "lost" and not game.player.down and not game.player.visible, "under, and no last stand")
			var why: PackedStringArray = game.endings.why_dead()
			check(why[0] == "The ice went from under you." and "Dynamite breaks the ice" in why[1], "told why: %s" % why)
			return true],
	]
