extends SceneTree
## Getting about between the towns (no townsfolk, no hanging):
##   esc      - a town picked is told first (its briefing), then the guns; Esc goes
##              back a step: the title to the picker, the briefing and the guns to the picker,
##              the picker to its way out of the game (Enter on it leaves); in town it
##              brings up the menu, the town paused under it (game time stands still),
##              and Esc again lets it go on. THE KEYS opens a page of them over it
##              (every input on it, each line fitting), and any key goes back.
##   budgets  - each town gives its own points: Silencio the fewest, Paso Esperanza
##              the most; the picker shows them.
##   onward   - a town won is marked on the picker, and Enter (or the menu's "ride on")
##              rides on to the next one, at its briefing; the last has none to ride on to.
##   retry    - a town lost: Enter goes straight back to its guns, the slow-motion gone.
##   godot --headless --path . --fixed-fps 60 -s tests/test_menu.gd

var game: Node
var frame := 0
var failures := 0
var step := ""
var phase := "start"
var waited := 0
var clock_at := 0.0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_hanging", true)
	Engine.set_meta("no_captive", true)
	Engine.set_meta("level", "san_miguel")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	return e


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 3:
		return false
	match phase:
		"start":
			_esc()
			_budgets()
			game.front._ride_in()
			game.front.open_menu()
			clock_at = game.clock
			phase = "paused"
			waited = 0
		"paused":
			waited += 1
			if waited < 20:
				return false
			step = "esc"
			check(paused and game.clock == clock_at, "the town should stand still under the menu (%.2f, %.2f)" % [clock_at, game.clock])
			game.front.menu_input(_key(KEY_ESCAPE))
			check(not paused and game.front.menu.is_empty(), "Esc again should let the town go on")
			phase = "running"
			waited = 0
		"running":
			waited += 1
			if waited < 20:
				return false
			check(game.clock > clock_at, "the town should go on after the menu (%.2f)" % game.clock)
			_onward()
			phase = "to cruz verde"
			waited = 0
		"to cruz verde":
			if not _arrived("cruz_verde", "brief"):
				return false
			step = "onward"
			check(game.front.ridden.has("san_miguel"), "San Miguel won, but not marked on the picker")
			game.front.brief_at = 0
			game._unhandled_input(_key(KEY_ENTER))
			check(game.state == "loadout", "Enter on the briefing should go on to the guns (%s)" % game.state)
			game.front._ride_in()
			game.end_level(false, "THE CAPTIVE IS DEAD")
			step = "retry"
			check(game.state == "lost" and game.hud.hint.contains("again"), "a loss should offer the town again (%s)" % game.hud.hint)
			game._unhandled_input(_key(KEY_ENTER))
			phase = "again"
			waited = 0
		"again":
			if not _arrived("cruz_verde", "loadout"):
				return false
			check(Engine.time_scale == 1.0, "the loss's slow-motion should be gone (%.2f)" % Engine.time_scale)
			print("menu test: ", "OK" if failures == 0 else "%d failures" % failures)
			quit(1 if failures else 0)
			return true
	return false


## Whether the scene has come back up with town `id`, at `at` (its briefing, or the
## guns), with a limit on the wait.
func _arrived(id: String, at: String) -> bool:
	waited += 1
	var g: Node = current_scene
	if g != game and g != null and g.is_node_ready() and g.state == at:
		game = g
		check(g.level_entry["id"] == id, "rode on to %s, not %s" % [g.level_entry["id"], id])
		check(not paused, "the new town shouldn't come up paused")
		return true
	if waited > 120:
		check(false, "no %s %s after %d frames (%s)" % [id, at, waited, g.state if g else "no scene"])
		quit(1)
	return false


func _esc() -> void:
	step = "esc"
	check(game.state == "title", "starts at %s" % game.state)
	game._unhandled_input(_key(KEY_ESCAPE))
	check(game.state == "levels", "Esc on the title should go to the picker (%s)" % game.state)
	game._unhandled_input(_key(KEY_ESCAPE))
	check(game.state == "levels" and game.front.level_pick == game.front.way_out(),
		"Esc on the picker should go to its way out (%d)" % game.front.level_pick)
	var out: Rect2 = game.hud._pick_rect(game.front.way_out())
	check(game.hud.level_hit(out.get_center() + game.hud.menu_at()) == game.front.way_out(), "the way out should take a click")
	var forget: Rect2 = game.hud._pick_rect(game.levels.size())
	check(game.hud.level_hit(forget.get_center() + game.hud.menu_at()) == game.levels.size(), "forgetting his record should take a click")
	game.front.pick_level(0)   # (the town already loaded: its briefing, then the guns)
	check(game.state == "brief", "picking San Miguel should tell him the job (%s)" % game.state)
	game._unhandled_input(_key(KEY_ESCAPE))
	check(game.state == "levels", "Esc on the briefing should go back to the picker (%s)" % game.state)
	game.front.pick_level(0)
	game._unhandled_input(_key(KEY_ENTER))
	check(game.state == "brief", "the click that picked it shouldn't read past the briefing too (%s)" % game.state)
	game.front.brief_at = 0
	game._unhandled_input(_key(KEY_ENTER))
	check(game.state == "loadout", "Enter on the briefing should go on to the guns (%s)" % game.state)
	game._unhandled_input(_key(KEY_ESCAPE))
	check(game.state == "levels", "Esc on the guns should go back to the picker (%s)" % game.state)
	game.front.pick_level(0)
	game._to_loadout()
	game.front._ride_in()
	check(game.state == "play", "he should ride in (%s)" % game.state)
	game._unhandled_input(_key(KEY_ESCAPE))
	check(not game.front.menu.is_empty() and paused, "Esc in town should bring the menu up, paused")
	check(game.front.menu == ["resume", "keys", "again", "levels", "quit"], "the menu in town: %s" % [game.front.menu])
	_keys()
	game.front.menu_input(_key(KEY_ESCAPE))
	check(game.front.menu.is_empty() and not paused, "Esc should close it")


## THE KEYS: its page over the paused town, back to the menu on any key; every input
## the game sets up is on it, and every line fits its column.
func _keys() -> void:
	step = "keys"
	game.front.menu_choose("keys")
	check(game.front.keys_open and paused, "THE KEYS should open its page, the town still paused")
	var listed := {}
	for g in game.hints["keys"]["groups"]:
		for r in g["rows"]:
			for a in r[2]:
				listed[a] = true
	for a in InputMap.get_actions():
		if not str(a).begins_with("ui_"):
			check(listed.has(str(a)), "the key for '%s' isn't on the page" % a)
	var cols: Array = game.hud.key_rows()
	for c in cols.size():
		var room: float = (game.hud.KEY_COL[1] - game.hud.KEY_COL[0] - 10.0) if c == 0 else (game.hud.PAGE.x - game.hud.KEY_COL[1] - 20.0)
		for r in cols[c]:
			var w: float = game.hud.small.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + (game.hud.KEY_W if r[0] != "#" else 0.0)
			check(w <= room, "'%s' runs out of its column (%d px)" % [r[1], w])
			check(r[3] <= 330.0, "'%s' runs into the foot of the page" % r[1])
	check(game.e_also().is_empty(), "with no hanging here, E should say nothing more: %s" % [game.e_also()])
	game.front.menu_input(_key(KEY_ESCAPE))
	check(not game.front.keys_open and not game.front.menu.is_empty() and paused, "Esc on the keys should go back to the menu, still paused")
	step = "esc"


func _budgets() -> void:
	step = "budgets"
	var b := {}
	for l in game.levels:
		b[l["id"]] = int(l.get("budget", game.BUDGET))
	check(b["silencio"] < b["san_miguel"] and b["san_miguel"] < b["cruz_verde"] and b["cruz_verde"] < b["train"],
		"the towns' points should run Silencio, San Miguel, Cruz Verde, Paso Esperanza (%s)" % [b])
	check(game.front.budget() == b["san_miguel"], "San Miguel's loadout gives %d" % game.front.budget())


func _onward() -> void:
	step = "onward"
	check(game.front.next_level()["id"] == "cruz_verde", "after San Miguel, Cruz Verde (%s)" % [game.front.next_level()])
	var last: Dictionary = game.level_entry
	game.level_entry = game.levels[-1]
	check(game.front.next_level().is_empty(), "Silencio is the last")
	game.level_entry = last
	game.end_level(true, "THE TOWN IS QUIET")
	check(game.state == "won" and game.hud.hint.contains("Cruz Verde"), "the win should offer Cruz Verde (%s)" % game.hud.hint)
	game.front.open_menu()
	check(game.front.menu == ["resume", "next", "keys", "again", "levels", "quit"], "the menu after a win: %s" % [game.front.menu])
	Engine.remove_meta("level")
	game.front.menu_choose("next")
