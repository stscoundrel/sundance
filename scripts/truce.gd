class_name Truce
extends RefCounted
## Silencio's two gangs keep a truce till the thaw. Break it and they're at war: each
## shoots the other's men on sight and pushes for the middle of town (see
## Enemy._feuding), till a gang that's lost a third of its men falls back to its
## holdout and digs in. The stranger's still everyone's enemy. It isn't only a fight
## down main street: each gang's "lines" are its own edge of nobody's ground on main
## street and, round the backs, a flank on the north and the south streets, pushed
## deep towards the other gang's end; a gang sends its pushes up each in turn, so
## the fighting spreads, and one flank getting round can turn it.
##
## What breaks it: the outlaws missing their gold (it can only be the hunters), or a
## gang finding one of its own dead with a reason to think the others did it: he's
## lying on their ground (the map's "turf"), or he was shot with a gun only they
## carry and the gang hasn't seen the stranger with one, or nobody else is in town
## to have done it (they haven't seen the stranger at all). Seen, and with nothing
## pointing elsewhere, it's the stranger they blame. Trigger happy: once is enough.
## And the other gang's men seen on their ground with guns out (chasing the stranger
## in there, say): if the gang hasn't seen him, it can only be an attack.

const DIG_IN := 0.33        # of a gang down: it falls back to its holdout and holds it
const PUSH_EVERY := 12.0    # s between a gang sending men up to the middle
const PUSH_MEN := 3

var game: Node
var war := false


func _init(g: Node) -> void:
	game = g


## Where a gang pushes up to, by turns: main street, then each flank (the map's
## "lines": one [x, y] or a list of them). `dice` picks one at random instead.
func war_line(g: String, dice: RandomNumberGenerator = null) -> Vector2:
	var lines: Array = game.level.get("lines", {}).get(g, [game.level["center"]["x"], game.level["center"]["y"]])
	if not lines[0] is Array:
		lines = [lines]
	var i := 0
	if dice:
		i = dice.randi_range(0, lines.size() - 1)
	else:
		i = game.gang_alarm.gangs[g].get("push_i", 0) % lines.size()
		game.gang_alarm.gangs[g]["push_i"] = i + 1
	return Iso.to_screen(Vector2(lines[i][0], lines[i][1]))


## Would these two shoot each other? Only at war, and of different gangs.
func at_war(a: Actor, b: Actor) -> bool:
	return war and is_instance_valid(a) and is_instance_valid(b) and a is Enemy and b is Enemy \
		and a.gang != b.gang and a.gang != "" and b.gang != ""


func other_gang(g: String) -> String:
	for o in game.level.get("gangs", []):
		if o != g:
			return o
	return ""


## Guns only this gang carries (what its men took the field with), not the other.
func gang_guns(g: String) -> Array:
	var mine := {}
	var theirs := {}
	for e: Enemy in game.enemies:
		for k in e.loadout:
			if e.gang == g:
				mine[k] = true
			elif e.gang != "":
				theirs[k] = true
	return mine.keys().filter(func(k): return not theirs.has(k))


func on_turf(at: Vector2, g: String) -> bool:
	var r: Array = game.level.get("turf", {}).get(g, [])
	if r.is_empty():
		return false
	var gp := Iso.to_grid(at)
	return gp.x >= r[0] and gp.y >= r[1] and gp.x <= r[2] and gp.y <= r[3]


## A man of this gang has the stranger in sight: they know there's someone else in
## town now, and what he's carrying.
func gang_sees_him(g: String) -> void:
	var gs: Dictionary = game.gang_alarm.gangs[g]
	gs["seen"] = true
	if game.player and game.player.weapon:
		gs["his_guns"][game.player.weapon.kind] = true


## One of their own found dead: whose doing was it?
func weigh_death(finder: Enemy, dead: Enemy) -> void:
	if dead.killed_with == "ice":
		return   # (cracked ice went under him: that's nobody's murder)
	if war or not game.level.has("turf") or dead.gang == "" or finder.gang != dead.gang:
		return
	var g := dead.gang
	var them := other_gang(g)
	var gs: Dictionary = game.gang_alarm.gangs[g]
	var why := ""
	if on_turf(dead.global_position, them):
		why = "the %s find their man dead on the %s' ground!  They blame the %s!" % [g, them, them]
	elif dead.killed_with in gang_guns(them) and not gs["his_guns"].has(dead.killed_with):
		why = "Shot with %s gun!  The %s blame the %s for murder!" % [
			"a hunter's" if them == "hunters" else "an outlaw's", g, them]
	elif not gs["seen"]:
		why = "Nobody else in town to do it!  The %s blame the %s for murder!" % [g, them]
	if why != "":
		game.stats["blamed"] = why
		start_war(why[0].to_upper() + why.substr(1))


## Men of one gang on the other's ground, hunting (fighting, searching, going to look,
## in a hurry about something), seen there by one of the other gang: if that gang
## hasn't seen the stranger, they've no idea who it is they're after. It's an attack.
func _trespass_tick() -> void:
	for h: Enemy in game.enemies:
		if not h.alive or h.gang == "" or not (h.st in [Enemy.St.COMBAT, Enemy.St.SEARCH, Enemy.St.INVESTIGATE] or h.reaction != ""):
			continue
		var them := other_gang(h.gang)
		if them == "" or game.gang_alarm.gangs[them]["seen"] or not on_turf(h.global_position, them):
			continue
		for o: Enemy in game.enemies:
			if o.alive and o.gang == them and o.visibility_of(h.global_position, false) > 0.0:
				game.stats["blamed"] = "trespass"
				o.foe = h
				start_war("%s on the %s' ground, guns out!  The %s take it for an attack!" % [
					h.gang[0].to_upper() + h.gang.substr(1), them, them])
				return


func start_war(why: String) -> void:
	if war:
		return
	war = true
	game.stats["war"] = 1
	game.hud.banner(why)
	game.hud.toast("The truce is broken: the street war is on!")
	game.sfx("sting", null, -6.0, 0.0, Enemy.feud_rng)
	for g in game.gang_alarm.gangs:
		game.gang_alarm.gangs[g]["push_cd"] = 2.0
	var named: Array = game.level.get("gangs", [])
	for i in named.size():
		game.gang_alarm.gangs[named[i]]["push_i"] = 1 + i   # (round a flank first, each gang its own: then main street)


## The war, every half second: a gang that's lost too many digs in; one that hasn't
## sends a few men up towards the middle of town.
func _war_tick(delta: float) -> void:
	for g in game.level.get("gangs", []):
		var gs: Dictionary = game.gang_alarm.gangs[g]
		var men: Array = game.enemies.filter(func(e): return e.gang == g)
		var up: Array = men.filter(func(e): return e.alive and not e.downed and e.st != Enemy.St.COMBAT)
		if not gs["dug_in"] and gs["fallen"] >= maxi(3, ceili(men.size() * DIG_IN)):
			gs["dug_in"] = true
			var holdouts: Array = game.level.get("holdouts", []).filter(func(h): return h.get("gang", "") == g)
			if gs["holdout"].is_empty() and not holdouts.is_empty():
				var h: Dictionary = holdouts[0]
				gs["holdout"] = {"name": h["name"], "at": Iso.to_screen(Vector2(h["x"], h["y"])), "taken": []}
			if not gs["holdout"].is_empty():
				game.hud.banner("The %s fall back to the %s and dig in!" % [g, gs["holdout"]["name"]])
				for e in up:
					if e.alarm_role != "fortified":
						e.fortify(game.gang_alarm._holdout_spot(e, gs["holdout"]), Iso.to_screen(Vector2(game.level["center"]["x"], game.level["center"]["y"])))
			continue
		if gs["dug_in"]:
			continue
		gs["push_cd"] -= delta
		if gs["push_cd"] > 0.0:
			continue
		gs["push_cd"] = PUSH_EVERY
		var line := war_line(g)   # (where it goes up to: main street, or round a flank)
		var free: Array = up.filter(func(e): return e.foe == null and e.reaction == "" and e.alarm_role == "" \
			and not e.tdata.get("boss", false) and not e.kind in ["sharpshooter", "woodsman"])
		free.sort_custom(func(a, b): return a.global_position.distance_to(line) < b.global_position.distance_to(line))
		for e in free.slice(0, PUSH_MEN):
			e.start_investigate(game.free_point_near(line, 50.0, Enemy.feud_rng), true)
