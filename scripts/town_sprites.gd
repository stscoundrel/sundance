class_name TownSprites
extends RefCounted
## The pictures a town holds: which bodies, and which guns and poses of theirs, anyone
## in it could come to show, all loaded before he rides in so that nothing's first
## read off the disk in the middle of a fight. And no more than that: every town's
## at once is more than many a card has room for. Whatever a town shares with the last
## stays loaded; the rest is let go as this one comes up.
##
## A new way for a man to come by a gun or a pose set goes into `town_parts`; a hole in
## it is a warning in play and a failure in any seeded test that walks into it (`tex`).

# Which pose set a townsman's role has him in (Civilian.setup's anim_gun), by role.
const ROLE_SET := {"undertaker": "tools", "priest": "prayer", "mourner": "grief", "gunsmith": "smith",
	"mayor": "mayor", "carpenter": "carpentry", "sweeper": "broom", "henwife": "broom", "keeper": "keeper",
	"sister": "nun", "barber": "barber", "visitor": "grief", "digger": "spade", "woodcutter": "woodcut",
	"condemned": "bound", "leader": "mayor", "reveller": "glass", "waiter": "tray"}

var game: Node

## Every sprite loaded, by path, kept across reloads (static): trying a town again, or
## riding to one that shares men with this, loads nothing twice. Each town lets go of
## what it doesn't use as it comes up (see _keep_sprites), so it never holds two towns.
static var _textures := {}
var _up_front := {}   # sprite_paths(), as a set: what tex() expects to have been asked for already
var _town_parts := {}   # town_parts(), worked out once a town
var late_sprites: Array[String] = []   # sprites asked for that weren't loaded up front (each a stall in play)


func _init(g: Node) -> void:
	game = g


## The sprites loaded up front, before the stranger rides in, so none is first
## needed in the middle of a fight: the town's own ground, the bodies of everyone who
## might walk into it (town_templates), and all the small things every town shares
## (the props, the guns in the dirt, the blood, the cards). Another town's ground and
## another town's men stay on the disk: all of them at once came to 3.6 GB of video
## memory, more than many a card has.
func sprite_paths() -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for k in game.meta:
		if k != "chars" and not k.begins_with("ground"):
			_sprite_walk(game.meta[k], out, seen)
	_sprite_walk(game._ground_meta(), out, seen)
	var fallen: String = game.level.get("ground", "ground") + "_fallen"   # (the river where a blown bridge was: see Bridge)
	if game.level.has("bridge") and game.meta.has(fallen):
		_sprite_walk(game.meta[fallen], out, seen)
	var parts := town_parts()
	for t in parts:
		for part in parts[t]:
			_sprite_walk(game.meta["chars"][t]["parts"][part], out, seen)
	return out


## The body templates anyone in this town might wear: the stranger's, then every sort
## of man or woman the town's data names anywhere (town_kinds), and any body it names
## outright (the train's dead, laid out in the dirt).
func town_templates() -> Array[String]:
	var out: Array[String] = [game.enemy_data["player"]["template"]]
	var named := {}
	_strings(game.level, named)
	_strings(game.level_entry, named)
	for k in town_kinds() + named.keys():
		var tpl: String = _kind_data(k).get("template", k)
		if game.meta["chars"].has(tpl) and not out.has(tpl):
			out.append(tpl)
	return out


## Every sort of man or woman the town's data names anywhere (its gang, townsfolk,
## reserves, the waves and camps, the guests, the hangman and his man, the briefing's
## who's who), and every sort those sorts name in turn. Too many costs a little
## memory; too few, a stall the first time he shows (tex warns of it).
func town_kinds() -> Array[String]:
	var types: Dictionary = game.enemy_data["types"]
	var civ: Dictionary = game.enemy_data["civilians"]["types"]
	var named := {}
	_strings(game.level, named)
	_strings(game.level_entry, named)
	var out: Array[String] = []
	var todo: Array = named.keys()
	while not todo.is_empty():
		var k: String = todo.pop_back()
		if out.has(k) or not (types.has(k) or civ.has(k)):
			continue
		out.append(k)
		var more := {}
		_strings(_kind_data(k), more)
		todo.append_array(more.keys().filter(func(m): return not out.has(m)))
	return out


func _kind_data(k: String) -> Dictionary:
	return game.enemy_data["types"].get(k, game.enemy_data["civilians"]["types"].get(k, {}))


## What a town loads of each body's sheet (template -> part names): the legs and
## deaths ("body"), and the part for every gun or pose set a man wearing it can come
## to hold in this town, and no other. The bake gives each body every gun its sorts
## carry anywhere (chars.template_guns): the company's men their torches and lanterns,
## the revolution's the rabble's horse pistols, and so on. Here it's only what this
## town's sorts carry (their loadouts and every choice in them, the Schofield for a
## Colt and the rest: Enemy.setup), the guns its waves hand out, the lanterns and
## torches of a night, the funeral's pistols and empty hands at the grave, and for the
## stranger every gun on his card, every gun the town's men can drop, the racks', and
## the revolver in his boot. tests/test_parts.gd holds it to what the men really
## carry in every town on the picker; a part missed still loads when it's first shown,
## with a warning (a stall: see tex).
func town_parts() -> Dictionary:
	if not _town_parts.is_empty():
		return _town_parts
	var guns := {}   # template -> {gun: true}
	var kinds := town_kinds()
	var placed: Array = game.level.get("enemies", [])
	var armed := {}   # the sorts a camp sends in, come armed for it (Director: "armed")
	for gang in game.level.get("camps", {}):
		for k in game.level["camps"][gang].get("kinds", []):
			armed[k] = true
	for k in kinds:
		if game.enemy_data["types"].has(k):
			var t: Dictionary = game.enemy_type(k)
			var mine := {}
			if game.level.has("arms") and not t.get("armed", false):
				_guest_guns(t, mine)
				if armed.has(k):
					_type_guns(t, mine)
			else:
				_type_guns(t, mine)
			_wants(guns, t["template"], mine.keys())
		else:
			var c: Dictionary = game.enemy_data["civilians"]["types"][k]
			var role: String = c.get("role", "")
			var sets: Array = ["unarmed"]   # (Civilian.setup: his hands his own again, whatever he was at)
			if role == "band":
				sets.append(c.get("instrument", "fiddle"))
			elif role == "carrier":
				for ld in [c.get("load", "case"), c.get("then", "")]:
					if ld != "":
						sets.append(Civilian.CARRY_SET.get(ld, ld))
			elif ROLE_SET.has(role):
				sets.append(ROLE_SET[role])
			_wants(guns, c["template"], sets)
	# the waves' own guns ("arms"), for whoever may walk in with them
	var sets_by_name: Dictionary = game._load_json("res://data/levels.json").get("arms", {})
	var wave_kinds: Array = game.level.get("wave_kinds", {}).keys()
	if wave_kinds.is_empty():
		wave_kinds = placed.map(func(e): return e["kind"])
	for w in game.level_entry.get("waves", []):
		for gr in w["groups"]:
			var arms = gr.get("arms", w.get("arms", []))
			if arms is String:
				arms = sets_by_name[arms]
			for k in gr.get("kinds", wave_kinds):
				var t: Dictionary = game.enemy_type(k, {"loadouts": arms})
				var mine := {}
				for o in arms:
					_option_guns(t, o, mine)
				_wants(guns, t["template"], mine.keys())
	# a night's lanterns and torches (Night), and the funeral's empty hands at the grave
	for e in placed:
		var t: Dictionary = game.enemy_type(e["kind"], e)
		if game.level_entry.has("night"):
			if t.get("torch", false) or t.get("torches", false):
				_wants(guns, t["template"], ["torch"])
			if t.get("lantern", game.level_entry["night"].get("patrol_lanterns", true) and e.get("patrol", []).size() > 1):
				_wants(guns, t["template"], ["lantern"])
		if t.get("mourning", false):
			_wants(guns, t["template"], ["unarmed"])
	# the stranger: his card, whatever the town's men can drop, the racks, his boot
	var his: Array = game.level_entry.get("guns", [])
	if his.is_empty():
		for slot in Player.ORDER:
			his.append_array(Player.choices(slot))
	his = his + Player.BOOT_GUNS
	for tpl in guns:
		for g in guns[tpl]:
			if Weapon.DATA.has(g):
				his.append_array(Weapon.DATA[g].get("drops", [g]))
	if game.level.has("arms"):
		for place in Arms.KINDS:
			his.append_array(Arms.KINDS[place].keys())
	if game.level.has("mg"):
		his.append("mgun")
	if game.level.has("strongbox"):
		his.append("strongbox")
	if game.level.has("bridge"):
		his.append("powder")
	_wants(guns, game.enemy_data["player"]["template"], his)
	for tpl in town_templates():
		var have: Dictionary = game.meta["chars"][tpl]["parts"]
		_town_parts[tpl] = ["body"] + guns.get(tpl, {}).keys().filter(func(g): return have.has(g) and g != "body")
	return _town_parts


func _wants(guns: Dictionary, tpl: String, more: Array) -> void:
	if not guns.has(tpl):
		guns[tpl] = {}
	for g in more:
		guns[tpl][g] = true


## Every gun a man of type `t` can come out with (Enemy.setup): his loadout or any
## of his loadouts, a Schofield for a Colt and the rest, a gun hidden or a strongbox
## fetched, the colours.
func _type_guns(t: Dictionary, out: Dictionary) -> void:
	_option_guns(t, {"guns": t["loadout"]}, out)
	for o in t.get("loadouts", []):
		_option_guns(t, o, out)
	if t.get("concealed", false):
		out["unarmed"] = true
	if t.get("fetches", false):
		out["strongbox"] = true
	if t.get("flag", ""):
		out["banner"] = true
		out["navy"] = true


## A guest's at a town where they've left their long guns with the horses (the map's
## "arms": the funeral): only his pistol on him, or a Navy if he never carried one,
## and the one long gun he goes back for (Enemy.setup, "stowed"; Arms).
func _guest_guns(t: Dictionary, out: Dictionary) -> void:
	var all: Array = t["loadout"].duplicate()
	var options: Array = t.get("loadouts", [])
	for o in options:
		all.append_array(o["guns"])
	var longs := all.filter(func(g): return not g in Enemy.PISTOLS)
	if not longs.is_empty():
		out[longs[0]] = true
	if options.is_empty():
		options = [{"guns": t["loadout"]}]
	options = options.filter(func(o): return o["guns"][0] in Enemy.PISTOLS)
	if options.is_empty():
		var short: Array = t["loadout"].filter(func(g): return g in Enemy.PISTOLS)
		options = [{"guns": short if not short.is_empty() else ["navy"]}]
	for o in options:
		for g in o["guns"]:
			out[g] = true
			if g == "colt" and float(t.get("schofield", Enemy.SCHOFIELD)) > 0.0:
				out["schofield"] = true


func _option_guns(t: Dictionary, o: Dictionary, out: Dictionary) -> void:
	var guns: Array = o["guns"]
	for g in guns:
		out[g] = true
		if g == "colt" and float(t.get("schofield", Enemy.SCHOFIELD)) > 0.0:
			out["schofield"] = true
		if g == "rifle" and float(t.get("henry", Enemy.HENRY)) > 0.0:
			out["henry"] = true
		if g == "coach" and float(t.get("pump", 0.0)) > 0.0:
			out["spencer82"] = true
	var lone: bool = guns.size() == 1 and guns[0] in Enemy.PISTOLS
	if lone and float(o.get("champion", t.get("champion", 0.0))) > 0.0:
		out["champion"] = true
	if lone and float(o.get("rollingblock", t.get("rollingblock", 0.0))) > 0.0:
		out["rollingblock"] = true
	if (lone or (not guns.is_empty() and guns[0] == "coach")) and float(t.get("revolving", 0.0)) > 0.0:
		out["colt55"] = true


## The sprites kept from the last town that this one doesn't use go (the card frees
## them as the last reference does); those it shares stay loaded.
func _keep_sprites() -> void:
	for path in _textures.keys():
		if not _up_front.has(path):
			_textures.erase(path)


## Every string anywhere in `node`, keys and values both, into `out`.
static func _strings(node: Variant, out: Dictionary) -> void:
	if node is Dictionary:
		for k in node:
			out[k] = true
			_strings(node[k], out)
	elif node is Array:
		for v in node:
			_strings(v, out)
	elif node is String:
		out[node] = true


func _sprite_walk(node: Variant, out: Array[String], seen: Dictionary) -> void:
	if node is Dictionary:
		for v in node.values():
			_sprite_walk(v, out, seen)
	elif node is Array:
		for v in node:
			_sprite_walk(v, out, seen)
	elif node is String and node.begins_with("res://") and node.ends_with(".png") and not seen.has(node):
		seen[node] = true
		out.append(node)


func tex(path: String) -> Texture2D:
	if not _textures.has(path):
		if not _up_front.is_empty() and not _up_front.has(path):
			push_warning("a sprite not loaded up front, loaded now: %s" % path)   # (a stall in play: see sprite_paths)
			late_sprites.append(path)
			var body := path.trim_prefix("res://assets/sprites/chars/").get_slice("/", 0)
			if Engine.has_meta("fixed_seed") and path.contains("/sprites/chars/") and _town_parts.has(body):
				# (a man of this town holding a gun it never loaded his poses for: town_parts
				# has a hole, and any test that walks into it fails, whatever it was testing;
				# a man the test brought in from another town only warns, as ever)
				print("FAIL: %s's poses not loaded up front in %s" % [path.trim_prefix("res://assets/sprites/chars/"), game.level_entry.get("id", "")])
		_textures[path] = load(path)
	return _textures[path]


## A sort of man who may only turn up later (in a wave, out of the den, from a camp):
## his body's pictures loaded now, while the town's being built. Left to the first of
## them walking in, a body's atlas is a tenth of a second off the middle of a fight.
func warm_type(kind: String) -> void:
	if not game.enemy_data["types"].has(kind):
		return
	var tpl: String = game.enemy_type(kind)["template"]
	for part in town_parts().get(tpl, []):
		tex(game.meta["chars"][tpl]["parts"][part]["atlas"])
