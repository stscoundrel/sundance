class_name Night
extends Node2D
## The night (a level's "night"): the town under a cold moon, and the lights in it.
## What a man sees by is the light the stranger stands in, not only how far his eyes
## reach: in a lantern's pool he's seen as far as by day, out in the dark only as
## close as a man's near band. A man standing in someone else's light (the yard's
## lanterns, by a fire) has his eyes on it: he sees anyone in that pool, but less
## beyond it. His own light in his hand he holds up and looks past, and out in the
## dark it carries his eyes further than a man's without one (see_by): a carrier is a
## light the stranger sees coming from far off, and gives him a wider berth to pass
## by. It steers the game, so it all runs on game time and
## where things are; the flicker of a flame is only a look.
##
## The lights: the lanterns hung out front of the porches (game.breakables.fragile's, shot out
## for good), the campfires, the lanterns the men on their rounds carry (a patrol's
## by default; a placement's "lantern" says otherwise), and the short ones: a muzzle
## flash, a blast, a match struck for a cigar or to light a lantern again. A carrier
## who falls, or who goes for his gun in earnest, lets his lantern drop, and it lies
## there burning, lighting up his body for anyone passing. The stranger can put out
## a lantern by hand (E held beside it: silent, but he stands in its light while he
## does it); a man who sees a light gone out goes to light it again.
##
## Torches (a placement's "torch"; a type's "torches" may take one up): a bigger pool
## than a lantern's, flickering hard, held up in a man's left hand with his pistol in
## the other, so a torch-bearer keeps his light through a fight (a lantern's dropped
## when the shooting starts). There's no glass to shoot out: only killing the man
## puts it down, and dropped it burns on in the dirt a while (TORCH_BURN) before it
## gutters out. The stranger can stamp out a dropped one as he puts out a lantern.
## Nobody goes to light a torch again.
##
## A signal rocket (Turnout's, when a party turns out): a streak up from its stand,
## and its stars bursting high over the yard (higher than the eye follows), whose
## white light falls on everything under them for a few seconds, from the sky, so no
## wall stands in its way (a light of kind "sky": SKY_R, SKY_T).
## Fireworks (Fireworks: the party's show, from the same stand) are rockets too, in
## colour, flying a real arc to their place (Rocket._path, a light running along the
## ground under them, FW_TRACK_R) and bursting lower, on the screen right over what
## they light (Rocket.FW_HIGH), a flash at the bang (FW_FLASH_R, FW_FLASH_T), their light after
## smaller and shorter (FW_R, FW_T); and low enough that a wall close by between a man
## and the burst keeps him in its shadow (FW_SHADE, "shade").
##
## What the stranger sees of them (sight_of): the dark hides the gang from him too,
## only less, for he looks harder than they do. Near him (SEE), or stood in any light
## at all (a lantern, a torch, a fire, a muzzle flash, a match), a man's seen as he is,
## from anywhere on the screen; further out (SEE_SHAPE) he's a dark shape with the moon
## on its rim, fading the further out he is, someone there and which way he walks, not
## who, and nothing on him: no cone, no marks over his head, no outline through a wall;
## past that, nothing, unless a light falls on him. A cigar's ember shows at any range. Townsfolk, guests and the
## dead the same. A level's "see": [seen, shape] stands over the two, and so does a
## --night-see=150,280 for a playtest. Clouds over the moon would shrink both (`moon`);
## the dawn widens them to the day. It's all only how they're drawn: nothing in the
## game asks it, so it may go by the wall clock.
##
## The dawn (the night's "dawn": [when, how long], game seconds): the moon's blue goes
## grey and pink and then the sun's up, and with it everything the night gave the
## stranger is gone. A man's eyes come back to him slowly over the whole of it, the
## light he sees by in the dark growing toward his day's reach as the sky does (reach),
## and his cone drawn the same. Once it's as good as day (SUN_UP), every man with a
## lantern or a torch puts it out when he gets round to it, each in his own time
## (DOUSE_AFTER, on his own dice): a torch thrown down smoking in the dirt, a lantern
## blown out and put by; nobody lights one again, or a doused lamp, by day. The
## porch lamps and the fires are left to burn on into the morning: by day they light
## nothing anyone needs. Without one, the night lasts.
##
## It draws itself: one rectangle over the view, multiplied into everything in the
## town beneath it (shaders/night_show.gdshader), its colour worked out once for each
## of the art's pixels into a light map the size of the view (a SubViewport,
## shaders/night.gdshader), from the lights given to it as a short list of points, so
## it costs the same on the web as anywhere, and the same however big the window. The pools come in a few
## hard steps, dithered on the art's own pixels, not a smooth glow. And it knows
## where the buildings stand (a map of them made once, from their sprites): a lamp
## behind a building lights the ground round it, never the building between it and
## the eye (the roof of a house a man walks behind with his lantern stays dark), and
## in the game a lamp's light doesn't carry through a wall.

static var rng := RandomNumberGenerator.new()   # (what a man says when he finds a light out)
static var dawn_rng := RandomNumberGenerator.new()   # (when each man puts his light out, sun up, and what he says)
const SHADER := preload("res://shaders/night.gdshader")
const SHOW := preload("res://shaders/night_show.gdshader")
const Z := 35               # over the town and everyone in it; under the ghosts (40) and the snow (60)
const MAX_LIGHTS := 48      # (the shader's)
const WARM := Color(1.0, 0.78, 0.5)
const FIRE := Color(1.0, 0.62, 0.32)
const FLASH_COL := Color(1.0, 0.9, 0.7)
const PORCH := 72.0         # px across the ground a porch lantern lights
const CARRIED := 62.0       # and a lantern in a man's hand
const DROPPED := 48.0       # and one lying in the dirt
const TORCH := 95.0         # a torch held up (half as far again as a lantern)
const TORCH_DROPPED := 70.0 # and one burning in the dirt
const TORCH_BURN := 45.0    # s a dropped torch burns on before it gutters out
const CAMPFIRE := 90.0      # a full campfire (less as it burns down)
const SKY_R := 460.0        # a signal rocket's stars, over the yard
const SKY_T := 6.5          # s they hang and fall, burning down
const SKY_COL := Color(0.92, 0.95, 1.0)
const FW_R := 260.0         # px a firework's stars light, round where they burst over
const FW_T := 4.0           # s they hang and fall
const FW_FLASH_R := 420.0   # px the bang's flash lights, all round where it bursts
const FW_FLASH_T := 0.35    # s, as hard as day, then gone
const FW_SHADE := 40.0      # px: tight in behind a wall from a firework's burst, a man's in its shadow
const FW_TRACK_R := 42.0    # px of ground a firework's lit under it as it flies, running toward where it'll burst
const LIT := 0.5            # light this strong, and a man's seen as far as by day
const DIM := 0.1            # and under this he's in the dark
const DAZZLE := 0.6         # of his near band a man standing in light sees into the dark
const DAZZLED := 0.55       # standing in light this strong, he is
const CARRY_SEE := 120.0    # px a man sees into the dark by the lantern in his hand (his near band's 95)
const TORCH_SEE := 135.0    # and by a torch held up
const DOUSE_REACH := 24.0   # px from the stranger's feet to the ground under the lantern
const DOUSE_T := 0.7        # s of E held to put one out
const RELIGHT_T := 3.0      # s for a man to get one going again
const RELIGHT_STRIKE := 0.6 # s in, the match
const NOTICE := 0.6         # of a man's sight he notices a light gone out from
const OCC_SCALE := 0.5      # the buildings' map: its pixels to a world pixel
const SEE := 150.0          # px from the stranger he sees a man by the moon alone (their near band's 95)
const SEE_SHAPE := 280.0    # and makes out a shape, no more (the view's 640 across)
const SEE_EASE := 0.25      # s for a man to come all the way out of the dark, or go back into it
const SEE_HOLD := 0.5       # s he stays seen after a light's fallen on him (a muzzle flash is 0.09)
const SEE_EVERY := 3        # frames between working out each man's band (taken in turns)
const SUN_UP := 0.1         # dark_now() under this and it's as good as day: the lights go out
const DOUSE_AFTER := Vector2(5.0, 60.0)   # s after sun-up a man gets round to putting his out
const SUN_LINES := ["Sun's up.", "Long night...", "¡Ya amaneció!", "About time.", "Hell of a party."]
# How high each kind of light hangs, px up from its spot on the ground (a world px a
# 1/15.7 m): the light reaches up that far too, so the post or the porch it hangs from,
# and the lantern, are lit by it and don't stand black in their own pool (a look only).
const HANGS := {"porch": 42.0, "carried": 22.0, "dropped": 4.0, "fire": 20.0, "torch": 34.0, "sky": 200.0}
# The short lights: [radius, strength, seconds].
const FLASHES := {"shot": [80.0, 1.0, 0.09], "blast": [280.0, 1.0, 0.45], "match": [26.0, 0.7, 1.4]}

var game: Node
var dawn := Vector2.INF     # when it starts coming up, and how long it takes (game s)
var lights: Array[Dictionary] = []
var douse_t := 0.0
var _mat: ShaderMaterial   # the light map's: the lights, the buildings' map, the dark
var _show: ShaderMaterial  # the night's over the town: the light map, multiplied in
var _map: SubViewport      # the light map, a world pixel to its pixel
var _paint: ColorRect      # (filling it, through _mat)
var occ_origin := Vector2.ZERO   # the buildings' map: where its corner is in the town
var see := Vector2(SEE, SEE_SHAPE)   # the stranger's bands after dark (a level's "see", --night-see)
var moon := 1.0             # how much of the moon's out: clouds over it shrink his bands (none yet)
var _sight_frame := 0
var _pools: Array[Vector4] = []   # (drawn_light's: the lights on this frame)
var _pool_hangs := PackedFloat32Array()
var _pool_torch: Array[bool] = []
var _pools_frame := -1
var _skies: Array[Dictionary] = []   # (skies': the rockets' lights on this frame)
var _skies_frame := -1
var _see_t := 0.0           # (the clock the easing runs on, and the light's hold)
var sun_up_at := INF        # game s the sun came up (SUN_UP), once it has

func setup(g: Node, cfg: Dictionary) -> void:
	game = g
	if cfg.has("dawn"):
		dawn = Vector2(cfg["dawn"][0], cfg["dawn"][1])
	if Engine.has_meta("dawn"):   # (a test's, to bring it on early)
		var d: Array = Engine.get_meta("dawn")
		dawn = Vector2(d[0], d[1])
	configure(cfg)
	z_index = Z
	z_as_relative = false
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_map = SubViewport.new()
	_map.disable_3d = true
	_map.transparent_bg = false
	_map.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_map.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_map.size = Vector2i(8, 8)
	_paint = ColorRect.new()
	_paint.material = _mat
	_map.add_child(_paint)
	add_child(_map)
	_show = ShaderMaterial.new()
	_show.shader = SHOW
	_show.set_shader_parameter("lightmap", _map.get_texture())
	material = _show
	_map_buildings()
	for item in game.breakables.fragile:
		if item["kind"] == "lantern":
			_add({"kind": "porch", "at": item["at"], "r": PORCH, "item": item})
	for f in game.fires:
		_add({"kind": "fire", "at": f.global_position, "r": CAMPFIRE * f.size, "fire": f, "tint": FIRE})
	var patrols: bool = cfg.get("patrol_lanterns", true)
	for e in game.enemies:
		if e.tdata.get("torch", false):
			carry_torch(e)
		elif e.tdata.get("lantern", patrols and e.patrol.size() > 1):
			carry(e)


func _add(l: Dictionary) -> Dictionary:
	var d := {"kind": "", "at": Vector2.ZERO, "r": 60.0, "k": 1.0, "tint": WARM, "out": false,
		"until": INF, "relighter": null, "lamp": null, "torch": false, "shade": false}
	d.merge(l, true)
	lights.append(d)
	_pools_frame = -1   # (drawn_light's gathered again, this one with them)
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


## A torch up in this man's left hand, his pistol in the other (Enemy.take_torch); a
## man with no pistol, or a body never baked holding one, carries a drawn one and
## lets it drop when he goes for his gun, as he would a lantern.
func carry_torch(e: Enemy) -> Dictionary:
	var l := _add({"kind": "carried", "torch": true, "man": e, "r": TORCH, "tint": FIRE})
	e.lamp = l
	if e.take_torch():
		var f := Flame.new()   # (the flame on the baked torch's head, alive)
		f.man = e
		e.add_child(f)
		l["flame"] = f
	else:
		_lamp_for(l, e)
	return l


## A man turning out (Turnout): whatever lantern he had put by, and a torch lit off a
## match.
func take_up_torch(e: Enemy) -> Dictionary:
	if not e.lamp.is_empty():
		if e.lamp["torch"]:
			return e.lamp
		_put_by(e)
	flash(e.global_position + e.facing * 6.0, "match")
	return carry_torch(e)


## A signal rocket up from `from`, its stars bursting high over `over` (Turnout): its
## light comes once it bursts, and fades as they fall. Or a firework (`colour` given:
## the party's show, see Fireworks): up faster, a hard flash all round at the bang, and
## its coloured stars' light after, smaller and shorter (FW_R, FW_T).
func rocket(from: Vector2, over: Vector2, colour := Color(0, 0, 0, 0)) -> Dictionary:
	var fw := colour.a > 0.0
	var r := Rocket.new()
	r.night = self
	r.from = from
	r.over = over
	r.t0 = game.clock
	var rise := Rocket.RISE
	if fw:
		rise = Rocket.FW_RISE
		r.rise = rise
		r.life = FW_T
		r.col = colour
		r.high = Rocket.FW_HIGH
		_add({"kind": "flash", "at": from, "r": FW_TRACK_R, "k": 0.6, "tint": FLASH_COL.lerp(colour, 0.35),
			"until": game.clock + rise, "track": [from, over, game.clock, rise]})   # (its light on the ground under it, on its way)
		_add({"kind": "sky", "at": over, "r": FW_FLASH_R, "k": 1.0, "tint": SKY_COL.lerp(colour, 0.2), "shade": true,
			"from": game.clock + rise, "until": game.clock + rise + FW_FLASH_T})   # (the bang's flash, over everything round)
	game.world.add_child(r)
	return _add({"kind": "sky", "at": over, "r": FW_R if fw else SKY_R, "k": 1.0, "shade": fw,
		"tint": SKY_COL.lerp(colour, 0.45) if fw else SKY_COL,
		"from": game.clock + rise, "until": game.clock + rise + (FW_T if fw else SKY_T)})


## His lantern out and put by: gone from his hand, his gun hand his own again.
func _put_by(e: Enemy) -> void:
	var l: Dictionary = e.lamp
	lights.erase(l)
	if is_instance_valid(l["lamp"]):
		l["lamp"].queue_free()
	if e.anim_gun == "lantern":
		e.anim_gun = ""
		e._hands_empty = false
	e.lamp = {}


## Sun's up, and he gets round to it: a torch thrown down in the dirt, out and
## smoking; a lantern blown out and put by.
func _put_out(l: Dictionary) -> void:
	var e: Enemy = l["man"]
	if l["torch"]:
		_drop(l)
		e.put_torch_down()   # (his long gun off his back again: it's day)
		l["out"] = true
		l["day"] = true   # (nobody's to light it again, or stamp it out)
		var lamp = l["lamp"]
		if is_instance_valid(lamp):
			lamp.smoke_from = game.clock
	else:
		_put_by(e)
	game.stats["lights out at sunup"] = game.stats.get("lights out at sunup", 0) + 1
	if e.shout_t <= 0.0 and dawn_rng.randf() < 0.3:
		e._say(SUN_LINES[dawn_rng.randi() % SUN_LINES.size()])


## The sun's up: as good as day, the lights put out.
func sun_up() -> bool:
	return game.clock >= sun_up_at


func _lamp_for(l: Dictionary, parent: Node) -> Lamp:
	var lamp := Lamp.new()
	lamp.night = self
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
	if l["out"] or smashed(l) or game.clock > l["until"] or game.clock < l.get("from", -INF):
		return false
	if l["kind"] == "fire":
		return is_instance_valid(l["fire"]) and l["fire"].lit()
	return true


## Its glass shot out: dark for good, whether it was burning or put out by hand first.
static func smashed(l: Dictionary) -> bool:
	return l["kind"] == "porch" and l["item"]["state"] > 0


func where(l: Dictionary) -> Vector2:
	if l.has("track"):   # (a firework in flight: the ground under it)
		var tr: Array = l["track"]
		return Rocket.ground(tr[0], tr[1], clampf((game.clock - tr[2]) / tr[3], 0.0, 1.0))
	if l["kind"] == "carried":
		var e: Enemy = l["man"]
		return e.global_position + e.facing * 8.0
	return l["at"]


func strength(l: Dictionary) -> float:
	if l["kind"] == "fire":
		return clampf(l["fire"].fuel * 1.6, 0.0, 1.0)
	if l["kind"] == "sky":   # (the stars burning down as they fall)
		return l["k"] * (1.0 - smoothstep(0.45, 1.0, (game.clock - l["from"]) / (l["until"] - l["from"])))
	return l["k"]


## How strongly the lamps and fires light this spot, by night (0 .. 1); `own` (a man's
## own light in his hand) not counted.
func lamplight(pos: Vector2, own: Dictionary = {}) -> float:
	var m := 0.0
	for l in lights:
		if is_same(l, own):
			continue
		var p := where(l)
		var r: float = l["r"]
		var rel := pos - p
		if absf(rel.x) >= r or absf(rel.y) * 2.0 >= r:
			continue   # (well out of its pool: the cheap test first, it's asked a lot)
		var d := (rel * Vector2(1.0, 2.0)).length()
		if d >= r or not is_on(l):
			continue
		var k := minf(falloff(l["torch"], d / r), 1.0) * strength(l)
		if k <= m:
			continue   # (no brighter than one already found: no need to look for a wall)
		if l["kind"] == "sky":
			if l["shade"] and _shaded(pos, p):
				continue   # (a firework's not so high: tight behind a wall from it, he's in its shadow)
		elif rel.length_squared() > 16.0 and not game.line_of_sight(p, pos, false):
			continue   # (a wall between; the signal rocket's light comes down from over them)
		m = k
	return m


## Whether `pos` is in a wall's shadow from a firework bursting over `burst`: a wall
## close by (FW_SHADE) between him and it. Further out from the wall the light falls
## over it onto him.
func _shaded(pos: Vector2, burst: Vector2) -> bool:
	var to := burst - pos
	if to.length() <= FW_SHADE:
		return false
	return not game.ray(pos, pos + to.normalized() * FW_SHADE, Iso.LAYER_WALL).is_empty()


## How strong a light is at `t` of the way out to the edge of its pool (the shader's
## curve): a lantern or a fire lights evenly, falling off only toward the edge; a
## torch is white-hot round the flame (over 1: the shader's glare) and thins out to a
## weak tail, where a man's only half seen.
static func falloff(torch: bool, t: float) -> float:
	if torch:
		return maxf(1.3 * (1.0 - smoothstep(0.05, 0.5, t)), 0.3 * (1.0 - smoothstep(0.35, 1.0, t)))
	return 1.0 - smoothstep(0.3, 1.0, t)


## How well lit this spot is, the daylight counted: 0 the dark .. 1 as by day.
func light_at(pos: Vector2) -> float:
	return maxf(1.0 - dark_now(), lamplight(pos))


## A man standing in light this strong, by night, has his eyes on it (any dazzle at
## all: from the dark easing under 0.7, less and less of it as the dawn comes up).
func dazzled(pos: Vector2) -> bool:
	return dazzle(pos) < 1.0


## How much of his near band a man standing here sees into the dark by: DAZZLE in
## light this strong, by night; all of it as the dawn comes up, a little at a time.
## `own`, the light in his own hand, never dazzles him: he holds it up and looks
## past it (see see_by).
func dazzle(pos: Vector2, own: Dictionary = {}) -> float:
	var dk := dark_now()
	if dk <= 0.3 or lamplight(pos, own) <= DAZZLED:
		return 1.0
	return lerpf(1.0, DAZZLE, smoothstep(0.3, 0.7, dk))


## How far a man sees into the dark by the light in his hand (`lamp`, Enemy.lamp):
## a lantern, CARRY_SEE; a torch, TORCH_SEE, the further for being held up and
## brighter; nothing in his hand (or it's out), 0.
func see_by(lamp: Dictionary) -> float:
	if lamp.is_empty() or not is_on(lamp):
		return 0.0
	return TORCH_SEE if lamp["torch"] else CARRY_SEE


## How lit this spot is as the screen draws it (the shader's sum, without its steps):
## a pool reaching round a corner, and up the post a lantern hangs from, so a man
## stood where the stranger sees light shows, and one where he sees dark doesn't.
func drawn_light(pos: Vector2) -> float:
	if _pools_frame != Engine.get_process_frames():
		_gather_pools()
	var m := 0.0
	for i in _pools.size():
		var l: Vector4 = _pools[i]   # x, y, radius, strength
		var rel := pos - Vector2(l.x, l.y)
		if rel.y < 0.0:   # (up the post to the lantern: as lit as the ground under it)
			rel.y = minf(0.0, rel.y + _pool_hangs[i])
		if absf(rel.x) >= l.z or absf(rel.y) * 2.0 >= l.z:
			continue
		var d := (rel * Vector2(1.0, 2.0)).length()
		if d < l.z:
			m = maxf(m, minf(falloff(_pool_torch[i], d / l.z), 1.0) * l.w)
	return m


## The lights on, once a frame, as drawn_light goes through them (asked for every man).
func _gather_pools() -> void:
	_pools_frame = Engine.get_process_frames()
	_pools.clear()
	_pool_hangs.clear()
	_pool_torch.clear()
	for l in lights:
		if not is_on(l):
			continue
		var p := where(l)
		_pools.append(Vector4(p.x, p.y, l["r"], strength(l)))
		_pool_hangs.append(HANGS.get("torch" if l["torch"] and l["kind"] == "carried" else l["kind"], 0.0))
		_pool_torch.append(l["torch"])


## The rockets' lights up now (a signal rocket's, the fireworks'), gathered once a
## frame: every cone on the screen asks, to draw where one lets its man see as by day.
func skies() -> Array[Dictionary]:
	if _skies_frame != Engine.get_process_frames():
		_skies_frame = Engine.get_process_frames()
		_skies.clear()
		for l in lights:
			if l["kind"] == "sky" and is_on(l):
				_skies.append(l)
	return _skies


## How strongly the rockets light this spot (0 .. 1), as lamplight counts them, but
## for a firework's wall shadow: a look only (the cones', VisionCone._sky_band), asked
## too often to cast a ray for it, and the cone stops at the walls anyway.
func skylight(pos: Vector2) -> float:
	var m := 0.0
	for l in skies():
		var r: float = l["r"]
		var at: Vector2 = l["at"]
		var d := ((pos - at) * Vector2(1.0, 2.0)).length()
		if d < r:
			m = maxf(m, minf(falloff(false, d / r), 1.0) * strength(l))
	return m


## How far this man sees someone at `pos`, by its light: `full` in a pool of light
## or by day, out to his near band (less, dazzled) in the dark; and as the dawn comes
## up, further into the dark the lighter the sky, a little more every moment of it.
func reach(near: float, pos: Vector2, full: float) -> float:
	var dk := dark_now()
	if dk <= 0.0:
		return full
	return lerpf(minf(near, full), full, maxf(1.0 - dk, smoothstep(DIM, LIT, lamplight(pos))))


## How far into the dark a man sees now, lamps aside (his cone's dark band, as drawn):
## his near band by night, and out toward `full` as the sky lightens.
func dark_band(near: float, full: float) -> float:
	return lerpf(minf(near, full), full, 1.0 - dark_now())


## The stranger's bands after dark: SEE and SEE_SHAPE, a level's "see" over them, and
## a --night-see (or the night_see meta, for tests) over that.
func configure(cfg: Dictionary) -> void:
	see = Vector2(SEE, SEE_SHAPE)
	if cfg.has("see"):
		see = Vector2(cfg["see"][0], cfg["see"][1])
	see = parse_see(str(Engine.get_meta("night_see", game._args.get("night-see", ""))), see)


## "150,280" (a --night-see): the stranger's two bands after dark, or `fallback` if
## that isn't two numbers.
static func parse_see(arg: String, fallback: Vector2) -> Vector2:
	var parts := arg.split(",")
	if parts.size() != 2 or not parts[0].strip_edges().is_valid_float() or not parts[1].strip_edges().is_valid_float():
		return fallback
	var v := Vector2(parts[0].to_float(), parts[1].to_float())
	return Vector2(v.x, maxf(v.x, v.y))


## The stranger's two bands now: by the moon, shrunk under cloud, wide by day.
func see_now() -> Vector2:
	var dk := dark_now()
	if dk <= 0.0:
		return Vector2.INF
	return see * moon / dk


## What the stranger makes of `a` (a man, a guest, a body) at `pos`: 2 seen (near
## him, or a light on him), 1 a dark shape (further out, fading: shape_fade), 0 nothing.
func sight_of(a: Node2D, pos: Vector2) -> int:
	var p: Node2D = game.player
	if p == null:
		return 2
	var bands := see_now()
	var d := pos.distance_to(p.global_position)
	if d <= bands.x or drawn_light(pos) > DIM:
		return 2
	return 1 if d <= bands.y else 0


## How much of a shape `d` px off is drawn: all of it at the seen band's edge, less
## the further out, and nothing at the far edge, so a man walking off into the dark
## fades away rather than being there one moment and gone the next.
func shape_fade(d: float) -> float:
	var bands := see_now()
	return clampf(inverse_lerp(bands.y, bands.x, d), 0.0, 1.0)


## Every man, guest and body drawn as the stranger makes them out (sight_of), eased
## from what he was; a few worked out each frame.
func _see(delta: float, dk: float) -> void:
	var people: Array = []
	people.append_array(game.enemies)
	people.append_array(game.civilians)
	_see_t += delta
	var now := _see_t
	var view: Rect2 = game.view_rect(60.0)
	var step := delta / SEE_EASE * 2.0
	_sight_frame += 1
	for i in people.size():
		var a: Actor = people[i]
		var want := 2.0
		if dk > 0.0 and game.player:
			if not view.has_point(a.global_position) and a.has_meta("sight_want"):
				continue   # (off the screen: nothing of him drawn to ease)
			if (i + _sight_frame) % SEE_EVERY != 0 and a.has_meta("sight_want"):
				want = a.get_meta("sight_want")
			else:
				var t := sight_of(a, a.global_position)
				if t == 2 and a.global_position.distance_to(game.player.global_position) > see_now().x:
					a.set_meta("sight_lit", now + SEE_HOLD)   # (lit: kept a moment, so a flash shows him)
				elif t < 2 and a.get_meta("sight_lit", -1.0) > now:
					t = 2
				want = float(t)
				if t == 1:   # (a shape, fading the further out he is, to nothing at the band's edge)
					want = shape_fade(a.global_position.distance_to(game.player.global_position))
				a.set_meta("sight_want", want)
		a.dark_seen = move_toward(a.dark_seen, want, step)
		a.draw_sight()
		if a is Enemy:
			var e: Enemy = a
			e.cone.modulate.a = clampf(a.dark_seen - 1.0, 0.0, 1.0)   # (a shape has no cone)
			if e.habits.ember:   # (unseen, the cigar's ember is all of him, and it glows over the dark)
				var bare := a.dark_seen < 1.5
				e.habits.ember.z_as_relative = not bare
				e.habits.ember.z_index = Z + 1 if bare else 1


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
	if sun_up():
		return {}   # (who lights a lamp by day)
	for l in lights:
		if not l["out"] or smashed(l) or l["relighter"] != null or l["torch"]:
			continue
		var p := where(l)
		var to := p - e.global_position
		if to.length() > e.view_range() * NOTICE * float(e.tdata.get("keen", 1.0)) or absf(e.facing.angle_to(to)) > e.half_fov():
			continue
		if game.line_of_sight(e.global_position, p, false):
			return l
	return {}


## Lit again (a man's match, at the end of his errand). Not by day: a man who set off
## for it before the sun came up gets there and leaves it be.
func relight(l: Dictionary) -> void:
	if sun_up():
		l["relighter"] = null
		return
	l["out"] = false
	l["relighter"] = null
	game.stats["lights relit"] = game.stats.get("lights relit", 0) + 1


# ------------------------------------------------------------------ the frame

func _physics_process(_delta: float) -> void:
	if sun_up_at == INF and dark_now() <= SUN_UP:
		sun_up_at = game.clock
	var up := sun_up()
	var douse: Array = []   # (put out once the list's been gone through)
	for l in lights:   # (each man's own time to get round to it, in the list's order: the same each run)
		if up and l["kind"] == "carried" and not l.has("douse_at"):
			l["douse_at"] = game.clock + dawn_rng.randf_range(DOUSE_AFTER.x, DOUSE_AFTER.y)
	var i := lights.size() - 1
	while i >= 0:
		var l: Dictionary = lights[i]
		if l["kind"] in ["flash", "sky"] and game.clock > l["until"]:
			lights.remove_at(i)
		elif l["kind"] == "carried":
			var e: Enemy = l["man"]
			if not e.alive or e.st == Enemy.St.COMBAT and e.anim_gun != "torch":
				_drop(l)
			elif up and game.clock >= l["douse_at"] and e.st != Enemy.St.COMBAT and not e.downed:
				douse.append(l)
		var by = l["relighter"]
		if by != null and (not is_instance_valid(by) or not by.alive or by.st != Enemy.St.ERRAND or by.errand != "relight"):
			l["relighter"] = null   # (he went down, or had something else to see to)
		i -= 1
	for l in douse:
		_put_out(l)


## Down it goes, lit, where he stood (his gun wanted, or him gone).
func _drop(l: Dictionary) -> void:
	var e: Enemy = l["man"]
	l["kind"] = "dropped"
	l["at"] = e.global_position + e.facing * 6.0 + Vector2(0, 2)
	l["r"] = DROPPED
	if l["torch"]:   # (burning on in the dirt a while)
		l["r"] = TORCH_DROPPED
		l["until"] = game.clock + TORCH_BURN
		if e.anim_gun == "torch":
			e.anim_gun = ""
	e.lamp = {}
	if is_instance_valid(l.get("flame")):
		l["flame"].queue_free()   # (it's in the dirt now: the Lamp draws it there)
	l.erase("flame")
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


func _process(delta: float) -> void:
	var dk := dark_now()
	visible = dk > 0.0
	_map.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	_see(delta, dk)
	if not visible:
		return
	_fit_map()
	var view: Rect2 = game.view_rect(140.0)
	var packed: Array[Vector4] = []
	var tints: Array[Vector3] = []
	var heights := PackedFloat32Array()
	var shapes := PackedFloat32Array()
	var t := Time.get_ticks_msec() / 1000.0   # (only the flicker: a look)
	for l in _to_draw(view):
		var p := where(l)
		var k := strength(l)
		var r: float = l["r"]
		if l["torch"]:   # (a flame in the open air: it leaps and sinks)
			var w := sin(t * 11.0 + p.x * 0.1) * sin(t * 6.7 + p.y) + 0.4 * sin(t * 23.0 + p.y * 0.3)
			k *= 0.84 + 0.12 * w
			r *= 1.0 + 0.05 * w
		elif l["kind"] in ["fire", "carried", "dropped"]:
			k *= 0.93 + 0.07 * sin(t * 9.0 + p.x * 0.1) * sin(t * 5.3 + p.y)
		packed.append(Vector4(p.x, p.y, r, k))
		var c: Color = l["tint"]
		tints.append(Vector3(c.r, c.g, c.b))
		heights.append(HANGS.get("torch" if l["torch"] and l["kind"] == "carried" else l["kind"], 0.0))
		shapes.append(2.0 if l["kind"] == "sky" else 1.0 if l["torch"] else 0.0)
	var n := packed.size()
	packed.resize(MAX_LIGHTS)   # (the shader's arrays are of a size: the rest go unread)
	tints.resize(MAX_LIGHTS)
	heights.resize(MAX_LIGHTS)
	shapes.resize(MAX_LIGHTS)
	_mat.set_shader_parameter("lights", packed)
	_mat.set_shader_parameter("heights", heights)
	_mat.set_shader_parameter("shapes", shapes)
	_mat.set_shader_parameter("tints", tints)
	_mat.set_shader_parameter("count", n)
	_mat.set_shader_parameter("dark", dk)
	queue_redraw()


## The lights on the screen, as many as the shader takes: the short ones (a flash, a
## rocket) and the torches first, then the nearest the stranger, so with a turned-out
## party's torches about it's the far lanterns at the edge of the view that go unlit
## on the screen (only on the screen: the game still counts them all).
func _to_draw(view: Rect2) -> Array:
	var near: Vector2 = game.player.global_position if game.player else view.get_center()
	var cands: Array = []
	for l in lights:
		if not is_on(l):
			continue
		var p := where(l)
		if not view.grow(l["r"]).has_point(p):
			continue
		var pri := p.distance_squared_to(near)
		if l["kind"] in ["flash", "sky"]:
			pri = -2.0
		elif l["torch"]:
			pri = -1.0 - 1.0 / (1.0 + pri)   # (the torches among themselves nearest first, too)
		cands.append([pri, l])
	if cands.size() > MAX_LIGHTS:
		cands.sort_custom(func(a, b): return a[0] < b[0])
		cands.resize(MAX_LIGHTS)
	return cands.map(func(c): return c[1])


func _draw() -> void:
	draw_rect(game.view_rect(8.0), Color.WHITE)


## The light map over what's drawn this frame (the rectangle _draw puts over the view):
## its corner on a whole world pixel, so each of its pixels is one of the town's.
func _fit_map() -> void:
	var r: Rect2 = game.view_rect(8.0)
	var corner := r.position.floor()
	var size := Vector2i((r.end - corner).ceil()) + Vector2i.ONE
	if _map.size != size:
		_map.size = size
		_paint.size = Vector2(size)
	_mat.set_shader_parameter("origin", corner)
	_show.set_shader_parameter("origin", corner)
	_show.set_shader_parameter("size", Vector2(size))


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
		for s in LongSprite.strips(spr):   # (a long one has its place strip by strip)
			var x0 := roundi((spr.position.x + s["x0"] * spr.scale.x - r.position.x) * OCC_SCALE)
			var x1 := roundi((spr.position.x + s["x1"] * spr.scale.x - r.position.x) * OCC_SCALE)
			fill.fill_rect(Rect2i(x0, 0, x1 - x0, wh.y), Color(spr.position.y + s["y"] * spr.scale.y, 0, 0, 1))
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
	const SMOKE_T := 12.0   # s a torch thrown down smokes
	var light: Dictionary
	var night: Night
	var smoke_from := INF   # (game s it was put out: a wisp going up off it a while)

	func _process(_delta: float) -> void:
		if light["kind"] == "carried":
			var e: Enemy = light["man"]
			var side := 1.0 if e.facing.x >= 0.0 else -1.0
			position = Vector2(5.0 * side, -18.0 if light["torch"] else -11.0) + e.facing * 2.0
			z_index = -1 if e.facing.y < -0.3 else 0   # (behind him, walking away)
		queue_redraw()

	func _draw() -> void:
		var lying: bool = light["kind"] == "dropped"
		var on: bool = night.is_on(light) if night else not light["out"] and not Night.smashed(light)
		if light["torch"]:
			_draw_torch(lying, on)
			return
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

	## A torch: a stave, its head black with pitch, and while it burns a flame off it
	## (up from a man's hand, or licking along it in the dirt).
	func _draw_torch(lying: bool, on: bool) -> void:
		var wood := Color(0.36, 0.26, 0.16)
		var head := Color(0.16, 0.12, 0.09)
		var t := Time.get_ticks_msec() / 1000.0   # (the flicker: a look)
		if lying:
			draw_line(Vector2(-5.0, 1.0), Vector2(3.0, -1.0), wood, 1.6)
			draw_circle(Vector2(4.0, -1.2), 1.6, head)
			if on:
				Flame.flame(self, Vector2(4.2, -1.0), 9.0, t, position.x, 0.5)   # (licking along it, low)
			elif night and smoke_from != INF and night.game.clock - smoke_from < SMOKE_T:   # (only one put out at sunup)
				var k := clampf(1.0 - (night.game.clock - smoke_from) / SMOKE_T, 0.0, 1.0)
				_draw_smoke(Vector2(4.0, -2.0), k, t)
				draw_circle(Vector2(4.0, -1.2), 0.9, Color(0.9, 0.35, 0.1, 0.8 * k))   # (the pitch still glowing)
			return
		draw_line(Vector2(0, 3.0), Vector2(0, -6.0), wood, 1.6)
		draw_circle(Vector2(0, -6.5), 1.6, head)
		if on:
			Flame.flame(self, Vector2(0, -7.0), Flame.SIZE, t, position.x)


	## Grey puffs drifting up off a torch just put out, thinning as it goes cold
	## (`k` 1 .. 0). A look, on the wall clock.
	func _draw_smoke(at: Vector2, k: float, t: float) -> void:
		for j in 5:
			var p := fposmod(t * 0.45 + j * 0.2, 1.0)
			var sway := sin(t * 1.7 + j * 2.1) * 2.5 * p + 3.0 * p
			var c := Color(0.62, 0.6, 0.58, 0.55 * k * (1.0 - p))
			draw_circle(at + Vector2(sway, -22.0 * p), 1.2 + 2.6 * p, c)


## A torch's flame, drawn live over the head of the torch baked in his hand (the
## frame's "flame" point: see tools/chars.py): tongues of red, orange and yellow that
## leap, sway and sink, and now and then a spark going up. A look only, on the wall
## clock.
class Flame extends Node2D:
	const SIZE := 12.0   # px tall at its tallest: a big flame, for the pool it throws
	var man: Enemy

	func _ready() -> void:
		z_index = 1   # (over his sprites: it's up above his hat)

	func _process(_delta: float) -> void:
		var at := man.flame_offset()
		visible = at != Vector2.INF
		if visible:
			position = at
		queue_redraw()

	func _draw() -> void:
		flame(self, Vector2.ZERO, SIZE, Time.get_ticks_msec() / 1000.0, float(man.get_instance_id() % 97))

	## A flame standing up from `at`, `size` px tall at its tallest; `low` squats it
	## (a torch lying in the dirt). `seed` keeps two flames from leaping in step.
	static func flame(ci: CanvasItem, at: Vector2, size: float, t: float, seed: float, low := 1.0) -> void:
		var layers := [[Color(0.9, 0.25, 0.06, 0.75), 1.0], [Color(1.0, 0.55, 0.14, 0.9), 0.72],
			[Color(1.0, 0.86, 0.42), 0.46], [Color(1.0, 0.98, 0.84), 0.22]]
		for i in layers.size():
			var c: Color = layers[i][0]
			var k: float = layers[i][1]
			var ph := seed + i * 1.7
			var h := size * k * low * (0.8 + 0.2 * sin(t * 13.0 + ph) + 0.1 * sin(t * 29.0 + ph * 2.0))
			var w := size * 0.36 * k * (0.9 + 0.1 * sin(t * 17.0 + ph))
			var sway := size * 0.22 * k * sin(t * 7.0 + ph) + size * 0.08 * sin(t * 19.0 + ph)
			var pts := PackedVector2Array([
				at + Vector2(-w, 0.0), at + Vector2(-w * 0.95, -h * 0.3), at + Vector2(-w * 0.55 + sway * 0.4, -h * 0.68),
				at + Vector2(sway, -h), at + Vector2(w * 0.5 + sway * 0.5, -h * 0.66), at + Vector2(w * 0.95, -h * 0.3),
				at + Vector2(w, 0.0), at + Vector2(0.0, w * 0.55)])
			ci.draw_colored_polygon(pts, c)
		for j in 2:   # (sparks off it, going up and out)
			var p := fposmod(t * 1.3 + seed * 0.37 + j * 0.5, 1.0)
			var drift := sin(seed + j * 3.1 + floorf(t * 1.3 + seed * 0.37 + j * 0.5) * 2.3) * size * 0.5
			ci.draw_rect(Rect2(at + Vector2(drift * p, -size * low * (1.0 + 1.6 * p)), Vector2(1, 1)),
				Color(1.0, 0.8, 0.4, 1.0 - p))


## A signal rocket (Night.rocket): a spitting streak up from its stand, and high over
## the yard (higher than the eye follows, mostly) a burst of white stars that spread,
## hang and fall burning down, a brighter one among them drifting slowest. Drawn over
## the night, as a light is. A look, on game time: the light it gives is the "sky"
## light in the list.
class Rocket extends Node2D:
	const RISE := 1.3          # s up, to the burst
	const HIGH := 640.0        # px over the yard it bursts
	const FW_RISE := 1.4       # s a firework takes: off fast and slowing, time to see it's coming his way
	const FW_HIGH := 140.0     # px over its place a firework bursts: still on the screen (it's ~350 tall), right over what it lights
	const STARS := 28
	var night: Night
	var from := Vector2.ZERO
	var over := Vector2.ZERO
	var t0 := 0.0
	var high := HIGH
	var rise := RISE
	var life := SKY_T          # s its stars burn
	var col := Color(0, 0, 0, 0)   # a firework's colour (none: the signal's white)

	func _ready() -> void:
		z_index = 41   # (over the night's dark, as a lamp's glow would be; under the snow)
		z_as_relative = false

	func _process(_delta: float) -> void:
		if night.game.clock - t0 > rise + life:
			queue_free()
		else:
			queue_redraw()

	func _draw() -> void:
		var t: float = night.game.clock - t0
		var top := over + Vector2(0.0, -high)
		if t < rise:
			var k := t / rise
			for i in 18:   # (the trail of sparks behind it, falling off as they cool)
				var kk := maxf(0.0, k - i * 0.014)
				var p := _path(kk, top) + Vector2(sin(i * 2.3 + t * 30.0) * i * 0.25, i * 0.6)
				var c := Color(1.0, 0.85 - i * 0.03, 0.5 - i * 0.025, 1.0 - i / 18.0)
				draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2) if i < 4 else Vector2(1, 1)), c)
			var head := _path(k, top)
			draw_circle(head, 4.0, Color(1.0, 0.8, 0.5, 0.35))
			draw_circle(head, 1.8, Color(1.0, 0.97, 0.88))
			return
		var b := t - rise   # since it burst
		if b < 0.3:   # (the flash of it)
			draw_circle(top, 14.0 + 50.0 * b / 0.3, Color(1.0, 1.0, 1.0, 0.7 * (1.0 - b / 0.3)))
		var left := 1.0 - b / life
		var fw := col.a > 0.0
		for i in STARS:   # each on its own way out, slowing, then falling as it burns down
			var a := i * 2.39996
			var sp := (70.0 + fmod(i * 37.0, 55.0)) * (1.25 if fw else 1.0)
			var out := (1.0 - exp(-b * (5.0 if fw else 2.4))) * sp   # (a firework's flung out hard)
			var fall := (14.0 * b + 5.0 * b * b) if fw else (22.0 * b + 7.0 * b * b)
			var p := top + Vector2(cos(a), sin(a) * 0.8) * out + Vector2(0.0, fall)
			var burn := clampf(left * 1.3 - fmod(i * 0.13, 0.3), 0.0, 1.0)
			if burn <= 0.0:
				continue
			var c := Color(0.95, 0.97, 1.0, burn)
			var tail := Color(1.0, 0.9, 0.7, burn * 0.5)
			if fw:   # (its own colour, white-hot at first; a few gold ones among them)
				c = Color(1.0, 0.86, 0.5) if i % 5 == 0 else col.lerp(Color.WHITE, clampf(0.5 - b, 0.0, 0.5))
				c.a = burn
				tail = Color(c.r, c.g, c.b, burn * 0.45)
			draw_line(p, p + Vector2(-cos(a) * 3.0, -2.0 - 3.0 * burn), tail, 1.0)
			if fw:   # (bigger, with a glow round each: they're the show)
				draw_line(p, p - Vector2(cos(a), sin(a) * 0.8) * 7.0 * burn, Color(c.r, c.g, c.b, burn * 0.35), 1.0)
				draw_circle(p, 3.5, Color(c.r, c.g, c.b, 0.22 * burn))
				draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3) if burn > 0.6 else Vector2(2, 2)), c)
				continue
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2) if burn > 0.5 else Vector2(1, 1)), c)
		if fw:
			return
		# the signal's own star, the bright one, coming down slowest
		var core := top + Vector2(sin(b * 0.7) * 10.0, 12.0 * b + 4.0 * b * b)
		var kc := clampf(left * 1.2, 0.0, 1.0)
		draw_circle(core, 10.0, Color(0.9, 0.95, 1.0, 0.25 * kc))
		draw_circle(core, 3.0, Color(1.0, 1.0, 1.0, kc))

	## Where a firework's over on the ground, `k` of the way through its flight: slow
	## to leave the stand (it's going up first), then over toward its place.
	static func ground(from_at: Vector2, to: Vector2, k: float) -> Vector2:
		return from_at.lerp(to, k * k)

	## Where it is, `k` of the way up: off the stand and curving over the yard. A
	## firework flies as it would: up off the stand like a shot, slowing as it climbs
	## (FW_HIGH at the top), its ground under it going over to its place; so even one
	## going south toward the eye climbs on the screen before it leans over.
	func _path(k: float, top: Vector2) -> Vector2:
		if col.a > 0.0:
			return ground(from, over, k) - Vector2(0.0, high * (1.0 - pow(1.0 - k, 3.0)))
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		return Vector2(lerpf(from.x, top.x, k), lerpf(from.y, top.y, e))
