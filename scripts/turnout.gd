class_name Turnout
extends Node
## A party's alarm, in two steps (the map's "turnout": Puente de Plata's yard).
##
## *A local stir*: trouble away from the party (a lantern out, a body found at the
## bridge or the mine head, a man missing from his post) is the business of the men
## near it. They go and look; the band plays on and the yard goes on drinking. A man
## of the night's watch whose mate at his post (within MATES of him) has been gone a
## while (MISS_T: killed and hauled off where nobody's seen him lying) asks after him
## and walks over to where he stood (Enemy.miss).
##
## *The party turns out* at trouble in the yard itself: a shot the band doesn't cover
## heard by one of the party's men, a body found or a killing seen within the party's
## reach (a guest's scream will do), one of the party's men seeing the stranger and
## opening up on him; or at the gang's alarm running high wherever the trouble was
## (ALARM_AT: the alarm's "sending men"). Then it's no party any more: the music
## stops, the guests, the waiters, the band and the girls run into the big house and
## stay there, and every man of the party (bar the forecourt's, who stay by Silverhand
## and his door: the map's "keep") takes a torch, if he's a man who carries one (a
## type's "torches"), and goes out in a search party of two or three to where the
## stranger was last seen or heard, and on to the bridge's spots (the map's "spots"),
## searching each a while, and at the last spot of his round he stays, torch and all.
## The drunk ones go still drunk. And the company sends up a signal rocket from its
## stand by the yard (the map's "rocket"): the nearest man runs to it and puts a match
## to it, and its stars hang over the yard a few seconds, lighting it white (see
## Night.rocket). Kill him on the way and there's no rocket that night.
##
## *The foreman's whistle*: while he's on his feet the whistle has them all out at
## once. With him dead it comes late and in pieces: no whistle; the men who heard or
## saw it for themselves turn out in a few seconds, the rest as word gets round
## (LATE_T), and the rocket goes up late; unless Silverhand, still standing, shouts the
## lot of them out (SHOUT_T on).
##
## All of it on game time, on its own dice (rng).

const ALARM_AT := 35.0        # the gang's alarm, and it turns out wherever the trouble is (game's SEND)
const TICK := 0.25            # s between looks
const TORCH_T := Vector2(0.5, 3.0)    # s after the whistle each man has his torch lit
const NEAR_T := Vector2(3.0, 10.0)    # no foreman: a man who heard or saw it himself
const LATE_T := Vector2(20.0, 40.0)   # no foreman: the rest, as word gets round
const NEAR := 300.0           # px from the trouble: near enough to know of it himself
const SHOUT_T := 30.0         # s on, Silverhand shouts out whoever isn't yet (no foreman)
const ROCKET_SOON := 0.5      # s after the whistle a man's sent running to the rocket
const ROCKET_LATE := Vector2(20.0, 30.0)   # and with no foreman
const LIGHT_T := 1.6          # s at the stand with a match before it goes
const LOOK_T := Vector2(8.0, 12.0)   # s a party searches each spot of its round
const LEGS := 3               # spots on a party's round; it stays at the last
const FIRST_OUT := 2          # parties that go first to where the trouble was
const PARTY := 3              # men to a party, at most
const WAIT := 15.0            # s a party waits at a spot for its stragglers
const MATES := 220.0          # px: men posted this close keep an eye out for each other
const MISS_T := Vector2(20.0, 30.0)  # s a mate's gone before he's missed
const MISS_EVERY := 1.0       # s between looks round for a missing mate
const FOLK_T := 0.6           # s after it turns out that the guests are sent in (those who saw it scream first)
const SLOTS := [Vector2.ZERO, Vector2(16.0, 7.0), Vector2(-16.0, 7.0)]   # px: a party's men round its spot

const WHISTLE_LINES := ["Turn out! Torches, all of you!", "On your feet! Get a light and get out there!"]
const OUT_LINES := ["Torches, boys!", "Get a light!", "He's out there somewhere!", "Come on, come on!", "Where is the bastard?"]
const SHOUT_LINES := ["Get out there, the lot of you! Torches!", "What am I paying you for? Out! Find him!"]

static var rng := RandomNumberGenerator.new()

var game: Node
var party_at := Vector2.ZERO  # the party's heart (tiles), and how far it reaches
var party_r := 0.0
var keep_at := Vector2.INF    # the forecourt (tiles), whose men stay by the house
var keep_r := 0.0
var stand := Vector2.INF      # the rocket's stand (screen)
var spots: Array[Vector2] = []   # the bridge's spots a party's round goes by (screen)
var men: Array[Enemy] = []    # the party's men: they're who turn out
var watch: Array[Enemy] = []  # the night's watch, away from the party
var mates := {}               # a watchman -> his mates at his post
var missed := {}              # a dead mate -> game.clock he'll be missed at (-1: asked after)

var out := false              # the party's turned out
var cause := ""
var at := Vector2.ZERO        # where the trouble was
var since := 0.0              # game.clock it turned out
var whistled := false
var shout_at := INF           # (no foreman) when Silverhand shouts them out
var due := {}                 # a man still to turn out -> game.clock he does
var parties: Array = []       # {men, route (screen), leg, first (clock the first got to the leg's spot), posted}
var rocket := ""              # "", "running", "up", "stopped", "none"
var rocket_due := INF
var runner: Enemy = null
var burst_at := INF           # game.clock the rocket bursts (its bang)
var folk_at := INF            # game.clock the party's folk are sent in
var _tick := 0.0
var _miss_t := 0.0


func setup(g: Node, d: Dictionary) -> void:
	game = g
	name = "Turnout"
	var pt: Dictionary = g.level.get("party", {})
	party_at = Vector2(pt.get("x", 0.0), pt.get("y", 0.0))
	party_r = float(pt.get("r", 0.0))
	if d.has("keep"):
		keep_at = Vector2(d["keep"][0], d["keep"][1])
		keep_r = float(d["keep"][2])
	if d.has("rocket"):
		stand = Iso.to_screen(Vector2(d["rocket"][0], d["rocket"][1]))
	for s in d.get("spots", []):
		spots.append(Iso.to_screen(Vector2(s[0], s[1])))
	for e: Enemy in g.enemies:
		if not e.revealed or e.indoors or e.tdata.get("coordinator", false) or not e.tdata.get("turns_out", true):
			continue   # (Silverhand sends men, and the detective goes his own way)
		var gp := Iso.to_grid(e.home)
		if keep_r > 0.0 and gp.distance_to(keep_at) <= keep_r:
			continue
		if gp.distance_to(party_at) <= party_r:
			men.append(e)
		else:
			watch.append(e)
	for e in watch:
		mates[e] = watch.filter(func(o: Enemy) -> bool: return o != e and o.home.distance_to(e.home) < MATES)


## A spot within the party's reach.
func in_party(pos: Vector2) -> bool:
	return Iso.to_grid(pos).distance_to(party_at) <= party_r


func is_party_man(e: Enemy) -> bool:
	return not out and e in men


## A body found: among the guests, it turns the party out.
func body_found(pos: Vector2) -> void:
	if in_party(pos):
		trouble(pos, "body")


## Trouble at the party (or the alarm high): the whole party turns out.
func trouble(pos: Vector2, why: String) -> void:
	if out or game.state != "play":
		return
	out = true
	cause = why
	at = pos
	since = game.clock
	game.stats["turned out"] = game.clock
	game.stats["turnout cause"] = why
	if game.band:
		game.band.stop()
	folk_at = game.clock + FOLK_T   # (a beat for whoever saw it to cry murder first: else they'd run without a word)
	var fm := _foreman()
	if fm:
		whistled = true
		game.stats["whistle"] = game.clock
		game.sfx("whistle", fm.global_position, 4.0, 0.03, rng)
		fm._say(WHISTLE_LINES[rng.randi() % WHISTLE_LINES.size()])
		game.hud.banner("A whistle from the yard: the music's stopped, and the party's turning out with torches.")
		for e in men:
			due[e] = game.clock + rng.randf_range(TORCH_T.x, TORCH_T.y)
		rocket_due = game.clock + ROCKET_SOON
	else:   # nobody to whistle them out: in ones and twos
		game.hud.banner("The music's stopped. No whistle: with the foreman dead, they're slow to turn out.")
		for e in men:
			var near: bool = e.global_position.distance_to(at) < NEAR \
				or e.st in [Enemy.St.INVESTIGATE, Enemy.St.SEARCH, Enemy.St.COMBAT]
			var w: Vector2 = NEAR_T if near else LATE_T
			due[e] = game.clock + rng.randf_range(w.x, w.y)
		rocket_due = game.clock + rng.randf_range(ROCKET_LATE.x, ROCKET_LATE.y)
		shout_at = game.clock + SHOUT_T
	_make_parties()


## The foreman, on his feet (the whistle's his: a type's "whistle").
func _foreman() -> Enemy:
	for e: Enemy in game.enemies:
		if e.alive and not e.downed and e.tdata.get("whistle", false):
			return e
	return null


## Everyone at the party who isn't the company's: into the big house, and in they stay.
func _send_in_the_folk() -> void:
	for c: Civilian in game.civilians:
		if not c.alive or c.bound:
			continue
		var gp := Iso.to_grid(c.home)
		if gp.distance_to(party_at) <= party_r or (keep_r > 0.0 and gp.distance_to(keep_at) <= keep_r):
			c.kept_in = true
			c.alarm(at, true)


## The party's men in twos and threes, a torch-bearer at the head of each; each party
## its round: where the trouble was (the first of them), then the bridge's spots.
func _make_parties() -> void:
	var torches := men.filter(func(e: Enemy) -> bool: return e.alive and not e.downed and e.tdata.get("torches", false))
	var others := men.filter(func(e: Enemy) -> bool: return e.alive and not e.downed and not e.tdata.get("torches", false))
	var all := torches + others
	if all.is_empty():
		return
	var n := clampi(ceili(all.size() / float(PARTY)), 1, maxi(1, torches.size()))
	for i in n:
		parties.append({"men": [], "route": [], "leg": 0, "first": INF, "posted": false})
	var heads := torches.slice(0, n) if torches.size() >= n else all.slice(0, n)
	for i in heads.size():
		parties[i]["men"].append(heads[i])
	for e in all:
		if e in heads:
			continue
		var best: Dictionary = {}
		var bd := INF
		for p in parties:
			if p["men"].size() >= PARTY and n * PARTY >= all.size():
				continue
			var d: float = p["men"][0].global_position.distance_to(e.global_position) + 1000.0 * p["men"].size()
			if d < bd:
				bd = d
				best = p
		best["men"].append(e)
	var trouble_at: Vector2 = at if at != Vector2.ZERO else game.seen_pos
	for i in parties.size():
		var route: Array = []
		if i < FIRST_OUT and trouble_at != Vector2.ZERO and not in_party(trouble_at):   # (in the yard: they're there)
			route.append(trouble_at)
		for k in LEGS - route.size():
			if not spots.is_empty():
				route.append(spots[(i + k) % spots.size()])
		if route.is_empty():
			route.append(trouble_at)
		parties[i]["route"] = route


func _physics_process(delta: float) -> void:
	if game == null or game.state != "play":
		return
	_miss_t -= delta
	if _miss_t <= 0.0:
		_miss_t = MISS_EVERY
		_look_for_mates()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	if not out:
		if game.alarm >= ALARM_AT:
			trouble(game.seen_pos, "alarm")
		return
	if game.clock >= folk_at:
		folk_at = INF
		_send_in_the_folk()
	if game.clock >= burst_at:
		burst_at = INF
		game.sfx("rocket_burst", Iso.to_screen(party_at) + Vector2(0.0, -Night.Rocket.HIGH * 0.5), 2.0, 0.05, rng)
	if game.clock >= shout_at:
		shout_at = INF
		_shout()
	for e: Enemy in due.keys():
		if not e.alive or e.downed:
			due.erase(e)
		elif game.clock >= due[e] and e.st != Enemy.St.COMBAT and not e.on_the_rocket() and not e.indoors:
			_turn_out(e)
	_rocket()
	for p in parties:
		_lead(p)


## Silverhand, standing among his guests: "Get out there!" (no foreman to do it).
func _shout() -> void:
	for e: Enemy in game.enemies:
		if e.alive and not e.downed and e.tdata.get("coordinator", false):
			e._say(SHOUT_LINES[rng.randi() % SHOUT_LINES.size()])
			game.stats["silverhand shout"] = game.clock
			game.hud.banner("Silverhand's shouting his men out of the yard.")
			for m in due.keys():
				due[m] = minf(due[m], game.clock + rng.randf_range(0.5, 4.0))
			return


## Out he goes: his torch lit (if he carries one), on to his party's round.
func _turn_out(e: Enemy) -> void:
	due.erase(e)
	e._break_off()
	e.alarm_role = "turnout"
	e.wary = true
	if e.tdata.get("torches", false) and game.night and (e.lamp.is_empty() or not e.lamp["torch"]):
		game.night.take_up_torch(e)
		game.sfx("match", e.global_position, -8.0, 0.06, rng)
	if e.shout_t <= 0.0 and rng.randf() < 0.35:
		e._say(OUT_LINES[rng.randi() % OUT_LINES.size()])
	game.stats["turned out men"] = game.stats.get("turned out men", 0) + 1


## The rocket: a man sent running to its stand, and up it goes, unless he's stopped.
func _rocket() -> void:
	if rocket == "" and game.clock >= rocket_due:
		if stand == Vector2.INF:
			rocket = "none"
			return
		var bd := INF
		for e in men:
			if e.alive and not e.downed and e.st != Enemy.St.COMBAT and not e.tdata.get("whistle", false) \
					and e.global_position.distance_to(stand) < bd:
				bd = e.global_position.distance_to(stand)
				runner = e
		if runner == null:
			rocket_due = game.clock + 2.0   # (everyone's in the fight: as soon as a man's free)
			return
		rocket = "running"
		runner.go_rocket(stand, LIGHT_T)
		game.stats["rocket runner"] = game.clock
	elif rocket == "running" and (not runner.alive or runner.downed or not runner.on_the_rocket()):
		rocket = "stopped"   # (cut down, or caught up in it: one try, and there's no rocket tonight)
		game.stats["rocket stopped"] = game.clock


## Up it goes (Enemy.go_rocket: his match to it).
func launch() -> void:
	if rocket != "running":
		return
	rocket = "up"
	game.stats["rocket"] = game.clock
	game.sfx("rocket", stand, 0.0, 0.05, rng)
	var over := Iso.to_screen(party_at)
	if game.night:
		game.night.rocket(stand, over)
	burst_at = game.clock + Night.Rocket.RISE


## A party on its round: each man sent on to its spot once he's free to go; when
## they're all there (or the first's waited long enough) and have had a look, on to
## the next; at the last, they stay.
func _lead(p: Dictionary) -> void:
	if p["posted"]:
		return
	var live: Array = p["men"].filter(func(e: Enemy) -> bool:
		return e.alive and not e.downed and not due.has(e) and e.alarm_role == "turnout")
	if live.is_empty():
		return
	var there := 0
	for e: Enemy in live:
		if _arrived(e, p):
			there += 1
		elif _free(e):
			_send(e, p)
	if there == 0:
		return
	if p["first"] == INF:
		p["first"] = game.clock
	if there < live.size() and game.clock - p["first"] < WAIT:
		return
	p["leg"] += 1
	p["first"] = INF
	if p["leg"] >= p["route"].size():
		p["posted"] = true   # (the end of his round: here he stays, torch and all)
		game.stats["parties posted"] = game.stats.get("parties posted", 0) + 1
		return
	for e: Enemy in live:
		if _arrived(e, p) or _free(e):
			_send(e, p)


## Free to be sent: at a loose end, or (not yet sent anywhere) looking into the body
## or the noise that turned them out, which the whistle's an order to leave. Not out of
## a fight. (His errand's own name may be left over from before a fight: his state's
## what counts.)
func _free(e: Enemy) -> bool:
	return e.st in [Enemy.St.GUARD, Enemy.St.PATROL, Enemy.St.RETURN] \
		or e.st in [Enemy.St.INVESTIGATE, Enemy.St.SEARCH] and e.get_meta("leg", -1) < 0


func _arrived(e: Enemy, p: Dictionary) -> bool:
	return e.get_meta("leg", -1) == p["leg"] and e.search_done


func _send(e: Enemy, p: Dictionary) -> void:
	var i: int = p["men"].find(e)
	var spot: Vector2 = p["route"][p["leg"]]
	var to: Vector2 = spot + SLOTS[i % SLOTS.size()]
	if not game.is_free(to):
		to = spot
	e.set_meta("leg", p["leg"])
	e.go_search(to, p["leg"] == 0, rng.randf_range(LOOK_T.x, LOOK_T.y))


## The night's watch: a mate gone from his post too long is missed (a local stir).
func _look_for_mates() -> void:
	for m: Enemy in watch:
		if not m.alive or m.downed:
			continue
		for mate: Enemy in mates[m]:
			if mate.alive or m.known_corpses.has(mate):
				continue
			if not missed.has(mate):
				missed[mate] = game.clock + rng.randf_range(MISS_T.x, MISS_T.y)
				continue
			if missed[mate] < 0.0 or game.clock < missed[mate]:
				continue
			if m.st in [Enemy.St.GUARD, Enemy.St.PATROL] and m.alarm_role == "" and m.reaction == "" and not m.sees_player:
				missed[mate] = -1.0   # (asked after the once)
				m.miss(mate)
				game.stats["missed"] = game.stats.get("missed", 0) + 1
				return
