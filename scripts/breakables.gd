class_name Breakables
extends RefCounted
## What a fight breaks: cover that wears away under fire (crates, wagons, the kegs that
## go up instead), and the things that are no cover at all: panes, lanterns, bottles,
## chairs, clay jars, signs, washing, a coop of hens. Every hit is a look further gone,
## with the noise and the bits to show it, and holes stay in the walls. Who puts it all
## right again afterwards is Tidying's.

# Cover that wears: crates, barrels, coffins, troughs and wagons take the rounds that
# hit them, look shot up past half, and fall to a heap of boards (no longer cover,
# nor in anyone's way). A damaged trough leaks. Toughness decides which rounds go
# straight through (a Winchester through a crate, a Sharps through a barrel too).
const PROP_HP := {"crate": 9, "coffin": 8, "barrel": 12, "trough": 21, "wagon": 33, "wagon_over": 33, "covered_wagon": 33, "nest_x": 120, "nest_y": 120, "crate_stack": 16,
	"upturned_n": 7, "upturned_s": 7, "upturned_e": 7, "upturned_w": 7, "keg": 1, "dyn_crate": 1}
const PROP_TOUGH := {"crate": 1, "coffin": 1, "barrel": 2, "trough": 3, "wagon": 3, "wagon_over": 3, "covered_wagon": 3, "nest_x": 3, "nest_y": 3, "crate_stack": 2,
	"upturned_n": 1, "upturned_s": 1, "upturned_e": 1, "upturned_w": 1, "keg": 9, "dyn_crate": 9}
# Props that go up when hit (see Charge): anyone's round, or a blast close by.
const EXPLOSIVE := ["keg", "dyn_crate"]
# Things gunfire breaks that are no cover at all: window panes, porch lanterns,
# tables of bottles, chairs, clay jars. Each hit moves one a look further gone.
const FRAGILE_R := {"olla": 5.0, "chair": 5.0, "table": 7.0, "lantern": 4.0, "coop": 9.0, "hencrate": 6.0,
	"sign": 7.0, "laundry": 6.0}
# Hanging signs swing when hit (a damped pendulum, a baked frame per angle); the
# third round parts a chain. Washing flaps; the first round holes it, the third
# tears it off the line.
const SIGN_REST := 3          # (frames: 7 angles of swing, then hanging askew)
const SIGN_STEP := 0.17       # rad between swing frames
const SIGN_K := 12.0          # pull back to the vertical (a swing of about two seconds)
const SIGN_DAMP := 1.4
const SIGN_KICK := 3.2        # rad/s a round sets it going
const SIGN_HITS := 3
const LAUNDRY_HITS := 3
const HENS_IN := {"coop": 4, "hencrate": 3}   # shut in, till a round lets them out
const HENS_OUT := 2                           # pecking about each coop from the start

var game: Node
static var wind_rng := RandomNumberGenerator.new()   # (the breeze in the washing: the town's dice stay as seeded)
var props: Array[Dictionary] = []   # {kind, sprite, body, g, fp, hp, state, cells, covers}
var fragile: Array[Dictionary] = []   # {kind, at, state, last, sprite, body, (glass: a, b, z, shutter)}
var swinging: Array[Dictionary] = []   # signs on the move
var laundry: Array[Dictionary] = []
var hens: Array[Chicken] = []


func _init(g: Node) -> void:
	game = g


func prop_centre(prop: Dictionary) -> Vector2:
	return Iso.to_screen(prop["g"] + prop["fp"] * 0.5)


## A round strikes a prop: it takes the damage, and its look changes as it goes.
## Returns true if the round carries on through (thin enough for the gun).
func hit_prop(prop: Dictionary, dmg: int, pierce: int, at: Vector2, by: Actor = null) -> bool:
	if prop["state"] >= 2:
		return true
	if prop["kind"] in EXPLOSIVE:   # not wear: one round and it's going up
		game.sfx("wood_hit", at, -6.0, 0.15)
		game.arm(prop, by)
		return false
	prop["hp"] -= dmg
	game.sfx("wood_hit", at, -6.0, 0.15)
	var full: int = PROP_HP[prop["kind"]]
	if prop["hp"] <= 0:
		_prop_state(prop, 2)
		return true
	if prop["state"] == 0 and prop["hp"] <= full * 0.55:
		_prop_state(prop, 1)
	return pierce >= PROP_TOUGH[prop["kind"]]


## `quiet`: as the level's laid out, so no sound and nothing counted.
func _prop_state(prop: Dictionary, n: int, quiet := false) -> void:
	prop["state"] = n
	var m: Dictionary = game.meta["objects"][prop["kind"]]
	var st: Dictionary = m["states"][n - 1]
	var spr: Sprite2D = prop["sprite"]
	var base: Vector2 = (Iso.to_screen(prop["g"]) - spr.position) / game.tex_scale
	spr.texture = game.tex(st["file"])
	spr.offset = (base - Vector2(st["anchor"][0], st["anchor"][1])).round()
	var c := prop_centre(prop)
	game.tidying._scar(c, prop)
	if prop["kind"] == "trough":
		game.effects._leak(c + Vector2(0, 10), 14.0 if n == 1 else 24.0)   # the water's getting out, into the street
	if n == 2:
		# down to a heap of boards: no cover, nothing in anyone's way
		if not quiet:
			game.sfx("wood_break", c, -2.0, 0.1)
		if prop["body"]:
			prop["body"].queue_free()
			prop["body"] = null
		game._unblock_cells(prop["cells"])
		for p in prop["covers"]:
			game.cover_points.erase(p)
		spr.z_index = -1   # it lies flat now: people walk over it
		if not quiet:
			game.stats["cover wrecked"] = game.stats.get("cover wrecked", 0) + 1
	elif not quiet:
		game.stats["cover damaged"] = game.stats.get("cover damaged", 0) + 1


## The cover the stranger's crouched behind, for a bandit to put rounds into: still
## standing, right by where he was last seen, and in view and reach of this man,
## with no more than two at it already.
func cover_to_break(e: Enemy, near: Vector2) -> Dictionary:
	for prop in props:
		if prop["state"] >= 2 or prop_centre(prop).distance_to(near) > Enemy.BREAK_NEAR:
			continue
		var c := prop_centre(prop)
		if e.global_position.distance_to(c) > e.weapon.d["range"] * 0.8 or not game.line_of_sight(e.global_position, c, false):
			continue
		var n := 0
		for o: Enemy in game.enemies:
			n += 1 if o != e and o.alive and o.suppress_t > 0.0 and o.breaking == prop else 0
		if n < 2:
			return prop
	return {}


## A building's breakable fixtures: its glazed panes (drawn under its shutters,
## shown once shot out) and the lantern hung out front.
func _add_fixtures(m: Dictionary, spr: Sprite2D, corner: Vector2, made: Array[Shutter]) -> void:
	for gl in m.get("glass", []):
		var ov := _overlay(m, gl, spr)
		ov.visible = false   # (drawn over the shutters' frames: they hide it as they close)
		var item := _add_fragile("glass", Vector2.ZERO, ov, 1, 0.0)
		item["a"] = Iso.to_screen(corner + Vector2(gl["span"][0][0], gl["span"][0][1]))
		item["b"] = Iso.to_screen(corner + Vector2(gl["span"][1][0], gl["span"][1][1]))
		item["at"] = (item["a"] + item["b"]) * 0.5
		item["z"] = Vector2(gl["z"][0], gl["z"][1]) * Actor.PZ
		item["shutter"] = made[int(gl["shutter"])] if int(gl["shutter"]) < made.size() else null
		if item["shutter"]:
			item["shutter"].glass = ov
	for la in m.get("lanterns", []):
		var ov := _overlay(m, la, spr)
		_add_fragile("lantern", Iso.to_screen(corner + Vector2(la["at"][0], la["at"][1])), ov, 1, FRAGILE_R["lantern"])
	for sg in m.get("signs", []):
		var ov := _overlay(m, sg, spr)
		ov.frame = SIGN_REST
		var item := _add_fragile("sign", Iso.to_screen(corner + Vector2(sg["at"][0], sg["at"][1])), ov, 1, FRAGILE_R["sign"])
		item.merge({"swing": 0.0, "spin": 0.0, "hits": 0, "frame0": SIGN_REST, "look0": [ov.texture, ov.offset]})
	for la in m.get("laundry", []):
		var ov := _overlay(m, la, spr)
		var item := _add_fragile("laundry", Iso.to_screen(corner + Vector2(la["at"][0], la["at"][1])), ov, 2, FRAGILE_R["laundry"])
		item.merge({"hits": 0, "flap_t": 0.0, "frame0": 0, "look0": [ov.texture, ov.offset], "cloth": la["kind"]})
		laundry.append(item)


func _overlay(m: Dictionary, o: Dictionary, building: Sprite2D) -> Sprite2D:
	var ov := Sprite2D.new()
	ov.texture = game.tex(o["file"])
	ov.centered = false
	ov.hframes = int(o["frames"])
	ov.offset = building.offset + Vector2(m["anchor"][0] - o["anchor"][0], m["anchor"][1] - o["anchor"][1])
	building.add_child(ov)
	LongSprite.seat(building, ov, LongSprite.FIXTURES)
	return ov


func _add_fragile(kind: String, at: Vector2, spr: Sprite2D, last: int, radius: float) -> Dictionary:
	var item := {"kind": kind, "at": at, "state": 0, "last": last, "sprite": spr, "body": null}
	if radius > 0.0:
		_fragile_body(item, radius)
	fragile.append(item)
	return item


func _fragile_body(item: Dictionary, radius: float) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = Iso.LAYER_FRAGILE
	body.collision_mask = 0
	body.position = item["at"]
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius
	cs.shape = c
	body.add_child(cs)
	body.set_meta("fragile", item)
	game.statics.add_child(body)
	item["body"] = body


## A round strikes a wall: if that's a pane of glass at the height it flew (and
## the shutters aren't shut over it), the pane goes. True if the window took it.
func glass_hit(at: Vector2, height: float) -> bool:
	for item in fragile:
		if item["kind"] != "glass" or item["state"] > 0:
			continue
		var z: Vector2 = item["z"]
		if height < z.x - 3.0 or height > z.y + 3.0:
			continue
		if Geometry2D.get_closest_point_to_segment(at, item["a"], item["b"]).distance_to(at) > 6.0:
			continue
		var sh = item["shutter"]
		if sh != null and sh.shut:
			return true   # the shutters take it
		hit_fragile(item, at, height)
		return true
	return false


## A round into a building's wall leaves a hole in it for good, on the faces you can
## see (one turned away would never show it). False if it left none.
func wall_hole(col: Object, at: Vector2, height: float, normal: Vector2) -> bool:
	if not col.has_meta("building") or normal.y <= 0.05:
		return false
	var spr: Sprite2D = col.get_meta("building")
	var p := at - Vector2(0, height * 0.7) - spr.position
	var called := "Holes"
	var y := 0.0   # (a long building's are kept a strip at a time)
	if spr.has_meta("strips"):
		var i := LongSprite.strip_at(spr, p.x / game.tex_scale)
		called += str(i)
		y = LongSprite.strips(spr)[i]["y"] * game.tex_scale + LongSprite.HOLES
	var holes: Holes = spr.get_node_or_null(called)
	if holes == null:
		holes = Holes.new()
		holes.name = called
		holes.position.y = y / game.tex_scale
		holes.scale = Vector2.ONE / game.tex_scale
		if col.get_meta("paint") == "adobe":
			holes.rim = Color(0.92, 0.84, 0.7, 0.45)   # chipped plaster
		spr.add_child(holes)
		spr.move_child(holes, 0)   # (under its shutters, panes, lanterns and signs)
	holes.add(p - Vector2(0, y))
	return true


## Hit: one look further gone, with the glass, crockery or splinters to show it.
func hit_fragile(item: Dictionary, at: Vector2, height := -1.0) -> void:
	if item["state"] >= item["last"]:
		return
	if item["kind"] == "sign":
		_hit_sign(item, at)
		return
	if item["kind"] == "laundry":
		_hit_laundry(item, at)
		return
	item["state"] += 1
	var n: int = item["state"]
	var kind: String = item["kind"]
	var spr: Sprite2D = item["sprite"]
	match kind:
		"glass":
			spr.set_meta("broken", true)
			spr.visible = item["shutter"] == null or item["shutter"].frame <= 1
		"lantern":
			spr.frame = 1
		_:
			var st: Dictionary = game.meta["objects"][kind]["states"][n - 1]
			var base: Vector2 = (Iso.to_screen(item["g"]) - spr.position) / game.tex_scale
			spr.texture = game.tex(st["file"])
			spr.offset = (base - Vector2(st["anchor"][0], st["anchor"][1])).round()
	var h: float = height if height >= 0.0 else {"glass": 24.0, "lantern": 36.0, "table": 13.0, "chair": 8.0,
		"olla": 6.0, "coop": 10.0, "hencrate": 7.0}[kind]
	var ground: Vector2 = item["at"] + (Vector2(0, 4) if kind == "glass" else Vector2.ZERO)   # (glass: onto the porch)
	match kind:
		"glass", "lantern":
			game.effects._shards(ground, h, Color(0.82, 0.9, 0.96), 12)
			game.sfx("glass", at, -4.0, 0.12)
		"table":
			if n == 1:
				game.effects._shards(ground, h, Color(0.5, 0.7, 0.5), 10)   # the bottles
				game.sfx("glass", at, -4.0, 0.12)
				game.decals.add(ground + Vector2(4, 2), 4.0, Color(0.24, 0.14, 0.08, 0.4))   # whisky in the dirt
			else:
				game.impact(ground, h, Vector2.RIGHT.rotated(randf() * TAU), true, false)
				game.sfx("wood_break", at, -6.0, 0.1)
		"chair":
			game.impact(ground, h, Vector2.RIGHT.rotated(randf() * TAU), true, false)
			game.sfx("wood_break" if n == item["last"] else "wood_hit", at, -6.0, 0.12)
		"coop", "hencrate":
			game.impact(ground, h, Vector2.RIGHT.rotated(randf() * TAU), true, false)
			game.sfx("wood_break" if n == item["last"] else "wood_hit", at, -6.0, 0.12)
			game.feathers(ground, 10)
			if item.get("hens", 0) > 0:
				# out they burst, every which way, squawking
				game.sfx("squawk", ground, -4.0, 0.1)
				for i in item["hens"]:
					_add_hen(ground, 8.0).scare(at)
				game.stats["hens loose"] = game.stats.get("hens loose", 0) + item["hens"]
				item["hens"] = 0
		"olla":
			game.effects._shards(ground, h, Color(0.69, 0.38, 0.24), 12)
			game.sfx("crock", at, -4.0, 0.12)
			game.decals.add(ground + Vector2(0, 2), 7.0, Color(0.16, 0.12, 0.1, 0.35))   # the water in it
	if n >= item["last"] and item["body"]:
		item["body"].queue_free()
		item["body"] = null
	game.stats["broken"] = game.stats.get("broken", 0) + 1
	game.tidying._scar(item["at"], item)


## A round through a hanging sign: it swings away from the shot, splinters flying;
## the third parts a chain and leaves it hanging from one corner.
func _hit_sign(item: Dictionary, at: Vector2) -> void:
	item["hits"] += 1
	var from: float = Iso.to_grid(at).y - Iso.to_grid(item["at"]).y   # (which side the round came in)
	item["spin"] += SIGN_KICK * (-1.0 if from > 0.0 else 1.0)
	if not item in swinging:
		swinging.append(item)
	game.impact(item["at"], 34.0, Vector2.RIGHT.rotated(randf() * TAU), true, false)
	if item["hits"] < SIGN_HITS:
		game.sfx("wood_hit", at, -6.0, 0.12)
		return
	item["state"] = 1
	item["sprite"].frame = SIGN_REST + 4   # (askew)
	swinging.erase(item)
	game.sfx("wood_break", at, -6.0, 0.1)
	_broken(item)


## A round through the washing: it jerks and flaps, holed; the third tears it off
## the line into the dirt.
func _hit_laundry(item: Dictionary, at: Vector2) -> void:
	item["hits"] += 1
	item["flap_t"] = 1.4
	game.sfx("tear", at, -10.0, 0.15)
	var puff := Puff.new()   # a wisp of lint
	puff.position = item["at"]
	for i in 4:
		puff.add(Vector2(0, -26), Vector2.RIGHT.rotated(randf() * TAU) * randf_range(10, 30), randf_range(0.4, 0.8),
			0.8, Color(0.93, 0.91, 0.86, 0.9), 0.0, 40.0)
	game.world.add_child(puff)
	if item["state"] == 0:
		item["state"] = 1
	if item["hits"] >= LAUNDRY_HITS:
		item["state"] = 2
		item["flap_t"] = 0.0
		item["sprite"].frame = 6
		_broken(item)


## Gone as far as it goes: no more to hit, and on the mayor's list.
func _broken(item: Dictionary) -> void:
	if item["body"]:
		item["body"].queue_free()
		item["body"] = null
	game.stats["broken"] = game.stats.get("broken", 0) + 1
	game.tidying._scar(item["at"], item)


## Signs swinging back to rest, washing flapping (shot, or now and then in the breeze).
func _sway(delta: float) -> void:
	for i in range(swinging.size() - 1, -1, -1):
		var it: Dictionary = swinging[i]
		it["spin"] += (-SIGN_K * it["swing"] - SIGN_DAMP * it["spin"]) * delta
		it["swing"] = clampf(it["swing"] + it["spin"] * delta, -SIGN_STEP * 3.4, SIGN_STEP * 3.4)
		it["sprite"].frame = SIGN_REST + clampi(roundi(it["swing"] / SIGN_STEP), -3, 3)
		if absf(it["swing"]) < SIGN_STEP * 0.5 and absf(it["spin"]) < 0.25:   # (back on its rest frame)
			it["swing"] = 0.0
			it["sprite"].frame = SIGN_REST
			swinging.remove_at(i)
	for it in laundry:
		if it["state"] >= 2:
			continue
		var base: int = it["state"] * 3
		if it["flap_t"] <= 0.0 and wind_rng.randf() < delta * 0.06:
			it["flap_t"] = wind_rng.randf_range(0.8, 1.6) * -1.0   # (a gust: negative, a lazier flap)
		var t: float = it["flap_t"]
		if t > 0.0:
			it["flap_t"] = maxf(0.0, t - delta)
			it["sprite"].frame = base + 1 + int(t * 9.0) % 2
		elif t < 0.0:
			it["flap_t"] = minf(0.0, t + delta)
			it["sprite"].frame = base + 1 + int(-t * 3.0) % 2
		else:
			it["sprite"].frame = base


## A hen near `at` (her own dice: the town's stay as seeded).
func _add_hen(at: Vector2, spread: float) -> Chicken:
	var p := at
	for i in 24:   # (wider and wider: a crate on a porch has the boards round it)
		var q := at + Vector2.from_angle(Chicken.rng.randf() * TAU) * Chicken.rng.randf_range(4.0, spread + i * 3.0)
		if game.is_free(q):
			p = q
			break
	var h := Chicken.new()
	game.world.add_child(h)
	h.setup(game, p)
	hens.append(h)
	return h
