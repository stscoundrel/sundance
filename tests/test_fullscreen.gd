extends SceneTree
## Full screen, or back to a window. Alt+Enter, F11 and Cmd+Ctrl+F are the keys and
## nothing else is (a plain Enter, Alt alone, F alone); the choice is kept. The Enter in
## Alt+Enter isn't heard as one: on the loadout screen he doesn't ride in, and Enter
## alone still does. (Headless, the window itself doesn't change: what's checked is
## the keys and what's kept.)
##   godot --headless --path . --fixed-fps 60 -s tests/test_fullscreen.gd

const FILE := "user://test_settings.json"

var game: Node
var frame := 0
var failures := 0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("no_hanging", true)   # (the gallows stays empty: see test_hanging)
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("settings_file", FILE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	seed(1)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


func _key(code: Key, alt := false, ctrl := false, meta := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	e.alt_pressed = alt
	e.ctrl_pressed = ctrl
	e.meta_pressed = meta
	return e


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		check(Screen.is_toggle(_key(KEY_ENTER, true)), "Alt+Enter should toggle it")
		check(Screen.is_toggle(_key(KEY_KP_ENTER, true)), "Alt and the keypad's Enter should toggle it")
		check(Screen.is_toggle(_key(KEY_F11)), "F11 should toggle it")
		check(Screen.is_toggle(_key(KEY_F, false, true, true)), "Cmd+Ctrl+F should toggle it")
		check(not Screen.is_toggle(_key(KEY_ENTER)), "Enter alone shouldn't")
		check(not Screen.is_toggle(_key(KEY_F)), "F alone (take the gun) shouldn't")
		check(not Screen.is_toggle(_key(KEY_F, false, true)), "Ctrl+F shouldn't")
		check(not Screen.is_toggle(_key(KEY_ALT, true)), "Alt alone shouldn't")
		var held := _key(KEY_ENTER, true)
		held.echo = true
		check(not Screen.is_toggle(held), "a held Alt+Enter shouldn't flicker it")
		game.front.picked.assign(["colt"])
		game._to_loadout()
		Input.parse_input_event(_key(KEY_ENTER, true))
	if frame == 6:
		check(game.state == "loadout", "Alt+Enter rode him into town (%s)" % game.state)
		check(Screen.kept().get("fullscreen", false), "full screen should be kept (%s)" % [Screen.kept()])
		Input.parse_input_event(_key(KEY_ENTER))
	if frame == 9:
		check(game.state == "play", "Enter alone should still ride in (%s)" % game.state)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
		print("fullscreen test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	return false
