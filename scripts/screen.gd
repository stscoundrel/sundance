class_name Screen
extends RefCounted
## Full screen, or back to a window: Alt+Enter, F11, or on a Mac Cmd+Ctrl+F. Borderless
## (alt-tab stays quick, the screen keeps its resolution); the game draws small and
## scales up anyway, and sees no further full screen than in a window (game.VIEW_CAP).
## The choice is kept in user://settings.json, so a player who went full screen comes
## back to it next time; the game first opens in a maximised window. The same file
## keeps what he chose last sitting (game.front._recall): his guns, kit, the towns left quiet.
##
## The tests never touch the player's own: under "fixed_seed" nothing is kept, unless
## a test names its own file (the "settings_file" meta).

const FILE := "user://settings.json"

static var _opened := false   # the kept choice put to the window, once a sitting


static func _file() -> String:
	if Engine.has_meta("settings_file"):
		return Engine.get_meta("settings_file")
	return "" if Engine.has_meta("fixed_seed") else FILE


## The settings kept, or none.
static func kept() -> Dictionary:
	var path := _file()
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	return d if d is Dictionary else {}


## These settings put in with the rest, and written.
static func keep(some: Dictionary) -> void:
	var path := _file()
	if path == "":
		return
	var d := kept()
	d.merge(some, true)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, " "))


## The game's first moment this sitting: full screen if that's how he left it. Only
## the once: a town ridden to later leaves the window as the player has it.
static func open() -> void:
	if _opened:
		return
	_opened = true
	if kept().get("fullscreen", false):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


static func is_full() -> bool:
	var m := DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## Over to the other, and kept.
static func toggle() -> void:
	var full := not is_full()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_MAXIMIZED)
	keep({"fullscreen": full})


## Is this key the one that toggles it? Alt+Enter (either Enter), F11, Cmd+Ctrl+F.
static func is_toggle(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return false
	var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	if code == KEY_F11:
		return true
	if (code == KEY_ENTER or code == KEY_KP_ENTER) and k.alt_pressed:
		return true
	return code == KEY_F and k.meta_pressed and k.ctrl_pressed
