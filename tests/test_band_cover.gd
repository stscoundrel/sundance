extends SceneTree
## The party's band covering the stranger's shots (Band.muffled and covers; Enemy.hear
## and Civilian.hear under it; game.make_noise), at Puente de Plata's yard:
##   muffled  - a man in the band's reach doesn't hear a shot a couple of hundred px
##              off, that he would anywhere else.
##   puzzled  - nearer, he hears it, but as some drunk's: a "?", and in a while he
##              walks over to look, not the alarm.
##   carries  - a man out of the band's reach hearing a shot fired in it takes it the
##              same way.
##   guest    - a guest in its reach doesn't take fright at a shot he'd see and hear
##              anywhere else; one close by he does.
##   alarm    - a shot in the band's reach raises no alarm and gives nothing away.
##   far      - a shot well away from the band, heard as anywhere: the fight.
##   beside   - a shot right beside a man is no drunk's, music or no.
##   stopped  - once the band's stopped, the yard hears as anywhere else.
##   godot --headless --path . --fixed-fps 60 -s tests/test_band_cover.gd

const NOISE := 380.0   # (a Colt's earshot)

var game: Node
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var band: Band
var man: Enemy
var alarm_was := 0.0
var seen_was := 0.0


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
		print("band cover test: ", "OK" if failures == 0 else "%d failures" % failures)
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


## A man of the company's at his ease, in the band's reach or out of it (and, out of
## it, at least `away` px clear of its edge), not yet used.
func _a_man(in_reach: bool, away := 0.0, not_him: Array = []) -> Enemy:
	var best: Enemy = null   # (out of reach: the nearest, so a shot at the reach's edge is in his earshot)
	for e: Enemy in game.enemies:
		if not e.alive or e.indoors or e in not_him or e.st == Enemy.St.COMBAT or e.puzzle_t != INF:
			continue
		var d := e.global_position.distance_to(band.spot)
		if in_reach and d < band.reach - 20.0:
			return e
		if not in_reach and d > band.reach + away and (best == null or d < best.global_position.distance_to(band.spot)):
			best = e
	return best


## Where to hear a shot from: `d` px off `at`, on the side that keeps it in the band's
## reach (or out of it).
func _shot_by(at: Vector2, d: float, in_reach: bool) -> Vector2:
	var best := at + Vector2(d, 0.0)
	for i in 16:
		var p := at + Vector2.from_angle(TAU * i / 16.0) * d
		if band.hears(p) == in_reach:
			return p
	return best


func _alarm() -> float:
	var a := 0.0
	for g in game.gang_alarm.gangs:
		a += game.gang_alarm.gangs[g]["alarm"]
	return a


func _plan() -> void:
	queue = [
		[0.0, func():
			return game.state == "play", 15.0],
		[0.5, func():
			step = "muffled"
			band = game.band
			check(band != null and band.playing, "no band playing")
			if band == null:
				queue.clear()
				return
			game.player.in_coffin = true   # (unseen throughout: only his shots count)
			man = _a_man(true)
			check(man != null, "nobody in the band's reach")
			if man == null:
				queue.clear()
				return
			var p := _shot_by(man.global_position, 200.0, true)
			man.hear(p, NOISE, "shot", game.player)
			check(man.puzzle_t == INF and man.st != Enemy.St.COMBAT and man.st != Enemy.St.INVESTIGATE,
				"heard a shot under the music")],
		[0.0, func():
			step = "puzzled"
			var p := _shot_by(man.global_position, 110.0, true)
			man.hear(p, NOISE, "shot", game.player)
			check(man.puzzle_t != INF, "not puzzled by it")
			check(man.st != Enemy.St.COMBAT, "off to the fight over a drunk's shot")
			check(game.stats.get("shots covered", 0) == 1, "not counted covered")],
		[0.0, func():
			return man.st == Enemy.St.INVESTIGATE, 10.0],
		[0.0, func():
			check(man.st != Enemy.St.COMBAT, "went to the fight, not to look")
			step = "carries"
			var out := _a_man(false, 80.0, [man])   # (past WAKE_NEAR of the shot at the reach's edge)
			check(out != null, "nobody out of the band's reach")
			if out == null:
				return
			var p := band.spot + (out.global_position - band.spot).normalized() * (band.reach - 30.0)
			var d := out.global_position.distance_to(p)
			check(d < NOISE, "staged too far to hear: %.0f px" % d)
			out.hear(p, NOISE, "shot", game.player)
			check(out.puzzle_t != INF and out.st != Enemy.St.COMBAT, "a shot in the yard not taken for a drunk's")],
		[0.0, func():
			step = "guest"
			var gs: Array = game.civilians.filter(func(c): return c.alive and not c.band \
				and c.st == Civilian.St.IDLE and band.hears(c.global_position))
			check(not gs.is_empty(), "no guest in the band's reach")
			if gs.is_empty():
				return
			var c: Civilian = gs[0]
			var p := c.global_position + Vector2(150.0, 0.0)
			for i in 16:
				var q: Vector2 = c.global_position + Vector2.from_angle(TAU * i / 16.0) * 150.0
				if game.line_of_sight(c.global_position, q, false):
					p = q
					break
			c.hear(p, NOISE, "shot", game.player)
			check(c.st == Civilian.St.IDLE, "a guest frightened by a shot under the music")
			c.hear(c.global_position + Vector2(40.0, 0.0), NOISE, "shot", game.player)
			check(c.st != Civilian.St.IDLE, "a guest not frightened by a shot right by him")],
		[0.0, func():
			step = "alarm"
			alarm_was = _alarm()
			seen_was = game.seen_at
			game.make_noise(band.floor_at, NOISE, "shot", game.player)
			check(is_equal_approx(_alarm(), alarm_was), "a covered shot raised the alarm")
			check(game.seen_at == seen_was, "a covered shot gave him away")],
		[0.0, func():
			step = "far"
			var out := _a_man(false, 100.0, [man])
			check(out != null, "nobody well away from the band")
			if out == null:
				return
			var p := _shot_by(out.global_position, 150.0, false)
			check(not band.covers(p, out.global_position), "covered well away from the band")
			out.hear(p, NOISE, "shot", game.player)
			check(out.st == Enemy.St.COMBAT and out.puzzle_t == INF, "a shot far from the band not heard as a fight")],
		[0.0, func():
			step = "beside"
			var e := _a_man(true, 0.0, [man])
			check(e != null, "nobody else in the band's reach")
			if e == null:
				return
			e.hear(_shot_by(e.global_position, 50.0, true), NOISE, "shot", game.player)
			check(e.st == Enemy.St.COMBAT, "a shot right beside him taken for a drunk's")],
		[0.0, func():
			step = "stopped"
			band.stop()
			var e := _a_man(true, 0.0, [man])
			check(e != null, "nobody left at ease in the band's reach")
			if e == null:
				return
			check(is_equal_approx(band.muffled(e.global_position, NOISE), NOISE), "still muffled with the band stopped")
			e.hear(_shot_by(e.global_position, 200.0, true), NOISE, "shot", game.player)
			check(e.st == Enemy.St.COMBAT and e.puzzle_t == INF, "the yard still deaf with the band stopped")],
	]
