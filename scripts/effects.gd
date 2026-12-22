class_name Effects
extends RefCounted
## What a fight looks like, but for the men in it: the flash and the smoke a shot
## leaves, brass and shells thrown out of a gun, splinters and dirt where a round
## strikes, blood, broken glass, feathers, a blast's fire and its cloud. All of it
## is bursts of particles (Puff) let go in the world and marks on the ground
## (Decals): looks only, nothing here hurts anyone or is heard by anyone.
##
## Most of it draws on the town's own dice, in the order it's drawn: the tests replay
## them, so one draw more or less here moves every fight after it. A `dice` given
## is used instead.

var game: Node


func _init(g: Node) -> void:
	game = g


func muzzle_flash(holder: Actor, dir: Vector2) -> void:
	var m: Dictionary = game.meta["muzzle"]
	var s := Sprite2D.new()
	s.texture = game.tex(m["file"])
	s.hframes = int(m["frames"])
	s.frame = randi() % 2
	s.centered = true
	s.position = holder.global_position + Vector2(0, 1)
	s.scale = Vector2.ONE * game.tex_scale
	var tip: Vector2 = holder.muzzle_offset() + dir * 2.0
	s.offset = (tip / game.tex_scale).round()
	game.world.add_child(s)
	game.get_tree().create_timer(0.05, false).timeout.connect(s.queue_free)
	# Black powder: every shot leaves a cloud that hangs and drifts off on the wind.
	var puff := Puff.new()
	puff.position = holder.global_position + Vector2(0, 2)
	var base := tip + Vector2(0, -1)
	var n: int = holder.weapon.d.get("smoke", 9)
	var push: float = holder.weapon.d.get("smoke_push", 1.0)
	for i in n:
		var shade := randf_range(0.78, 0.95)
		puff.smoke(base + dir * randf_range(0, 8), dir.rotated(randf_range(-0.5, 0.5)) * randf_range(10, 50) * push + Vector2(0, -randf_range(2, 10)),
			randf_range(2.5, 4.5), randf_range(1.5, 3.0), Color(shade, shade * 0.97, shade * 0.93, 0.42), randf_range(2.5, 4.5),
			game.WIND + Vector2(randf_range(-3, 3), randf_range(-3, 0)))
	game.world.add_child(puff)


## Animation events: brass flicking out of a Winchester or Colt, shells out of a
## shotgun's barrels; and (from the gun itself) a Schofield's whole cylinder, `n` of them,
## thrown out together and dropping round his feet. Where they land they stay (`brass`).
func anim_event(a: Actor, ev: String, n := 1) -> void:
	if ev == "brass" and a.weapon and a.weapon.action == "lever" and not a.weapon.ejecting:
		return   # working the lever on an empty chamber: nothing to throw out
	var puff := Puff.new()
	puff.position = a.global_position + Vector2(0, 2)
	puff.keep = game.brass
	var at: Vector2 = a.muzzle_offset() - a.facing * 6.0
	var side := a.facing.orthogonal()
	if ev == "dump":   # out of the gun held up at his chest, straight down round his boots
		var gun := Vector2(a.facing.x * 4.0, -a.gun_height() * 0.8)
		for i in n:
			puff.case(gun + Vector2(randf_range(-1.5, 1.5), randf_range(-1, 1)),
				Vector2(randf_range(-18, 18), -randf_range(0, 15)), randf_range(2.2, 3.0),
				Color(0.9, 0.72, 0.3).darkened(randf_range(0.0, 0.25)), 900.0, Brass.rng.randf_range(-3.0, 3.0))
		game.world.add_child(puff)
		return
	if ev == "brass" and a.weapon and a.weapon.d.get("pump", false):   # the Spencer's: straight up out of the frame
		puff.case(at + Vector2(0, -2), Vector2(Brass.rng.randf_range(-12, 12), -Brass.rng.randf_range(70, 95)),
			Brass.rng.randf_range(1.5, 2.5), Color(0.72, 0.16, 0.12), 200.0, Brass.rng.randf_range(-6.0, 5.0))
		game.world.add_child(puff)
		return
	if ev == "shells":   # a shell out of each barrel: two from a double gun, one from the Champion
		n = a.weapon.barrels.size() if a.weapon and not a.weapon.barrels.is_empty() else 2
	for i in n:
		var c := Color(0.72, 0.16, 0.12) if ev == "shells" else Color(0.9, 0.72, 0.3)
		puff.case(at, side * randf_range(15, 35) * (1 if randf() < 0.5 else -1) + Vector2(0, -randf_range(25, 45)),
			randf_range(1.5, 2.5), c, 200.0, Brass.rng.randf_range(-6.0, 5.0))
	game.world.add_child(puff)


func impact(pos: Vector2, height: float, vel: Vector2, wall: bool, hole := true) -> void:
	var puff := Puff.new()
	var back := -vel.normalized()
	if wall:
		# Splinters and plaster fly off, a dust cloud hangs, and a hole stays in the wall.
		puff.position = pos + Vector2(0, 6)
		var at := Vector2(0, -height * 0.7 - 6)
		for i in 7:
			puff.add(at, back.rotated(randf_range(-0.9, 0.9)) * randf_range(30, 80) + Vector2(0, -randf_range(10, 40)),
				randf_range(0.5, 0.9), randf_range(0.8, 1.2), Color(0.86, 0.74, 0.56), 0.0, 220.0)
		for i in 5:
			puff.smoke(at, back.rotated(randf_range(-0.6, 0.6)) * randf_range(8, 25), randf_range(1.0, 1.8),
				randf_range(1.5, 2.5), Color(0.84, 0.72, 0.56, 0.5), 5.0, game.WIND * 0.5)
		puff.add(at, back * 20.0, 0.07, 1.6, Color(1, 0.92, 0.6, 1))
		if hole:   # (not in a prop: it'll change, or be gone)
			puff.mark(at, 25.0, 1.4, Color(0.13, 0.09, 0.07, 0.95))
		if randf() < 0.3:
			game.sfx("ricochet", pos, -8.0, 0.15)
	else:
		# Dirt kicked up where the round strikes the street.
		puff.position = pos
		for i in 9:
			puff.add(Vector2.ZERO, Vector2(randf_range(-18, 18), -randf_range(40, 95)), randf_range(0.5, 0.9),
				randf_range(0.8, 1.3), Color(0.42, 0.31, 0.21), 0.0, 230.0)
		for i in 5:
			puff.smoke(Vector2(randf_range(-2, 2), -randf_range(0, 3)), Vector2(randf_range(-10, 10), -randf_range(6, 18)),
				randf_range(1.0, 2.0), randf_range(1.5, 2.5), Color(0.8, 0.66, 0.48, 0.5), 5.0, game.WIND * 0.5)
		game.decals.add(pos, 1.3, Color(0.27, 0.19, 0.13, 0.7))
	game.world.add_child(puff)


func blood(pos: Vector2, dir: Vector2, height: float) -> void:
	var puff := Puff.new()
	puff.position = pos + Vector2(0, 1)
	for i in 8:
		puff.add(Vector2(0, -height * 0.8), dir.rotated(randf_range(-0.6, 0.6)) * randf_range(20, 60) + Vector2(0, -randf_range(0, 20)),
			randf_range(0.25, 0.5), randf_range(0.8, 1.6), Color(0.55, 0.06, 0.04, 1.0), 0.0, 120.0)
	game.world.add_child(puff)
	for i in 3:
		game.decals.add(pos + dir * randf_range(4, 18) + Vector2(randf_range(-4, 4), randf_range(-2, 2)), randf_range(1.0, 2.5), Color(0.38, 0.05, 0.04, 0.85), true)


func _shards(at: Vector2, height: float, col: Color, n: int) -> void:
	var puff := Puff.new()
	puff.position = at
	for i in n:
		puff.add(Vector2(randf_range(-2, 2), -height), Vector2(randf_range(-50, 50), -randf_range(10, 60)),
			randf_range(0.6, 1.1), randf_range(0.6, 1.1), col * randf_range(0.85, 1.15), 0.0, 300.0)
	game.world.add_child(puff)
	for i in 4:   # it stays where it fell, glinting
		game.decals.add(at + Vector2(randf_range(-7, 7), randf_range(-3, 4)), 0.7, Color(col.r, col.g, col.b, 0.8))


## A few feathers drifting down.
func feathers(at: Vector2, n: int) -> void:
	var puff := Puff.new()
	puff.position = at
	for i in n:
		var c: Color = [Color(0.94, 0.92, 0.88), Color(0.6, 0.36, 0.2), Color(0.25, 0.22, 0.22)][Chicken.rng.randi() % 3]
		puff.add(Vector2(Chicken.rng.randf_range(-4, 4), -Chicken.rng.randf_range(4, 12)),
			Vector2(Chicken.rng.randf_range(-25, 25), -Chicken.rng.randf_range(10, 40)), Chicken.rng.randf_range(1.6, 2.8),
			0.9, c, 0.0, 22.0, game.WIND * 0.7)
	game.world.add_child(puff)


## A puddle spreading from a holed trough over a few seconds.
func _leak(at: Vector2, r: float) -> void:
	var wet := Color(0.13, 0.15, 0.18, 0.42)
	for i in 5:
		var tw := game.create_tween()
		tw.tween_interval(i * 1.2)
		tw.tween_callback(func(): game.decals.add(at + Vector2(randf_range(-8, 8), i * 2.5), r * (0.5 + 0.2 * i), wet))


func _blast_fx(at: Vector2, big := 1.0, dice: RandomNumberGenerator = null) -> void:
	var puff := Puff.new()
	puff.position = at
	puff.add(Vector2(0, -6), Vector2.ZERO, 0.12, 20.0, Color(1.0, 0.95, 0.72, 1.0), -60.0)   # the flash
	for i in int(16 * big):   # the fireball
		var v := Vector2.from_angle(_fx_r(dice, 0.0, 1.0) * TAU) * _fx_r(dice, 50, 150) * big
		puff.add(Vector2(_fx_r(dice, -4, 4), -_fx_r(dice, 2, 10)), Vector2(v.x, v.y * 0.5 - _fx_r(dice, 30, 90)),
			_fx_r(dice, 0.2, 0.45), _fx_r(dice, 3.0, 6.0), Color(1.0, _fx_r(dice, 0.5, 0.8), 0.18, 0.95), -9.0)
	for i in int(34 * big):   # dirt and splinters thrown up
		puff.add(Vector2(_fx_r(dice, -6, 6), -2), Vector2(_fx_r(dice, -130, 130), -_fx_r(dice, 80, 240)) * big,
			_fx_r(dice, 0.8, 1.5), _fx_r(dice, 0.8, 1.6), _fx_pick(dice, [Color(0.42, 0.31, 0.21), Color(0.3, 0.22, 0.15),
			Color(0.62, 0.48, 0.32)]), 0.0, 320.0)
	for i in int(30 * big):   # a grimy cloud that hangs and drifts
		var v := Vector2.from_angle(_fx_r(dice, 0.0, 1.0) * TAU) * _fx_r(dice, 15, 70) * big
		var shade := _fx_r(dice, 0.36, 0.56)
		puff.smoke(Vector2(_fx_r(dice, -12, 12), -_fx_r(dice, 2, 18)), Vector2(v.x, v.y * 0.5 - _fx_r(dice, 5, 30)),
			_fx_r(dice, 3.0, 5.5), _fx_r(dice, 2.5, 4.5), Color(shade, shade * 0.93, shade * 0.86, 0.4),
			_fx_r(dice, 1.5, 3.0), game.WIND + Vector2(_fx_r(dice, -3, 3), _fx_r(dice, -4, 0)))
	for i in 18:   # the dust ring rolling out along the street
		var a := TAU * i / 18.0
		puff.smoke(Vector2(cos(a), sin(a) * 0.5) * 6.0, Vector2(cos(a), sin(a) * 0.5) * _fx_r(dice, 90, 130) * big,
			_fx_r(dice, 1.5, 2.6), _fx_r(dice, 3.0, 5.0), Color(0.78, 0.65, 0.48, 0.45), 4.0, game.WIND * 0.5)
	game.world.add_child(puff)
	game.decals.add(at, 24.0 * big, Color(0.1, 0.08, 0.06, 0.5))   # scorched earth
	game.decals.add(at, 13.0 * big, Color(0.06, 0.05, 0.04, 0.65))
	for i in int(7 * big):
		game.decals.add(at + Vector2.from_angle(_fx_r(dice, 0.0, 1.0) * TAU) * _fx_r(dice, 14, 30) * big * Vector2(1, 0.5), _fx_r(dice, 2, 4),
			Color(0.08, 0.06, 0.05, 0.5))


## A blast's dice: its own, for one a test replays (the bridge), or the global ones.
func _fx_r(dice: RandomNumberGenerator, lo: float, hi: float) -> float:
	return dice.randf_range(lo, hi) if dice else randf_range(lo, hi)


func _fx_pick(dice: RandomNumberGenerator, from: Array) -> Variant:
	return from[dice.randi() % from.size()] if dice else from.pick_random()
