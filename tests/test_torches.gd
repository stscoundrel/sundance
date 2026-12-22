extends SceneTree
## Torches (Night.carry_torch, Enemy.take_torch), at Puente de Plata's bridge:
##   who      - the guard at the ore shed holds a torch from the start (the rest of the
##              bridge's watch carry lanterns), and two more guards are handed one (as
##              a turn-out will): up in the left hand, baked so (its flame drawn live
##              over its head), a pistol out in the other, a pool half as big again as
##              a lantern's, hung higher; and no lanterns among them.
##   watch    - a torch-bearer's on watch: no smoke, no drink, no dance.
##   glass    - there's no glass to shoot out: a torch isn't one of the fragile things.
##   fight    - in a fight he keeps his torch up and his pistol going; a man with only
##              a long gun lets a torch drop, as he would a lantern.
##   dropped  - killed, his torch burns on in the dirt (a smaller pool), and gutters out
##              in its own time; nobody goes to light it again.
##   stamp    - the stranger stamps a dropped one out with E held.
##   sunup    - his torch put out by day, a man has his long gun in his hands again;
##              but not one he threw down for his pistol before he took it up.
##   godot --headless --path . --fixed-fps 60 -s tests/test_torches.gd

var game: Node
var night: Night
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []
var bearers: Array = []
var fighter: Enemy
var long_gun: Enemy
var long_light: Dictionary
var dead_light: Dictionary
var other_light: Dictionary


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "puente")
	seed(43)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
		_plan()
	if frame <= 3:
		return false
	t += delta
	if queue.is_empty():
		print("torches test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	if t >= queue[0][0]:
		var c: Callable = queue[0][1]
		var limit: float = queue[0][2] if queue[0].size() > 2 else INF
		var r = c.call()
		if r == false and t < limit:
			return false   # (not yet: ask again next frame)
		if r == false:
			check(false, "timed out")
		queue.pop_front()
		t = 0.0
	return false


func _torches() -> Array:
	return night.lights.filter(func(l): return l["torch"])


func _plan() -> void:
	queue = [
		[0.0, func():
			return game.state == "play", 15.0],
		[0.5, func():
			step = "who"
			night = game.night
			check(night != null, "no night")
			if night == null:
				queue.clear()
				return
			game.player.in_coffin = true   # (unseen throughout)
			var ts := _torches()
			check(ts.size() == 1, "%d torches, not the ore shed's one" % ts.size())
			check(ts.size() == 1 and ts[0]["man"].global_position.distance_to(Iso.to_screen(Vector2(12.6, 27.0))) < 30.0,
				"the torch not at the ore shed")
			check(night.lights.filter(func(l): return l["kind"] == "carried" and not l["torch"] \
				and l["man"].global_position.x < Iso.to_screen(Vector2(47.0, 38.5)).x + 60.0).size() >= 1,
				"no lantern on the bridge's rounds")
			for e: Enemy in game.enemies:   # (two more, roused: handed a torch each)
				if ts.size() < 3 and e.alive and e.kind == "guard" and e.lamp.is_empty() and not e.indoors \
						and e.loadout.any(func(g): return g in Enemy.PISTOLS) and not e.tdata.get("torch", false):
					ts.append(night.carry_torch(e))
			check(ts.size() == 3, "no guards to hand torches to")
			for l in ts:
				var e: Enemy = l["man"]
				bearers.append(e)
				check(e.kind == "guard", "a torch in a %s's hand" % e.kind)
				check(e.anim_gun == "torch" and e.has_anim("upper/torch/aim") and e.has_anim("upper/torch/fire"),
					"not baked holding his torch")
				check(e.weapon.kind in Enemy.PISTOLS and e.loadout.size() == 1, "not his pistol out: %s" % [e.loadout])
				check(e.lamp == l, "his torch not his")
				check(l["r"] > Night.CARRIED * 1.4 and l["tint"] == Night.FIRE, "not a torch's pool")
				check(l["lamp"] == null, "a drawn torch on a baked man")
				check(e.anim("upper/torch/aim").has("flame"), "no flame's place baked on his torch")
				check(l.get("flame") is Night.Flame and l["flame"].get_parent() == e, "no live flame on his torch")
				var beside := night.where(l) + Vector2(Night.CARRIED + 15.0, 0.0)
				if game.is_free(beside) and game.line_of_sight(night.where(l), beside, false):
					check(night.lamplight(beside) > 0.0, "not lit past a lantern's reach")
			check(night.lights.all(func(l): return not (l["kind"] == "carried" and not l["torch"] and l["man"] in bearers)),
				"a lantern in a torch-bearer's hand")],
		[0.0, func():
			step = "watch"
			for e: Enemy in bearers:
				check(e.flame_offset() != Vector2.INF and e.flame_offset().y < -24.0, "the flame not up over his head: %s" % e.flame_offset())
				for what in ["smoke", "drink", "talk", "dance", "relieve", "salute"]:
					check(not e.has_anim(e._upper_key(what)), "a torch-bearer can %s" % what)
				check(e.has_anim(e._upper_key("throw")), "a torch-bearer can't throw his dynamite")
				check(not e.would_drink() and not e.would_dance(), "a torch-bearer at the party's ways")],
		[0.0, func():
			step = "glass"
			for l in _torches():
				check(not l.has("item"), "a torch with glass")],
		[0.0, func():
			step = "fight"
			fighter = bearers[0]
			fighter.enter_combat(fighter.global_position + Vector2(120.0, 0.0), false, false)
			# and one with only a long gun, given a torch
			for e: Enemy in game.enemies:
				if e.alive and e.lamp.is_empty() and not e.indoors and not e.loadout.any(func(g): return g in Enemy.PISTOLS):
					long_gun = e
					break
			check(long_gun != null, "nobody with only a long gun")
			if long_gun:
				long_light = night.carry_torch(long_gun)
				check(long_gun.anim_gun != "torch" and long_light["lamp"] != null, "a man with no pistol holding a torch up")
				long_gun.enter_combat(long_gun.global_position + Vector2(120.0, 0.0), false, false)],
		[1.0, func():
			var l: Dictionary = fighter.lamp
			check(not l.is_empty() and l["kind"] == "carried" and l["torch"], "dropped his torch in the fight")
			check(fighter.anim_gun == "torch", "put his torch hand down in the fight")
			check(fighter.st == Enemy.St.COMBAT, "not fighting")
			if long_gun:
				check(long_light["kind"] == "dropped", "a man with only a long gun still holding his torch")
				check(long_gun.anim_gun != "torch", "his long gun in the torch's hand")],
		[0.0, func():
			step = "dropped"
			dead_light = fighter.lamp
			fighter.die(Vector2.RIGHT, game.player)],
		[0.2, func():
			check(dead_light["kind"] == "dropped" and night.is_on(dead_light), "his torch not burning in the dirt")
			check(dead_light["r"] == Night.TORCH_DROPPED, "not a dropped torch's pool")
			check(dead_light["until"] <= game.clock + Night.TORCH_BURN and dead_light["until"] > game.clock + Night.TORCH_BURN - 1.0,
				"not burning its while: %.1f s left" % (dead_light["until"] - game.clock))
			check(dead_light["lamp"] != null and is_instance_valid(dead_light["lamp"]), "no torch drawn in the dirt")
			check(not dead_light.has("flame"), "his torch's flame still up in the air")
			dead_light["until"] = game.clock + 0.3],   # (its 45 s, gone by)
		[0.5, func():
			check(not night.is_on(dead_light), "not guttered out")
			for e: Enemy in game.enemies:
				if e.alive:
					check(night.out_light_seen_by(e) != dead_light, "a man going to light a torch again")],
		[0.0, func():
			step = "stamp"
			other_light = bearers[1].lamp
			bearers[1].die(Vector2.RIGHT, game.player)],
		[0.2, func():
			var at := night.where(other_light)
			check(night.douse_target(at + Vector2(6.0, 0.0)) == other_light, "can't reach the torch to stamp it out")
			for i in 60:
				night.dousing(at + Vector2(6.0, 0.0), 1.0 / 60.0)
			check(not night.is_on(other_light), "not stamped out")],
		[0.0, func():
			step = "sunup"
			var men: Array = game.enemies.filter(func(e): return e.alive and e.lamp.is_empty() and e.loadout.size() == 2 \
				and not e.loadout[0] in Enemy.PISTOLS and e.loadout[1] in Enemy.PISTOLS and e.has_anim("upper/torch/aim"))
			check(men.size() >= 2, "not two men with a long gun and a pistol (%d)" % men.size())
			if men.size() < 2:
				return
			for e: Enemy in men.slice(0, 2):
				var long: String = e.loadout[0]
				var threw: bool = e == men[1]
				if threw:
					e._draw_sidearm()
				var pistol: String = e.loadout[-1]
				check(e.take_torch() and e.weapon.kind == pistol, "no pistol out with his torch (%s)" % e.weapon.kind)
				e.put_torch_down()
				check(e.weapon.kind == (pistol if threw else long), "%s his %s, and at sunup he has a %s" % [
					"threw down" if threw else "slung", long, e.weapon.kind])],
	]
