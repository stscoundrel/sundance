class_name River
extends Node
## A river down the map (a level's "river", Puente de Plata's): deep, slow water no man
## can walk or wade, though a round or a look goes over it as over open ground; the
## bridge that carries the road across, its deck as good as the road; and beside it,
## upstream, the ford, the bed come up near the top. Wading the ford is slow, and loud:
## every step a slosh that carries, even crouched, so the darkest way across the river
## is also the one a man hears. The banks are [y, west x, east x] down the map, tiles.
## Further down, other shallows (the river's "shallows", rows of y) wade the same.

const WADE := 0.6         # of his pace, in the ford: knee-deep
const SPLASH := 90.0      # px a wading step's heard (a walking step on dry ground, 55)
const SPLASH_LOW := 60.0  # crouched, feeling for the stones: quieter, never quiet
const SPLASH_T := 0.5     # s between a wading man's steps

static var rng := RandomNumberGenerator.new()   # (the splashes' own dice: the town's stay as seeded)

var game: Node
var banks: Array
var ford: Vector2      # rows of y the ford covers, top and bottom (it runs up to the deck)
var bridge: Vector2    # rows of y the deck covers
var shallows: Array[Vector2] = []   # other rows of y shallow enough to wade (Puente de Plata's south ford)
var fallen := Vector2(INF, -INF)   # the deck's span gone into the river, x from and to (see Bridge), once it's blown
var _splashed := {}    # man -> game time of his last splash


func setup(g: Node, cfg: Dictionary) -> void:
	game = g
	banks = cfg["banks"]
	ford = Vector2(cfg["ford"][0], cfg["ford"][1])
	bridge = Vector2(cfg["bridge"][0], cfg["bridge"][1])
	for s in cfg.get("shallows", []):
		shallows.append(Vector2(s[0], s[1]))
	_block()


## The water's west and east edges (x, tiles) at row y; none, off the banks' ends.
func across(y: float) -> Vector2:
	for i in banks.size() - 1:
		var a: Array = banks[i]
		var b: Array = banks[i + 1]
		if y >= float(a[0]) and y <= float(b[0]):
			var k := 0.0 if b[0] == a[0] else (y - float(a[0])) / (float(b[0]) - float(a[0]))
			return Vector2(lerpf(a[1], b[1], k), lerpf(a[2], b[2], k))
	return Vector2(INF, -INF)


func _wet(g: Vector2) -> bool:
	var x := across(g.y)
	return g.x > x.x and g.x < x.y


func _deep_g(g: Vector2) -> bool:
	if _wet(g) and g.x > fallen.x and g.x < fallen.y and g.y > bridge.x and g.y <= bridge.y:
		return true   # (where the deck was)
	return _wet(g) and not (g.y >= ford.x and g.y <= bridge.y) and not _shallow(g.y)


## In one of the other shallows' rows.
func _shallow(y: float) -> bool:
	for s in shallows:
		if y >= s.x and y < s.y:
			return true
	return false


## In the deep water (nobody can be: the banks stop him; for placing things).
func deep(pos: Vector2) -> bool:
	return _deep_g(Iso.to_grid(pos))


## In the ford, wading.
func wading(pos: Vector2) -> bool:
	var g := Iso.to_grid(pos)
	return _wet(g) and ((g.y >= ford.x and g.y < ford.y) or _shallow(g.y))


## On the bridge's deck, over the water (what's left of it, once it's blown).
func on_bridge(pos: Vector2) -> bool:
	var g := Iso.to_grid(pos)
	return _wet(g) and g.y >= bridge.x and g.y <= bridge.y and not (g.x > fallen.x and g.x < fallen.y)


## On the deck between `x0` and `x1`: the span about to go.
func on_span(pos: Vector2, x0: float, x1: float) -> bool:
	var g := Iso.to_grid(pos)
	return g.x > x0 and g.x < x1 and g.y >= bridge.x - 0.15 and g.y <= bridge.y + 0.15


## The deck between `x0` and `x1` gone into the river (Bridge): the water there deep
## like the rest, shut to paths and to a body walking off the stubs.
func fall(x0: float, x1: float) -> void:
	fallen = Vector2(x0, x1)
	var n: int = game.size * 2
	for i in range(int(floor(x0 * 2.0)), int(ceil(x1 * 2.0)) + 1):
		for j in range(int(floor(bridge.x * 2.0)), int(ceil(bridge.y * 2.0)) + 1):
			var c := Vector2i(i, j)
			if i < 0 or j < 0 or i >= n or j >= n or game.astar.is_point_solid(c):
				continue
			if _deep_g((Vector2(c) + Vector2(0.5, 0.5)) * 0.5):
				game.astar.set_point_solid(c, true)
				game._solid[c] = game._solid.get(c, 0) + 1
	var body := StaticBody2D.new()
	body.collision_layer = Iso.LAYER_POST
	body.collision_mask = 0
	var poly := CollisionPolygon2D.new()
	poly.polygon = PackedVector2Array([Iso.to_screen(Vector2(x0, bridge.x)), Iso.to_screen(Vector2(x1, bridge.x)),
		Iso.to_screen(Vector2(x1, bridge.y)), Iso.to_screen(Vector2(x0, bridge.y))])
	body.add_child(poly)
	game.statics.call_deferred("add_child", body)


## The deep water shut off: the cells nobody's paths cross, and the banks a man walks
## into and stops (the layer posts are on: it stops a body, not a round or a look).
func _block() -> void:
	var n: int = game.size * 2
	for i in n:
		for j in n:
			var c := Vector2i(i, j)
			if _deep_g((Vector2(c) + Vector2(0.5, 0.5)) * 0.5):
				game.astar.set_point_solid(c, true)
				game._solid[c] = game._solid.get(c, 0) + 1
	var body := StaticBody2D.new()
	body.collision_layer = Iso.LAYER_POST
	body.collision_mask = 0
	var spans: Array[Vector2] = []   # (the deep water's stretches, between the ways across)
	var from := -4.0
	var gaps: Array[Vector2] = [Vector2(ford.x, bridge.y)]
	gaps.append_array(shallows)
	gaps.sort_custom(func(a, b): return a.x < b.x)
	for gp in gaps:
		spans.append(Vector2(from, gp.x))
		from = gp.y
	spans.append(Vector2(from, game.size + 4.0))
	for span in spans:
		var ys: Array[float] = [span.x]
		for b in banks:
			if float(b[0]) > span.x and float(b[0]) < span.y:
				ys.append(float(b[0]))
		ys.append(span.y)
		var pts := PackedVector2Array()
		for y in ys:
			pts.append(Iso.to_screen(Vector2(across(y).x, y)))
		for k in range(ys.size() - 1, -1, -1):
			pts.append(Iso.to_screen(Vector2(across(ys[k]).y, ys[k])))
		var poly := CollisionPolygon2D.new()
		poly.polygon = pts
		body.add_child(poly)
	game.statics.add_child(body)


## The company's men and the townsfolk in the ford, sloshing: each step heard (the
## stranger's own are his, in Player).
func _physics_process(_delta: float) -> void:
	for group in [game.enemies, game.civilians]:
		for m in group:
			if not is_instance_valid(m) or not m.alive or m.velocity.length() < 4.0 or not wading(m.global_position):
				continue
			if game.clock - _splashed.get(m, -INF) >= SPLASH_T:
				_splashed[m] = game.clock
				game.sfx("wade", m.global_position, -6.0, 0.1, rng)
