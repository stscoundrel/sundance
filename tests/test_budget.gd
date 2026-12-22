extends SceneTree
## The loadout's points. Each gun costs by how good it is (the horse pistol and the
## escopeta and the derringer nothing, the howdah 1, the Navy 2, the Walker 3, the
## Colt and the Schofield 4, the coach gun 4, the Winchester 6) and kit too (a bandage 1, a stick 2), out of
## the level's budget. A gun he can't afford stays where it is: a click on it, or
## going on through the slot with 1 2 3, passes it by. A choice kept from a richer
## level gives back its dearest first. He rides in with the kit he bought, and none
## he didn't, a stick in any town:
##   godot --headless --path . --fixed-fps 60 -s tests/test_budget.gd

var game: Node
var frame := 0
var failures := 0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("level", "cruz_verde")
	Engine.set_meta("no_captive", true)   # (nobody at the pole: see test_captive)
	seed(1)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	game.front._loadout_input(e)


func _click(k: String) -> void:
	var i := Player.ORDER.find(Player.SLOT[k])
	var at: Vector2 = game.hud._option(i, Player.choices(Player.SLOT[k]).find(k)).get_center()
	game.front._loadout_pick(game.hud.loadout_hit(at))


func _process(_delta: float) -> bool:
	frame += 1
	var p: Player = game.player
	if frame == 3:
		check(Player.cost(["colt"]) == Player.cost(["schofield"]), "the Colt and the Schofield should cost the same")
		check(Player.cost(["colt"]) == 4 and Player.cost(["walker"]) == 3 and Player.cost(["navy"]) == 2, "the Colt 4, the Walker 3, the Navy 2")
		check(Player.cost(["howdah"]) == 1 and Player.cost(["derringer"]) == 0, "the howdah 1, the derringer free")
		check(Player.choices("colt") == ["colts", "colt", "schofield", "walker", "navy", "howdah", "derringer", "pistola"],
			"the sidearms, dearest first (%s)" % [Player.choices("colt")])
		check(Player.cost(["pistola"]) == 0 and Player.cost(["escopeta"]) == 0, "junk should be free")
		check(Player.cost(["rifle"]) == 6 and Player.cost(["coach"]) == 4 and Player.cost(["sawnoff"]) == 1
			and Player.cost(["champion"]) == 2, "the Winchester 6, the coach gun 4, the sawn-off 1, the Champion 2")
		for k in Player.SLOT:
			check(Weapon.DATA[k].has("points"), "%s has no price" % k)
		check(game.front.budget() == 14, "Cruz Verde gives 14 (%d)" % game.front.budget())
		var cv: int = game.level_entry["budget"]
		game.level_entry.erase("budget")
		check(game.front.budget() == 12, "with no budget named, 12 (%d)" % game.front.budget())
		game.level_entry["budget"] = cv
		check(Player.cost(["walker", "coach", "spencer"], ["bandage"]) == 12,
			"the default budget should just buy the Walker, the coach gun, the Spencer carbine and a bandage")
		check(game.front.kit_offered() == ["bandage", "dynamite"], "Cruz Verde sells both (%s)" % [game.front.kit_offered()])

		# a poorer level: 7 points
		game.level_entry["budget"] = 7
		game.front.picked.assign(["navy", "coach", "rifle"])
		game.front.kit.assign(["bandage", "dynamite"])
		game._to_loadout()
		check(game.front.spent() <= 7, "a kept choice over budget should be trimmed (%d)" % game.front.spent())
		check(game.front.picked == ["navy"] and game.front.kit == ["bandage", "dynamite"],
			"the Winchester, then the coach gun, should go first (%s %s)" % [game.front.picked, game.front.kit])
		_click("rifle")
		check(not "rifle" in game.front.picked, "the Winchester is too dear with 2 points left")
		_click("springfield")
		check("springfield" in game.front.picked and game.front.spent() == 7, "the Springfield should fit (%s)" % [game.front.picked])
		_key(KEY_G)
		check(game.front.kit == ["bandage"], "G gives the stick back (%s)" % [game.front.kit])
		_key(KEY_2)
		check(game.front.picked_for("coach") == "champion", "2 should pass the coach gun by, to the Champion (%s)" % [game.front.picked])
		_key(KEY_G)
		check(game.front.kit == ["bandage"], "no points left for a stick (%s)" % [game.front.kit])
		_key(KEY_3)
		check(game.front.picked_for("rifle") == "rollingblock", "3 goes on from the Springfield to the cheapest rifle, the Rolling Block (%s)" % [game.front.picked])
		_key(KEY_3)
		check(game.front.picked_for("rifle") == "", "and on to none (%s)" % [game.front.picked])
		_key(KEY_3)
		check(game.front.picked_for("rifle") == "springfield", "and passes the Winchester and the Spencer by (%s)" % [game.front.picked])
		_key(KEY_1)
		check(game.front.picked_for("colt") == "howdah", "1 goes on from the Navy to the cheaper howdah (%s)" % [game.front.picked])
		_key(KEY_ENTER)
		check(game.state == "play", "Enter should ride in")
		check(p.bandages == 1 and p.sticks == 0, "he should ride in with what he bought (%d %d)" % [p.bandages, p.sticks])
		check(p.weapons["coach"].kind == "champion" and p.weapons["colt"].kind == "howdah", "and the Champion and the howdah")
	if frame == 6:
		# the kit he didn't buy, he hasn't
		game.state = "loadout"
		game.front.kit.assign([])
		game.front._ride_in()
		check(p.bandages == 0 and p.sticks == 0, "kit he didn't buy shouldn't come (%d %d)" % [p.bandages, p.sticks])
		# a level with no dynamite of its own still sells a stick
		game.level_entry.erase("dynamite")
		game.front.kit.assign(["bandage", "dynamite"])
		check(game.front.kit_offered() == ["bandage", "dynamite"], "a stick should be on sale anywhere")
		game.state = "loadout"
		game.front._ride_in()
		check(p.sticks == 1, "the stick he bought should come")
		print("budget test: ", "OK" if failures == 0 else "%d FAILED" % failures)
		quit(failures)
	return false
