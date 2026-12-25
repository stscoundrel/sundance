extends SceneTree
## The party's band and the dancing (Band; Civilian "band" and the dance; Enemy
## "dance", at Puente de Plata's yard):
##   who     - three players on their stools (a fiddle, a guitar, a cornet), baked
##             seated and playing; the band playing from the start, its tune heard
##             no further than its reach, which stops well short of the river.
##   duck    - the town's score keeps out of the band's way near it, and comes back
##             away from it.
##   dance   - a saloon girl takes a drunk man of the company's out on the floor:
##             they turn round each other there, his eyes cut down.
##   swap    - two pairs on the floor change partners.
##   called  - a man called away from the dance: she leaves the floor.
##   stop    - a player shot: the others run for the big house, the music stops for
##             good, the dancing with it, and the dead man's an innocent.
##   godot --headless --path . --fixed-fps 60 -s tests/test_band.gd

var game: Node
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var band: Band
var girl: Civilian
var girl2: Civilian
var man: Enemy
var a_was := 0.0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	seed(43)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _players() -> Array:
	return game.civilians.filter(func(c): return c.band)


func _girls() -> Array:
	return game.civilians.filter(func(c): return c.flirts and c.alive)


func _dancing() -> Array:
	return _girls().filter(func(c): return c.st == Civilian.St.DANCE)


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
		_plan()
	if frame <= 3:
		return false
	game._quiet = maxf(game._quiet, 30.0)   # (a long quiet: the men at their ease)
	t += delta
	if queue.is_empty():
		print("band test: ", "OK" if failures == 0 else "%d failures" % failures)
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
		[0.0, func():
			return game.state == "play", 15.0],
		[0.5, func():
			step = "who"
			band = game.band
			check(band != null, "no band")
			if band == null:
				queue.clear()
				return
			var ps := _players()
			check(ps.size() == 3, "%d players" % ps.size())
			var kinds := {}
			for c in ps:
				kinds[c.anim_gun] = true
				check(c.seated, "a %s not on his stool" % c.kind)
				check(c.has_anim(c._upper_key("play")), "a %s isn't baked playing" % c.kind)
				check(c.has_anim("legs/seat"), "a %s isn't baked seated" % c.kind)
				check(c.pose == "play", "a %s not playing" % c.kind)
				check(c.refuge != Vector2.INF, "a player with nowhere to run")
				check(not c.snitch, "a player who snitches")
			check(kinds.size() == 3, "not three instruments: %s" % [kinds.keys()])
			check(band.playing, "the band's not playing")
			check(band.tune.stream != null and band.tune.playing, "the tune's not going")
			check(is_equal_approx(band.tune.max_distance, band.reach), "the tune heard past the band's reach")
			var bank := Iso.to_screen(Vector2(44.0, 46.9))   # (the river's east bank, level with the band)
			check(band.spot.distance_to(bank) > band.reach + 40.0, "the band heard across the river")
			check(band.duck(bank) == 0.0, "the score ducked at the river")
			check(game.music != null and game.level_entry.get("music", "") == "puente", "not the level's own score")],
		[0.0, func():
			step = "duck"
			game.player.in_coffin = true   # (unseen: he's only here to listen)
			game.player.global_position = band.floor_at + Vector2(-60.0, 30.0)],
		[0.0, func():
			return game.music.ducked > 0.9, 4.0],
		[0.0, func():
			game.player.global_position = Iso.to_screen(Vector2(20.0, 40.0))   # (back over on the miners' bank)
			game.player.in_coffin = false],
		[0.0, func():
			return game.music.ducked < 0.05, 4.0],
		[0.0, func():
			step = "dance"
			var ds := _dancing()
			if ds.is_empty():
				return false
			girl = ds[0]
			man = girl.dancer
			check(man != null and man.is_drunk(), "dancing with a sober man")
			check(man.st == Enemy.St.ERRAND and man.errand == "dance" and man.habits.dance_with == girl, "he's not dancing with her")
			check(girl.dance_c.distance_to(band.floor_at) < band.floor_r + 4.0, "not on the floor")
			check(game.stats.get("dances", 0) >= 1, "no dance counted"), 40.0],
		[0.0, func():
			if man.errand_t < 1.0 or girl.st != Civilian.St.DANCE \
					or girl.global_position.distance_to(girl._my_spot()) > 6.0:
				return false
			check(man.eyes() == Vector2(0.35, 0.5), "his eyes not on her")
			check(man.global_position.distance_to(girl.global_position) < Civilian.PAIR_R * 2.0 + 8.0, "not close enough to dance: %.0f px (him %.0f, her %.0f off)" % [man.global_position.distance_to(girl.global_position), man.global_position.distance_to(girl.his_spot()), girl.global_position.distance_to(girl._my_spot())])
			a_was = girl.dance_a, 15.0],
		[1.0, func():
			check(girl.dance_a > a_was + 0.5, "not turning")
			check(girl.pose == "dance" and man.pose == "dance", "not in the dance pose")],
		[0.0, func():
			step = "swap"
			var ds := _dancing().filter(func(c): return c != girl)
			if ds.is_empty() or girl.st != Civilian.St.DANCE:
				girl.dance_t = maxf(girl.dance_t, 30.0)
				return false
			girl2 = ds[0]
			var m2: Enemy = girl2.dancer
			girl.dance_t = 30.0
			girl.swap_with(girl2)
			check(girl.dancer == m2 and girl2.dancer == man, "the men not swapped")
			check(man.habits.dance_with == girl2 and m2.habits.dance_with == girl, "the men don't know it")
			check(game.stats.get("partners swapped", 0) == 1, "no swap counted"), 40.0],
		[0.0, func():
			man = girl.dancer
			return man.global_position.distance_to(girl.his_spot()) < 10.0 and man.errand == "dance", 8.0],
		[0.0, func():
			step = "called"
			man.start_investigate(man.global_position + Vector2(80.0, 0.0), false)],
		[0.0, func():
			if girl.st == Civilian.St.DANCE:
				return false
			check(girl.dancer == null, "still holding on to him")
			check(man.habits.dance_with == null, "he's still hers"), 2.0],
		[0.0, func():
			step = "stop"
			var ps := _players()
			ps[0].die(Vector2.RIGHT, game.player)],
		[0.0, func():
			return not band.playing, 3.0],
		[0.0, func():
			check(game.innocents == 1, "the player shot not counted an innocent")
			var ps := _players().filter(func(c): return c.alive)
			check(ps.all(func(c): return c.st == Civilian.St.FLEE or c.st == Civilian.St.COWER or c.st == Civilian.St.GONE),
				"a player still sitting there")
			check(ps.all(func(c): return c.hid_at == c.refuge or c.st == Civilian.St.GONE), "not off to the big house")],
		[1.5, func():
			check(not band.tune.playing, "the tune still going")
			check(_dancing().is_empty(), "still dancing with the music stopped")
			check(game.enemies.all(func(e): return e.errand != "dance"), "a man still dancing")],
	]
