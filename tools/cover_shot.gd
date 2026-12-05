extends SceneTree
## One screenshot for the README's back cover (tools/back_cover.py runs it once a
## shot): the real game in a window of a set size, so the art comes out at a whole
## number of screen pixels to a world pixel. The game's own debug flags stage the
## moment (--level, --at, --bot, --alert, --shot, --shot-time...); `--size=WxH` sets
## the window (960x540 by default: two screen pixels to a world pixel).
##   godot --path . -s tools/cover_shot.gd -- --level=cruz_verde --skip-title --shot=out.png

func _initialize() -> void:
	var size := Vector2i(960, 540)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var wh := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(wh[0]), int(wh[1]))
	Engine.set_meta("settings_file", "")   # (not the player's full screen: this window's size)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	root.size = size
	root.add_child(load("res://scenes/main.tscn").instantiate())
