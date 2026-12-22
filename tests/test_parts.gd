extends SceneTree
## A body's sheet comes in parts, its legs and deaths and then a part for each gun or
## pose set, and a town loads only the parts its men can use there (game.town_parts).
## This holds that list to what the men really carry, in every town on the picker:
##   held     - everyone standing in the town once it's built (the gang, the townsfolk,
##              the guests, the hangman and his man, the prisoner): the guns they came
##              out with, the one in hand, the pose set they're in (a lantern, the broom,
##              the colours), and the torch a torch-bearer takes up when the party turns out.
##   rolled   - every sort of man the town names, re-rolled a few dozen times through
##              the game's own Enemy.setup (as placed, as a camp's man come armed, and
##              in every wave with the guns it hands out): a Schofield for a Colt, a
##              Champion slung behind a pistol, the funeral's pistols only, the rabble's.
##   stranger - every gun on his card (or the town's own: the funeral's pair of Colts),
##              the revolver in his boot, every gun the town's men can drop or the racks
##              hold, the machine gun, the strongbox and the powder where there are any.
##   drawn    - every man's two sprites draw from the part of the sheet the frame they
##              show is on (a drawing his guns share is on the body's: it once came out of
##              his gun's sheet instead, and the mourners at the grave lost their tops).
##   late     - and nothing of a body was asked for that wasn't loaded up front.
## Every other test checks the last as it goes: under the tests, a body's part loaded late
## prints a FAIL of its own (game.tex).
##   godot --headless --path . --fixed-fps 60 -s tests/test_parts.gd

const ROLLS := 20

var game: Node
var frame := 0
var failures := 0
var step := "held"
var towns: Array = []
var town := -1
var waited := 0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("no_alarm", true)
	seed(53)
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))["levels"]
	towns = all.filter(func(l): return not l.get("hidden", false)).map(func(l): return l["id"])
	_next()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s %s] %s" % [towns[town] if town >= 0 else "", step, msg])


func _next() -> void:
	if game:
		game.queue_free()
	town += 1
	waited = 0
	if town >= towns.size():
		return
	Engine.set_meta("level", towns[town])
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func _process(_delta: float) -> bool:
	if town >= towns.size():
		print("parts test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	waited += 1
	if waited < 5 or not game.is_node_ready():
		return false
	_held()
	_drawn()
	_rolled()
	_stranger()
	step = "late"
	var late: Array = game.sprites.late_sprites.filter(func(p): return p.contains("/sprites/chars/"))
	check(late.is_empty(), "bodies' parts loaded late: %s" % [late])
	print("%-12s %s" % [towns[town], ", ".join(game.town_parts().keys().map(
		func(t): return "%s %d/%d" % [t, game.town_parts()[t].size(), game.meta["chars"][t]["parts"].size()]))])
	_next()
	return false


## Gun (or pose set) `gun` in the hands of a man wearing body `tpl`: its part loaded
## up front. A gun his body was never baked holding has no part
## to load (the game draws what it has: test_types says what must be baked).
func _has(tpl: String, gun: String, who: String) -> void:
	var parts: Dictionary = game.meta["chars"][tpl]["parts"]
	if gun == "" or not parts.has(gun):
		return
	var ok: bool = game.town_parts().get(tpl, []).has(gun) and game.sprites._up_front.has(parts[gun]["atlas"])
	check(ok, "%s (%s) can hold a %s, and its poses aren't loaded" % [who, tpl, gun])


func _held() -> void:
	step = "held"
	for e in game.enemies:
		var tpl: String = e.char_key
		for g in e.loadout:
			_has(tpl, g, e.kind)
		_has(tpl, e.weapon.kind if e.weapon else "", e.kind)
		_has(tpl, e.anim_gun, e.kind)
		if e.tdata.get("torches", false) and game.night:   # (the turn-out: Turnout, Night.take_up_torch)
			_has(tpl, "torch", e.kind)
	for c in game.civilians:
		_has(c.char_key, c.weapon.kind if c.weapon else "", c.kind)
		_has(c.char_key, c.anim_gun, c.kind)


func _drawn() -> void:
	step = "drawn"
	var actors: Array = game.enemies + game.civilians + [game.player]
	for a in actors:
		for i in 2:
			var fr = a._shown[i]
			var spr: Sprite2D = a.legs_spr if i == 0 else a.upper_spr
			if fr == null or not spr.visible:
				continue
			var parts: Dictionary = a.cdata["parts"]
			var want: String = fr[6] if fr.size() > 6 else a._worn[i]
			check(a._worn[i] == want and spr.texture != null and spr.texture.resource_path == parts[want]["atlas"],
				"%s (%s) draws his %s from %s, not %s" % [a.kind if "kind" in a else "the stranger", a.char_key,
				"legs" if i == 0 else "top", spr.texture.resource_path.get_file() if spr.texture else "nothing", want])


## Every sort of man the town names, through Enemy.setup again and again: as placed,
## as a camp's man come armed for it, and in each wave with its guns.
func _rolled() -> void:
	step = "rolled"
	var at: Vector2 = game.player.global_position
	var tries: Array = []   # [kind, overrides, who]
	for k in game.sprites.town_kinds():
		if game.enemy_data["types"].has(k):
			tries.append([k, {}, k])
	for gang in game.level.get("camps", {}):   # (a camp's men come armed for it: Director._walk_in)
		for k in game.level["camps"][gang].get("kinds", []):
			tries.append([k, {"gang": gang, "armed": true}, k + " (from the camp)"])
	var placings := {}   # (one try for each different way a kind is placed: a torch, a lantern, at the grave)
	for e in game.level.get("enemies", []):
		var how: Dictionary = e.duplicate()
		for k in ["x", "y", "patrol", "facing", "post", "route"]:
			how.erase(k)
		placings[JSON.stringify(how)] = e
	for e in placings.values():
		tries.append([e["kind"], e, e["kind"] + " (placed)"])
	var sets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))["arms"]
	var wave_kinds: Array = game.level.get("wave_kinds", {}).keys()
	if wave_kinds.is_empty():
		wave_kinds = game.level.get("enemies", []).map(func(e): return e["kind"])
	for w in game.level_entry.get("waves", []):
		for gr in w["groups"]:
			var arms = gr.get("arms", w.get("arms", []))
			if arms is String:
				arms = sets[arms]
			for k in gr.get("kinds", wave_kinds):
				tries.append([k, {} if arms.is_empty() else {"loadouts": arms}, k + " (wave)"])
	for t in tries:
		for i in ROLLS:
			var e := Enemy.new()   # (rolled out of the town: never walks in, so never slows it)
			e.setup(game, t[0], at, PackedVector2Array(), 0.0, t[1])
			for g in e.loadout:
				_has(e.char_key, g, t[2])
				for d in Weapon.DATA.get(g, {}).get("drops", [g]):   # (and the stranger can take it off him)
					_has("hero", d, "the stranger, off a " + t[2])
			_has(e.char_key, e.anim_gun, t[2])
			if e.cone:
				e.cone.free()
			e.free()


func _stranger() -> void:
	step = "stranger"
	var p: Player = game.player
	var card: Array = game.level_entry.get("guns", [])
	if card.is_empty():
		for slot in Player.ORDER:
			card.append_array(Player.choices(slot))
	for g in card + Player.BOOT_GUNS + p.weapons.values().map(func(w): return w.kind if w else ""):
		_has("hero", g, "the stranger")
	if game.arms:
		for place in game.arms.places:
			_has("hero", place["offer"].get("kind", ""), "the stranger, at a rack")
		for kind in Arms.KINDS:
			for g in Arms.KINDS[kind]:
				_has("hero", g, "the stranger, at a " + kind)
	for g in game.guns.loose_guns:
		_has("hero", g["kind"], "the stranger, off the ground")
	if game.mgun:
		_has("hero", "mgun", "the stranger, on the machine gun")
	if game.strongbox:
		_has("hero", "powder" if game.strongbox is Powder else "strongbox", "the stranger, carrying it")
