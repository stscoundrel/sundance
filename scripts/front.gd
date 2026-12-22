class_name Front
extends RefCounted
## Everything he sees that isn't the town: the picker (where to ride, forgetting his
## record or the hints, the way out), the briefing, the guns and kit he buys with the
## town's points, and Esc's menu over a town stood still. What he chose is kept over
## the reload that brings each town up (static), and between sittings too (`_recall`,
## `_remember`: see Screen).
##
## The game's `state` says which of them is up ("levels", "brief", "loadout"), and the
## HUD draws it; the riding itself, and riding in, are the game's (`ride_to`, `begin`).

var game: Node
static var ridden := {}         # the towns he's left quiet (the picker marks them), kept between sittings
static var _recalled := false   # what he chose last sitting taken from settings.json, once
static var picked: Array[String] = ["colt", "coach"]   # the loadout screen's choice (a gun a slot at most), kept across restarts
static var kit: Array[String] = ["bandage", "dynamite"]   # the kit bought on the loadout screen, kept too
var brief_at := 0   # when the briefing came up (wall clock: only for not reading past it on the same click)
var menu: Array[String] = []    # Esc's menu, while it's up (the town stands still under it)
var menu_pick := 0
var keys_open := false          # the menu's page of keys is up over it
var level_pick := 0             # the picker's cursor (past the towns: forgetting his record, then the way out)
var forget_armed := false       # "FORGET WHAT HE DID" taken once: again, and it's gone
var hints_armed := false        # "FORGET THE HINTS" the same
var start_guns: Array = Player.ORDER   # what he rides in with (tests: all three)
var start_kit: Array = []      # the kit he rides in with...
var kit_chosen := false        # ...once he's come through the loadout screen (tests keep the level's own)


func _init(g: Node) -> void:
	game = g


## The game's first moment this sitting: the guns and kit he chose, the towns he
## left quiet and the town he rode to last, as he left them (Screen's settings.json,
## which a browser keeps in the page's own storage). Then a reload of the page or a
## start of the game picks up where he was. A --level on the command line still wins.
func _recall() -> void:
	if _recalled:
		return
	_recalled = true
	var d := Screen.kept()
	var guns: Array[String] = []
	for k in d.get("guns", []):
		if k is String and Player.SLOT.has(k) and not k in Player.TROPHIES \
				and guns.all(func(g): return Player.SLOT[g] != Player.SLOT[k]):   # (one a slot)
			guns.append(k)
	if not guns.is_empty():
		picked = guns
	if d.get("kit") is Array:
		kit.assign(d["kit"].filter(func(k): return k in ["bandage", "dynamite"]))
	for id in d.get("quiet", []):
		if id is String:
			ridden[id] = true
	if d.get("town") is String and not game._args.has("level") and not game._args.has("credits"):
		game.chosen_level = d["town"]


## What he's chosen, kept for next time (nothing under the tests: see Screen).
func _remember() -> void:
	Screen.keep({"guns": picked, "kit": kit, "quiet": ridden.keys(), "town": game.level_entry.get("id", "")})


## Esc goes back a step: the title to the picker, the guns to the picker, and the
## picker to its last row (leaving: Enter on it). In town it brings up the menu.
func _escape() -> void:
	match game.state:
		"title":
			_to_levels()
		"levels":
			if not game.in_browser():   # (no way out on a web page to send him to)
				level_pick = way_out()
			forget_armed = false
			hints_armed = false
			game.sfx("close", null, -14.0)
		"loadout", "brief":
			_to_levels()
			game.sfx("close", null, -14.0)
		"riding":
			pass   # (too late to turn back: he's on his way)
		"credits":
			game.ride_to(game.level_entry["id"], "levels")   # (enough of the names: choose where to ride)
		_:
			open_menu()


## The title card gives way to choosing where to ride.
func _to_levels() -> void:
	game.state = "levels"
	game.hud.hide_title()


## Up and down (or W S) move the cursor, 1-9 or a click picks, Enter or Space
## takes the one under the cursor.
func _levels_input(event: InputEvent) -> void:
	if event is InputEventKey:
		match event.keycode:
			KEY_UP, KEY_W:
				level_pick = posmod(level_pick - 1, way_out() + 1)
				forget_armed = false
				hints_armed = false
				game.sfx("close", null, -14.0)
			KEY_DOWN, KEY_S:
				level_pick = posmod(level_pick + 1, way_out() + 1)
				forget_armed = false
				hints_armed = false
				game.sfx("close", null, -14.0)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				pick_level(level_pick)
			_:
				var i: int = event.keycode - KEY_1
				if i >= 0 and i < mini(9, game.levels.size()):
					pick_level(i)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var i: int = game.hud.level_hit(game.hud.get_local_mouse_position())
		if i >= 0:
			pick_level(i)


## The picker's last row: after the towns, forgetting his record, forgetting the
## hints, then the way out. In a browser there's no way out to offer (quitting would
## only freeze the page): the tab's own close does that, so the hints row is the last.
func way_out() -> int:
	return game.levels.size() + (1 if game.in_browser() else 2)


## This one: on to the guns if it's the town already loaded, else load it (the
## scene comes back up at the loadout). Under the towns, forgetting what he did (it
## asks again first), and leaving the game.
func pick_level(i: int) -> void:
	if i == game.levels.size():
		forget_record()
		return
	if i == game.levels.size() + 1:
		forget_hints()
		return
	if i >= game.levels.size() + 2:
		if not game.in_browser():
			game.get_tree().quit()
		return
	var l: Dictionary = game.levels[i]
	game.sfx("close", null, -8.0)
	if l["id"] == game.level_entry["id"]:
		_to_brief()
		return
	game.ride_to(l["id"], "brief")


## The next town on the picker, or {} after the last (or a hidden one, in the tests).
func next_level() -> Dictionary:
	var i: int = game.levels.find(game.level_entry)
	return game.levels[i + 1] if i >= 0 and i + 1 < game.levels.size() else {}


## "FORGET WHAT HE DID": once to ask, twice to wipe every town's record (see Record).
## The picker's "FORGET THE HINTS": asked twice, like his record, then every
## first-time hint is told again.
func forget_hints() -> void:
	level_pick = game.levels.size() + 1
	if not hints_armed:
		hints_armed = true
		game.sfx("close", null, -8.0)
		return
	hints_armed = false
	game.firsts.forget()
	game.hud.toast("Forgotten. He'll be told again.")
	game.sfx("bell", null, -8.0, 0.0)


func forget_record() -> void:
	level_pick = game.levels.size()
	if not forget_armed:
		forget_armed = true
		game.sfx("close", null, -8.0)
		return
	forget_armed = false
	Record.forget()
	ridden.clear()   # (the towns' "quiet now" goes with the wins it marked)
	_remember()
	game.hud.toast("Forgotten. He rides in with a clean name.")
	game.sfx("bell", null, -8.0, 0.0)


## The town stops where it is under the menu: back to it, the guns again, another
## town, or out of the game; after a win, on to the next town too.
func open_menu() -> void:
	menu.assign(["resume"])
	if game.state == "won" and not next_level().is_empty():
		menu.append("next")
	menu.append_array(["keys", "again", "levels"])
	if not game.in_browser():   # (leaving is the tab's to do in a browser)
		menu.append("quit")
	menu_pick = 0
	game.get_tree().paused = true
	game.sfx("close", null, -10.0)


func close_menu() -> void:
	menu.clear()
	keys_open = false
	game.get_tree().paused = false


## The menu's keys (the hud hands them on: the game's paused under it). Up and down
## and Enter, a number, or a click; Esc closes it.
func menu_input(event: InputEvent) -> void:
	if keys_open:   # (the page of keys: anything at all goes back to the menu)
		if event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton):
			keys_open = false
			game.sfx("close", null, -14.0)
		return
	if event.is_action_pressed("quit"):
		close_menu()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP, KEY_W:
				menu_pick = posmod(menu_pick - 1, menu.size())
				game.sfx("close", null, -14.0)
			KEY_DOWN, KEY_S:
				menu_pick = posmod(menu_pick + 1, menu.size())
				game.sfx("close", null, -14.0)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				menu_choose(menu[menu_pick])
			_:
				var i: int = event.keycode - KEY_1
				if i >= 0 and i < menu.size():
					menu_choose(menu[i])
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i: int = game.hud.menu_hit(game.hud.get_local_mouse_position())
		if i >= 0:
			menu_choose(menu[i])


func menu_choose(k: String) -> void:
	game.sfx("close", null, -8.0)
	match k:
		"resume":
			close_menu()
		"keys":
			keys_open = true
		"next":
			game.ride_to(next_level()["id"], "brief")
		"again":
			game.ride_to(game.level_entry["id"], "loadout")
		"levels":
			game.ride_to(game.level_entry["id"], "levels")
		"quit":
			if not game.in_browser():
				game.get_tree().quit()


## A town he's chosen (or ridden on to) is told before he picks his guns: who hired
## him, the job, and who's who (the level's brief; hud._draw_brief). Starting it over
## or trying it again after a loss goes straight to the guns: he's heard it.
func _to_brief() -> void:
	if game.level_entry.get("brief", {}).get("who", []).is_empty():
		_to_loadout()
		return
	game.state = "brief"
	brief_at = Time.get_ticks_msec()
	game.hud.hide_title()


## The title card (or the level picker) gives way to choosing his guns.
## A town that hands him his guns (the burial ground: what's in the coffin with him)
## skips the choosing and rides straight in.
func _to_loadout() -> void:
	game.state = "loadout"
	if game.level_entry.has("guns"):
		game.begin()
		return
	_fit_budget()
	game.hud.hide_title()


## The points he has to spend on guns and kit: the level's, else BUDGET.
func budget() -> int:
	return int(game.level_entry.get("budget", game.BUDGET))


## The kit on sale: a bandage and a stick, in every town (the budget decides).
func kit_offered() -> Array:
	return Player.KIT.keys()


## What he's chosen costs: the guns, and the kit this level sells.
func spent() -> int:
	return Player.cost(picked, kit.filter(func(k): return k in kit_offered()))


## Whether he could swap what's in `slot` for `k` ("" to empty it) and stay in budget.
func affords(slot: String, k: String) -> bool:
	var now := picked_for(slot)
	var change := (Player.cost([k]) if k != "" else 0) - (Player.cost([now]) if now != "" else 0)
	return spent() + change <= budget()


## A choice kept from a richer level may cost more than this one gives: the dearest
## thing goes back first, kit before a gun of the same price, until it fits.
func _fit_budget() -> void:
	while spent() > budget():
		var dear := ""
		var price := -1
		for k in kit.filter(func(k): return k in kit_offered()):
			if Player.KIT[k] > price:
				dear = k
				price = Player.KIT[k]
		for k in picked:
			if Player.cost([k]) > price:
				dear = k
				price = Player.cost([k])
		if dear in kit:
			kit.erase(dear)
		else:
			picked.erase(dear)


## One gun a slot, or none. 1 2 3 (or a click on the card) goes through a slot's
## guns and then none; a click on a gun's name takes it, or puts it back if taken.
## Enter, Space or "ride in" starts with them.
func _loadout_input(event: InputEvent) -> void:
	var k := ""
	if event is InputEventKey:
		match event.keycode:
			KEY_1, KEY_2, KEY_3:
				k = "slot:" + Player.ORDER[event.keycode - KEY_1]
			KEY_B:
				k = "kit:bandage"
			KEY_G:
				k = "kit:dynamite"
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_ride_in()
				return
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var hit: String = game.hud.loadout_hit(game.hud.get_local_mouse_position())
		if hit == "ride":
			_ride_in()
			return
		k = hit
	_loadout_pick(k)


## `k`: a gun's name clicked, "slot:<slot>" to go on to that slot's next gun he can
## afford, or "kit:<thing>" to buy it or give it back. Too dear: a dry click.
func _loadout_pick(k: String) -> void:
	if k == "":
		return
	if k.begins_with("slot:"):
		var slot := k.trim_prefix("slot:")
		var options: Array = Player.choices(slot) + [""]
		var now := options.find(picked_for(slot))
		for step in range(1, options.size() + 1):
			var o: String = options[(now + step) % options.size()]
			if affords(slot, o):
				_take_for_slot(slot, o)
				break
	elif k.begins_with("kit:"):
		var thing := k.trim_prefix("kit:")
		if not thing in kit_offered():
			return
		if thing in kit:
			kit.erase(thing)
		elif spent() + Player.KIT[thing] <= budget():
			kit.append(thing)
		else:
			game.sfx("dry", null, -6.0)
			return
	elif k in picked:
		picked.erase(k)
	elif affords(Player.SLOT[k], k):
		_take_for_slot(Player.SLOT[k], k)
	else:
		game.sfx("dry", null, -6.0)
		return
	game.sfx("close", null, -10.0)


## The gun taken for this slot on the loadout screen, or "".
func picked_for(slot: String) -> String:
	for k in picked:
		if Player.SLOT.get(k, "") == slot:
			return k
	return ""


func _take_for_slot(slot: String, k: String) -> void:
	picked.erase(picked_for(slot))
	if k != "":
		picked.append(k)
	picked.sort_custom(func(a, b): return Player.ORDER.find(Player.SLOT[a]) < Player.ORDER.find(Player.SLOT[b]))


func _ride_in() -> void:
	if picked.is_empty():
		game.sfx("dry", null, -6.0)
		return
	start_guns = picked.duplicate()
	start_kit = kit.filter(func(k): return k in kit_offered())
	kit_chosen = true
	_remember()
	game.player.menu_click = true   # (a click on RIDE IN is the trigger's button too: it isn't his first shot)
	game.begin()
