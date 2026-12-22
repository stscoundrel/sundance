extends SceneTree
## What the game keeps between sittings, and the browser's menus:
##   browser  - on a web page there's no leaving the game: the picker's last row is
##              forgetting the hints (two to the row, still on the page), Esc on the
##              picker doesn't send the cursor anywhere, the town's menu has no
##              "leave the territory", and its key does nothing. The installed game
##              keeps all three.
##   kept     - riding in keeps his guns, his kit and the town in settings.json; a
##              win keeps the town's "quiet now".
##   recalled - a new sitting picks them up again, and what can't be his (a trophy,
##              a gun that's no gun, two in a slot, kit nobody sells) is passed over.
##   forget   - "FORGET WHAT HE DID" takes the "quiet now" marks with it.
##   godot --headless --path . --fixed-fps 60 -s tests/test_remember.gd

const FILE := "user://test_remember_settings.json"

var game: Node
var G: GDScript
var frame := 0
var failures := 0
var step := ""


func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("settings_file", FILE)
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_hanging", true)
	Engine.set_meta("level", "san_miguel")
	G = load("res://scripts/game.gd")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _kept() -> Dictionary:
	var f := FileAccess.open(FILE, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	return d if d is Dictionary else {}


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 3:
		return false
	_browser()
	_kept_and_recalled()
	_forget()
	G.chosen_level = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	print("remember test: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)
	return true


func _browser() -> void:
	step = "browser"
	var n: int = game.levels.size()
	check(game.front.way_out() == n + 2, "the installed game should end the picker on the way out")
	game.front.open_menu()
	check("quit" in game.front.menu, "the installed game's menu should have the way out: %s" % [game.front.menu])
	game.front.close_menu()
	Engine.set_meta("web", true)
	check(game.front.way_out() == n + 1, "a web page's picker should end on forgetting the hints, not %d" % game.front.way_out())
	var last: Rect2 = game.hud._pick_rect(game.front.way_out())
	var first: Rect2 = game.hud._pick_rect(n)
	check(is_equal_approx(first.size.x, last.size.x) and first.size.x > 160.0, "two rows side by side, wider: %s %s" % [first, last])
	check(last.end.x <= game.hud.PAGE.x and last.position.x > first.end.x, "the hints row after the record's, on the page: %s" % [last])
	game.state = "levels"
	game.front.level_pick = 1
	game.front._escape()
	check(game.front.level_pick == 1, "Esc on a web page's picker should leave the cursor be, not move it to %d" % game.front.level_pick)
	game.front.pick_level(n + 2)   # (a stray Enter on the way out that isn't there)
	check(game.state == "levels", "no way out to take on a web page")
	game.front.open_menu()
	check(not "quit" in game.front.menu, "a web page's menu shouldn't offer leaving: %s" % [game.front.menu])
	game.front.menu_choose("quit")
	game.front.close_menu()
	Engine.remove_meta("web")
	game.state = "title"


func _kept_and_recalled() -> void:
	step = "kept"
	game.front._take_for_slot("colt", "schofield")
	game.front._take_for_slot("rifle", "remington")
	Front.kit.assign(["bandage"])
	game.front._ride_in()
	var d := _kept()
	check(d.get("guns", []) == Front.picked and "schofield" in d.get("guns", []), "his guns should be kept: %s" % [d])
	check(d.get("kit", []) == ["bandage"], "his kit should be kept: %s" % [d.get("kit")])
	check(d.get("town", "") == "san_miguel", "the town he rode into should be kept: %s" % [d.get("town")])
	check(not "san_miguel" in d.get("quiet", []), "not quiet before he's won it")
	game.end_level(true, "THE TOWN IS QUIET")
	check("san_miguel" in _kept().get("quiet", []), "a win should keep the town's quiet: %s" % [_kept()])

	step = "recalled"
	var guns: Array = Front.picked.duplicate()
	Front.picked.assign(["colt", "coach"])
	Front.kit.assign([])
	Front.ridden.clear()
	G.chosen_level = ""
	Front._recalled = false
	game.front._recall()
	check(Array(Front.picked) == guns, "his guns should come back: %s, not %s" % [guns, Front.picked])
	check(Array(Front.kit) == ["bandage"], "his kit should come back: %s" % [Front.kit])
	check(Front.ridden.has("san_miguel"), "the town's quiet should come back")
	check(G.chosen_level == "san_miguel", "the town he rode to should be where he comes back: %s" % G.chosen_level)
	game.front._recall()   # (only the once a sitting)

	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"guns": ["buntline", "nonsense", "navy", "colt", 7], "kit": ["bandage", "whiskey"], "quiet": [3, "train"]}))
	f.close()
	Front.picked.assign(["colt", "coach"])
	Front.ridden.clear()
	Front._recalled = false
	game.front._recall()
	check(Array(Front.picked) == ["navy"], "only what can be his, one a slot: %s" % [Front.picked])
	check(Array(Front.kit) == ["bandage"], "only kit that's sold: %s" % [Front.kit])
	check(Front.ridden.keys() == ["train"], "only towns by name: %s" % [Front.ridden])


func _forget() -> void:
	step = "forget"
	Front.ridden["san_miguel"] = true
	game.front.forget_record()
	game.front.forget_record()
	check(Front.ridden.is_empty(), "forgetting what he did should take the quiet marks too: %s" % [Front.ridden])
	check(_kept().get("quiet", ["?"]).is_empty(), "and keep them gone: %s" % [_kept()])
