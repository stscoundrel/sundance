class_name GangAlarm
extends RefCounted
## The gang's alarm: sustained gunfire, men going down and survivors' news build it
## up, and the men far from the fight (who can't know where the stranger is) answer
## by stages: uneasy at their posts; then each group sends a pair to look (and more
## later); then, once a third of the gang is down, the rest fall back to a holdout
## away from the fight and dig in.

const UNEASY := 12.0
const SEND := 35.0
const SEND_EVERY := 30.0       # s before each group sends another pair
const FORTIFY_LOSS := 0.33     # of the gang down: time to fall back
const GROUP := 220.0           # px: men this close together are one post
const FAR := 350.0             # px from the fight: out of it
# Two gangs in one town (Silencio's hunters and outlaws: a type's "gang") keep
# each their own alarm, their own losses, their own holdout and their own head.
# Trouble at the other end of town puts a gang on edge, no more: it watches its
# own ground (OTHER_END: uneasy, never sending men out or falling back), and a
# leader's death breaks only his own. Everywhere else there's the one gang, "",
# whose state these names below are.
const OTHER_END := SEND - 5.0

var game: Node
var gangs := {"": _gang_state()}
var alarm: float:
	get: return gangs[""]["alarm"]
	set(v): gangs[""]["alarm"] = v
var alarm_stage: int:
	get: return gangs[""]["stage"]
	set(v): gangs[""]["stage"] = v
var send_cd: float:
	get: return gangs[""]["send_cd"]
	set(v): gangs[""]["send_cd"] = v
var fallen: int:               # dead or downed
	get: return gangs[""]["fallen"]
	set(v): gangs[""]["fallen"] = v
var holdout: Dictionary:
	get: return gangs[""]["holdout"]
	set(v): gangs[""]["holdout"] = v
# A gang with a coordinator (El General: "coordinator" in his type) fights to his
# orders while he lives: the alarm sends men out and falls back on a holdout. Down
# he goes, and it's over: no more orders, every man shaken, the faint-hearted run.
# (Each gang's own: see `gangs`. This is the one gang's, or the unnamed one's.)
var leaderless: bool:
	get: return gangs[""]["leaderless"]
	set(v): gangs[""]["leaderless"] = v


func _init(g: Node) -> void:
	game = g


static func _gang_state() -> Dictionary:
	return {"alarm": 0.0, "stage": 0, "send_cd": 0.0, "fallen": 0, "holdout": {}, "leaderless": false,
		"seen": false, "his_guns": {}, "dug_in": false, "push_cd": 0.0}


## The gang a man's in ("" if the level has the one).
static func gang_of(a: Node) -> String:
	return a.gang if a is Enemy else ""


## The gang whose men are nearest this spot: whose trouble it is.
func gang_near(at: Vector2) -> String:
	var best := ""
	var best_d := INF
	for e: Enemy in game.enemies:
		if e.alive and e.global_position.distance_to(at) < best_d:
			best_d = e.global_position.distance_to(at)
			best = e.gang
	return best


## Living men of this gang.
func alive_in(g: String) -> int:
	return game.enemies.filter(func(e): return e.alive and e.gang == g).size()


## `at`: where it happened, and `own`: whose trouble it is (else the gang nearest
## it); the other gang only gets uneasy over it.
func raise_alarm(amount: float, at := Vector2.INF, own := "?") -> void:
	if amount <= 0.0 or Engine.has_meta("no_alarm"):
		return
	if gangs.size() == 1:
		alarm += amount
		return
	var theirs := own if own != "?" else (gang_near(at) if at != Vector2.INF else "?")
	for g in gangs:
		var gs: Dictionary = gangs[g]
		if theirs == "?" or g == theirs:
			gs["alarm"] += amount
		elif gs["alarm"] < OTHER_END:
			gs["alarm"] = minf(gs["alarm"] + amount, OTHER_END)


func _gang_alarm(delta: float) -> void:
	for g in gangs:
		_one_gang_alarm(g, gangs[g], delta)


func _one_gang_alarm(g: String, gs: Dictionary, delta: float) -> void:
	if gs["leaderless"]:
		return   # nobody giving the orders now: every man for himself
	if game.quiet_for() > 30.0:
		gs["alarm"] = maxf(0.0, gs["alarm"] - 0.2 * delta)   # a long quiet: the nerves settle (a little)
	if gs["alarm"] < UNEASY or game.seen_pos == Vector2.ZERO:
		return
	var far := _far_from_fight(g)
	gs["stage"] = maxi(gs["stage"], 1)
	for e in far:
		e.get_uneasy(game.seen_pos)
	# losing badly: the rest fall back to a holdout away from the fight
	var holdouts: Array = game.level.get("holdouts", []).filter(func(h): return h.get("gang", g) == g)
	var men: int = game.enemies.filter(func(e): return e.gang == g).size()
	if gs["fallen"] >= maxi(3, ceili(men * FORTIFY_LOSS)) and not holdouts.is_empty():
		if gs["holdout"].is_empty():
			_pick_holdout(g, gs, holdouts)
		for e in far:
			if e.alarm_role != "fortified" and not e.posted():   # (scouts back at their posts too; the hangman and the captor keep theirs)
				e.fortify(_holdout_spot(e, gs["holdout"]), game.seen_pos)
		gs["stage"] = 3
		return
	# a long fight: each post sends a pair to see what's going on
	gs["send_cd"] -= delta
	if gs["alarm"] >= SEND and gs["send_cd"] <= 0.0:
		gs["send_cd"] = SEND_EVERY
		gs["stage"] = 2
		for group in _posts(far.filter(func(e): return e.alarm_role != "turnout")):   # (a search party's sent already)
			if group.size() < 2:
				continue   # a man alone holds his post
			group.sort_custom(func(a, b): return a.global_position.distance_to(game.seen_pos) < b.global_position.distance_to(game.seen_pos))
			for e in group.slice(0, 2):
				e.scout(game.seen_pos + Vector2(randf_range(-50, 50), randf_range(-25, 25)))


## Men of this gang out of the fight, at their posts (or on their rounds) well away from it.
func _far_from_fight(g := "") -> Array:
	var out := []
	for e: Enemy in game.enemies:
		if e.alive and e.gang == g and e.revealed and not e.in_posse and e.st in [Enemy.St.GUARD, Enemy.St.PATROL, Enemy.St.RETURN, Enemy.St.ERRAND] \
				and e.global_position.distance_to(game.seen_pos) > FAR:
			out.append(e)
	return out


## The men grouped by post: each with whoever's within GROUP of him.
func _posts(men: Array) -> Array:
	var left := men.duplicate()
	var out := []
	while not left.is_empty():
		var g := [left.pop_back()]
		var i := 0
		while i < g.size():
			for o in left.duplicate():
				if o.global_position.distance_to(g[i].global_position) < GROUP:
					g.append(o)
					left.erase(o)
			i += 1
		out.append(g)
	return out


func _pick_holdout(g: String, gs: Dictionary, holdouts: Array) -> void:
	var best: Dictionary = {}
	for h in holdouts:
		var at := Iso.to_screen(Vector2(h["x"], h["y"]))
		if best.is_empty() or at.distance_to(game.seen_pos) > best["at"].distance_to(game.seen_pos):
			best = {"name": h["name"], "at": at, "taken": []}
	gs["holdout"] = best
	if g == "" and _english(g):
		game.hud.banner("To the %s, boys!  They're falling back to the %s!" % [best["name"], best["name"]])
	elif g == "":
		game.hud.banner("¡Al %s, muchachos!  The gang falls back to the %s!" % [best["name"], best["name"]])
	else:
		game.hud.banner("The %s fall back to the %s!" % [g, best["name"]])
	game.stats["holdout"] = best["name"]


## Whether a gang calls out in English: most of its men have no Spanish (the silver company).
func _english(g: String) -> bool:
	var men: Array = game.enemies.filter(func(e): return e.gang == g)
	return men.filter(func(e): return e.tdata.get("tongue", "") == "english").size() * 2 > men.size()


## A place at the holdout for him: cover near it nobody's taken, else open ground.
func _holdout_spot(e: Enemy, ho: Dictionary) -> Vector2:
	var at: Vector2 = ho["at"]
	var best := Vector2.INF
	for c in game.cover_points:
		if c.distance_to(at) < 150.0 and not c in ho["taken"] \
				and (best == Vector2.INF or c.distance_to(at) < best.distance_to(at)):
			best = c
	if best == Vector2.INF:
		best = game.free_point_near(at, 60.0)
	ho["taken"].append(best)
	return best


## A man running from the fight: the nearest of his comrades not in it (and not
## back towards the stranger) to run to with the news; or INF.
func comrades_to_tell(e: Enemy, threat: Vector2) -> Vector2:
	var away := (e.global_position - threat).normalized()
	var best := Vector2.INF
	var best_d := 700.0
	for o: Enemy in game.enemies:
		if o == e or not o.alive or not o.revealed or o.st == Enemy.St.COMBAT or o.gang != e.gang:
			continue   # (the news is for his own: the other gang can find out for itself)
		var to: Vector2 = o.global_position - e.global_position
		var d := to.length()
		if d < best_d and d > 60.0 and to.normalized().dot(away) > -0.2:
			best_d = d
			best = o.global_position
	return best


## He's made it to them: they all know now.
func news(from: Enemy, threat: Vector2) -> void:
	raise_alarm(8.0, from.global_position, from.gang)
	for o: Enemy in game.enemies:
		if o != from and o.alive and o.revealed and o.st != Enemy.St.COMBAT and o.gang == from.gang \
				and o.global_position.distance_to(from.global_position) < 160.0:
			o.get_uneasy(threat)
	game.stats["news brought"] = game.stats.get("news brought", 0) + 1
