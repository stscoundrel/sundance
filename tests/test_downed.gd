extends SceneTree
## Downed, not dead (every killing shot downs here; everyone else held still, out
## of town):
##   down    - a killing shot puts a bandido in the dirt: out of the fight (not
##             counted standing) but still there to hit.
##   bleed   - nobody comes for him: he bleeds out in 45 s.
##   finish  - another round finishes him (no sin: he's still the gang).
##   rescue  - a comrade runs to him, drags him into cover and bandages him: the clock
##             stops while he's got him, and he gets up with 1 HP, gun in hand.
##   dropped - the rescuer shot dead mid-drag: he's left there, the clock running.
##   knife   - the knife finishes a downed man, quietly.
##   once    - a man who's been down and got up dies from the next one, and he's
##             counted the once: not at all while he's up.
##   body    - however he fell and whichever way he lies, a round aimed at his body as
##             drawn hits him (not just one at his boots), and the cursor finds him there.
##   godot --headless --path . --fixed-fps 60 -s tests/test_downed.gd

const SPOT := Vector2(26.0, 31.4)   # open main street

var game: Node
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var used: Array[Enemy] = []
var a: Enemy
var b: Enemy
var at0 := Vector2.ZERO
var down0 := 0.0
var max_drag_t := 0.0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("no_hanging", true)   # (the gallows stays empty: see test_hanging)
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_reserve", true)
	Engine.set_meta("always_downed", true)
	seed(10)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _take(kind: String) -> Enemy:
	for x in game.enemies:
		if x.alive and not x in used and x.kind == kind:
			used.append(x)
			return x
	return null


func _away() -> void:
	for x in used:
		if x.alive:
			x.process_mode = Node.PROCESS_MODE_DISABLED
		x.global_position += Vector2(0, -4000)


func _here(dx := 0.0) -> Vector2:
	return Iso.to_screen(SPOT) + Vector2(dx, 0)


func _put(e: Enemy, at: Vector2) -> void:
	e.global_position = at
	e.process_mode = Node.PROCESS_MODE_INHERIT
	e.enter_combat(game.player.global_position, false, false)


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.alerted_once = true
		game.player.hp = 100000
		game.player.process_mode = Node.PROCESS_MODE_DISABLED
		game.player.global_position = Iso.to_screen(Vector2(-40, -40))
		for e in game.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.global_position += Vector2(0, -4000)
		_down()
	if frame <= 3:
		return false
	t += delta
	if b and a and a.downed and a.rescuer == b and b.rescue_phase in ["drag", "treat"]:
		check(a.down_t <= down0 + 0.05, "his clock ran while his comrade had him (%.2f > %.2f)" % [a.down_t, down0])
		max_drag_t += delta
	elif a and a.downed:
		down0 = a.down_t
	if queue.is_empty():
		print("stats: ", game.stats)
		print("downed test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	if t >= queue[0][0] or (queue[0].size() > 2 and queue[0][2].call()):   # (or as soon as it's done)
		t = 0.0
		var c: Callable = queue.pop_front()[1]
		c.call()
	return false


func _down() -> void:
	step = "down"
	a = _take("bandido")
	_put(a, _here())
	var n0: int = game.alive_enemies()
	a.take_hit(5, Vector2.RIGHT, game.player)
	check(a.downed and not a.alive, "a killing shot should down him")
	check(game.alive_enemies() == n0 - 1, "a downed man still counts as standing")
	queue = [[0.2, func():
		check(a.hurtbox.collision_layer == Iso.LAYER_HURT, "a downed man can't be hit")
		_bleed()]]


func _bleed() -> void:
	step = "bleed"
	queue.append([44.0, func(): check(a.downed, "he bled out too soon (%.1f s)" % a.down_t)])
	queue.append([1.5, func():
		check(not a.downed and not a.alive, "he should have bled out")
		check(game.stats.get("bleeds out", 0) == 1, "no bleeding out counted")
		_finish()])


func _finish() -> void:
	step = "finish"
	_away()
	a = _take("bandido")
	_put(a, _here(30))
	a.take_hit(5, Vector2.RIGHT, game.player)
	queue.append([0.3, func():
		var from: Vector2 = a.global_position + Vector2(-60, 0)
		game.spawn_bullet(from, Vector2(900, 0), 120.0, 2, game.player, Iso.GUN_H, false)])
	queue.append([0.4, func():
		check(not a.downed and not a.alive, "a round should finish a downed man")
		check(game.verdict_t <= 0.0, "finishing him counted as a sin: '%s'" % game.verdict_title)
		_rescue()])


func _rescue() -> void:
	step = "rescue"
	_away()
	a = _take("pistolero")
	b = _take("cowboy")
	_put(a, _here(60))
	_put(b, _here(60) + Vector2(100, 30))
	a.take_hit(5, Vector2.RIGHT, game.player)
	at0 = a.global_position
	max_drag_t = 0.0
	queue.append([40.0, func():
		print("rescue: dragged %.0f px, held %.1f s, %s" % [a.global_position.distance_to(at0), max_drag_t,
			"up again" if a.alive else ("still down" if a.downed else "dead")])
		check(game.stats.get("goes to get a downed man", 0) >= 1, "nobody went for him")
		check(a.alive and a.hp == 1 and not a.downed, "he should be back up with 1 HP")
		check(a.weapon != null and a.weapon.kind == a.loadout[0], "his gun back in hand")
		check(max_drag_t > 3.0, "he wasn't dragged or bandaged for long (%.1f s)" % max_drag_t)
		_dropped(),
		func(): return a.alive and not a.downed])


func _dropped() -> void:
	step = "dropped"
	_away()
	b = null
	a = _take("pistolero")
	var r := _take("rifleman")
	_put(a, _here(120))
	_put(r, _here(120) + Vector2(110, 20))
	a.take_hit(5, Vector2.RIGHT, game.player)
	queue.append([0.2, func(): _wait_drag(r, 0.0)])


func _wait_drag(r: Enemy, waited: float) -> void:
	if r.rescue_phase != "drag" and waited < 20.0:
		queue.push_front([0.2, func(): _wait_drag(r, waited + 0.2)])
		return
	check(r.rescue_phase == "drag", "the rescuer never got to dragging")
	r.die(Vector2.RIGHT, game.player)
	var held: float = a.down_t
	queue.push_front([2.0, func():
		check(a.downed and a.rescuer == null, "he should be left lying there")
		check(a.down_t > held + 1.5, "his clock should run again")
		_knife()])


func _knife() -> void:
	step = "knife"
	var p: Player = game.player
	p.process_mode = Node.PROCESS_MODE_INHERIT
	a.global_position = Iso.to_screen(Vector2(30.0, 31.4))   # (out on the street: he'd been dragged in behind something)
	p.global_position = a.global_position + Vector2(-16, 0)
	queue.append([0.1, func():
		check(p.knife_cand == a and p.knife_silent, "the knife should find the downed man")
		check(p.knife(), "the knife didn't go")])
	queue.append([1.0, func():
		check(not a.downed and not a.alive, "the knife should finish him")
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.global_position = Iso.to_screen(Vector2(-40, -40))
		_once()])


func _once() -> void:
	step = "once"
	_away()
	a = _take("cowboy")
	_put(a, _here(180))
	var count := func() -> Array:
		return [game.stats.get("his kills", 0), game.stats.get("kills while down", 0), game.gang_alarm.fallen, game.deaths.size()]
	var before: Array = count.call()
	game.player.down = true   # (one from the dirt)
	a.take_hit(5, Vector2.RIGHT, game.player)
	game.player.down = false
	check(count.call() == before.map(func(n): return n + 1), "down, he should count as fallen (%s, %s before)" % [count.call(), before])
	a.revive()
	check(a.alive, "revive failed")
	check(count.call() == before, "up again, he's still counted among the dead (%s, %s before)" % [count.call(), before])
	a.take_hit(5, Vector2.RIGHT, game.player)
	check(count.call() == [before[0] + 1, before[1], before[2] + 1, before[3] + 1], "dead, not counted once (%s, %s before)" % [count.call(), before])
	check(not a.alive and not a.downed, "down once and up again: the next one kills him")
	_body_cases = []
	for death in ["death_back", "death_knees", "death_spin", "death_slump"]:
		for dir in [Vector2.RIGHT, Vector2(1, 1).normalized(), Vector2(-1, -0.4).normalized()]:
			_body_cases.append([death, dir])
	_body()


var _body_cases: Array = []


## The middle of the body as drawn: the solid pixels of the frame he's lying in.
func _drawn_centre(e: Enemy) -> Vector2:
	var spr: Sprite2D = e.upper_spr
	var img := spr.texture.get_image()
	var r := spr.region_rect
	var sum := Vector2.ZERO
	var n := 0
	for y in range(int(r.position.y), int(r.end.y)):
		for x in range(int(r.position.x), int(r.end.x)):
			if img.get_pixel(x, y).a > 0.9:
				sum += Vector2(x - r.position.x, y - r.position.y)
				n += 1
	return spr.get_global_transform() * (spr.offset + sum / maxf(n, 1))


func _body() -> void:
	step = "body"
	if _body_cases.is_empty():
		return
	var c: Array = _body_cases.pop_front()
	_away()
	a = null
	for x in game.enemies:
		if x.alive and not x in used:
			a = x
			used.append(x)
			break
	if a == null:
		check(false, "ran out of men")
		return
	_put(a, _here())
	a.go_down(c[1], null)
	a._death = c[0]
	a.lie_dir = -1
	a._lay_hurtbox()
	a.update_anim(0.0)
	a.update_anim(5.0)   # (on to the last frame: how he lies)
	var p: Player = game.player
	var aim := _drawn_centre(a)
	var what := "%s facing %s" % [c[0], c[1]]
	check(game.enemy_under(aim) == a, "the cursor on his body (%s) doesn't find him, %s" % [aim - a.global_position, what])
	queue.append([0.1, func():
		var from := Vector2.INF
		for o in [Vector2(-150, 40), Vector2(150, 40), Vector2(-150, -40), Vector2(150, -40), Vector2(0, 120)]:
			if game.ray(a.global_position + o, aim, Iso.LAYER_WALL | Iso.LAYER_COVER | Iso.LAYER_FRAGILE).is_empty():
				from = a.global_position + o   # (a clear line to him)
				break
		check(from != Vector2.INF, "no clear line to him")
		game.spawn_bullet(from, (aim - from).normalized() * 900.0, 400.0, 5, p, p.gun_height(), false)])
	queue.append([0.5, func():
		check(not a.downed, "a round at his body (%s from his boots) missed, %s" % [aim - a.global_position, what])
		_body()])
