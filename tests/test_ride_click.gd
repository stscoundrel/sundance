extends SceneTree
## The click that rides into town isn't a shot. The mouse button that presses RIDE IN
## is the trigger too: it lets go of it, so the stranger's first moment in town
## doesn't put a bullet in the dirt (Enter never had the trouble). Once it's up, the
## next click is a shot as ever:
##   godot --headless --path . --fixed-fps 60 -s tests/test_ride_click.gd

var game: Node
var frame := 0
var failures := 0
var loaded := 0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("no_hanging", true)   # (the gallows stays empty: see test_hanging)
	Engine.set_meta("no_civilians", true)
	seed(1)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


func _process(_delta: float) -> bool:
	frame += 1
	var p: Player = game.player
	if frame == 3:
		game.front.picked.assign(["colt"])
		game._to_loadout()
		# the button pressed down on RIDE IN, as a click on it is
		_button(true)
		Input.flush_buffered_events()
		check(Input.is_action_pressed("fire"), "the click should be the trigger too, or this proves nothing")
		game.front._ride_in()
		check(game.state == "play", "the click should ride in (%s)" % game.state)
		loaded = p.weapon.loaded()
	if frame > 3 and frame < 31:
		check(p.weapon.loaded() == loaded, "the click that rode in fired a shot (%d of %d left)" % [p.weapon.loaded(), loaded])
	if frame == 30:
		_button(false)
	if frame == 32:
		check(not p.menu_click, "letting go of the button should end it")
		_button(true)
	if frame > 32 and frame < 90 and p.weapon.loaded() < loaded:
		frame = 90
	if frame == 91:
		check(p.weapon.loaded() < loaded, "the next click, once he's in town, should be a shot")
		_button(false)
		print("ride click test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	return false


func _button(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	Input.parse_input_event(e)
