class_name Director
extends Node
## A level's waves: more of the gang arriving at set times, on foot, down the roads
## into town, whether or not the stranger has dealt with the last lot (that's his
## problem). The level lists them ("waves": [{"at": seconds into the fight, "groups":
## [{"from": an entry's name, "count": n, "kinds": [...] optional}]}]); the map names
## its entries, where the roads cross its edge. A countdown shows the next; a little
## before, word comes of which way they're coming. Arrivals make for the middle of
## town, unless there's shooting going on they can hear: then they go to it.
##
## A map can also keep some of its gang indoors ("sleepers", each at the door he'll
## come out of): nobody's there till the first shot (or till everyone outside has gone
## quiet for good). Then out they come, the ready ones in a couple of seconds, the
## rest when they've woken and found their boots. A level can count its waves from
## that first shot instead of from the start ("waves_from": "first_shot"). No more
## than CROWD of the gang are about at once: past that, the rest wait out on the
## road till there's room (the frame time's the reason, and a fair fight).
##
## A wave marked "rally" comes after a lull: word comes, a little after the one
## before it, that they're gathering outside the walls. A wave (or one of its
## groups) can hand its men other guns than their own ("arms": a set named in
## levels.json; [] for their own): the last of them, scraped together, are badly armed.
## A wave can come in slower than a band ("every": seconds between men off the same
## road, for EVERY): stragglers, a few at a time, where a man can hold a door. And a
## wave can be for a stranger who's having it too easy ("if_unhurt"): when the wave
## before it walks in, it's still coming only if he's whole (no wound, no bleeding, no
## limp); else that one was the last. A man who's had to bind his wounds has had enough.
##
## Where the level has a cargo to get away (Paso Esperanza), a wave can come with the
## loading instead of the clock ("loads": n, once that many are in the wagons): the
## faster the arms go, the sooner the army's on them. Word of it comes a couple of
## loads before.
##
## Two gangs in one town (Silencio) each have a camp of their own off the map (the
## map's "camps": {gang: {"name", "x", "y" where the way to it leaves the map,
## "count", "after"}}). A gang down to its last RUNNER_AT men sends one running for
## it, the nearest, everything else forgotten: a banner says so, and the stranger (or
## the other gang) can stop him. Once he's off the map they're on their way, and
## "after" seconds on they walk in by the same way: at war, up to the gang's lines;
## else at the stranger, or to their holdout. Each gang tries it once: the runner
## shot, and no help is coming. A camp may say who's in it ("kinds"; else the gang's
## own sorts as the map has them) and when the runner goes ("losses": once that many
## of the gang have fallen; else down to RUNNER_AT). The stranger's funeral has four
## (each faction of the guests its own road), and there a runner needs only get within
## shouting distance of the map's edge (the level's "shout", tiles): his men are
## waiting just past it, armed (see Enemy, "armed"). And there the help always comes
## (the map's "help_comes"): a runner shot, or his whole faction down before one
## went, and they've heard the shooting anyway and come LATE seconds after they
## would have; a faction never touched sends its runner once the rest are down to
## the posse's few with all their help in, so the posse never waits on nobody.

const WARN := 15.0          # s of warning: which roads they're coming down
const EVERY := 0.45         # s between men walking in off the same road (a band, not a file)
const HEAR := 1100.0        # px: gunfire this close to where they come in, and recent,
const HEAR_FOR := 8.0       # s: is a fight going on (they go to it)
const CROWD := 40           # alive at once, at most: the rest wait out on the road for room
const READY := Vector2(1.5, 2.5)     # s: out of the door, the ones who were ready
const ASLEEP := Vector2(12.0, 18.0)  # s: the ones who had to wake up first
const WARN_LOADS := 2       # loads of warning, for a wave that comes with the loading
const RALLY_AFTER := 20.0   # s after a wave's due that word comes of the next one rallying, after a lull
const RUNNER_AT := 3        # men left on their feet, and a gang sends for its camp
const CAMP_T := 25.0        # s from the runner getting there to the first of them walking back in
const LATE := 10.0          # s later than that where the help comes regardless, no runner home ("help_comes")

var game: Node
var waves: Array = []
var clock := 0.0            # into the fight (only while it's on)
var next := 0               # the next wave due
var warned := -1            # the last wave word has come of
var queue: Array = []       # men still to walk in: [entry dict, kind, arms, s between men off a road]
var spawn_t := 0.0
var arrived := 0
var entries := {}           # name -> {name, at (screen), into (a step inside, screen)}
var rng := RandomNumberGenerator.new()
var sleepers: Array = []    # still indoors: {kind, at (screen, outside his door), delay}
var roused := -1.0          # when the first shot was fired (or the quiet noticed), or -1
var quiet := false          # roused by the quiet, not the shooting
var from_shot := false      # the waves count from the first shot
var rallied := -1           # the last wave word has come of it rallying
var arms_sets := {}         # name -> loadout options (levels.json "arms")
var camps := {}             # gang -> {name, at, count, after, state ("", "running", "fetching", "sent", "lost"), runner, due}


func setup(g: Node, wave_list: Array, from_first_shot := false) -> void:
	game = g
	waves = wave_list
	from_shot = from_first_shot
	rng.seed = 7919 + waves.size()
	arms_sets = g._load_json("res://data/levels.json").get("arms", {})
	for sl in g.level.get("sleepers", []):
		var r: Vector2 = READY if sl.get("ready", false) else ASLEEP
		var delay := rng.randf_range(r.x, r.y)
		if sl.has("after"):   # (or a set time after the shot, give or take)
			delay = maxf(0.5, float(sl["after"]) + rng.randf_range(-0.5, 0.5))
		sleepers.append({"kind": sl["kind"], "at": Iso.to_screen(Vector2(sl["x"], sl["y"])),
			"delay": delay, "ready": delay < 5.0})
	for gang in g.level.get("camps", {}):
		var c: Dictionary = g.level["camps"][gang]
		camps[gang] = {"name": c["name"], "at": Iso.to_screen(Vector2(c["x"], c["y"])), "count": int(c["count"]),
			"after": float(c.get("after", CAMP_T)), "state": "", "runner": null, "due": 0.0,
			"kinds": c.get("kinds", []), "losses": int(c.get("losses", 0))}
	var coming: Array = g.level.get("wave_kinds", {}).keys()   # (whoever may walk in: their bodies loaded now)
	coming.append_array(g.level.get("enemies", []).map(func(e): return e["kind"]))
	coming.append_array(sleepers.map(func(sl): return sl["kind"]))
	for gang in camps:
		coming.append_array(camps[gang]["kinds"])
	for w in waves:
		for gr in w["groups"]:
			coming.append_array(gr.get("kinds", []))
	for k in coming:
		g.warm_type(k)
	var mid := _center()
	for e in g.level.get("entries", []):
		var at := Iso.to_screen(Vector2(e["x"], e["y"]))
		entries[e["name"]] = {"name": e["name"], "at": at, "into": at + (mid - at).normalized() * 40.0}


func _center() -> Vector2:
	var c: Dictionary = game.level.get("center", {"x": game.size / 2.0, "y": game.size / 2.0})
	return Iso.to_screen(Vector2(c["x"], c["y"]))


## How far into the waves' own clock: from the start, or from the first shot (-1
## till then).
func wave_clock() -> float:
	if not from_shot:
		return clock
	return clock - roused if roused >= 0.0 else -1.0


## Seconds to the next wave, or -1 when there are no more (or none's begun counting,
## or it comes with the loading, not the clock).
func next_in() -> float:
	if next >= waves.size() or wave_clock() < 0.0 or not waves[next].has("at"):
		return -1.0
	return float(waves[next]["at"]) - wave_clock()


## The roads the next wave is coming down, once word of it has come (else empty).
func warned_from() -> Array:
	if next >= waves.size() or warned < next:
		return []
	return waves[next]["groups"].map(func(gr): return entries[gr["from"]])


## The roads men are walking in by right now.
func arriving_from() -> Array:
	var seen := {}
	for q in queue:
		seen[q[0]["name"]] = q[0]
	return seen.values()


## All in: no wave still to come or still walking in, nobody still indoors.
func done() -> bool:
	return next >= waves.size() and queue.is_empty() and sleepers.is_empty() \
		and camps.values().all(func(c): return not c["state"] in ["running", "fetching"])


## Every camp's help on the field, or not coming: its men walked in, its runner shot,
## or nobody of its gang left to run (the funeral's posse waits on this).
func all_in() -> bool:
	return done() and camps.keys().all(func(g): return camps[g]["state"] in ["sent", "lost"] \
		or camps[g]["state"] == "" and game.alive_in(g) == 0)


## Men still to come: walking in down a road now, or waiting down one for word (a
## camp whose men haven't come; where the help always comes, its runner shot or not).
func still_to_come() -> int:
	var n: int = queue.size()
	for g in camps:
		var c: Dictionary = camps[g]
		if c["state"] in ["running", "fetching"] or c["state"] == "" and game.level.get("help_comes", false):
			n += int(c["count"])
	return n


## The men running for help, for the HUD's arrows: [where he is, "RUNNER: THE GANG"].
func runners() -> Array:
	var out := []
	for g in camps:
		var c: Dictionary = camps[g]
		if c["state"] == "running" and is_instance_valid(c["runner"]) and c["runner"].alive:
			out.append([c["runner"].global_position, "RUNNER: %s" % g.to_upper()])
	return out


## The help on its way, a line each for under the count: "HELP FOR THE FEDERALES  0:24".
func help_coming() -> Array:
	var out := []
	for g in camps:
		var c: Dictionary = camps[g]
		if c["state"] == "fetching":
			var t := maxf(0.0, float(c["due"]) - clock)
			out.append("HELP FOR THE %s  %d:%02d" % [g.to_upper(), int(t) / 60, int(t) % 60])
	return out


## The bands still to come, as he'd count them: one only for a stranger who's whole
## counts only while he is.
func bands_left() -> int:
	var n := 0
	for i in range(next, waves.size()):
		if not waves[i].get("if_unhurt", false) or game.player.unhurt():
			n += 1
	return n


## How many in the gang all told, those indoors included.
func indoors() -> int:
	return sleepers.size()


func _process(delta: float) -> void:
	if game.state != "play":
		return
	clock += delta
	_rouse()
	_camps()
	var wc := wave_clock()
	if next < waves.size() and wc >= 0.0:
		var w: Dictionary = waves[next]
		if w.get("rally", false) and rallied < next and next > 0 and wc >= float(waves[next - 1]["at"]) + RALLY_AFTER:
			rallied = next
			game.hud.banner("The enemy is rallying their troops outside the fort!")
			game.sfx("sting", null, -14.0, 0.0)
			game.stats["rallies"] = game.stats.get("rallies", 0) + 1
		if warned < next and _due(w, wc, WARN, WARN_LOADS):
			warned = next
			var names: Array = w["groups"].map(func(gr): return gr["from"])
			game.hud.banner("%s coming in by the %s!" % [game.level.get("foes", "Men"), " and the ".join(names)])
			game.sfx("sting", null, -12.0, 0.0)
			game.stats["waves warned"] = game.stats.get("waves warned", 0) + 1
		if _due(w, wc):
			_send(w)
			next += 1
			while next < waves.size() and waves[next].get("if_unhurt", false) and not game.player.unhurt():
				next += 1   # (he's been hurt: the last of them stay home)
				game.stats["waves spared"] = game.stats.get("waves spared", 0) + 1
	if not queue.is_empty() and game.alive_enemies() < CROWD:
		spawn_t -= delta
		if spawn_t <= 0.0:
			_walk_in(queue.pop_front())
			if not queue.is_empty():
				spawn_t = float(queue[0][3]) / maxf(1.0, _roads_in_queue())


## Is this wave due (or, with some warning given, nearly)? By the clock, or by the
## loads in the wagons.
func _due(w: Dictionary, wc: float, early := 0.0, early_loads := 0) -> bool:
	if w.has("loads"):
		return game.cargo != null and game.cargo.loaded >= int(w["loads"]) - early_loads
	return wc >= float(w["at"]) - early


## The first shot (or, for one who's done it all with the knife, everyone outside
## gone quiet for good) brings out those indoors.
func _rouse() -> void:
	if sleepers.is_empty() and not from_shot or roused >= 0.0:
		_wake()
		return
	if game.last_gunfire > -1e8:
		roused = clock
		game.stats["roused by"] = "the shooting"
	elif game.enemies.size() > 0 and game.alive_enemies() == 0:
		roused = clock
		quiet = true
		game.stats["roused by"] = "the quiet"
	if roused >= 0.0 and not sleepers.is_empty():
		game.hud.banner("¡Despierten, muchachos!  The garrison's waking!" if not quiet else "It's gone very quiet out there...")
	_wake()


## Out of the doors, each when he's ready.
func _wake() -> void:
	if roused < 0.0:
		return
	for i in range(sleepers.size() - 1, -1, -1):
		var sl: Dictionary = sleepers[i]
		if clock - roused < sl["delay"]:
			continue
		sleepers.remove_at(i)
		var at: Vector2 = sl["at"]
		if not game.is_free(at):
			at = game.free_point_near(at, 20.0, rng)
		# out in a hurry with a pistol, the rifles left in the rack (all but the boss: his
		# own gun goes where he goes)
		var hurry := {} if game.enemy_type(sl["kind"]).get("boss", false) else {"pistols_only": true}
		var en: Enemy = game._add_enemy(sl["kind"], at, PackedVector2Array(), 90.0, hurry)
		game.stats["out of doors"] = game.stats.get("out of doors", 0) + 1
		if game.gang_alarm.leaderless:
			en.lose_heart()
		if quiet:   # nobody about, and no answer: they go and look
			en.wary = true
			en.start_investigate(_center(), true)
		else:
			en.enter_combat(game.seen_pos if game.staleness() < 15.0 else game.last_gunfire_at, false, false)
		if rng.randf() < 0.4:
			en.say_line("spot", ["¡Vámonos!", "¿Qué pasa?", "¡A las armas!"] if sl["ready"] else ["¡Mis botas!", "¿Quién dispara?", "¡Ay, mi cabeza!"])


# ------------------------------------------------------------------ the camps

func _camps() -> void:
	var sure: bool = game.level.get("help_comes", false)
	for g in camps:
		var c: Dictionary = camps[g]
		match c["state"]:
			"":
				var left: int = game.alive_in(g)
				var low: bool = game.gang_alarm.gangs[g]["fallen"] >= c["losses"] if c["losses"] > 0 else left <= RUNNER_AT
				if left > 0 and (low or sure and _last_out(g)):
					_send_runner(g, c)
				elif left == 0 and sure:   # (all of them down before a man could run: the shooting's heard anyway)
					_heard(g, c)
			"running":
				var r: Enemy = c["runner"]
				if not is_instance_valid(r) or not r.alive:
					game.stats["runners down"] = game.stats.get("runners down", 0) + 1
					if sure:
						_heard(g, c)
					else:
						c["state"] = "lost"
						game.hud.banner("The %s' runner is down!  No help is coming." % g)
			"fetching":
				if clock >= c["due"]:
					c["state"] = "sent"
					_send_camp(g, c)


## No runner home, but the help comes all the same ("help_comes"), LATE seconds behind.
func _heard(g: String, c: Dictionary) -> void:
	c["state"] = "fetching"
	c["due"] = clock + c["after"] + LATE
	game.hud.banner("No runner came, but the %s heard the shooting!  %d more are on their way." % [g, c["count"]])
	game.sfx("sting", null, -8.0, 0.0, rng)
	game.stats["help heard"] = game.stats.get("help heard", 0) + 1


## A faction never touched, its help never sent for, with the rest down to the posse's
## few and all their help in: it sends now, so the posse doesn't wait for ever.
func _last_out(g: String) -> bool:
	if game.alive_enemies() > game.posse_size or not queue.is_empty():
		return false
	for o in camps:
		if o != g and not (camps[o]["state"] in ["sent", "lost"] or camps[o]["state"] == "" and game.alive_in(o) > 0):
			return false
	return true


## The nearest of them to the camp (the boss last of all) drops everything and runs.
func _send_runner(g: String, c: Dictionary) -> void:
	var men: Array = game.enemies.filter(func(e): return e.alive and e.gang == g)
	men.sort_custom(func(a, b):
		if a.tdata.get("boss", false) != b.tdata.get("boss", false):
			return b.tdata.get("boss", false)
		return a.global_position.distance_to(c["at"]) < b.global_position.distance_to(c["at"]))
	var r: Enemy = men[0]
	c["runner"] = r
	c["state"] = "running"
	r.run_to_camp(c["at"])
	game.hud.banner("One of the %s breaks for %s!  Stop him, or %d more are coming!" % [g, c["name"], c["count"]])
	game.sfx("sting", null, -10.0, 0.0, rng)
	game.stats["runners"] = game.stats.get("runners", 0) + 1


## He's there (off the map): they're on their way.
func runner_home(r: Enemy) -> void:
	for g in camps:
		var c: Dictionary = camps[g]
		if c["runner"] == r and c["state"] == "running":
			c["state"] = "fetching"
			c["due"] = clock + c["after"]
			game.hud.banner("The %s' runner made it to %s!  %d more are on their way." % [g, c["name"], c["count"]])
			game.sfx("sting", null, -8.0, 0.0, rng)
			game.stats["runners home"] = game.stats.get("runners home", 0) + 1
	game.gone_off(r)


## The men from the camp, of the gang's own sorts as the map has them (no second boss),
## down the way the runner went. They come back with him.
func _send_camp(g: String, c: Dictionary) -> void:
	var pool: Array = c["kinds"].duplicate()
	if pool.is_empty():
		for e in game.level["enemies"]:
			var t: Dictionary = game.enemy_type(e["kind"])
			if t.get("gang", "") == g and not e.has("gang") and not t.get("boss", false) and not t.get("coordinator", false):
				pool.append(e["kind"])
	var entry := {"name": c["name"], "at": c["at"], "into": c["at"] + (_center() - c["at"]).normalized() * 40.0, "gang": g}
	for i in c["count"]:
		queue.append([entry, pool[rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() else "bandido", [], EVERY])
	spawn_t = 0.0
	var gs: Dictionary = game.gang_alarm.gangs[g]
	gs["dug_in"] = false   # (new blood: they push again, and dig in again only after losing a third of the lot)
	gs["fallen"] = 0
	game.hud.banner("%d %s come in from %s!" % [c["count"], g, c["name"]])
	game.sfx("sting", null, -6.0, 0.0, rng)
	game.stats["camp men"] = game.stats.get("camp men", 0) + c["count"]


func _roads_in_queue() -> float:
	var seen := {}
	for q in queue:
		seen[q[0]["name"]] = true
	return float(seen.size())


## A wave: its men lined up on their roads, interleaved so each road sends one in turn.
func _send(w: Dictionary) -> void:
	var lines: Array = []
	for gr in w["groups"]:
		var kinds: Array = gr.get("kinds", [])
		if kinds.is_empty():
			kinds = range(int(gr["count"])).map(func(_i): return _a_kind())
		var arms = gr.get("arms", w.get("arms", []))
		if arms is String:
			arms = arms_sets[arms]
		var every := float(w.get("every", EVERY))
		lines.append(kinds.map(func(k): return [entries[gr["from"]], k, arms, every]))
	var longest := 0
	for l in lines:
		longest = maxi(longest, l.size())
	for i in longest:
		for l in lines:
			if i < l.size():
				queue.append(l[i])
	spawn_t = 0.0
	game.stats["waves"] = game.stats.get("waves", 0) + 1


## One of the gang's sort: the map's own mix for its waves ("wave_kinds", by weight),
## or else the mix of the men already in town (those passing as townsfolk and the
## boss don't come marching in).
func _a_kind() -> String:
	var mix: Dictionary = game.level.get("wave_kinds", {})
	if not mix.is_empty():
		var total := 0.0
		for k in mix:
			total += float(mix[k])
		var r := rng.randf() * total
		for k in mix:
			r -= float(mix[k])
			if r <= 0.0:
				return k
		return mix.keys()[0]
	var pool: Array = game.level["enemies"].map(func(e): return e["kind"]).filter(
		func(k): return not (game.enemy_type(k).get("boss", false) or game.enemy_type(k).get("concealed", false)))
	if pool.is_empty():
		return "bandido"
	return pool[rng.randi_range(0, pool.size() - 1)]


func _walk_in(q: Array) -> void:
	var entry: Dictionary = q[0]
	var at: Vector2 = entry["at"]
	if not game.is_free(at):
		at = game.free_point_near(at, 30.0)
	var arms: Array = q[2]
	var over := {} if arms.is_empty() else {"loadouts": arms}
	if entry.has("gang"):   # (his camp's: one of the gang's own, whatever his type, and come armed for it)
		over["gang"] = entry["gang"]
		over["armed"] = true
	var en: Enemy = game._add_enemy(q[1], at, PackedVector2Array(), rad_to_deg((entry["into"] - entry["at"]).angle()), over)
	arrived += 1
	game.stats["arrivals"] = game.stats.get("arrivals", 0) + 1
	if game.gang_alarm.leaderless:   # word on the road: their general's dead
		en.shaken = 0.7
		en.nerve *= 0.7
		game.stats["arrive headless"] = game.stats.get("arrive headless", 0) + 1
	if entry.has("gang"):   # from a gang's camp: into its war, or after the stranger
		if game.truce.war:
			en.start_investigate(game.truce.war_line(entry["gang"], rng), true)
		elif game.staleness() < 20.0:
			en.enter_combat(game.seen_pos, false, false)
		else:
			en.wary = true
			en.start_investigate(_center(), true)
		return
	if game.level.has("assault"):   # an army: each man for a spot by the train, the stranger or no
		en.assault_to(_assault_spot(en, at))
		en.enter_combat(game.player.global_position, false, false)
		return
	var fight: bool = game.clock - game.last_gunfire < HEAR_FOR and game.last_gunfire_at.distance_to(at) < HEAR
	if fight:
		en.enter_combat(game.last_gunfire_at, false, false)   # the shooting: that's where they're wanted
		game.stats["arrive to a fight"] = game.stats.get("arrive to a fight", 0) + 1
	else:
		en.arrive(_post_near_center(), entry["at"])


## A spot of his own about the middle of town: they spread out there and wait.
## His spot by the train: one of the few nearest the road he came by (the flankers'
## on its far side), so a company spreads along it.
func _assault_spot(en: Enemy, from: Vector2) -> Vector2:
	var a: Dictionary = game.level["assault"]
	var spots: Array = a["flank"] if en.tdata.get("flanker", false) and a.has("flank") else a["train"]
	var pts: Array = spots.map(func(s): return Iso.to_screen(Vector2(s[0], s[1])))
	pts.sort_custom(func(p, q): return p.distance_to(from) < q.distance_to(from))
	return pts[rng.randi_range(0, mini(2, pts.size() - 1))]


func _post_near_center() -> Vector2:
	var mid := _center()
	for r in [0.0, 40.0, 80.0, 120.0, 160.0]:
		for k in 8:
			var p: Vector2 = mid + Vector2.from_angle(k * TAU / 8.0 + rng.randf() * 0.4) * r
			if game.is_free(p) and game.enemies.all(func(e): return not e.alive or e.home.distance_to(p) > 24.0):
				return p
	return mid
