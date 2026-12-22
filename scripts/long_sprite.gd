class_name LongSprite
## A long building (a fort wall, the barracks) drawn in upright strips a tile wide,
## each sorted by the ground it stands on. Sorted whole, by its middle, it was in front
## of a man stood before its far end and behind one gone round the back of its near one.
## Only the drawing's cut: it's still the one sprite to everything else, which draws
## nothing itself but has the strips for children, so they fade and go with it. What's
## on its walls (holes, soot, shutters) sits a pixel or so over the strip behind it.

const LONG := 1.5     # tiles longer than it's wide: under this the middle does (a man's own width hides it)
const HOLES := 1.0    # px in front of the strip, in the order they're painted
const WOUNDS := 2.0
const SHUTTERS := 3.0
const FIXTURES := 4.0


static func is_long(fp: Vector2) -> bool:
	return absf(fp.x - fp.y) >= LONG


## Halfway between its back and its front, `s` tiles across the screen from its back
## corner: anyone nearer than that is in front of it there. In tiles down the screen (x + y).
static func depth(fp: Vector2, s: float) -> float:
	return (absf(s) + minf(2.0 * fp.x - s, 2.0 * fp.y + s)) * 0.5


## Cut a placed building's sprite, its corner at `g` (tiles). The strips are kept on it,
## left to right: {x0, x1 (in the picture's own pixels), y (its place in the order)}, all
## from the sprite's position.
static func cut(spr: Sprite2D, g: Vector2, fp: Vector2) -> void:
	var px := spr.scale.x
	var size := spr.texture.get_size()
	var left := spr.offset.x
	var right := left + size.x
	var strips: Array[Dictionary] = []
	var n := ceili(fp.x + fp.y)
	var from := left   # (the first and the last take in what hangs out past the ends: eaves, shadow)
	for i in n:
		var s1 := minf(i + 1 - fp.y, fp.x)
		var mid := (i - fp.y + s1) * 0.5
		var to := right if i == n - 1 else clampf(roundf((Iso.to_screen(g).x + s1 * 16.0 - spr.position.x) / px), from, right)
		if to > from:
			var y := roundf(Iso.to_screen(g).y + depth(fp, mid) * 8.0 - spr.position.y) / px   # (whole px, or they'd shift against each other)
			strips.append({"x0": from, "x1": to, "y": y})
		from = to
	spr.set_meta("strips", strips)
	spr.y_sort_enabled = true
	spr.self_modulate.a = 0.0
	for s in strips:
		spr.add_child(copy(spr, s, 0.0))


## The building's own picture, only as wide as the strip, `over` px in front of it.
static func copy(spr: Sprite2D, s: Dictionary, over: float) -> Sprite2D:
	var c := Sprite2D.new()
	c.texture = spr.texture
	c.centered = false
	c.region_enabled = true
	c.region_rect = Rect2(s["x0"] - spr.offset.x, 0, s["x1"] - s["x0"], spr.texture.get_size().y)
	c.position.y = s["y"] + over / spr.scale.x
	c.offset = Vector2(s["x0"], spr.offset.y - c.position.y)
	return c


static func strips(spr: Sprite2D) -> Array:
	return spr.get_meta("strips", [])


## Which strip has this x (the picture's pixels, from the sprite's position); the nearest end past them.
static func strip_at(spr: Sprite2D, x: float) -> int:
	var all := strips(spr)
	for i in all.size():
		if x < all[i]["x1"]:
			return i
	return all.size() - 1


## Something painted to fit the building (a shutter, a lantern) put in front of every
## strip it's across, and looking just as it did.
static func seat(spr: Sprite2D, part: Sprite2D, over: float) -> void:
	if strips(spr).is_empty():
		return
	var y := -INF
	for i in range(strip_at(spr, part.offset.x), strip_at(spr, part.offset.x + part.texture.get_size().x / part.hframes - 1.0) + 1):
		y = maxf(y, strips(spr)[i]["y"])
	part.position.y = y + over / spr.scale.x
	part.offset.y -= part.position.y
