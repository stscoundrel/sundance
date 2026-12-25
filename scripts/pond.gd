class_name Pond
extends Node2D
## Silencio's frozen pond (the map's "ice": [x, y, across, down], ovals in tiles). It'll
## bear a man, or a gang coming in from its camp, but not a stick of dynamite: a blast
## on it opens a hole, black water with the ice standing up in splinters round it, and
## whoever's on that ice goes under and doesn't come up, the stranger like the rest.
## Out as far as the blast reaches the ice is only cracked. It groans under a
## man who sets foot on it, and in a moment it goes, wherever on it he's got to: he has
## to be quick, and lucky, to be over it first. A round only chips it, and it never breaks by itself.
##
## A hole stays open, and men walk round it. Those who saw the ice go keep off the pond
## from then on, and stop at the shore for a man out on it; one who didn't see it (in
## from the camp, say) comes over it as before. A man goes in with a great splash, to the waist,
## thrashing, then to the neck, and under (Sinking), and he's gone: no body to find,
## no gun to take, only his hat on the water, and nobody's to blame for what cracked
## ice did. The gold doesn't sink: it fetches up on the edge.

static var rng := RandomNumberGenerator.new()   # (its own dice: how the ice breaks, the splash, a shout)
static var look := RandomNumberGenerator.new()  # (and for what's only seen, frame by frame)

const HOLE := 0.63        # of a blast's reach: open water
const CRACKED := 1.0      # and out to here it's cracked
const GIVES := Vector2(0.3, 0.9)   # s from his first foot on it to cracked ice going, from and to
const PATCH := 0.95       # tiles round him that go
const SHORE := 0.86       # how far out (1 the pond's edge) the ice breaks: the rim's frozen to the ground
const EDGE := 0.96        # and how far out it's ice at all
const SAW := 340.0        # px: near enough to see the ice go up
const SAW_PATCH := 200.0  # and to see a man go through
const HEAVY := 14.0       # what a step on it costs a man who's seen it go, against one on the ground
const POINTS := 22        # round a hole's edge
const RINGS_T := 2.6      # s the rings spread from a splash

const WATER := Color(0.1, 0.145, 0.19)
const DEEP := Color(0.065, 0.1, 0.14)
const LIP := Color(0.92, 0.95, 0.98)
const LIP_SHADE := Color(0.56, 0.65, 0.74)
const CRACK := Color(0.27, 0.35, 0.44, 0.85)
const CRACK_LIT := Color(0.95, 0.98, 1.0, 0.75)

var game: Node
var ovals: Array = []
var holes: Array[Dictionary] = []     # {at, poly (screen), by, floes}
var cracks: Array[Dictionary] = []    # cracked ice round a hole: {at, poly, by, lines}
var going: Array[Dictionary] = []     # stepped on, and about to go: {at, man, due, by, lines}
var hats: Array[Dictionary] = []      # {at, col, band, up (afloat: he's gone under)}
var _rings: Array[Dictionary] = []    # {at, t0, r}
var _t := 0.0                         # frame time: the water settles though the town's over
var _cells: Array[Vector2i] = []      # the pathfinder's cells on the ice


func setup(g: Node) -> void:
	game = g
	name = "Pond"
	z_index = -13   # (on the ground, over the blood and the soot: there's water there now)
	ovals = g.level["ice"]
	for i in g.size * 2:
		for j in g.size * 2:
			if _ice_g(Vector2(i + 0.5, j + 0.5) * 0.5):
				_cells.append(Vector2i(i, j))


# ------------------------------------------------------------------ where it is

## How far out from the middle of the nearest oval (1 its edge), and which.
func _out(g: Vector2) -> Array:
	var best := INF
	var which: Array = ovals[0]
	for o in ovals:
		var d := Vector2((g.x - o[0]) / o[2], (g.y - o[1]) / o[3]).length()
		if d < best:
			best = d
			which = o
	return [best, which]


func _ice_g(g: Vector2) -> bool:
	return _out(g)[0] < EDGE


## On the pond, hole or no hole.
func on_ice(pos: Vector2) -> bool:
	return _ice_g(Iso.to_grid(pos))


## In open water.
func in_hole(pos: Vector2) -> bool:
	return holes.any(func(h): return Geometry2D.is_point_in_polygon(pos, h["poly"]))


## On cracked ice.
func on_cracks(pos: Vector2) -> bool:
	return not in_hole(pos) and cracks.any(func(c): return Geometry2D.is_point_in_polygon(pos, c["poly"]))


## The shore nearest `pos`, if that's out on the ice: as near as a man who's seen it
## go will come.
func ashore(pos: Vector2) -> Vector2:
	var g := Iso.to_grid(pos)
	var o := _out(g)
	if o[0] >= 1.08:
		return pos
	var c := Vector2(o[1][0], o[1][1])
	var r := Vector2(o[1][2], o[1][3])
	var way := (g - c) / r
	way = way.normalized() if way.length() > 0.01 else Vector2(0, 1)
	return game._cell_center(game._nearest_free(game._cell(Iso.to_screen(c + way * r * 1.12))))


## Does the straight line from `a` to `b` go out on the ice?
func crosses(a: Vector2, b: Vector2) -> bool:
	for o in ovals:
		var c := Vector2(o[0], o[1])
		var r := Vector2(o[2], o[3]) * EDGE
		var p := (Iso.to_grid(a) - c) / r
		var q := (Iso.to_grid(b) - c) / r
		if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, p, q).length() < 1.0:
			return true
	return false


## The ice made dear to the pathfinder, for a man who keeps off it (the cells go in
## `touched`, for find_path to put back).
func weigh(touched: Array[Vector2i]) -> void:
	for c in _cells:
		if not game.astar.is_point_solid(c):
			game.astar.set_point_weight_scale(c, HEAVY)
			touched.append(c)


# ------------------------------------------------------------------ breaking it

## A blast on the ice (game.blast, before it hurts anyone: those in the hole are gone
## already).
func blasted(at: Vector2, r: float, by: Actor) -> void:
	var g := Iso.to_grid(at)
	var o := _out(g)
	if o[0] >= EDGE:
		return
	if o[0] > SHORE * 0.94:   # (hard by the shore: it breaks out from there)
		var c := Vector2(o[1][0], o[1][1])
		at = Iso.to_screen(c + (g - c) * (SHORE * 0.94 / o[0]))
	var reach := r / (16.0 * sqrt(2.0))   # (the ring on the ground, in tiles)
	cracks.append({"at": at, "poly": _jagged(at, reach * CRACKED, 0.1, 0.98), "by": by,
		"lines": _crack_lines(at, reach * HOLE * 0.9, reach * CRACKED, 26)})
	_open(at, reach * HOLE, by, true)
	game.sfx("ice_break", at, 2.0, 0.05, rng)
	_seen(at, SAW)


## Open water, `r` tiles across from `at`: whoever's there goes under, and whatever's
## lying there.
func _open(at: Vector2, r: float, by: Actor, blast: bool) -> void:
	var poly := _jagged(at, r, 0.2, SHORE)
	holes.append({"at": at, "poly": poly, "by": by, "floes": _floes(at, r)})
	game.stats["ice broken"] = game.stats.get("ice broken", 0) + 1
	_shut(poly)
	var men: Array = [game.player]
	men.append_array(game.enemies)
	men.append_array(game.civilians)
	for m in men:
		if is_instance_valid(m) and m.visible and Geometry2D.is_point_in_polygon(m.global_position, poly):
			_under(m, by, blast)
	_swallow()
	_way_round()
	_splash(at, r)
	queue_redraw()


## A man in the water, and the ice over him: gone, with all he had on him. A body
## lying there goes the same way.
func _under(m: Actor, by: Actor, blast: bool) -> void:
	var alive := m.alive
	var facing := m.facing
	m.sunk = true
	if m.alive:
		game.stats["drowned"] = game.stats.get("drowned", 0) + 1
		if m is Enemy:
			m.killed_with = "dynamite" if blast else "ice"
			m.silent_death = not blast   # (nobody hears him go: only a man who's looking knows)
		m.die(Vector2(0, 1), by)
	elif m is Enemy and m.downed:
		m.finish(by)
		alive = true
	m.visible = false
	m.set_meta("buried", true)   # (nothing to find, to bury or to drag)
	_man_splash(m.global_position, 1.0 if alive else 0.6)
	if alive:
		var s := Sinking.new()
		s.setup(self, m, facing, _hat(m))
		game.world.add_child(s)


## What was lying there goes down with it: guns, cartridges, a stick still fizzing,
## the blood on the ice.
func _swallow() -> void:
	for g in game.guns.loose_guns.duplicate():
		if in_hole(g["at"]):
			game.guns.loose_guns.erase(g)
			if g["sprite"]:
				g["sprite"].queue_free()
	for p in game.world.get_children():
		if p is Pickup and in_hole(p.global_position):
			p.queue_free()
	for s in game.lit.duplicate():
		if s.fuse > 0.0 and s.st == Dynamite.S.GROUND and in_hole(s.global_position):
			_douse(s)
	for i in range(game.blood_pools.size() - 1, -1, -1):
		if in_hole(game.blood_pools[i]["at"]):
			game.blood_pools.remove_at(i)


func _douse(s: Dynamite) -> void:
	game.lit.erase(s)
	_splash(s.global_position, 0.4)
	s.queue_free()


## The hole shut to feet (not to rounds or looks), and to everyone's paths.
func _shut(poly: PackedVector2Array) -> void:
	for c in _cells:
		if not game.astar.is_point_solid(c) and Geometry2D.is_point_in_polygon(game._cell_center(c), poly):
			game.astar.set_point_solid(c, true)
			game._solid[c] = game._solid.get(c, 0) + 1
	var body := StaticBody2D.new()
	body.collision_layer = Iso.LAYER_POST
	body.collision_mask = 0
	var shape := CollisionPolygon2D.new()
	shape.polygon = poly
	body.add_child(shape)
	game.statics.call_deferred("add_child", body)


## Posts, rounds and the ways men are on: none of them through the hole any more.
func _way_round() -> void:
	for e: Enemy in game.enemies:
		if not e.alive:
			continue
		e.home = _firm(e.home)
		for i in e.patrol.size():
			e.patrol[i] = _firm(e.patrol[i])
		if _through(e.global_position, e.path, e.path_i):
			e.path_to(_firm(e.path[-1]))
	for c: Civilian in game.civilians:
		if c.alive and _through(c.global_position, c.path, c.path_i):
			c.path = game.find_path(c.global_position, _firm(c.path[-1]))
			c.path_i = 0


func _firm(pos: Vector2) -> Vector2:
	return game._cell_center(game._nearest_free(game._cell(pos))) if in_hole(pos) else pos


func _through(from: Vector2, path: PackedVector2Array, i: int) -> bool:
	while i < path.size():
		for h in holes:
			if Geometry2D.is_point_in_polygon(path[i], h["poly"]) \
					or not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([from, path[i]]), h["poly"]).is_empty():
				return true
		from = path[i]
		i += 1
	return false


## Those who saw it go keep off the pond from here on: the ones out on it make for
## the shore, a man posted there takes his post on the bank, and one of them says so.
func _seen(at: Vector2, near: float) -> void:
	var caller: Enemy = null
	for e: Enemy in game.enemies:
		if not e.alive or e.downed or e.ice_shy or e.indoors or e.global_position.distance_to(at) > near \
				or not game.line_of_sight(e.global_position, at, false):
			continue
		e.ice_shy = true
		if on_ice(e.home):
			e.home = ashore(e.home)
		for i in e.patrol.size():
			if on_ice(e.patrol[i]):
				e.patrol[i] = ashore(e.patrol[i])
		if e.path_i < e.path.size():
			e.path_to(e.path[-1])
		elif on_ice(e.global_position):
			e.path_to(e.global_position)
		if caller == null or e.global_position.distance_to(at) < caller.global_position.distance_to(at):
			caller = e
	if caller and caller.shout_t <= 0.0:
		caller.say_line("ice", ["The ice! Get off the ice!", "The ice is going!", "Keep off the pond!"], rng)


func _physics_process(_delta: float) -> void:
	if holes.is_empty() or game.state == "title" or game.state == "loadout":
		return
	for i in range(going.size() - 1, -1, -1):
		var p: Dictionary = going[i]
		if game.clock >= p["due"]:
			going.remove_at(i)
			var at: Vector2 = p["at"]
			if is_instance_valid(p["man"]) and p["man"].alive and on_cracks(p["man"].global_position):
				at = p["man"].global_position   # (still out on it: it goes from under him)
			_open(at, PATCH, p["by"], false)
			game.sfx("ice_break", at, -5.0, 0.12, rng)
			_seen(at, SAW_PATCH)
	_tread(game.player)
	for e in game.enemies:
		_tread(e)
	for c in game.civilians:
		_tread(c)
	for s in game.lit.duplicate():   # (a stick dropped in the water's a wet stick)
		if s.st == Dynamite.S.GROUND and in_hole(s.global_position):
			_douse(s)
	var box: Strongbox = game.strongbox
	if box and box.lying() and in_hole(box.global_position):
		box.put_down(_firm(box.global_position))


func _process(delta: float) -> void:
	_t += delta
	if not _rings.is_empty():
		_rings = _rings.filter(func(q): return _t - q["t0"] < RINGS_T)
		queue_redraw()


## A man on cracked ice: it groans under him, and it's going.
func _tread(m: Actor) -> void:
	if not is_instance_valid(m) or not m.alive or not m.visible or not on_cracks(m.global_position):
		return
	var g := Iso.to_grid(m.global_position)
	if going.any(func(p): return is_same(p["man"], m) or Iso.to_grid(p["at"]).distance_to(g) < PATCH * 0.8):
		return
	var by: Actor = null
	for c in cracks:
		if Geometry2D.is_point_in_polygon(m.global_position, c["poly"]):
			by = c["by"]
	going.append({"at": m.global_position, "man": m, "due": game.clock + rng.randf_range(GIVES.x, GIVES.y), "by": by if is_instance_valid(by) else null,
		"lines": _crack_lines(m.global_position, 0.1, PATCH, 9)})
	game.sfx("ice_groan", m.global_position, -3.0, 0.1, rng)
	if m == game.player:
		game.firsts.once("ice", true)
	queue_redraw()


# ------------------------------------------------------------------ the look of it

## A ragged ring `r` tiles out from `at` (screen points), no further out than `shore`.
func _jagged(at: Vector2, r: float, rough: float, shore: float) -> PackedVector2Array:
	var g := Iso.to_grid(at)
	var o: Array = _out(g)[1]
	var c := Vector2(o[0], o[1])
	var pts := PackedVector2Array()
	for i in POINTS:
		var dir := Vector2.from_angle(TAU * (i + rng.randf_range(-0.3, 0.3)) / POINTS)
		var d := r * (1.0 + rng.randf_range(-rough, rough))
		while d > 0.1:
			var q := g + dir * d
			if Vector2((q.x - c.x) / o[2], (q.y - c.y) / o[3]).length() < shore:
				break
			d -= 0.1
		pts.append(Iso.to_screen(g + dir * d))
	return pts


## Cracks running out from `at`, each a crooked line from `r0` to about `r1` tiles,
## some of them forking.
func _crack_lines(at: Vector2, r0: float, r1: float, n: int) -> Array:
	var g := Iso.to_grid(at)
	var out := []
	for i in n:
		var a := TAU * (i + rng.randf_range(-0.4, 0.4)) / n
		var d := r0
		var line := PackedVector2Array([Iso.to_screen(g + Vector2.from_angle(a) * d)])
		var end := r1 * rng.randf_range(0.75, 1.0)
		while d < end:
			d += rng.randf_range(0.25, 0.5)
			a += rng.randf_range(-0.14, 0.14)
			var q := g + Vector2.from_angle(a) * minf(d, end)
			if not _ice_g(q):
				break
			line.append(Iso.to_screen(q))
			if rng.randf() < 0.22:   # (a crack across to the next one: a plate loose)
				var f := g + Vector2.from_angle(a + TAU / n) * minf(d + rng.randf_range(-0.2, 0.2), end)
				if _ice_g(f):
					out.append(PackedVector2Array([Iso.to_screen(q), Iso.to_screen(f)]))
		if line.size() > 1:
			out.append(line)
	return out


## Plates of ice adrift in the hole.
func _floes(at: Vector2, r: float) -> Array:
	var out := []
	var g := Iso.to_grid(at)
	for i in int(2 + r * 3.0):
		var c := g + Vector2.from_angle(rng.randf() * TAU) * r * sqrt(rng.randf_range(0.02, 0.5))
		var size := rng.randf_range(0.1, 0.3)
		var turn := rng.randf() * TAU
		var pts := PackedVector2Array()
		for k in 5:
			pts.append(Iso.to_screen(c + Vector2.from_angle(turn + TAU * k / 5.0) * size * rng.randf_range(0.7, 1.2)))
		out.append(pts)
	return out


## His hat, in its own colours, left on the water once he's under.
func _hat(m: Actor) -> Dictionary:
	var pal: PackedVector3Array = (m.legs_spr.material as ShaderMaterial).get_shader_parameter("pal")
	var names: Array = game.enemy_data["slots"]
	var h: Vector3 = pal[names.find("hat") + 1]
	var b: Vector3 = pal[names.find("band") + 1]
	hats.append({"at": m.global_position, "col": Color(h.x, h.y, h.z), "band": Color(b.x, b.y, b.z), "up": false})
	return hats[-1]


## Something as big as a man going in: a column of water thrown up, a crown of it
## round him, and foam.
func _man_splash(at: Vector2, big: float) -> void:
	game.sfx("ice_splash", at, 1.0 if big >= 1.0 else -5.0, 0.12, rng)
	ripple(at, 1.7 * big)
	var puff := Puff.new()
	puff.position = at + Vector2(0, 1)   # (in front of him)
	for i in int(100 * big):   # the column, well over his head, the fastest of it nearest the middle
		var up := look.randf()
		puff.add(Vector2(look.randf_range(-7, 7), look.randf_range(-3, 2)), Vector2(look.randf_range(-34, 34) * (1.3 - up), -lerpf(80.0, 310.0, up) * big),
			lerpf(0.6, 1.6, up) * look.randf_range(0.85, 1.1), look.randf_range(1.0, 3.0), _drop_colour(), -0.6, 330.0)
	for i in int(48 * big):   # the crown, flung out flat
		var a := TAU * i / (48.0 * big)
		puff.add(Vector2(cos(a) * 7.0, sin(a) * 3.0), Vector2(cos(a) * look.randf_range(55, 120), sin(a) * 36.0 - look.randf_range(50, 115)) * big,
			look.randf_range(0.45, 0.8), look.randf_range(0.8, 1.8), _drop_colour(), 0.0, 320.0)
	for i in int(24 * big):   # the spray hanging after it, up the height of the column
		puff.smoke(Vector2(look.randf_range(-11, 11), -look.randf_range(4, 62)), Vector2(look.randf_range(-14, 14), -look.randf_range(8, 34)),
			look.randf_range(0.5, 1.2), look.randf_range(3.0, 6.0), Color(0.88, 0.94, 0.98, 0.28), 3.0, Vector2.ZERO)
	game.world.add_child(puff)


func _drop_colour() -> Color:
	return [Color(0.86, 0.92, 0.97, 0.95), Color(0.6, 0.72, 0.82, 0.95), Color(0.97, 0.99, 1.0, 1.0)][look.randi() % 3]


func ripple(at: Vector2, r := 1.0) -> void:
	_rings.append({"at": at, "t0": _t, "r": r})


func surfaced(hat: Dictionary) -> void:
	hat["up"] = true
	ripple(hat["at"])
	queue_redraw()


func _splash(at: Vector2, r: float) -> void:
	game.sfx("ice_splash", at, -4.0 if r > 1.0 else -8.0, 0.1, rng)
	ripple(at)
	var puff := Puff.new()
	puff.position = at
	var wide := r * 16.0
	for i in int(16 + 26 * r):
		var c: Color = [Color(0.86, 0.92, 0.97, 0.9), Color(0.55, 0.67, 0.77, 0.9), Color(0.96, 0.98, 1.0, 0.95)][rng.randi() % 3]
		puff.add(Vector2(rng.randf_range(-wide, wide), rng.randf_range(-wide, wide) * 0.4),
			Vector2(rng.randf_range(-45, 45), -rng.randf_range(60, 130 + 45 * r)),
			rng.randf_range(0.5, 1.0), rng.randf_range(0.7, 1.7), c, 0.0, 320.0)
	game.world.add_child(puff)


func _draw() -> void:
	for c in cracks:
		draw_colored_polygon(c["poly"], Color(0.72, 0.8, 0.88, 0.22))
		_draw_cracks(c["lines"])
	for p in going:
		_draw_cracks(p["lines"])
	for h in holes:   # the lip all round, thicker on the far side, where its cut edge shows
		var ring: PackedVector2Array = h["poly"].duplicate()
		ring.append(ring[0])
		draw_polyline(ring, LIP, 3.0)
	for h in holes:
		draw_colored_polygon(h["poly"], LIP_SHADE)
	for h in holes:
		draw_set_transform(Vector2(0, 2))
		_draw_water(h["poly"], WATER)
	draw_set_transform(Vector2.ZERO)
	for h in holes:
		var deep := PackedVector2Array()
		for p in h["poly"]:
			deep.append(h["at"].lerp(p, 0.72) + Vector2(0, 2))
		_draw_water(deep, DEEP)
	for h in holes:
		for f in h["floes"]:
			var under := PackedVector2Array()
			for p in f:
				under.append(p + Vector2(0, 1))
			draw_colored_polygon(under, LIP_SHADE)
			draw_colored_polygon(f, Color(0.82, 0.89, 0.95))
	for q in _rings:
		var k: float = clampf((_t - q["t0"]) / RINGS_T, 0.0, 1.0)
		draw_set_transform(q["at"], 0.0, Vector2(1.0, 0.5))
		for i in 2:
			var rr: float = 5.0 + (22.0 - 9.0 * i) * k * q["r"]
			draw_arc(Vector2.ZERO, rr, 0.0, TAU, 24, Color(0.75, 0.84, 0.92, 0.5 * (1.0 - k)), 1.0)
	draw_set_transform(Vector2.ZERO)
	for h in hats:
		if not h["up"]:
			continue
		draw_set_transform(h["at"], 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2(0, 1.5), 4.2, Color(0.03, 0.05, 0.08, 0.6))
		draw_circle(Vector2.ZERO, 4.0, h["col"])
		draw_circle(Vector2(0, -2.0), 2.3, h["band"])
		draw_circle(Vector2(0, -3.4), 2.1, h["col"].lightened(0.12))
	draw_set_transform(Vector2.ZERO)


func _draw_water(poly: PackedVector2Array, col: Color) -> void:
	draw_colored_polygon(poly, col)


func _draw_cracks(lines: Array) -> void:
	for l in lines:
		draw_set_transform(Vector2(0, 1))
		draw_polyline(l, CRACK_LIT, 1.0)
		draw_set_transform(Vector2.ZERO)
		draw_polyline(l, CRACK, 1.0)


# ------------------------------------------------------------------ going under

## A man in the water (a likeness of him: he's dead already as far as anyone's
## counting): in to the waist, his arms thrown up, thrashing; then to the neck; then
## under, and his hat comes up where he was. He's let down past the waterline, and
## nothing of him is drawn below it.
class Sinking extends Node2D:
	const WAIST := 17.0
	const NECK := 25.5
	const UNDER := 40.0
	const STAGES := [   # [until (s), how deep by then (px)]
		[0.14, WAIST], [0.85, WAIST + 1.5], [1.15, NECK], [1.65, NECK + 1.0], [1.95, UNDER]]
	const FLAIL := 0.13   # s to a swing of his arms

	var pond: Pond
	var man_anim: Dictionary
	var parts: Dictionary
	var hat: Dictionary
	var dir := 0
	var t := 0.0
	var depth := 0.0
	var spr := Sprite2D.new()
	var foam := Node2D.new()
	var _next_drops := 0.3
	var _strokes := 0


	func setup(p: Pond, m: Actor, facing: Vector2, his_hat: Dictionary) -> void:
		pond = p
		hat = his_hat
		position = m.global_position
		man_anim = m.anim("full/death_back")
		parts = m.cdata["parts"]
		dir = Iso.dir8(Vector2(0, 1 if facing.y >= 0.0 else -1))   # (square on: sideways, the falling back takes him out of his own foam)
		spr.centered = false
		spr.region_enabled = true
		spr.scale = m.legs_spr.scale
		var paint: ShaderMaterial = m.legs_spr.material.duplicate()
		paint.set_shader_parameter("clip_y", position.y)
		spr.material = paint
		add_child(spr)
		foam.draw.connect(_draw_foam)
		add_child(foam)
		_pose()


	func _process(delta: float) -> void:
		t += delta
		var from := 0.0
		var was := 0.0
		for s in STAGES:
			if t < s[0]:
				depth = lerpf(was, s[1], smoothstep(0.0, 1.0, (t - from) / (s[0] - from)))
				break
			from = s[0]
			was = s[1]
		if t >= STAGES[-1][0]:
			pond.surfaced(hat)
			queue_free()
			return
		_pose()
		if t >= _next_drops and t < 1.6:   # (the water he's beating up)
			_next_drops += 0.25
			_strokes += 1
			if _strokes % 2 == 0:
				pond.ripple(position, 0.8)
			var puff := Puff.new()
			puff.position = position + Vector2(0, 1)
			for i in 9:
				puff.add(Vector2(Pond.look.randf_range(-8, 8), 0), Vector2(Pond.look.randf_range(-38, 38), -Pond.look.randf_range(30, 85)),
					Pond.look.randf_range(0.3, 0.55), Pond.look.randf_range(0.7, 1.6), pond._drop_colour(), 0.0, 320.0)
			pond.game.world.add_child(puff)


	func _pose() -> void:
		var frames: Array = man_anim["frames"][dir]
		var fr: Array = frames[int(t / FLAIL) % 2]   # (his arms going up, and back)
		var part: String = fr[6] if fr.size() > 6 else man_anim.get("part", "body")
		spr.texture = pond.game.tex(parts[part]["atlas"])
		spr.region_rect = Rect2(fr[0], fr[1], fr[2], fr[3])
		spr.offset = Vector2(fr[4], fr[5])
		spr.position = Vector2(sin(t * 17.0) * 0.8, depth + sin(t * 11.0) * 0.8)
		foam.queue_redraw()


	## The water broken white round him, where he goes into it.
	func _draw_foam() -> void:
		foam.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		var r := 6.5 + sin(t * 13.0) * 0.8 if depth < Pond.Sinking.NECK - 2.0 else 5.0 + sin(t * 13.0) * 0.6
		foam.draw_arc(Vector2.ZERO, r, 0.1, PI - 0.1, 12, Color(0.93, 0.97, 1.0, 0.9), 1.6)
		foam.draw_arc(Vector2.ZERO, r + 3.0, 0.3, PI - 0.3, 12, Color(0.7, 0.8, 0.88, 0.55), 1.0)
