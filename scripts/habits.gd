class_name Habits
extends RefCounted
## What a man does with himself at his post while nothing's up: a smoke, a call of
## nature, a drink and a word with a mate at a party, a round at the sky, a turn on the
## floor with a girl, a visit to the man posted down the way. Each man has his own, and
## it works on him: his legs, his errands and his temper are still his (see Enemy), and
## anything that wants his attention has him _break_off. Smokes and drinks cost him his
## eyes a while (Enemy.eyes).

# A man at his post has his habits. Now and then he lights up: a good ten seconds
# fishing in his pockets for a cigar and the matches, head bent to the flame in his
# cupped hand, and he sees little; then he stands there puffing, his eyes his own
# again. And now and then (not in a fight's towns: game.flirting_ok) he has to go:
# off to the nearest wall a short way from his post, his back to the street and his
# gun put by, for a quarter of a minute, then back. A mate of his post (if he has
# one) notices if he's gone too long, and goes to see. Their own dice.
const SMOKE_EVERY := Vector2(60.0, 150.0)   # s at his post between smokes
const SMOKE_LIGHT := 10.0                   # s finding it and getting it lit
const SMOKE_STRIKE := 6.0                   # s in, the match flares
const SMOKE_PUFF := Vector2(30.0, 60.0)     # s he stands there smoking it after
const PUFF_EYES := Vector2(0.85, 0.85)      # his reach and width meanwhile
const NATURE_EVERY := Vector2(100.0, 260.0) # s at his post between calls of nature
const NATURE_T := Vector2(12.0, 18.0)       # s at it
const NATURE_FAR := Vector2(40.0, 130.0)    # px from his post: the wall he goes to
const NATURE_MISSED := 40.0                 # s gone, and a mate goes to look for him
# Somewhere decent for it: nobody within NATURE_PRIVATE of the spot, and after dark out
# of the light (under NATURE_DARK); at a party, further off, out past the tables and
# the lanterns (NATURE_FAR_PARTY), behind a house or into the dark.
const NATURE_PRIVATE := 90.0                # px: nobody this near the spot
const NATURE_DARK := 0.2                    # after dark, no more light than this there
const NATURE_FAR_PARTY := Vector2(90.0, 210.0)
const NATURE_LINES := ["Ahorita vuelvo.", "Back in a minute.", "Cover for me.", "Nature calls, amigo."]
const MISSED_LINES := ["¿Pepe?", "Where'd he get to?", "¿Dónde se metió?", "He's taking his time..."]
static var habit_rng := RandomNumberGenerator.new()
const WAKE_EASE := 0.35      # his smokes and calls of nature come round this much sooner at the wake
var smoke_at := INF          # game.clock of his next smoke
var smoke_t := -1.0          # time into lighting up; < 0 when not
var puff_until := -1.0       # game.clock: smoking it till then
var nature_at := INF         # game.clock of his next call of nature
var waiting_on: Enemy = null # a mate gone off on a call of nature, and him keeping count
var ember: Node2D            # the match, the cigar's glow and its smoke

# A party (the map's "party": a spot and a reach, Puente de Plata's yard): the men
# there drink at their posts, a swig every so often, the bottle up and his eyes off
# the dark a few seconds, and a drink may be the one that does it (his type's
# "tipple": the chance; a "sober" type never touches it). In a party's town men at
# ease near each other fall to talking, turned to one another, half watching. And a
# drunk with a pistol now and then lets one off at the sky and whoops, which nobody
# at a party minds ("revelry": see game.make_noise). All on their own dice, on game
# time. Kept to knobs, so another town could take them up.
const DRINK_EVERY := Vector2(25.0, 70.0)   # s at his post between swigs
const DRINK_T := Vector2(3.0, 5.0)         # s the bottle's up
const TIPPLE := 0.2                        # chance a drink makes him drunk, unless his type says
const TALK_EVERY := Vector2(30.0, 80.0)    # s between his falling to talk
const TALK_T := Vector2(8.0, 16.0)         # s they talk
const TALK_NEAR := 80.0                    # px: a man this near, at ease, to talk to
const SKY_EVERY := Vector2(40.0, 120.0)    # s between a drunk's rounds at the sky
static var party_rng := RandomNumberGenerator.new()
var drink_at := INF
var drink_t := -1.0             # time into a swig; < 0 when not
var drink_len := 0.0
var talk_at := INF
var talk_with: Enemy = null     # who he's talking to
var talk_until := 0.0
var sky_at := INF
var dance_with: Civilian = null # a saloon girl who's taken him out on the floor (errand "dance": see Band)

# A watchman who keeps company (a placement's "visits": Puente de Plata's man at the
# miners' graves). Now and then, at his ease, he leaves his post and walks over to one
# of the men posted near enough to pass the time with (the posts, picked on his own
# dice), finds him where he stands or walks, and the two stand and talk a while, as at
# a party ("talk" pose); then he walks back. The man he went to see dead: he walks to
# where he stood, and a body lying there he finds as anyone would, on the way; none,
# and he asks after him and looks about the place. So nothing left at those posts lies
# there long unknown. Their own dice, on game time.
static var visit_rng := RandomNumberGenerator.new()
var visit_posts := PackedVector2Array()   # the posts he goes to (screen)
var visit_every := Vector2(50.0, 110.0)   # s between his visits
var visit_talk := Vector2(10.0, 18.0)     # s they talk
var visit_at := INF
var visit_mate: Enemy = null              # the man he's gone to see
var visit_way := PackedVector2Array()     # (that man dead and on his rounds: the round, walked from the near end)
const VISIT_NEAR := 30.0                  # px: near enough the man to talk
const VISIT_LOOK := 3.0                   # s he looks about where a man should be, before he's missed
const VISIT_LINES := ["Quiet night.", "Got a light?", "Cold up there with the dead.", "Anything moving?"]
const VISIT_MISS_LINES := ["Jim? Where'd you get to?", "Hey! Where are you?", "Bill? Quit fooling.", "Now where's he gone..."]

var man: Enemy


func _init(m: Enemy) -> void:
	man = m


## His first smoke and call of nature, some way into the level (game._spawn_actors).
func roll_habits() -> void:
	smoke_at = man.game.clock + habit_rng.randf_range(SMOKE_EVERY.x * 0.3, SMOKE_EVERY.y) * _ease()
	nature_at = man.game.clock + habit_rng.randf_range(NATURE_EVERY.x * 0.3, NATURE_EVERY.y) * _ease()
	if at_party():
		drink_at = man.game.clock + party_rng.randf_range(DRINK_EVERY.x * 0.2, DRINK_EVERY.y)
		sky_at = man.game.clock + party_rng.randf_range(SKY_EVERY.x * 0.3, SKY_EVERY.y)
	if man.game.level.has("party"):
		talk_at = man.game.clock + party_rng.randf_range(TALK_EVERY.x * 0.2, TALK_EVERY.y)
	if not visit_posts.is_empty():
		visit_at = man.game.clock + visit_rng.randf_range(visit_every.x * 0.3, visit_every.y)


## His post's at the party (the map's "party": within its reach of its spot), and
## he's a drinking man.
func at_party() -> bool:
	var pt: Dictionary = man.game.level.get("party", {})
	if pt.is_empty() or man.tdata.get("sober", false):
		return false
	return Iso.to_grid(man.home).distance_to(Vector2(pt["x"], pt["y"])) <= float(pt["r"])


## Whatever he was about (a smoke, a swig, a word with a mate) can wait.
func _break_off() -> void:
	smoke_t = -1.0
	drink_t = -1.0
	if man.revelry:   # (the round for the party's sake, not let off after all)
		man.revelry = false
		man.rabble_shot = -1.0
	if talk_with:
		if is_instance_valid(talk_with) and talk_with.habits.talk_with == man:
			talk_with.habits.talk_with = null
		talk_with = null


## How much sooner his habits come round: at the funeral's wake (all of them at their
## ease, the drink coming) WAKE_EASE of the usual; else as usual.
func _ease() -> float:
	return WAKE_EASE if man.game.level.get("wake", false) else 1.0


## At his post with nothing going on: a smoke, or a call of nature. True while he's
## busy lighting up (nothing else for him to do meanwhile).
func _habits(delta: float) -> bool:
	if waiting_on:
		_count_the_minutes()
	if man.revelry and man.rabble_shot >= 0.0:   # (a round at the sky, the gun on its way up)
		man.rabble_shot -= delta
		if man.rabble_shot < 0.0:
			man.weapon.salute("revelry")
			man.revelry = false
	if smoke_t >= 0.0:
		smoke_t += delta
		man.pose = "smoke"
		man.desired = man.home_facing.rotated(0.4)   # (turned a little, out of the wind)
		if smoke_t >= SMOKE_STRIKE and smoke_t - delta < SMOKE_STRIKE:
			man.game.sfx("match", man.global_position, -10.0, 0.08, habit_rng)
			if man.game.night:
				man.game.night.flash(man.global_position + man.facing * 4.0, "match")
		if smoke_t >= SMOKE_LIGHT:
			smoke_t = -1.0
			puff_until = man.game.clock + habit_rng.randf_range(SMOKE_PUFF.x, SMOKE_PUFF.y)
			smoke_at = puff_until + habit_rng.randf_range(SMOKE_EVERY.x, SMOKE_EVERY.y) * _ease()
		return true
	if drink_t >= 0.0:
		drink_t += delta
		man.pose = "drink"
		if drink_t >= drink_len:
			drink_t = -1.0
			drink_at = man.game.clock + party_rng.randf_range(DRINK_EVERY.x, DRINK_EVERY.y)
			if party_rng.randf() < float(man.tdata.get("tipple", TIPPLE)):
				man.get_drunk()
		return true
	if talk_with:
		if not is_instance_valid(talk_with) or not talk_with.alive or talk_with.habits.talk_with != man \
				or man.game.clock >= talk_until or not _at_ease() or talk_with.habits._called_off_visit():
			_break_off()
			talk_at = man.game.clock + party_rng.randf_range(TALK_EVERY.x, TALK_EVERY.y)
			return false
		man.desired = (talk_with.global_position - man.global_position).normalized()
		if man.has_anim(man._upper_key("talk")) and fposmod(talk_until - man.game.clock, 5.0) < 2.0:
			man.pose = "talk"   # (a word and a wave of the hand, now and then)
		if man.marker_t <= 0.0:
			man._mark("...")
		return true
	if not _at_ease():
		return false
	if man.game.clock >= sky_at and _sky_shot():
		return false
	if man.game.clock >= drink_at and man.has_anim(man._upper_key("drink")):
		drink_t = 0.0
		drink_len = party_rng.randf_range(DRINK_T.x, DRINK_T.y)
		man.game.stats["drinks"] = man.game.stats.get("drinks", 0) + 1
		return true
	if man.game.clock >= talk_at and _fall_to_talking():
		return true
	if man.game.clock >= visit_at and _go_visiting():
		return true
	if man.game.clock >= nature_at and man.game.flirting_ok() and man.has_anim(man._upper_key("relieve")):
		nature_at = man.game.clock + habit_rng.randf_range(NATURE_EVERY.x, NATURE_EVERY.y) * _ease()
		if _go_off_for_nature():
			return true
	if not man.game.fires.is_empty() and man._think_warm():
		return true
	if man.game.clock >= smoke_at and man.game.clock > puff_until and man.has_anim(man._upper_key("smoke")):
		smoke_t = 0.0
		man.game.stats["smokes"] = man.game.stats.get("smokes", 0) + 1
		_light_ember()
		return true
	return false


## Would he take a glass off a waiter's tray now: at his post at the party, at his
## ease, his hands not already full of a bottle or a cigar, nor his mind on a mate.
func would_drink() -> bool:
	return man.alive and at_party() and _at_ease() and drink_t < 0.0 and smoke_t < 0.0 and talk_with == null \
		and man.global_position.distance_to(man.home) <= 6.0 and man.has_anim(man._upper_key("drink"))


## Would he go out on the floor with a girl now: drunk enough to, at his post at the
## party, at his ease, nothing in his hands nor on his mind (see Band).
func would_dance() -> bool:
	return man.alive and man.is_drunk() and at_party() and _at_ease() and drink_t < 0.0 and smoke_t < 0.0 \
		and talk_with == null and dance_with == null and man.global_position.distance_to(man.home) <= 6.0 \
		and man.has_anim(man._upper_key("dance"))


## A girl's asked him: out to the floor with her, his post left to look after itself.
func ask_to_dance(girl: Civilian) -> void:
	_break_off()
	man.st = Enemy.St.ERRAND
	man.errand = "dance"
	man.errand_t = 0.0
	dance_with = girl
	man.path_to(girl.his_spot())
	if Civilian.dance_rng.randf() < 0.4:
		man._say(man._line("dance", ["Well, now!", "¡Ándale pues!", "Don't mind if I do.", "Hic! Lead on."], Civilian.dance_rng))
	man._log("dances")


## Out on the floor: to his place across from her, then round and round with her
## while the band plays. She lets him go, the music stops or she runs, and he's back
## to his post.
func _dance_errand(delta: float) -> void:
	var g := dance_with
	if g == null or not is_instance_valid(g) or not g.alive or g.dancer != man \
			or not g.st in [Civilian.St.TO_DANCE, Civilian.St.DANCE] or man.game.band == null or not man.game.band.playing:
		if g and is_instance_valid(g) and g.dancer == man:
			g.dancer = null
		dance_with = null
		man.errand = ""
		man.errand_t = 0.0
		man._go_back()
		return
	var at := g.his_spot()
	if man.errand_t <= 0.0 and man.global_position.distance_to(at) > 8.0:   # (on his way out to her)
		if man.path.is_empty() or man.path_i >= man.path.size() or man.path[man.path.size() - 1].distance_to(at) > 10.0:
			man.path_to(at)
		man.follow_path(man.walk)
		return
	man.errand_t += delta
	var to := at - man.global_position   # (his place goes round with the turning: he keeps to it, and a step to catch up)
	var round_: Vector2 = -(at - g.dance_c).orthogonal() * Civilian.SPIN if g.is_dancing() else Vector2.ZERO
	man.velocity = round_ + to * 4.0
	man.velocity = man.velocity.limit_length(maxf(man.walk, round_.length() * 1.5))
	man.desired = (g.global_position - man.global_position).normalized()
	if g.is_dancing():
		man.pose = "dance"


## A waiter at his elbow with the tray: he takes a glass and drinks it there and then,
## as he would a swig of his own, and it may be the one that does it (_habits). His
## own next swig is put back from the end of it.
func take_drink(dice: RandomNumberGenerator) -> bool:
	if not would_drink():
		return false
	drink_t = 0.0
	drink_len = dice.randf_range(DRINK_T.x, DRINK_T.y)
	man.game.stats["drinks"] = man.game.stats.get("drinks", 0) + 1
	man.game.stats["drinks served"] = man.game.stats.get("drinks served", 0) + 1
	return true


## A mate near, at ease and doing nothing: they turn to each other and talk.
func _fall_to_talking() -> bool:
	talk_at = man.game.clock + party_rng.randf_range(TALK_EVERY.x, TALK_EVERY.y)
	for e in man.game.enemies:
		if e != man and e.alive and e.gang == man.gang and e.habits.talk_with == null and e.habits.smoke_t < 0.0 and e.habits.drink_t < 0.0 \
				and e.global_position.distance_to(man.global_position) < TALK_NEAR and e.habits._at_ease() \
				and e.global_position.distance_to(e.home) <= 6.0:
			talk_with = e
			e.habits.talk_with = man
			talk_until = man.game.clock + party_rng.randf_range(TALK_T.x, TALK_T.y)
			e.habits.talk_until = talk_until
			man.game.stats["talks"] = man.game.stats.get("talks", 0) + 1
			return true
	return false


## Time for a visit (a placement's "visits"): off to one of the men posted near, picked
## on his own dice. True if he's gone.
func _go_visiting() -> bool:
	visit_at = man.game.clock + visit_rng.randf_range(visit_every.x, visit_every.y)
	var post := visit_posts[visit_rng.randi() % visit_posts.size()]
	var mate: Enemy = null
	var best := 40.0   # (px: the man whose post it is, alive or not)
	for e in man.game.enemies:
		if e != man and e.gang == man.gang and e.home.distance_to(post) < best:
			best = e.home.distance_to(post)
			mate = e
	if mate == null:
		return false
	visit_mate = mate
	man.st = Enemy.St.ERRAND
	man.errand = "visit"
	man.errand_t = 0.0
	visit_way = PackedVector2Array([mate.home])
	if not mate.alive and mate.patrol.size() > 1:   # (he'll be somewhere on his round: walk it)
		var k := 0
		for i in mate.patrol.size():
			if mate.patrol[i].distance_to(man.global_position) < mate.patrol[k].distance_to(man.global_position):
				k = i
		visit_way = PackedVector2Array()
		var back := k == mate.patrol.size() - 1
		for i in mate.patrol.size():
			visit_way.append(mate.patrol[(k - i + mate.patrol.size()) % mate.patrol.size()] if back
				else mate.patrol[(k + i) % mate.patrol.size()])
	man.path_to(mate.global_position if mate.alive else visit_way[0])
	man.game.stats["visits"] = man.game.stats.get("visits", 0) + 1
	man._log("goes over to see a mate")
	return true


## Off to see a mate, then talking with him; the mate dead, to where he stood, and if
## there's no body there he's missed (a body seen on the way is found as any is, and
## that takes him off this).
func _visit_errand(delta: float) -> void:
	var m := visit_mate
	if m == null or not is_instance_valid(m):
		_end_visit()
		return
	if not m.alive:
		if man.errand_t <= 0.0 and not man.follow_path(man.walk):
			return   # (right up to where he stood: not to be fooled by a corner)
		if man.errand_t <= 0.0 and visit_way.size() > 1:   # (on along his round)
			visit_way.remove_at(0)
			man.path_to(visit_way[0])
			return
		man.errand_t += delta   # (there, and no man: he looks about him a moment, his lantern round)
		man.velocity = Vector2.ZERO
		man.desired = Vector2.from_angle(man.errand_t * 1.4)
		if man.errand_t < VISIT_LOOK:
			return
		_end_visit()
		if not man.known_corpses.has(m):   # (not lying where he stood: gone)
			man.start_investigate(m.home, false)
			man.wary = true
			man._say(man._line("missing", VISIT_MISS_LINES, visit_rng))
			man.game.stats["missed"] = man.game.stats.get("missed", 0) + 1
			man._log("misses a mate he came to see")
		return
	if man.errand_t <= 0.0:   # (on his way over: the man may be on his rounds, so after him)
		if not m.st in [Enemy.St.GUARD, Enemy.St.PATROL]:
			_end_visit()   # (busy with something: another time)
			return
		if man.global_position.distance_to(m.global_position) > VISIT_NEAR:
			man.repath_t -= delta
			if man.path.is_empty() or man.path_i >= man.path.size() or man.repath_t <= 0.0 \
					or man.path[man.path.size() - 1].distance_to(m.global_position) > 16.0:
				man.path_to(m.global_position)
			man.follow_path(man.walk)
			return
		if m.habits.talk_with != null:
			return   # (a word with someone else: he waits his turn)
		man.errand_t = delta
		talk_with = m
		m.habits.talk_with = man
		m.habits.smoke_t = -1.0
		m.habits.drink_t = -1.0
		talk_until = man.game.clock + visit_rng.randf_range(visit_talk.x, visit_talk.y)
		m.habits.talk_until = talk_until
		if visit_rng.randf() < 0.5:
			man._say(man._line("visit", VISIT_LINES, visit_rng))
		man.game.stats["talks"] = man.game.stats.get("talks", 0) + 1
		man.game.stats["visit talks"] = man.game.stats.get("visit talks", 0) + 1
		man._log("talks with a mate at his post")
		return
	man.errand_t += delta
	if not m.alive or m.habits.talk_with != man or man.game.clock >= talk_until or not m.st in [Enemy.St.GUARD, Enemy.St.PATROL]:
		_end_visit()
		return
	man.velocity = Vector2.ZERO
	man.desired = (m.global_position - man.global_position).normalized()
	if man.has_anim(man._upper_key("talk")) and fposmod(talk_until - man.game.clock, 5.0) < 2.0:
		man.pose = "talk"
	if man.marker_t <= 0.0:
		man._mark("...")


## Done visiting (or called off it): back to his post.
func _end_visit() -> void:
	if talk_with:
		if is_instance_valid(talk_with) and talk_with.habits.talk_with == man:
			talk_with.habits.talk_with = null
		talk_with = null
	visit_mate = null
	man.errand = ""
	man.errand_t = 0.0
	man._go_back()


## A visitor who's been called away from talking with a man (st no longer his errand):
## the man he was talking to stops too.
func _called_off_visit() -> bool:
	return not visit_posts.is_empty() and man.st != Enemy.St.ERRAND


## A man on his rounds stopped to talk with a visitor: he stands and talks till it's
## done or something's up, then goes on. True while he's at it.
func _talking_on_round() -> bool:
	if not is_instance_valid(talk_with) or not talk_with.alive or talk_with.habits.talk_with != man \
			or man.game.clock >= talk_until or talk_with.habits._called_off_visit() \
			or man.reaction != "" or man.suspicion >= 0.2 or man.sees_player or man.alarm_role != "":
		_break_off()
		return false
	man.velocity = Vector2.ZERO
	man.desired = (talk_with.global_position - man.global_position).normalized()
	if man.has_anim(man._upper_key("talk")) and fposmod(talk_until - man.game.clock, 5.0) < 2.0:
		man.pose = "talk"
	if man.marker_t <= 0.0:
		man._mark("...")
	return true


## A drunk with a pistol in his hand and rounds in it: one at the sky, and a whoop.
## True if he does.
func _sky_shot() -> bool:
	sky_at = man.game.clock + party_rng.randf_range(SKY_EVERY.x, SKY_EVERY.y)
	if not man.is_drunk() or man.kind_of_gun() != "pistol" or man.weapon.loaded() < 3 \
			or not man.weapon.can_fire() or not man.has_anim(man._upper_key("salute")):
		return false
	man.rabble_shot = 0.5
	man.revelry = true
	man.play_action("salute")
	man._say(man._line("whoop", ["Yee-haw!", "Ha-ha!", "Woo-hoo!", "To the company!", "¡Ajúa!", "¡Salud!"], party_rng))
	man.game.stats["rounds at the sky"] = man.game.stats.get("rounds at the sky", 0) + 1
	return true


## Somewhere he'd go for it: nobody near (man or woman, sitting at a table or not;
## the mates of his own post he's used to, bar at a party), and after dark out of
## the light.
func _decent(at: Vector2) -> bool:
	if man.game.night and man.game.night.lamplight(at) > NATURE_DARK:
		return false   # (a lamp's pool: the dawn coming up lights everywhere, and that's no matter)
	var party := at_party()
	for e in man.game.enemies:
		if e != man and e.alive and e.global_position.distance_to(at) < NATURE_PRIVATE \
				and (party or e.home.distance_to(man.home) >= Enemy.PESO_MATES):   # (his own post's mates don't count, but at a party)
			return false
	for c in man.game.civilians:
		if c.alive and c.global_position.distance_to(at) < NATURE_PRIVATE:
			return false
	return true


## Standing his post, calm, nobody at his elbow, nobody of his post off already.
func _at_ease() -> bool:
	return man.revealed and man.st == Enemy.St.GUARD and man.alarm_role == "" and not man.in_posse and not man.posted() \
		and man.reaction == "" and man.suspicion < 0.2 and man.sweetheart == null and man.watching == null \
		and waiting_on == null and not man.sees_player and man.game.quiet_for() > 20.0


## Off to the nearest wall a little way from his post, his back to the street (or,
## with none handy, a little way off with his back to his post).
func _go_off_for_nature() -> bool:
	var best := INF
	var spot := Vector2.INF
	var face := Vector2.ZERO
	var turn := habit_rng.randf() * TAU
	var far := NATURE_FAR_PARTY if at_party() else NATURE_FAR
	for i in 16:
		var dir := Vector2.from_angle(turn + TAU * i / 16.0)
		var hit: Dictionary = man.game.ray(man.home, man.home + dir * far.y, Iso.LAYER_WALL)
		if hit.is_empty():
			continue
		var d := man.home.distance_to(hit["position"])
		if d < far.x or d >= best:
			continue
		var at: Vector2 = hit["position"] + hit["normal"] * 9.0
		if not _decent(at):
			continue
		var way: PackedVector2Array = man.game.find_path(man.home, at, [], 3.5, man.ice_shy)
		if way.is_empty() or way[way.size() - 1].distance_to(at) > 8.0:
			continue
		best = d
		spot = at
		face = -hit["normal"]
	if spot == Vector2.INF:   # no wall handy: a little way off, his back to his post
		for i in 8:
			var dir := Vector2.from_angle(turn + TAU * i / 8.0)
			var at: Vector2 = man.home + dir * (habit_rng.randf_range(far.x, far.y * 0.8) if at_party() else habit_rng.randf_range(70.0, 100.0))
			if not man.game.ray(man.home, at, Iso.LAYER_WALL | Iso.LAYER_COVER).is_empty() or not _decent(at):
				continue
			var way: PackedVector2Array = man.game.find_path(man.home, at, [], 3.5, man.ice_shy)
			if way.is_empty() or way[way.size() - 1].distance_to(at) > 8.0:
				continue
			spot = at
			face = dir
			break
	if spot == Vector2.INF:
		return false
	for e in man.game.enemies:
		if e != man and e.alive and e.st == Enemy.St.GUARD and e.revealed and e.habits.waiting_on == null \
				and e.home.distance_to(man.home) < Enemy.PESO_MATES:
			e.habits.waiting_on = man   # (his mate keeps count)
			break
	man.st = Enemy.St.ERRAND
	man.errand = "nature"
	man.errand_t = 0.0
	man.errand_at = spot
	man.errand_face = face
	man.errand_since = man.game.clock
	man.errand_len = habit_rng.randf_range(NATURE_T.x, NATURE_T.y)
	man.path_to(spot)
	if habit_rng.randf() < 0.5:
		man._say(man._line("nature", NATURE_LINES, habit_rng))
	man.game.stats["calls of nature"] = man.game.stats.get("calls of nature", 0) + 1
	return true


func _nature_errand(delta: float) -> void:
	if man.errand_t <= 0.0 and man.global_position.distance_to(man.errand_at) > 6.0 and not man.follow_path(man.walk):
		return
	man.velocity = Vector2.ZERO
	man.desired = man.errand_face
	man.pose = "relieve"
	man.errand_t += delta
	if man.errand_t >= man.errand_len:
		man.errand = ""
		man.errand_t = 0.0
		man._go_back()


## A mate of his post off on a call of nature: back, and that's that; gone too long,
## and he goes to see where he's got to: to the wall the man went off to, which is all
## he knows, wherever he (or his body) may be by then.
func _count_the_minutes() -> void:
	var m := waiting_on
	if not is_instance_valid(m) or (m.alive and not (m.st == Enemy.St.ERRAND and m.errand == "nature")):
		waiting_on = null
		return
	if man.game.clock - m.errand_since < NATURE_MISSED + 2.0 * m.home.distance_to(m.errand_at) / maxf(m.walk, 1.0):
		return   # (and the walk there and back: further at a party, slower for a drunk)
	waiting_on = null
	man._say(man._line("missed", MISSED_LINES, habit_rng))
	man.start_investigate(m.errand_at, false)
	man._log("missed mate")


## The match, then the cigar's glow and a thread of smoke, at his mouth.
func _light_ember() -> void:
	if ember == null:
		ember = Node2D.new()
		ember.z_index = 1
		ember.draw.connect(_draw_ember)
		man.add_child(ember)


func _draw_ember() -> void:
	var lighting := smoke_t >= 0.0
	if not man.alive or (not lighting and man.game.clock > puff_until) or man.st != Enemy.St.GUARD:
		return
	var mouth := Vector2(man.facing.x * 3.0, -29.0)
	if lighting:
		if smoke_t >= SMOKE_STRIKE and smoke_t < SMOKE_STRIKE + 2.5:   # the match, flaring then steady
			var k := clampf(1.0 - (smoke_t - SMOKE_STRIKE) / 2.5, 0.3, 1.0)
			var flick := 0.5 + 0.5 * sin(man.t * 37.0)
			ember.draw_circle(mouth + Vector2(man.facing.x * 2.0, 4.0), 4.0 * k + flick, Color(1.0, 0.75, 0.3, 0.25 * k))
			ember.draw_circle(mouth + Vector2(man.facing.x * 2.0, 4.0), 1.2 + flick * 0.5, Color(1.0, 0.95, 0.6, 0.9))
		return
	var glow := 0.55 + 0.45 * sin(man.t * 1.3)
	if man.dark_seen < 1.5:   # (after dark, too far to make him out: only the ember, a point of orange)
		if not man.occluded:
			ember.draw_circle(mouth + Vector2(man.facing.x * 2.5, 1.0), 0.9, Color(1.0, 0.5, 0.18, 0.5 + 0.5 * glow))
		return
	ember.draw_circle(mouth + Vector2(man.facing.x * 2.5, 1.0), 0.8, Color(1.0, 0.45, 0.15, glow))
	for i in 4:   # a thread of smoke, drifting up and off
		var f := fposmod(man.t * 0.35 + i * 0.25, 1.0)
		var at := mouth + Vector2(man.facing.x * 3.0 + sin(man.t * 1.7 + i) * 2.0 + f * 5.0, -f * 16.0)
		ember.draw_circle(at, 1.0 + f * 2.2, Color(0.85, 0.85, 0.82, 0.3 * (1.0 - f)))
