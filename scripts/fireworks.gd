class_name Fireworks
extends Node
## A party's fireworks (the map's "fireworks": Puente de Plata's yard). The company's
## letting them off from the signal rockets' stand at the yard's corner, a volley on
## the clock (EVERY), so a man who's watched one knows when the next is due. A man of
## theirs works the stand (a placement's "fireworks", sober): he strikes a match, the
## fuse hisses a few seconds (FUSE), and the volley goes up, a rocket after a rocket
## (VOLLEY apart), each to a different place, drawn from the map's list (the yard, the
## forecourt, behind the big house, the bridge...: "places", weighted). Each goes up
## fast (Night.Rocket.FW_RISE: time enough to see it's coming his way) and bursts over
## its place, on the screen, right above the ground it lights (FW_HIGH), with a bang
## heard all over and a flash that lights everything round as hard as day for a moment;
## then its coloured stars light the ground under them a few seconds (Night.rocket: "sky"
## lights): as good as day to the gang's eyes and the stranger's. Not so high that no
## wall stands in its way: tight in behind a building from the burst (Night.FW_SHADE),
## a man's in its shadow.
##
## The bangs cover his shooting: a shot fired while a volley's going up and bursting
## (from just before the first goes up till a moment after the last bursts: covers)
## passes for one of them. Nobody looks into it, it raises no alarm and gives nothing
## away, men and guests alike, unless whoever heard it was close (CLOSE) and saw him
## fire. A man who sees his mate fall sees that, fireworks or not.
##
## Kill the man at the stand and the show's over. It's over anyway once the party's
## turned out (Turnout), and the signal rocket, white, single and high, can't be
## taken for it. A volley waits for him at his post, not looking into anything;
## once the match is struck, it goes. All on game time, on its own dice (rng).

const EVERY := 40.0           # s from one volley to the next
const FIRST := 25.0           # s into the night, the first (the opening past)
const FUSE := 3.0             # s from his match to the first rocket up
const VOLLEY := 2             # rockets to a volley
const APART := 1.5            # s between them
const BEFORE := 0.5           # s before the first goes up that a shot passes for it
const AFTER := 2.0            # s after the last bursts (its stars crackling)
const CLOSE := 100.0          # px: a man this near who sees him fire knows a gun
const POSTED := 30.0          # px: the man at the stand is at it
const COLOURS := [Color(1.0, 0.3, 0.25), Color(0.35, 1.0, 0.45), Color(0.45, 0.6, 1.0),
	Color(1.0, 0.8, 0.3), Color(0.9, 0.4, 1.0)]

static var rng := RandomNumberGenerator.new()

var game: Node
var stand := Vector2.ZERO     # where they go up from (screen)
var places: Array = []        # [name, where (screen), weight]
var every := EVERY
var volley := VOLLEY
var man: Enemy = null         # who works the stand
var show := "on"              # "on", "over" (his death, or the party turned out)
var due := INF                # game.clock the next volley's match is struck
var fuse_at := INF            # game.clock the match was struck (the volley's coming)
var launches: Array[float] = []   # game.clock each of this volley's rockets goes up
var cover := Vector2(INF, -INF)   # the window a shot passes for a firework in (game.clock)
var bursts: Array = []        # [game.clock, where]: bangs still to come
var fired: Array = []         # [game.clock, place name] of every rocket so far (for the tests)


func setup(g: Node, d: Dictionary) -> void:
	game = g
	name = "Fireworks"
	stand = Iso.to_screen(Vector2(d["stand"][0], d["stand"][1]))
	every = float(d.get("every", EVERY))
	volley = int(d.get("volley", VOLLEY))
	for p in d["places"]:
		places.append([p[0], Iso.to_screen(Vector2(p[1], p[2])), float(p[3]) if p.size() > 3 else 1.0])
	for e: Enemy in g.enemies:
		if e.tdata.get("fireworks", false):
			man = e
	due = float(d.get("first", FIRST))
	if man == null:
		show = "over"


## Whether a shot of his fired at `pos` passes for a firework to a listener at `at`
## (`sees`: he has the stranger in sight as he fires).
func covers(pos: Vector2, at: Vector2, sees: bool) -> bool:
	if game.clock < cover.x or game.clock > cover.y:
		return false
	return not (sees and at.distance_to(pos) < CLOSE)


## Whether a volley's in the air (or just about to be): the window a shot's covered in.
func going() -> bool:
	return game.clock >= cover.x and game.clock <= cover.y


func _ready_at_stand() -> bool:
	return man.alive and not man.downed and man.st == Enemy.St.GUARD \
		and man.global_position.distance_to(man.home) < POSTED


func _physics_process(_delta: float) -> void:
	if game == null or game.state != "play":
		return
	for i in range(bursts.size() - 1, -1, -1):   # (the bangs come whether or not the show's over)
		if game.clock >= bursts[i][0]:
			game.sfx("firework", bursts[i][1] + Vector2(0.0, -Night.Rocket.FW_HIGH), 4.0, 0.08, rng)
			bursts.remove_at(i)
	while not launches.is_empty() and game.clock >= launches[0]:
		launches.pop_front()
		_launch()
	if show != "on":
		return
	if not man.alive or man.downed:
		_over("man down")
		return
	if game.turnout and game.turnout.out:
		_over("turned out")
		return
	if fuse_at == INF and game.clock >= due and _ready_at_stand():
		_light()


## His match to the fuse: the volley's coming.
func _light() -> void:
	fuse_at = game.clock
	man.desired = (stand - man.global_position).normalized()
	if game.night:
		game.night.flash(stand + Vector2(0.0, -6.0), "match")
	game.sfx("match", stand, -6.0, 0.06, rng)
	game.sfx("fuse", stand, -10.0, 0.04, rng)
	var first: float = game.clock + FUSE
	for i in volley:
		launches.append(first + i * APART)
	cover = Vector2(first - BEFORE, first + (volley - 1) * APART + Night.Rocket.FW_RISE + AFTER)
	due = first + every
	game.stats["volleys"] = game.stats.get("volleys", 0) + 1
	game.firsts.once("fireworks")


## One up: to a place not yet hit this volley.
func _launch() -> void:
	var taken: Array = []
	for f in fired:
		if f[0] >= fuse_at:
			taken.append(f[1])
	var p: Array = _pick(taken)
	fired.append([game.clock, p[0]])
	if launches.is_empty():
		fuse_at = INF   # (the volley's all up: he'll be ready for the next)
	game.sfx("rocket", stand, -3.0, 0.1, rng)
	var c: Color = COLOURS[rng.randi() % COLOURS.size()]
	if game.night:
		game.night.rocket(stand, p[1], c)
	bursts.append([game.clock + Night.Rocket.FW_RISE, p[1]])
	game.stats["fireworks"] = game.stats.get("fireworks", 0) + 1


## A place for a rocket, by weight, from those not in `taken`.
func _pick(taken: Array) -> Array:
	var left := places.filter(func(p: Array) -> bool: return not p[0] in taken)
	if left.is_empty():
		left = places
	var total := 0.0
	for p in left:
		total += p[2]
	var r := rng.randf() * total
	for p in left:
		r -= p[2]
		if r <= 0.0:
			return p
	return left[-1]


func _over(why: String) -> void:
	show = "over"
	game.stats["fireworks over"] = why
