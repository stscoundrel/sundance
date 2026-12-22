class_name Bullet
extends Node2D
## A fast projectile traced along the ground plane and drawn at gun height.
## Low cover stops it, unless the shooter is right behind that cover or the target
## just past it is standing (shooting over a crate). A crate, barrel and the like
## takes the hit (see game.hit_prop), and a round strong enough goes on through.
## Bottles, chairs, lanterns and the like break as it passes (game.hit_fragile), and
## a window it strikes shatters (game.breakables.glass_hit). A Sharps round goes through one
## thin wall (_through), and on through a man into the one behind him.

var game: Node
var vel := Vector2.ZERO
var range_left := 0.0
var damage := 1
var shooter: Actor
var h := 20.0
var pellet := false
var own_cover := 26.0   # px: low cover this near the shooter, it goes over (he's behind it)
var pierce := 0
var any_side := false   # (the bridge's splinters: they hit whoever's there, the shooter's own men too)
var walls := {}   # the most of each kind of wall it gets through, in tiles (its gun's "walls")
var men := 0      # how many men it goes on through (its gun's "men")
# Tiles more of it than that, along the path: a wall as thick, crossed at a slant
# (to about 45 degrees for a tile of mud brick), but never the narrowest house.
const SLANT := 0.4
var travelled := 0.0
var exclude: Array[RID] = []
var scared: Array[Actor] = []


func setup(g: Node, origin: Vector2, v: Vector2, rng: float, dmg: int, sh: Actor, height: float, is_pellet: bool) -> void:
	game = g
	position = origin
	vel = v
	range_left = rng
	damage = dmg
	shooter = sh
	h = height
	pellet = is_pellet
	exclude = [sh.get_rid(), sh.hurtbox.get_rid()]


func _physics_process(delta: float) -> void:
	var step := vel * delta
	var to := position + step
	var mask := Iso.LAYER_WALL | Iso.LAYER_COVER | Iso.LAYER_HURT | Iso.LAYER_FRAGILE
	for i in 5:
		var hit: Dictionary = game.ray(position, to, mask, exclude, true)
		if hit.is_empty():
			break
		var col: CollisionObject2D = hit["collider"]
		var hp: Vector2 = hit["position"]
		if col.has_meta("rope"):
			col.get_meta("rope").rope_shot(shooter)   # (and it's spent: not on into him as he runs)
			queue_free()
			return
		if col.has_meta("powder"):
			if not (shooter is Player):   # (the company's men know what's in it, and fire wide of it)
				exclude.append(col.get_rid())
				continue
			col.get_meta("powder").shot(shooter)   # (the company's dynamite: it catches)
			queue_free()
			return
		if col.has_meta("fragile"):
			game.hit_fragile(col.get_meta("fragile"), hp)
			exclude.append(col.get_rid())   # it breaks; the round flies on
			continue
		if col is Area2D:
			var a: Actor = col.get_meta("actor")
			# bandits don't gun each other down (nor finish their own)
			if a is Civilian and a.bound and shooter.is_player and a.alive:
				if game.hanging:
					game.hanging.rope_shot(shooter)   # (the stranger's round at the man on the gallows: he meant the rope)
					queue_free()
					return
				exclude.append(col.get_rid())   # (and the man at the pole: it goes past him)
				continue
			if (a.alive or (a is Enemy and a.downed)) and not (not any_side and a is Enemy and shooter is Enemy and not game.truce.at_war(a, shooter)):
				a.take_hit(damage, vel.normalized(), shooter)
				if men > 0:   # (the Sharps: on through him, into whoever's behind)
					men -= 1
					damage = maxi(1, damage - 1)
					exclude.append(col.get_rid())
					continue
				queue_free()
				return
			exclude.append(col.get_rid())
			continue
		if col.collision_layer & Iso.LAYER_COVER:
			if hp.distance_to(shooter.global_position) < own_cover or _standing_target_behind(hp) \
					or game.hanging and game.hanging.over_gallows(hp, vel):
				exclude.append(col.get_rid())
				continue
			if col.has_meta("prop"):
				game.impact(hp, h, vel, true, false)
				if game.hit_prop(col.get_meta("prop"), damage, pierce, hp, shooter):
					exclude.append(col.get_rid())   # through the boards, a little spent
					damage = maxi(1, damage - 1)
					continue
				_scare_impact(hp)
				queue_free()
				return
		var holed := false
		if col.collision_layer & Iso.LAYER_WALL and not game.breakables.glass_hit(hp, h):
			holed = game.breakables.wall_hole(col, hp, h, hit["normal"])
		if col.collision_layer & Iso.LAYER_WALL and _through(col, hp):
			game.impact(hp, h, vel, true, not holed)
			continue
		game.impact(hp, h, vel, true, not holed)   # (a lasting hole: no fading one too)
		_scare_impact(hp)
		queue_free()
		return
	if shooter.is_player:
		_scare(position, to)
	_scare_town(position, to)
	travelled += step.length()
	position = to
	if travelled >= range_left:
		# spent: it drops into the dirt
		game.impact(position, h, vel, false)
		_scare_impact(position)
		queue_free()
		return
	queue_redraw()


## A round that goes through walls, at one: how much of it lies along the round's
## path. No more than it gets through of that kind (adobe or wood), and out it
## comes on the far side, a hole there too, a little spent; and that was its one
## wall. A house is too deep, end to end: only its corner can be shot through.
func _through(col: CollisionObject2D, at: Vector2) -> bool:
	var most: float = walls.get(col.get_meta("paint", ""), 0.0)
	if most <= 0.0:
		return false
	var dir := vel.normalized()
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = Iso.LAYER_WALL
	var space := get_world_2d().direct_space_state
	var s := 1.0
	while true:
		q.position = at + dir * s
		if not space.intersect_point(q).any(func(r): return r["rid"] == col.get_rid()):
			break
		if Iso.to_grid(q.position).distance_to(Iso.to_grid(at)) > most + SLANT:
			return false
		s += 1.5
	walls = {}
	exclude.append(col.get_rid())
	damage = maxi(1, damage - 1)
	game.breakables.wall_hole(col, q.position, h, dir)
	game.impact(q.position, h, vel, true, false)
	return true


## Bandits the round cracks past get a fright, unless there's a wall between.
func _scare(a: Vector2, b: Vector2) -> void:
	for e in game.enemies:
		if not e.alive or scared.has(e):
			continue
		var p := Geometry2D.get_closest_point_to_segment(e.global_position, a, b)
		if p.distance_to(e.global_position) < 55.0 and game.line_of_sight(e.global_position, p, false):
			scared.append(e)
			e.near_miss(shooter.global_position)


## Townsfolk dive for it whoever's shooting.
func _scare_town(a: Vector2, b: Vector2) -> void:
	for c in game.civilians:
		if not c.alive or c.gone() or scared.has(c):
			continue
		var p := Geometry2D.get_closest_point_to_segment(c.global_position, a, b)
		if p.distance_to(c.global_position) < 55.0 and game.line_of_sight(c.global_position, p, false):
			scared.append(c)
			c.near_miss(shooter.global_position)


func _scare_impact(p: Vector2) -> void:
	if not shooter.is_player:
		return
	for e in game.enemies:
		# the strike is on the near face of whatever it hit: seen from the shooter's side
		var face := p + (shooter.global_position - p).normalized() * 4.0
		if e.alive and not scared.has(e) and e.global_position.distance_to(p) < 70.0 \
				and game.line_of_sight(e.global_position, face, false):
			e.near_miss(shooter.global_position)


func _standing_target_behind(p: Vector2) -> bool:
	var hit: Dictionary = game.ray(p, p + vel.normalized() * 30.0, Iso.LAYER_HURT, exclude, true)
	if hit.is_empty():
		return false
	var a: Actor = hit["collider"].get_meta("actor")
	return a.alive and not a.crouched


func _draw() -> void:
	var tip := Vector2(0, -h)
	var tail: Vector2 = tip - vel.normalized() * min(travelled + 2.0, 9.0 if not pellet else 4.0)
	draw_line(tail, tip, Color(1.0, 0.93, 0.66, 0.9), 1.0)
	draw_rect(Rect2(tip - Vector2(0.5, 0.5), Vector2(1, 1)), Color(1, 1, 0.9))
