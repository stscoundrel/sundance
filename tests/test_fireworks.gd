extends SceneTree
## The party's fireworks (Fireworks; Night.rocket's coloured ones; the cover in
## Enemy.hear, Civilian.hear and game.make_noise), at Puente de Plata's yard:
##   schedule  - the man at the stand strikes his match and the volley goes up after
##               the fuse, two rockets to two different places from the map's list,
##               the next due a volley's length on.
##   seeded    - the places come off the show's own dice: the same seed, the same ones.
##   light     - where a rocket bursts is lit as by day, to the gang's eyes and the
##               stranger's, for a few seconds, and then dark again.
##   shade     - tight in behind a wall from a burst, a man's in its shadow; further
##               out, the light falls over the wall onto him.
##   uncovered - away from the band, between volleys, a shot is a shot: the fight.
##   covered   - while a volley's up, a man away from the band hears a shot and makes
##               nothing of it; a guest neither; and it raises no alarm, gives nothing away.
##   close     - unless he's close and sees the stranger fire: that's a gun.
##   unseen    - close but looking the other way, it's another firework.
##   man down  - kill the man at the stand and the show's over; in the dark, the
##               guests about the yard never see it.
##   in the dark - a guest sees a killing after dark only if it's lit.
##   turned out- once the party's turned out, the show's over.
##   godot --headless --path . --fixed-fps 60 -s tests/test_fireworks.gd

const NOISE := 380.0   # (a Colt's earshot)

var game: Node
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var fw: Fireworks
var lit_at := Vector2.ZERO
var before := {}   # place name -> how lit it was before the volley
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
	game._quiet = maxf(game._quiet, 30.0)
	t += delta
	if queue.is_empty():
		print("fireworks test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	if t >= queue[0][0]:
		var c: Callable = queue[0][1]
		var limit: float = queue[0][2] if queue[0].size() > 2 else INF
		var r = c.call()
		if r == false and t < limit:
			return false
		if r == false:
			check(false, "timed out")
		queue.pop_front()
		t = 0.0
	return false


## A man of the company's at his ease well away from the band (and the stand's man),
## not yet used.
func _a_man(not_him: Array = [], far := true) -> Enemy:
	for e: Enemy in game.enemies:
		if e.alive and not e.indoors and e != fw.man and not e in not_him and e.st in [Enemy.St.GUARD, Enemy.St.PATROL] \
				and e.puzzle_t == INF and e in game.turnout.watch and (not far \
				or e.global_position.distance_to(game.band.spot) > game.band.reach + 40.0):
			return e
	return null


## A spot `d` px off a man where he can see (ahead) or not (`behind`), in the open.
func _by(e: Enemy, d: float, behind: bool) -> Vector2:
	var f := -e.facing if behind else e.facing
	for i in 9:
		var p := e.global_position + f.rotated((i - 4) * 0.12) * d
		if game.is_free(p) and game.line_of_sight(e.global_position, p, false):
			return p
	return e.global_position + f * d


func _alarm() -> float:
	var a := 0.0
	for g in game.gang_alarm.gangs:
		a += game.gang_alarm.gangs[g]["alarm"]
	return a


func _plan() -> void:
	var used: Array = []
	queue = [
		[0.0, func():
			return game.state == "play", 15.0],
		[0.3, func():
			step = "schedule"
			fw = game.fireworks
			check(fw != null and fw.man != null and fw.show == "on", "no show, or nobody at the stand")
			if fw == null or fw.man == null:
				queue.clear()
				return
			game.player.in_coffin = true   # (unseen but where a test says: only his shots count)
			check(fw.due > game.clock, "a volley before the night's begun")
			check(not fw.going(), "a volley up already")
			fw.due = game.clock + 0.5],   # (staged: the first volley now, not 25 s in)
		[0.0, func():
			step = "schedule"
			return fw.fuse_at != INF, 30.0],
		[0.0, func():
			check(game.stats.get("volleys", 0) == 1, "not one volley")
			check(fw.launches.size() == 2, "not two rockets to the volley")
			check(is_equal_approx(fw.due, fw.launches[0] + fw.every), "the next not due a volley on")
			for p in fw.places:
				before[p[0]] = game.night.lamplight(p[1])],
		[0.0, func():
			return fw.fired.size() == 2, 10.0],
		[0.0, func():
			check(fw.fired[0][1] != fw.fired[1][1], "both rockets to the one place: %s" % fw.fired[0][1])
			step = "seeded"
			var names := fw.places.map(func(p: Array) -> String: return p[0])
			for f in fw.fired:
				check(f[1] in names, "a rocket to nowhere on the list: %s" % f[1])
			check(fw.fired[0][1] == "below the bridge" and fw.fired[1][1] == "the yard",
				"not the seed's places: %s, %s (if the dice changed, update this)" % [fw.fired[0][1], fw.fired[1][1]])
			var darkest := INF   # (where it shows: not the yard's lanterns)
			for p in fw.places:
				if p[0] in [fw.fired[0][1], fw.fired[1][1]] and before[p[0]] < darkest:
					darkest = before[p[0]]
					lit_at = p[1]
			check(darkest < Night.LIT, "staged: both places lit before the volley")],
		[0.0, func():
			return fw.bursts.is_empty(), 5.0],
		[0.3, func():
			step = "light"
			check(game.night.lamplight(lit_at) >= Night.LIT, "not lit where it burst: %.2f" % game.night.lamplight(lit_at))
			check(game.night.drawn_light(lit_at) >= Night.LIT, "not drawn lit where it burst")
			var off := lit_at + Vector2(Night.FW_R + 30.0, 0.0)
			check(game.night.lamplight(off) < game.night.lamplight(lit_at), "lit as much out of its reach")
			step = "shade"
			_shade_check()
			step = "light"
			step = "covered"
			check(fw.going(), "the volley's cover over already")
			var e := _a_man(used)
			check(e != null, "nobody else well away from the band")
			if e == null:
				return
			used.append(e)
			e.hear(_by(e, 200.0, false), NOISE, "shot", game.player)
			check(e.st in [Enemy.St.GUARD, Enemy.St.PATROL] and e.puzzle_t == INF, "a shot under the fireworks heard as one")
			alarm_was = _alarm()
			seen_was = game.seen_at
			game.make_noise(e.global_position + Vector2(0.0, 150.0), NOISE, "shot", game.player)
			check(is_equal_approx(_alarm(), alarm_was), "a shot under the fireworks raised the alarm")
			check(game.seen_at == seen_was, "a shot under the fireworks gave him away")
			check(game.stats.get("shots under fireworks", 0) == 1, "not counted")
			var gs: Array = game.civilians.filter(func(c): return c.alive and c.st == Civilian.St.IDLE and not c.band)
			check(not gs.is_empty(), "no guest at his ease")
			if not gs.is_empty():
				var c: Civilian = gs[0]
				c.hear(c.global_position + c.facing * 150.0, NOISE, "shot", game.player)
				check(c.st == Civilian.St.IDLE, "a guest frightened by a shot under the fireworks")
			step = "unseen"
			var u := _a_man(used, false)
			check(u != null, "nobody for the unseen")
			if u != null:
				used.append(u)
				game.player.in_coffin = false
				game.player.global_position = _by(u, 60.0, true)
				u.hear(game.player.global_position, NOISE, "shot", game.player)
				check(u.st in [Enemy.St.GUARD, Enemy.St.PATROL] and u.puzzle_t == INF, "a shot close behind him, unseen, heard as a gun")
			step = "close"
			var s := _a_man(used, false)
			check(s != null, "nobody for the close")
			if s != null:
				game.player.global_position = _by(s, 60.0, false)
				check(s.visibility_of(game.player.global_position, false) > 0.0, "staged: he doesn't see him")
				s.hear(game.player.global_position, NOISE, "shot", game.player)
				check(s.st == Enemy.St.COMBAT, "saw him fire, close, and took it for a firework")
			game.player.in_coffin = true
			game.player.global_position = Vector2(-2000.0, -2000.0)],
		[0.0, func():
			return not fw.going(), 10.0],
		[0.0, func():
			step = "uncovered"
			var e := _a_man(used)
			check(e != null, "nobody for the uncovered")
			if e != null:
				used.append(e)
				e.hear(_by(e, 150.0, true), NOISE, "shot", game.player)
				check(e.st == Enemy.St.COMBAT, "a shot between volleys taken for a firework")
			step = "light"],
		[0.0, func():
			return game.night.lamplight(lit_at) < Night.LIT, 5.0],
		[0.0, func():
			step = "man down"
			check(fw.show == "on", "the show's over already: %s" % game.stats.get("fireworks over", ""))
			fw.man.die(Vector2.RIGHT, game.player)
			fw.due = game.clock + 0.2],
		[1.0, func():
			check(fw.show == "over" and game.stats.get("fireworks over", "") == "man down", "the show goes on without him: %s %s %s" % [fw.show, game.stats.get("fireworks over", ""), fw.man.alive])
			check(fw.fuse_at == INF and game.stats.get("volleys", 0) == 1, "a volley with him dead")
			check(not game.turnout.out, "killed in the dark, and the guests saw it: %s" % game.turnout.cause)
			step = "in the dark"
			var c: Civilian = null   # (a guest, and a spot in the dark a killing's in his sight at)
			var at := Vector2.ZERO
			for g: Civilian in game.civilians:
				if g.alive and g.screams and c == null:
					for i in 16:
						var p := g.global_position + Vector2.from_angle(TAU * i / 16.0) * 160.0
						if game.night.lamplight(p) < Night.DIM and game.line_of_sight(g.global_position, p, false):
							c = g
							at = p
							break
			check(c != null, "no guest with a dark spot in his sight")
			if c != null:
				check(not c._saw_it(at, 200.0), "a guest sees a killing in the dark")
				game.night.flash(at, "blast")
				check(c._saw_it(at, 200.0), "a guest doesn't see a killing lit up")
			step = "turned out"
			for e: Enemy in game.enemies:   # (another at the stand, staged, for the show to stop again)
				if e.alive and e.st == Enemy.St.GUARD and not e in used:
					fw.man = e
					break
			fw.show = "on"
			fw.due = game.clock + 5.0
			game.turnout.trouble(game.turnout.stand, "test")],
		[0.2, func():
			check(fw.show == "over" and game.stats.get("fireworks over", "") == "turned out", "the show goes on with the party out")],
	]


## Tight in behind a wall from where a firework bursts, a man's in its shadow; further
## out from the wall, the light falls over it onto him. (Staged: a burst's light put
## over whichever of the show's places has a building inside its pool.)
func _shade_check() -> void:
	var n: Night = game.night
	for pl in fw.places:
		var at: Vector2 = pl[1]
		for i in 48:
			var d := Vector2.from_angle(TAU * i / 48.0)
			var reach := Night.FW_R / Vector2(d.x, d.y * 2.0).length()   # (the pool's an ellipse on the ground)
			var hit: Dictionary = game.ray(at, at + d * reach, Iso.LAYER_WALL)
			if hit.is_empty():
				continue
			var q: Vector2 = hit["position"]
			while q.distance_to(at) < reach and not game.is_free(q):
				q += d * 2.0
			q += d * 6.0
			var far := q + d * (Night.FW_SHADE + 12.0)
			if far.distance_to(at) >= reach * 0.9 or not game.is_free(q) or not game.is_free(far) or not n._shaded(q, at):
				continue
			var q_was := n.lamplight(q)   # (the place's own lanterns)
			var far_was := n.lamplight(far)
			var l := n._add({"kind": "sky", "at": at, "r": Night.FW_R, "shade": true, "from": game.clock, "until": game.clock + 0.5})
			check(is_equal_approx(n.lamplight(q), q_was), "the burst over %s lights a man tight behind a wall from it" % pl[0])
			check(not n._shaded(far, at) and n.lamplight(far) > far_was, "in the shadow well out from the wall at %s" % pl[0])
			n.lights.erase(l)
			return
	check(false, "staged: no wall inside any firework place's pool to stand behind")
