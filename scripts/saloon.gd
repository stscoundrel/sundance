class_name Saloon
extends RefCounted
## The gang's reserve, drinking in the den (the saloon, the map's "reserve") until the
## shooting comes close and loud enough (heat), or a runner fetches them. Silence the
## street first and they never come; once out, they have to die too.

const DEN_EAR := 450.0       # px from the den door: gunfire this close heats it up
const DEN_HEAT := 7.0        # this much heat (about a shot each) and out they come
const DEN_COOL := 0.25       # heat lost a second
const RUNNER_AFTER := 3.0    # seconds of fighting before someone runs for help
const RUNNER_CD := 15.0      # after a runner falls, before another goes

var game: Node
var den := {}   # {door, sprite, corner, squad, heat, rallied, cause, spawn_t, runner, runner_cd, fight_t, alarm}; empty: no reserve here


func _init(g: Node) -> void:
	game = g


## Gunfire, near enough the door: they put their glasses down.
func hear_shot(pos: Vector2, kind: String) -> void:
	if den.has("door") and not den["rallied"] and pos.distance_to(den["door"]) < DEN_EAR:
		den["heat"] += 3.0 if kind == "blast" else 1.0
		den["alarm"] = pos
		if den["heat"] >= DEN_HEAT:
			rally("gunfire")


func _update_den(delta: float) -> void:
	if not den.has("door"):
		return
	if den["rallied"]:
		_spill_out(delta)
		return
	den["heat"] = maxf(0.0, den["heat"] - DEN_COOL * delta)
	den["runner_cd"] = maxf(0.0, den["runner_cd"] - delta)
	var fighting := false
	for e: Enemy in game.enemies:
		if e.alive and e.st == Enemy.St.COMBAT:
			fighting = true
			break
	den["fight_t"] = den["fight_t"] + delta if fighting else 0.0
	var r = den["runner"]
	if r != null and (not is_instance_valid(r) or not r.alive):
		den["runner"] = null
		den["runner_cd"] = RUNNER_CD
		r = null
	if r == null and fighting and den["fight_t"] > RUNNER_AFTER and den["runner_cd"] <= 0.0:
		_send_runner()


## Someone breaks off from the fight and runs for the saloon: the least use in it
## (the weak types first), nearest the door, and not the one with the stranger in
## his sights.
func _send_runner() -> void:
	var best: Enemy = null
	var best_score := INF
	for e: Enemy in game.enemies:
		if not e.alive or e.st != Enemy.St.COMBAT or e.in_posse or e.rank >= 2 or e.sees_player or e.posted():
			continue
		var score: float = e.global_position.distance_to(den["door"])
		score += 0.0 if e.kind in ["bandido", "pistolero", "drunkard"] else 300.0
		if score < best_score:
			best_score = score
			best = e
	if best:
		den["runner"] = best
		best.run_for_help(den["door"])
		game.stats["runners"] = game.stats.get("runners", 0) + 1


## The reserve comes out: a shout from inside, the den's shutters slam, and a
## moment later they spill out of the door one after another, spoiling for a fight.
func rally(cause: String) -> void:
	if den.is_empty() or den["rallied"] or game.state != "play":
		return
	den["rallied"] = true
	den["cause"] = cause
	den["spawn_t"] = 2.5   # chairs scrape: a moment's warning
	if game.seen_pos != Vector2.ZERO and game.staleness() < 10.0:
		den["alarm"] = game.seen_pos
	for sh in game.shutters:
		if sh.get_parent() == den["sprite"] and not sh.shut:
			sh._slam_in(randf_range(0.0, 0.6))
	game.hud.banner("¡Vámonos, muchachos!  The saloon empties!")
	game.sfx("sting", null, -6.0, 0.0)
	game.stats["rally"] = cause


func _spill_out(delta: float) -> void:
	if den["squad"].is_empty() or game.state != "play":
		return
	den["spawn_t"] -= delta
	if den["spawn_t"] > 0.0:
		return
	den["spawn_t"] = 0.7
	var kind: String = den["squad"].pop_front()
	var door: Vector2 = den["door"]
	var at := door + Vector2(randf_range(-6.0, 6.0), randf_range(0.0, 6.0))
	var en: Enemy = game._add_enemy(kind, at, PackedVector2Array(), rad_to_deg((den["alarm"] - door).angle()))
	# after the fight: back out front of the den, each to his own spot, out in the
	# open towards where the trouble was (all on one, or one they can't reach, and
	# they'd jostle there for good, blocking the way past)
	var fwd: Vector2 = (den["alarm"] - door).normalized()
	var homes: Array = den.get_or_add("homes", [])
	var angles: Array = range(12).map(func(k): return k * TAU / 12.0)
	angles.sort_custom(func(a, b): return Vector2.from_angle(a).dot(fwd) > Vector2.from_angle(b).dot(fwd))
	en.home = door + fwd * 40.0
	var found := false
	for r in [36.0, 56.0, 76.0]:
		for a in angles:
			var spot: Vector2 = door + Vector2.from_angle(a) * r
			if game.is_free(spot) and game.clear_path(door, spot) and homes.all(func(h): return h.distance_to(spot) > 18.0):
				en.home = spot
				found = true
				break
		if found:
			break
	homes.append(en.home)
	en.enter_combat(den["alarm"], false, false)
	if randf() < 0.5:
		en.say_line("spot", ["¡Vámonos!"])
	game.stats["reinforcements"] = game.stats.get("reinforcements", 0) + 1
