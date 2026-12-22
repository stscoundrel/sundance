extends SceneTree
## Puente de Plata's company men (data/enemies.json, tools/make_puente.py):
##   types    - every company type speaks English, its body is baked holding every gun
##              it may carry, and Silverhand alone leads them.
##   placed   - the company holds the valley: guards, strikebreakers, the foreman, the
##              detective, the marksman and Silverhand, with the gunslinger, the gamblers,
##              the drunkards, a saloon girl and the rurales brought along.
##   drunk    - a man placed drunk aims worse, sees slower and walks slower than the same
##              man sober; the bridge guards are sober.
##   lanterns - the guards on their rounds and the foreman carry a light (a lantern, or
##              the bridge's a torch: see test_torches); the detective
##              walks the dark without one.
##   dazzled  - stood in a lantern's light, a guard sees less into the dark; the
##              detective doesn't.
##   leader   - Silverhand down, the company's leaderless.
##   godot --headless --path . --fixed-fps 60 -s tests/test_company.gd

const COMPANY := ["guard", "strikebreaker", "foreman", "detective", "marksman", "silverhand"]

var game: Node
var frame := 0
var failures := 0
var step := "types"


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_alarm", true)
	seed(31)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _types() -> void:
	step = "types"
	var types: Dictionary = game.enemy_data["types"]
	for k in COMPANY:
		var td: Dictionary = types[k]
		check(td.get("tongue", "") == "english", "a %s speaks Spanish" % k)
		var body: Dictionary = game.meta["chars"].get(td["template"], {})
		check(not body.is_empty(), "%s's body (%s) isn't baked" % [k, td["template"]])
		var guns: Array = []
		for o in td.get("loadouts", [{"guns": td["loadout"]}]):
			guns += o["guns"]
		for gk in guns:
			check(gk in body.get("guns", []), "%s's body isn't baked holding a %s" % [k, gk])
	var leads: Array = COMPANY.filter(func(k): return types[k].get("coordinator", false))
	check(leads == ["silverhand"], "the company's leaders: %s" % [leads])
	check(types["silverhand"].get("boss", false), "Silverhand's no boss")


func _of(kind: String) -> Array:
	return game.enemies.filter(func(e): return e.kind == kind)


func _placed() -> void:
	step = "placed"
	for k in COMPANY + ["gunslinger", "gambler", "drunkard", "saloon_girl", "rural", "teniente"]:
		check(not _of(k).is_empty(), "no %s in the valley" % k)
	check(_of("silverhand").size() == 1, "%d Silverhands" % _of("silverhand").size())
	var stand_ins: Array = game.enemies.filter(func(e): return e.kind in ["rifleman", "cowboy", "pistolero", "poacher", "hillbilly", "bandido"])
	check(stand_ins.is_empty(), "other towns' men still stand in: %s" % [stand_ins.map(func(e): return e.kind)])
	check(game.enemies.size() >= 28 and game.enemies.size() <= 36, "%d men at night" % game.enemies.size())

	step = "drunk"
	var plain: Dictionary = game.enemy_type("guard")
	var drunk: Array = _of("guard").filter(func(e): return e.tdata.get("drunk", false))
	var sober: Array = _of("guard").filter(func(e): return not e.tdata.get("drunk", false))
	check(drunk.size() >= 3 and sober.size() >= 5, "%d drunk guards, %d sober" % [drunk.size(), sober.size()])
	for e in drunk:
		check(float(e.tdata["aim"]) > float(plain["aim"]) * 1.5, "a drunk guard aims %.2f" % e.tdata["aim"])
		check(e.tdata["reflex"][0] > plain["reflex"][0] * 1.4, "a drunk guard sees as quick as a sober one")
		check(e.walk < Enemy.WALK * float(plain["speed"]), "a drunk guard walks as straight as a sober one")
	for e in sober:
		check(is_equal_approx(float(e.tdata["aim"]), float(plain["aim"])), "a sober guard aims %.2f" % e.tdata["aim"])
	var bridge: Array = game.enemies.filter(func(e): return Iso.to_grid(e.home).x < 52.0 and Iso.to_grid(e.home).y < 45.0)
	check(bridge.filter(func(e): return e.tdata.get("drunk", false)).is_empty(), "a drunk at the bridge")
	check(_of("strikebreaker").all(func(e): return e.tdata.get("drunk", false)), "a sober strikebreaker")

	step = "lanterns"
	var rounds: Array = _of("guard").filter(func(e): return e.patrol.size() > 1 and e.tdata.get("lantern", true))
	check(rounds.size() >= 2, "%d guards on their rounds with a light" % rounds.size())
	for e in rounds:
		var held := "torch" if e.tdata.get("torch", false) else "lantern"
		check(not e.lamp.is_empty() and e.anim_gun == held, "a guard on his rounds without a %s in his hand" % held)
	for e in _of("foreman"):
		check(not e.lamp.is_empty(), "the foreman's without his lantern")
	for e in _of("detective"):
		check(e.lamp.is_empty(), "the detective carries a light")
		check(e.patrol.size() > 1, "the detective stands still")


func _dazzle() -> void:
	step = "dazzled"
	var carrier: Enemy = _of("guard").filter(func(e): return not e.lamp.is_empty())[0]
	var at: Vector2 = carrier.global_position + Vector2(6, 0)
	check(game.night.dazzled(at), "not dazzling by a lit lantern")
	var g: Enemy = _of("guard").filter(func(e): return e.lamp.is_empty())[0]
	var d: Enemy = _of("detective")[0]
	g.global_position = at
	d.global_position = at
	check(g.dark_reach() < Enemy.NEAR, "a guard in the light sees as far into the dark (%.0f)" % g.dark_reach())
	check(is_equal_approx(d.dark_reach(), Enemy.NEAR), "the detective's dazzled (%.0f)" % d.dark_reach())


func _leader() -> void:
	step = "leader"
	check(not game.gang_alarm.leaderless, "leaderless before he's down")
	var s: Enemy = _of("silverhand")[0]
	s.die(Vector2.RIGHT, game.player)
	check(game.gang_alarm.leaderless, "Silverhand down, and still they've a leader")


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
	if frame == 6:
		for e in game.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		_types()
		_placed()
		_dazzle()
		_leader()
		print("company test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	return false
