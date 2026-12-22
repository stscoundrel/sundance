class_name Bridge
extends Node2D
## Puente de Plata's job (the map's "bridge"; the river's "fall" is the span that goes):
## the company's bridge, brought down with the company's own powder. The crate stands
## by the powder hut at their bridgehead (see Powder); the stranger carries it down
## into the ford and sets it at the middle pier, where the miners have run a wire
## to it under the deck, out of the water and up the bank into the rocks on their
## side, to a blasting machine they'd dug in there: the wire's on the ground to
## follow. Back across, in the rocks, E on the plunger, and the middle of the bridge
## goes up: whoever's on the span goes into the river with it, the stubs either side
## burn a while on their piers, and from then on the ford's the only way over.
## That's what the miners paid for; he's done once he's back among their tents
## (the map's "camp"), with or without the man at the pole (see Captive: his count
## starts at the bang). The powder shot, set or lying, goes up all the same: at the
## pier it does the plunger's work; anywhere else the job goes up with it.

static var rng := RandomNumberGenerator.new()   # (the flames and the splinters: only looks, but its own dice)

const REACH := 22.0         # px from the plunger: near enough to work it
const PUSH := 0.4           # s from the handle going down to the bang
const R := 210.0            # px the blast reaches: the biggest bang there's been
const CORE := 80.0          # and nobody lives through it this near
const BURN := 70.0          # s the stubs burn on their piers
const STUB_R := 95.0        # px each burning stub lights
const FLAME_EVERY := 0.09   # s between a stub's flames
# The splinters: planks, spikes and bolts and the pier's stones flung out all round, a
# shotgun's spread in every direction and far past the blast, thinning as they go.
const SPLINTERS := 72
const SPLINTER_SPEED := Vector2(520.0, 760.0)   # px/s
const SPLINTER_RANGE := Vector2(240.0, 440.0)   # px each flies before it drops
const SPLINTER_HEAVY := 0.25   # of them a bolt or a stone: 2, not 1

var game: Node
var powder: Powder
var pier := Vector2.ZERO     # the middle pier's foot, in the ford: where the charge goes
var at := Vector2.ZERO       # the plunger
var wire: Array[Vector2] = []   # the miners' wire, from the plunger to the pier (screen)
var span := Vector2.ZERO     # the deck's span that goes (x, tiles)
var camp := Rect2()          # the miners' tents (tiles): back here, and he's done
var stubs: Array[Vector2] = []   # the deck's broken ends, burning
# "" (the powder at the hut, or in his arms), "set" (at the pier, wired), "pushed",
# "down" (the bridge is gone), "lost" (the powder went up somewhere else)
var state := ""
var pushed_at := 0.0
var down_at := INF
var by: Actor = null
var spr: Sprite2D            # the plunger
var ground: Node2D           # the wire, under everyone
var patch: Sprite2D          # the river where the span was: the ground baked again without it
var _flame_t := 0.0
var _told := false


func setup(g: Node, d: Dictionary) -> void:
	game = g
	name = "Bridge"
	pier = Iso.to_screen(Vector2(d["pier"][0], d["pier"][1]))
	at = Iso.to_screen(Vector2(d["plunger"][0], d["plunger"][1]))
	position = at
	for q in d["wire"]:
		wire.append(Iso.to_screen(Vector2(q[0], q[1])))
	assert(g.level.has("river") and g.level["river"].has("fall"), "a bridge to blow needs the river's \"fall\": the span that goes")
	var f: Array = g.level["river"]["fall"]
	span = Vector2(f[0], f[1])
	var by_y: Vector2 = Vector2(g.level["river"]["bridge"][0], g.level["river"]["bridge"][1])
	for x in [span.x, span.y]:
		stubs.append(Iso.to_screen(Vector2(x, (by_y.x + by_y.y) * 0.5)))
	camp = Rect2(d["camp"][0], d["camp"][1], d["camp"][2] - d["camp"][0], d["camp"][3] - d["camp"][1])
	spr = Sprite2D.new()
	spr.centered = false
	spr.scale = Vector2.ONE * g.tex_scale
	add_child(spr)
	_show(0)
	ground = Node2D.new()
	ground.z_as_relative = false
	ground.z_index = -9   # on the ground: over the view cones, under everyone
	ground.top_level = true
	ground.draw.connect(_draw_ground)
	add_child(ground)
	powder = Powder.new()
	g.world.add_child(powder)
	powder.setup_powder(g, self, Vector2(d["powder"][0], d["powder"][1]), pier)
	g.strongbox = powder   # (carried as the gold is: see Player)
	var key: String = g.level.get("ground", "ground") + "_fallen"
	if g.meta.has(key):
		var pm: Dictionary = g.meta[key]
		patch = Sprite2D.new()
		patch.texture = g.tex(pm["file"])
		patch.centered = false
		patch.position = Vector2(pm["origin"][0], pm["origin"][1])
		patch.scale = Vector2.ONE * g.tex_scale
		patch.z_index = -19   # (over the town's ground, under the blood and the soot)
		patch.visible = false
		g.add_child(patch)


func _show(i: int) -> void:
	var f: Dictionary = game.meta["plunger"][i]
	spr.texture = game.tex(f["file"])
	spr.offset = -Vector2(f["anchor"][0], f["anchor"][1])


func is_down() -> bool:
	return state == "down"


## Where the stranger's wanted next, for the HUD's arrows.
func marks() -> Array:
	match state:
		"":
			if powder.holder == game.player:
				return [[pier, "THE MIDDLE PIER"]]
			return [[powder.global_position, "THE POWDER"]]
		"set":
			return [[at, "THE PLUNGER"]]
		"down":
			return [[Iso.to_screen(camp.get_center()), "THE MINERS' CAMP"]]
	return []


## The line under the count: [text, urgent], or [].
func status() -> Array:
	match state:
		"":
			if powder.lit:
				return ["THE POWDER'S BURNING!", true]
			if powder.holder == game.player:
				return ["CARRY THE POWDER TO THE MIDDLE PIER, IN THE FORD", true]
			if powder.at_home():
				return ["THE POWDER: ROUND THE SIDE OF THEIR HUT, BY THE RIVER", false]
			return ["THE POWDER: WHERE YOU LEFT IT", false]
		"set", "pushed":
			return ["THE CHARGE IS SET  -  THE PLUNGER'S IN THE ROCKS ON THE MINERS' SIDE", true]
		"down":
			return ["THE BRIDGE IS DOWN  -  GET BACK TO THE MINERS' CAMP", true]
	return []


## The end card.
func line() -> String:
	return "the bridge: blown   -   " if state == "down" else ""


func can_push(p: Vector2) -> bool:
	return state == "set" and p.distance_to(at) < REACH


## The handle goes down: a moment, and the bang.
func push(who: Actor) -> void:
	if state != "set":
		return
	state = "pushed"
	by = who
	pushed_at = game.clock
	_show(1)
	game.sfx("cock", at, -2.0, 0.02, rng)
	game.stats["plunger"] = game.clock


## Powder: wedged in at the pier and wired.
func powder_set(_who: Actor) -> void:
	state = "set"
	game.hud.banner("The charge is set. Get back across to the plunger in the rocks.")
	ground.queue_redraw()


## Powder: it's gone up (shot, or a blast caught it). At the pier the bridge goes with
## it; anywhere else the job's gone up instead.
func powder_up(where: Vector2, who: Actor, placed: bool) -> void:
	if state in ["down", "lost"]:
		return
	if placed:
		_blow(who)
		return
	state = "lost"
	game.blast(where, who, Charge.KINDS["dyn_crate"]["r"], Charge.KINDS["dyn_crate"]["core"])
	game.stats["powder lost"] = game.clock
	if game.state == "play":
		game.end_level(false, "THE POWDER'S GONE UP", "and the bridge still stands.   " + game.endings._tally().trim_suffix("   -   "))


## A blast near the crate lying out catches it too.
func blasted(where: Vector2, r: float, who: Actor) -> void:
	if state == "" and powder.holder == null and not powder.lit and not powder.away \
			and powder.global_position.distance_to(where) < r:
		powder.shot(who, rng.randf_range(game.CHAIN.x, game.CHAIN.y))


func _physics_process(delta: float) -> void:
	if not _told and game.state == "play":
		_told = true
		game.hud.banner("The company's powder is round the river side of their hut, past the bridge. Set it on the middle pier, from the ford.")
	match state:
		"pushed":
			if game.clock - pushed_at >= PUSH:
				_blow(by)
		"down":
			if game.clock - down_at < BURN:
				_burn(delta)
			if game.state == "play" and game.player.alive and not game.player.down \
					and camp.has_point(Iso.to_grid(game.player.global_position)):
				game.stats["back at the camp"] = game.clock
				game.end_level(true, "THE BRIDGE IS DOWN")


## The bang, and the middle of the bridge into the river.
func _blow(who: Actor) -> void:
	if state == "down":
		return
	state = "down"
	down_at = game.clock
	by = who
	game.stats["bridge"] = game.clock
	powder.sprite.visible = false
	powder.away = true
	for c in game.charges.duplicate():   # (the crate's own fuse, if it was shot: this is its bang)
		if c.prop.get("powder") == powder:
			game.charges.erase(c)
			c.queue_free()
	var mid := (stubs[0] + stubs[1]) * 0.5
	game.blast(pier, who, R, CORE)
	for s in stubs:   # (fire and splinters all along the span)
		game.effects._blast_fx(s.lerp(mid, 0.4), 1.1, rng)
	game.effects._blast_fx(mid + Vector2(0, -4), 1.6, rng)
	game.sfx("boom", mid, 6.0, 0.05, rng)
	game.add_shake(14.0)
	game.make_noise(mid, 2000.0, "blast", who)
	_splinters(mid, who)
	var gone := 0
	var hurt: Array = [game.player]
	hurt.append_array(game.enemies)
	hurt.append_array(game.civilians)
	for a in hurt:   # whoever was on it goes into the river with it
		if a.visible and game.river.on_span(a.global_position, span.x, span.y):
			if a.alive:
				a.blasted = true
				a.take_hit(99, Vector2(0, 1), who)
				a.blasted = false
			if a != game.player:
				a.visible = false   # (taken downstream)
				gone += 1
	game.stats["into the river"] = gone
	var rail: Dictionary = game.placed_near("fence_x", Vector2((span.x + span.y) * 0.5 - 2.0, game.river.bridge.y - 0.25), 1.5)
	if not rail.is_empty():
		game.lift_object(rail)
	game.river.fall(span.x, span.y)
	if patch:
		patch.visible = true
	if game.night:
		for s in stubs:
			game.night._add({"kind": "flash", "at": s, "r": STUB_R, "k": 0.85, "until": game.clock + BURN, "tint": Night.FIRE})
	_reroute()
	_to_the_wreck()
	if game.turnout:
		game.turnout.trouble(pier, "bridge")
	if game.state == "play" and game.player.alive:
		game.hud.banner("The bridge is down! Get back to the miners' camp.")
	ground.queue_redraw()


## Splinters out from the span all round, like a shotgun fired every way at once: they
## hit whoever's in their path, and a wall or a wagon stops them. Whoever set it off is
## the one they're from (the stranger at the plunger is well clear of the span, down
## among his rocks, and they pass him by).
func _splinters(from: Vector2, who: Actor) -> void:
	if who == null:
		return
	for i in SPLINTERS:
		var dir := Vector2.from_angle(TAU * (i + rng.randf()) / SPLINTERS)
		var b := Bullet.new()
		b.setup(game, from + dir * Vector2(12.0, 6.0), dir * rng.randf_range(SPLINTER_SPEED.x, SPLINTER_SPEED.y),
			rng.randf_range(SPLINTER_RANGE.x, SPLINTER_RANGE.y), 2 if rng.randf() < SPLINTER_HEAVY else 1, who,
			rng.randf_range(4.0, 14.0), true)
		b.own_cover = 0.0
		b.any_side = true   # (whoever set it off, they find his own men as soon as anyone)
		game.world.add_child(b)
	game.stats["splinters"] = SPLINTERS


## A man posted to watch another way over (a placement's "wreck": the south ford's)
## walks up to look at what's left of the bridge, and keeps his watch there after:
## his ford's left open.
func _to_the_wreck() -> void:
	for e: Enemy in game.enemies:
		if not e.alive or not e.tdata.has("wreck"):
			continue
		var w: Array = e.tdata["wreck"]   # (the south ford's man: up the bank to see it, and he stays)
		e.home = Iso.to_screen(Vector2(w[0], w[1]))
		e.home_facing = Vector2.from_angle(deg_to_rad(float(w[2])))
		if e.st in [Enemy.St.GUARD, Enemy.St.PATROL, Enemy.St.RETURN]:
			e.st = Enemy.St.RETURN
			e.path_to(e.home)
		game.stats["to the wreck"] = game.stats.get("to the wreck", 0) + 1


## Rounds that took a man over the span now stop at his side of the river, and the
## detective's crossings are done with.
func _reroute() -> void:
	var mid := (span.x + span.y) * 0.5
	for e: Enemy in game.enemies:
		e.detour = PackedVector2Array()
		e.detour_i = -1
		if e.patrol.size() < 2:
			continue
		var crosses := false
		for i in e.patrol.size():
			var a := Iso.to_grid(e.patrol[i])
			var b := Iso.to_grid(e.patrol[(i + 1) % e.patrol.size()])
			if (a.x - mid) * (b.x - mid) < 0.0 and minf(a.y, b.y) < game.river.bridge.y + 1.0 \
					and maxf(a.y, b.y) > game.river.bridge.x - 1.0:
				crosses = true
		if not crosses:
			continue
		var west: bool = Iso.to_grid(e.global_position).x < mid
		var keep := PackedVector2Array()
		for p in e.patrol:
			if (Iso.to_grid(p).x < mid) == west:
				keep.append(p)
		e.patrol = keep
		e.patrol_i = 0
		if keep.size() < 2:
			if keep.size() == 1:
				e.home = keep[0]
			e.patrol = PackedVector2Array()
			if e.st == Enemy.St.PATROL:   # (nothing left to walk: he stands his side of it)
				e.st = Enemy.St.GUARD
				e.path = PackedVector2Array()
				e.path_i = 0


## The stubs burning on their piers: flames off the broken planks, black smoke.
func _burn(delta: float) -> void:
	_flame_t -= delta
	if _flame_t > 0.0:
		return
	_flame_t = FLAME_EVERY
	var left: float = 1.0 - (game.clock - down_at) / BURN
	for s in stubs:
		var puff := Puff.new()
		puff.position = s
		for i in 2:
			puff.add(Vector2(rng.randf_range(-12, 12), rng.randf_range(-4, 4)), Vector2(rng.randf_range(-8, 8), -rng.randf_range(25, 55)),
				rng.randf_range(0.25, 0.5) * (0.4 + 0.6 * left), rng.randf_range(2.0, 3.5), Color(1.0, rng.randf_range(0.45, 0.75), 0.15, 0.9), -3.0)
		if rng.randf() < 0.5:
			puff.smoke(Vector2(rng.randf_range(-8, 8), -6), Vector2(rng.randf_range(-6, 6), -rng.randf_range(25, 45)),
				rng.randf_range(1.5, 2.5), rng.randf_range(3.0, 4.5), Color(0.2, 0.18, 0.16, 0.45), 4.0, game.WIND)
		game.world.add_child(puff)


## The miners' wire: out of the rocks from the plunger, down the bank, along under
## the deck's edge in the ford to the middle pier; a coil of it left there till he
## makes it fast to the charge. Gone with the bridge.
func _draw_ground() -> void:
	if state == "down" or state == "lost":
		return
	var col := Color(0.16, 0.12, 0.09, 0.6)
	for i in wire.size() - 1:
		_dashes(wire[i], wire[i + 1], col)
	if state == "":
		ground.draw_set_transform(pier + Vector2(-4, 2), 0.0, Vector2(1.0, 0.5))
		ground.draw_arc(Vector2.ZERO, 4.0, 0.0, TAU, 12, col, 1.0)
		ground.draw_arc(Vector2(1, 0), 3.0, 0.0, TAU, 10, col, 1.0)
		ground.draw_set_transform(Vector2.ZERO)


## A wire on the ground: showing a few px, then under the dirt or the water a while.
func _dashes(a: Vector2, b: Vector2, col: Color) -> void:
	var d := a.distance_to(b)
	var dir := (b - a) / maxf(d, 0.01)
	var s := 0.0
	while s < d:
		ground.draw_line(a + dir * s, a + dir * minf(s + 5.0, d), col, 1.0)
		s += 9.0
