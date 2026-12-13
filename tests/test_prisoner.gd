extends SceneTree
## Puente de Plata's strike leader at the pole (scripts/captive.gd, a town's own way):
##   tied     - tied in the yard, a sober guard over him who isn't one to turn out; a
##              shot alone starts no count.
##   turnout  - the party turning out (his cover blown) sets the guard counting, 25 s.
##   guard    - the guard dropped: the count stops, the man lives.
##   boss     - and Silverhand's on his way down to the pole, and counts it out himself
##              (SILVERHAND under the count); dropped too, and the man lives.
##   free     - E held by him: loose, and off on his own down the yard and away off the
##              bottom of the map, never near the river; gone there, and for good.
##   record   - saved, he's kept on the record for the funeral as the striker (not as
##              Cruz Verde's captive), the company not wiped out.
##   powder   - the powder shot where it lies by the hut: it burns, it goes up, and the
##              job with it (the level's lost).
##   godot --headless --path . --fixed-fps 60 -s tests/test_prisoner.gd

var game: Node
var frame := 0
var failures := 0
var step := "tied"
var t := 0.0
var mark := 0.0
var waded := false
var bridged := false
const HOME := Vector2(83.2, 82.8)   # (the bottom of the map, past the barracks and the pines)
const SAFE := Vector2(-2000, 2000)


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_alarm", true)
	Engine.set_meta("no_fireworks", true)
	Engine.set_meta("record_file", "user://test_prisoner_record.json")
	Record.forget()
	seed(31)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _finish() -> bool:
	Input.action_release("knife")
	print("prisoner test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


func at(x: float, y: float) -> Vector2:
	return Iso.to_screen(Vector2(x, y))


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
	if frame <= 3:
		return false
	t += delta
	if t < 5.0:
		return false   # (the opening)
	if t > 80.0:
		check(false, "stuck in %s" % step)
		return _finish()
	var cap: Captive = game.captive
	match step:
		"tied":
			check(cap != null, "no strike leader")
			if cap == null:
				return _finish()
			check(cap.state == "tied" and cap.starts == "turnout", "not tied, or counting from the first shot")
			check(cap.guard != null and cap.guard.captor and Iso.to_grid(cap.guard.global_position).distance_to(Vector2(68.0, 56.2)) < 2.0,
				"his guard isn't by the pole: %s" % (Iso.to_grid(cap.guard.global_position) if cap.guard else "none"))
			check(not cap.guard in game.turnout.men, "his guard would turn out with the party")
			check(cap.marks().size() == 1 and cap.marks()[0][1] == "THE STRIKE LEADER", "the HUD's not pointing at him")
			for e in game.enemies:   # (nobody about but the guard)
				if e != cap.guard:
					e.process_mode = Node.PROCESS_MODE_DISABLED
					e.global_position = SAFE + Vector2(e.get_index() * 30, 0)
			game.player.in_coffin = true   # (unseen)
			game.player.global_position = at(10.0, 44.0)
			game.last_gunfire = game.clock   # (a shot somewhere)
			mark = t
			step = "shot"
		"shot":
			if t - mark > 1.0:
				check(cap.state == "tied" and cap.seconds_left() < 0.0, "a shot alone set him counting")
				game.turnout.trouble(at(64.0, 50.0), "test")
				mark = t
				step = "turnout"
		"turnout":
			if cap.state == "guard":
				check(cap.seconds_left() > 24.0 and cap.seconds_left() <= 25.0, "the count's %.1f s" % cap.seconds_left())
				check(cap.guard.alive and cap.holds(cap.guard), "the guard's not holding him")
				mark = t
				step = "guard"
			elif t - mark > 1.0:
				check(false, "the party turned out, and no count")
				return _finish()
		"guard":
			if t - mark > 2.0:
				cap.guard.take_hit(99, Vector2.RIGHT, game.player)
				mark = t
				step = "dropped"
		"dropped":
			if t - mark > 0.5:
				check(cap.state == "coming" and cap.general != null and cap.general.kind == "silverhand" and cap.man.alive,
					"his guard down, and Silverhand's not coming: %s" % cap.state)
				if cap.general == null:
					return _finish()
				cap.general.global_position = at(70.0, 49.0)   # (a short walk down from his forecourt)
				cap.general.process_mode = Node.PROCESS_MODE_INHERIT
				mark = t
				step = "boss"
		"boss":
			if cap.state == "general":
				check(cap.seconds_left() > 24.0, "Silverhand's count is %.1f s" % cap.seconds_left())
				var says := false
				for l in game.hud.status_lines():
					says = says or str(l[0]).begins_with("SILVERHAND: ")
				check(says, "the HUD doesn't say Silverhand's counting")
				cap.general.take_hit(99, Vector2.RIGHT, game.player)
				mark = t
				step = "boss_down"
			elif t - mark > 20.0:
				check(false, "Silverhand never got to the pole: %s at %s" % [cap.state, Iso.to_grid(cap.general.global_position)])
				return _finish()
		"boss_down":
			if t - mark > 0.5:
				check(cap.state == "tied" and cap.man.alive, "Silverhand down, and still: %s" % cap.state)
				game.player.in_coffin = false
				game.player.global_position = cap.man.global_position + Vector2(-14, 6)
				game.player.velocity = Vector2.ZERO
				Input.action_press("knife")
				mark = t
				step = "free"
		"free":
			if cap.state == "freed":
				Input.action_release("knife")
				game.player.in_coffin = true
				game.player.global_position = at(10.0, 44.0)
				check(Iso.to_grid(cap.man.refuge).distance_to(HOME) < 1.0, "he's not making for the bottom of the map")
				mark = t
				step = "home"
			elif t - mark > 3.0:
				check(false, "never cut loose")
				return _finish()
		"home":
			var m: Civilian = cap.man
			waded = waded or game.river.wading(m.global_position)
			bridged = bridged or game.river.on_bridge(m.global_position)
			if m.st == Civilian.St.GONE:
				check(not waded and not bridged, "away by the river")
				check(m.kept_in and m.home.distance_to(m.refuge) < 1.0, "he'll come back out and walk to the pole when it's quiet")
				check(Iso.to_grid(m.global_position).distance_to(HOME) < 3.0, "gone at %s, not off the bottom of the map" % Iso.to_grid(m.global_position))
				check(m.alive and game.stats.get("captive", "") == "saved", "not saved")
				step = "record"
				game.level_entry["hidden"] = false   # (a hidden town keeps nothing)
				game._keep_record()
				game.level_entry["hidden"] = true
				var rec: Dictionary = Record.towns().get("puente", {})
				check(rec.get("striker") == "saved" and not rec.has("captive"), "kept wrong: %s" % rec)
				check(rec.get("company_wiped") == false, "the company counted wiped out: %s" % rec)
				Record.forget()
				game.bridge.powder.shot(game.player)
				mark = t
				step = "powder"
			elif t - mark > 40.0:
				check(false, "never home: at %s" % Iso.to_grid(m.global_position))
				return _finish()
		"powder":
			if game.state == "lost":
				check(t - mark > 2.5, "it went up in %.1f s" % (t - mark))
				check(game.bridge.state == "lost" and game.stats.has("powder lost"), "lost, but not for the powder")
				check(game.river.on_bridge(at(38.6, 38.5)), "the bridge went with it")
				return _finish()
			elif t - mark > 6.0:
				check(false, "the powder shot, and the level goes on: %s" % game.state)
				return _finish()
	return false
