class_name Night
extends Node2D
## The night (a level's "night"): the town under a cold moon, and the lights in it.
## What a man sees by is the light the stranger stands in, not only how far his eyes
## reach: in a lantern's pool he's seen as far as by day, out in the dark only as
## close as a man's near band. And a man standing in the light himself (by a lantern,
## carrying one) has his eyes on it: he sees anyone in his own pool, but less beyond
## it, so a carrier is a light the stranger sees coming from far off while the
## carrier never sees him. It steers the game, so it all runs on game time and
## where things are; the flicker of a flame is only a look.
##
## The lights: the lanterns hung out front of the porches (game.fragile's, shot out
## for good), the campfires, the lanterns the men on their rounds carry (a patrol's
## by default; a placement's "lantern" says otherwise), and the short ones: a muzzle
## flash, a blast, a match struck for a cigar or to light a lantern again. A carrier
## who falls, or who goes for his gun in earnest, lets his lantern drop, and it lies
## there burning, lighting up his body for anyone passing. The stranger can put out
## a lantern by hand (E held beside it: silent, but he stands in its light while he
## does it); a man who sees a light gone out goes to light it again.
##
## The dawn (the night's "dawn": [when, how long], game seconds): the moon's blue goes
## grey and pink and then the sun's up, and with it everything the night gave the
## stranger is gone. Without one, the night lasts.
##
## It draws itself: one rectangle over the view, multiplied into everything in the
## town beneath it (shaders/night.gdshader), the lights given to it as a short list
## of points, so it costs the same on the web as anywhere. The pools come in a few
## hard steps, dithered on the art's own pixels, not a smooth glow. And it knows
## where the buildings stand (a map of them made once, from their sprites): a lamp
## behind a building lights the ground round it, never the building between it and
## the eye (the roof of a house a man walks behind with his lantern stays dark), and
## in the game a lamp's light doesn't carry through a wall.

static var rng := RandomNumberGenerator.new()   # (what a man says when he finds a light out)
const SHADER := preload("res://shaders/night.gdshader")
const Z := 35               # over the town and everyone in it; under the ghosts (40) and the snow (60)
const MAX_LIGHTS := 48      # (the shader's)
const WARM := Color(1.0, 0.78, 0.5)
const FIRE := Color(1.0, 0.62, 0.32)
const FLASH_COL := Color(1.0, 0.9, 0.7)
const PORCH := 72.0         # px across the ground a porch lantern lights
const CARRIED := 62.0       # and a lantern in a man's hand
const DROPPED := 48.0       # and one lying in the dirt
const CAMPFIRE := 90.0      # a full campfire (less as it burns down)
const LIT := 0.5            # light this strong, and a man's seen as far as by day
const DIM := 0.1            # and under this he's in the dark
const DAZZLE := 0.6         # of his near band a man standing in light sees into the dark
const DAZZLED := 0.55       # standing in light this strong, he is
const DOUSE_REACH := 24.0   # px from the stranger's feet to the ground under the lantern
const DOUSE_T := 0.7        # s of E held to put one out
const RELIGHT_T := 3.0      # s for a man to get one going again
const RELIGHT_STRIKE := 0.6 # s in, the match
const NOTICE := 0.6         # of a man's sight he notices a light gone out from
const OCC_SCALE := 0.5      # the buildings' map: its pixels to a world pixel
# How high each kind of light hangs, px up from its spot on the ground (a world px a
# 1/15.7 m): the light reaches up that far too, so the post or the porch it hangs from,
# and the lantern, are lit by it and don't stand black in their own pool (a look only).
const HANGS := {"porch": 42.0, "carried": 22.0, "dropped": 4.0, "fire": 20.0}
# The short lights: [radius, strength, seconds].
const FLASHES := {"shot": [80.0, 1.0, 0.09], "blast": [280.0, 1.0, 0.45], "match": [26.0, 0.7, 1.4]}

var game: Node
var dawn := Vector2.INF     # when it starts coming up, and how long it takes (game s)
var lights: Array[Dictionary] = []
var douse_t := 0.0
var _mat: ShaderMaterial
var occ_origin := Vector2.ZERO   # the buildings' map: where its corner is in the town

func setup(g: Node, cfg: Dictionary) -> void:
	game = g
	if cfg.has("dawn"):
		dawn = Vector2(cfg["dawn"][0], cfg["dawn"][1])
	z_index = Z
	z_as_relative = false
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat
	_map_buildings()
	for item in game.fragile:
		if item["kind"] == "lantern":
			_add({"kind": "porch", "at": item["at"], "r": PORCH, "item": item})
	for f in game.fires:
		_add({"kind": "fire", "at": f.global_position, "r": CAMPFIRE * f.size, "fire": f, "tint": FIRE})
	var patrols: bool = cfg.get("patrol_lanterns", true)
	for e in game.enemies:
		if e.tdata.get("lantern", patrols and e.patrol.size() > 1):
			carry(e)


func _add(l: Dictionary) -> Dictionary:
	var d := {"kind": "", "at": Vector2.ZERO, "r": 60.0, "k": 1.0, "tint": WARM, "out": false, "broken": false,
		"until": INF, "relighter": null, "lamp": null}
	d.merge(l, true)
	lights.append(d)
	return d


## A lantern in this man's hand: lit, and going wherever he goes.
func carry(e: Enemy) -> Dictionary:
	var l := _add({"kind": "carried", "man": e, "r": CARRIED})
	e.lamp = l
	if e.has_anim("upper/lantern/aim"):   # (baked into his arm: his gun put up meanwhile)
		e.anim_gun = "lantern"
		e._hands_empty = true
	else:   # (a body never baked with one: a drawn lantern at his side)
		_lamp_for(l, e)
	return l


func _lamp_for(l: Dictionary, parent: Node) -> Lamp:
	var lamp := Lamp.new()
	lamp.light = l
	parent.add_child(lamp)
	l["lamp"] = lamp
	return lamp


## How dark it is: 1 the dead of night, 0 the sun up.
func dark_now() -> float:
	if dawn == Vector2.INF:
		return 1.0
	return 1.0 - smoothstep(dawn.x, dawn.x + dawn.y, game.clock)


func is_on(l: Dictionary) -> bool:
	if l["out"] or l["broken"] or game.clock > l["until"]:
		return false
	if l["kind"] == "porch" and l["item"]["state"] > 0:
		return false   # (shot out)
	if l["kind"] == "fire":
		return is_instance_valid(l["fire"]) and l["fire"].lit()
	return true


func where(l: Dictionary) -> Vector2:
	if l["kind"] == "carried":
		var e: Enemy = l["man"]
		return e.global_position + e.facing * 8.0
	return l["at"]


func strength(l: Dictionary) -> float:
	if l["kind"] == "fire":
		return clampf(l["fire"].fuel * 1.6, 0.0, 1.0)
	return l["k"]


## How strongly the lamps and fires light this spot, by night (0 .. 1).
func lamplight(pos: Vector2) -> float:
	var m := 0.0
	for l in lights:
		var p := where(l)
		var r: float = l["r"]
		var rel := pos - p
		if absf(rel.x) >= r or absf(rel.y) * 2.0 >= r:
			continue   # (well out of its pool: the cheap test first, it's asked a lot)
		var d := (rel * Vector2(1.0, 2.0)).length()
		if d >= r or not is_on(l):
			continue
		var k := (1.0 - smoothstep(r * 0.3, r, d)) * strength(l)
		if k <= m:
			continue   # (no brighter than one already found: no need to look for a wall)
		if rel.length_squared() > 16.0 and not game.line_of_sight(p, pos, false):
			continue   # (a wall between)
		m = k
	return m


## How well lit this spot is, the daylight counted: 0 the dark .. 1 as by day.
func light_at(pos: Vector2) -> float:
	return maxf(1.0 - dark_now(), lamplight(pos))


## A man standing in light this strong sees less into the dark.
func dazzled(pos: Vector2) -> bool:
	return dark_now() > 0.5 and lamplight(pos) > DAZZLED


## How far this man sees someone at `pos`, by its light: `full` in a pool of light
## or by day, out to his near band (less, dazzled) in the dark.
func reach(near: float, pos: Vector2, full: float) -> float:
	if dark_now() <= 0.0:
		return full
	return lerpf(minf(near, full), full, smoothstep(DIM, LIT, light_at(pos)))


## A short light: a muzzle flash, a blast, a match.
func flash(at: Vector2, kind: String) -> void:
	var f: Array = FLASHES[kind]
	_add({"kind": "flash", "at": at, "r": f[0], "k": f[1], "until": game.clock + f[2], "tint": FLASH_COL if kind != "match" else WARM})


# ------------------------------------------------------------------ by hand

## The light he'd put out from here: a lantern lit, hung or lying, within reach.
func douse_target(from: Vector2) -> Dictionary:
	var best := {}
	var bd := DOUSE_REACH
	for l in lights:
		if not l["kind"] in ["porch", "dropped"] or not is_on(l):
			continue
		var d := from.distance_to(where(l))
		if d < bd:
			bd = d
			best = l
	return best


## E held beside a lantern: a little longer and it's out. True while he's at one.
func dousing(from: Vector2, delta: float) -> bool:
	var l := douse_target(from)
	if l.is_empty():
		douse_t = 0.0
		return false
	douse_t += delta
	if douse_t >= DOUSE_T:
		douse_t = 0.0
		l["out"] = true
		l["out_at"] = game.clock
		game.stats["lights out"] = game.stats.get("lights out", 0) + 1
	return true


## A light gone out that this man can see from where he stands, and nobody's gone to
## see to yet; or none.
func out_light_seen_by(e: Enemy) -> Dictionary:
	for l in lights:
		if not l["out"] or l["broken"] or l["relighter"] != null:
			continue
		var p := where(l)
		var to := p - e.global_position
		if to.length() > e.view_range() * NOTICE or absf(e.facing.angle_to(to)) > e.half_fov():
			continue
		if game.line_of_sight(e.global_position, p, false):
			return l
	return {}


## Lit again (a man's match, at the end of his errand).
func relight(l: Dictionary) -> void:
	l["out"] = false
	l["relighter"] = null
	game.stats["lights relit"] = game.stats.get("lights relit", 0) + 1


# ------------------------------------------------------------------ the frame

func _physics_process(_delta: float) -> void:
	var i := lights.size() - 1
	while i >= 0:
		var l: Dictionary = lights[i]
		if l["kind"] == "flash" and game.clock > l["until"]:
			lights.remove_at(i)
		elif l["kind"] == "carried":
			var e: Enemy = l["man"]
			if not e.alive or e.st == Enemy.St.COMBAT:
				_drop(l)
		var by = l["relighter"]
		if by != null and (not is_instance_valid(by) or not by.alive or by.st != Enemy.St.ERRAND or by.errand != "relight"):
			l["relighter"] = null   # (he went down, or had something else to see to)
		i -= 1


## Down it goes, lit, where he stood (his gun wanted, or him gone).
func _drop(l: Dictionary) -> void:
	var e: Enemy = l["man"]
	l["kind"] = "dropped"
	l["at"] = e.global_position + e.facing * 6.0 + Vector2(0, 2)
	l["r"] = DROPPED
	e.lamp = {}
	if e.anim_gun == "lantern":
		e.anim_gun = ""   # (his hand free for his gun)
		e._hands_empty = false
	var lamp = l["lamp"]
	if is_instance_valid(lamp):
		lamp.get_parent().remove_child(lamp)
		game.world.add_child(lamp)
	else:
		lamp = _lamp_for(l, game.world)
	lamp.position = l["at"]
	lamp.queue_redraw()


func _process(_delta: float) -> void:
	var dk := dark_now()
	visible = dk > 0.0
	if not visible:
		return
	var view: Rect2 = game.view_rect(140.0)
	var packed: Array[Vector4] = []
	var tints: Array[Vector3] = []
	var heights := PackedFloat32Array()
	var t := Time.get_ticks_msec() / 1000.0   # (only the flicker: a look)
	for l in lights:
		if packed.size() >= MAX_LIGHTS or not is_on(l):
			continue
		var p := where(l)
		if not view.grow(l["r"]).has_point(p):
			continue
		var k := strength(l)
		if l["kind"] in ["fire", "carried", "dropped"]:
			k *= 0.93 + 0.07 * sin(t * 9.0 + p.x * 0.1) * sin(t * 5.3 + p.y)
		packed.append(Vector4(p.x, p.y, l["r"], k))
		var c: Color = l["tint"]
		tints.append(Vector3(c.r, c.g, c.b))
		heights.append(HANGS.get(l["kind"], 0.0))
	var n := packed.size()
	packed.resize(MAX_LIGHTS)   # (the shader's arrays are of a size: the rest go unread)
	tints.resize(MAX_LIGHTS)
	heights.resize(MAX_LIGHTS)
	_mat.set_shader_parameter("lights", packed)
	_mat.set_shader_parameter("heights", heights)
	_mat.set_shader_parameter("tints", tints)
	_mat.set_shader_parameter("count", n)
	_mat.set_shader_parameter("dark", dk)
	queue_redraw()


func _draw() -> void:
	draw_rect(game.view_rect(8.0), Color.WHITE)


## Where the buildings stand, as the eye sees them: every pixel of a building's sprite
## holds how far down the town its middle is (its place in the drawing order), the
## frontmost on top. A lamp further up the town than that is behind it, and doesn't
## light it. Made once: the buildings don't move. (A sprite whose pixels can't be read
## back counts as its whole rectangle.)
func _map_buildings() -> void:
	var sprites: Array[Sprite2D] = []
	var box := Rect2()
	for b in game.buildings:
		var spr: Sprite2D = b["sprite"]
		var r := _rect_of(spr)
		box = r if sprites.is_empty() else box.merge(r)
		sprites.append(spr)
	if sprites.is_empty():
		_mat.set_shader_parameter("occ_on", false)
		return
	sprites.sort_custom(func(a, b): return a.position.y < b.position.y)   # (the frontmost drawn last)
	occ_origin = box.position.floor()
	var size := Vector2i((box.size * OCC_SCALE).ceil()) + Vector2i(2, 2)
	var map := Image.create_empty(size.x, size.y, false, Image.FORMAT_RH)
	for spr in sprites:
		var r := _rect_of(spr)
		var at := Vector2i(((r.position - occ_origin) * OCC_SCALE).round())
		var wh := Vector2i(maxi(1, roundi(r.size.x * OCC_SCALE)), maxi(1, roundi(r.size.y * OCC_SCALE)))
		var fill := Image.create_empty(wh.x, wh.y, false, Image.FORMAT_RH)
		fill.fill(Color(spr.position.y, 0, 0, 1))
		var img: Image = spr.texture.get_image() if spr.texture else null
		if img == null:
			map.blit_rect(fill, Rect2i(Vector2i.ZERO, wh), at)
			continue
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(wh.x, wh.y, Image.INTERPOLATE_NEAREST)
		map.blit_rect_mask(fill, img, Rect2i(Vector2i.ZERO, wh), at)
	_mat.set_shader_parameter("occ", ImageTexture.create_from_image(map))
	_mat.set_shader_parameter("occ_origin", occ_origin)
	_mat.set_shader_parameter("occ_scale", OCC_SCALE)
	_mat.set_shader_parameter("occ_size", Vector2(size))
	_mat.set_shader_parameter("occ_on", true)


func _rect_of(spr: Sprite2D) -> Rect2:
	var sz := spr.texture.get_size() if spr.texture else Vector2.ONE
	return Rect2(spr.position + spr.offset * spr.scale, sz * spr.scale)


## A lantern: tin and glass, in a man's hand or lying in the dirt, its glass glowing
## while it burns.
class Lamp extends Node2D:
	var light: Dictionary

	func _process(_delta: float) -> void:
		if light["kind"] == "carried":
			var e: Enemy = light["man"]
			var side := 1.0 if e.facing.x >= 0.0 else -1.0
			position = Vector2(5.0 * side, -11.0) + e.facing * 2.0
			z_index = -1 if e.facing.y < -0.3 else 0   # (behind him, walking away)
		queue_redraw()

	func _draw() -> void:
		var lying: bool = light["kind"] == "dropped"
		var on: bool = not light["out"] and not light["broken"]
		var glow := Color(1.0, 0.86, 0.52) if on else Color(0.22, 0.2, 0.18)
		if lying:   # on its side in the dirt
			draw_rect(Rect2(-3.5, -3.0, 7.0, 4.0), Color(0.16, 0.13, 0.1))
			draw_rect(Rect2(-2.5, -2.4, 5.0, 2.8), glow)
			return
		draw_arc(Vector2(0, -4.5), 1.6, PI, TAU, 6, Color(0.2, 0.17, 0.13), 0.7)   # the bail
		draw_rect(Rect2(-2.0, -4.0, 4.0, 6.0), Color(0.16, 0.13, 0.1))
		draw_rect(Rect2(-1.4, -3.2, 2.8, 4.2), glow)
		if on:
			draw_circle(Vector2(0, -1.2), 3.0, Color(1.0, 0.8, 0.45, 0.25))
