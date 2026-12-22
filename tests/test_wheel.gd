extends SceneTree
## The mouse wheel, a notch at a time (the test yard, its gang parked out of the way):
##   standing - on to the next of his guns, and back.
##   busy     - on the machine gun, mid-lunge, bent to the box or it in his arms, a body
##              by the collar, a stick lit, in the coffin: the gun he has stays in hand,
##              and nothing's dropped.
##   bandage  - at a bandage, it's broken off for the next gun, as a number key does it;
##              with only the one gun to his name he goes on binding.
##   dirt     - in his last stand, the Colt stays in his hand, slow as it was, and he
##              still fires it; up again, his own guns work at their usual pace.
##   godot --headless --path . --fixed-fps 60 -s tests/test_wheel.gd

var game: Node
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var queue: Array = []


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "test_yard")
	seed(17)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _notch(button := MOUSE_BUTTON_WHEEL_DOWN) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	game._unhandled_input(ev)


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.global_position = Iso.to_screen(Vector2(12, 12))
		for e in game.enemies:   # (out of the way, alive: or the yard's won)
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.global_position = Iso.to_screen(Vector2(1.5, 22.5))
		_plan()
	if frame <= 3:
		return false
	t += delta
	if queue.is_empty():
		print("wheel test: ", "OK" if failures == 0 else "%d failures" % failures)
		quit(1 if failures else 0)
		return true
	if t >= queue[0][0]:
		t = 0.0
		var c: Callable = queue.pop_front()[1]
		c.call()
	return false


func _plan() -> void:
	var p: Player = game.player
	queue = [
		[0.0, func():
			step = "standing"
			p.arm(["colt", "coach", "rifle"])
			_notch()
			check(p.current == "coach", "a notch on gave him the %s" % p.current)
			_notch(MOUSE_BUTTON_WHEEL_UP)
			check(p.current == "colt", "a notch back gave him the %s" % p.current)],
		[0.0, func():
			step = "busy"
			var body: Enemy = game.enemies[0]
			var stick := Dynamite.new()
			var gun := MGun.new()
			var box := Strongbox.new()
			for held in [["gun", gun, null], ["knife_t", 0.0, -1.0], ["lift_t", 0.0, -1.0], ["box", box, null],
					["dragging", body, null], ["stick", stick, null], ["in_coffin", true, false], ["rising_t", 0.0, -1.0]]:
				p.set(held[0], held[1])
				_notch()
				check(p.current == "colt" and p.weapon == p.weapons["colt"], "'%s', and the wheel gave him the %s" % [held[0], p.current])
				check(p.get(held[0]) == held[1], "'%s' given up for a notch of the wheel" % held[0])
				p.set(held[0], held[2])
			for n in [stick, gun, box]:
				n.free()],
		[0.0, func():
			step = "bandage"
			p.hp = 2
			p.bandages = 1
			check(p.start_bandage(), "no bandaging")
			_notch()
			check(p.bandage_t < 0.0 and p.pose == "" and p.bandages == 1, "still binding, the next gun in his hand")
			check(p.current == "coach", "he has the %s" % p.current)
			p.arm(["colt"])
			check(p.start_bandage(), "no bandaging with the one gun")
			_notch()
			check(p.bandage_t >= 0.0, "broken off for no other gun")
			p.stop_bandage()],
		[0.0, func():
			step = "dirt"
			p.arm(["colt", "coach"])
			p.crouched = false
			p.hp = 1
			p.take_hit(2, Vector2.RIGHT, game.enemies[0])
			check(p.down, "not down")
			_notch()
			check(p.current == "colt" and p.weapon.slow == Player.STAND_SLOW, "from the dirt, the %s (slow %.1f)" % [p.current, p.weapon.slow])],
		[1.5, func():
			var n := p.weapon.loaded()
			p.weapon.trigger()
			check(p.weapon.loaded() == n - 1, "his Colt won't fire from the dirt")
			check(p.has_anim("full/" + p._death), "lying in a pose he hasn't got (%s)" % p._death)
			p._get_up(false)
			check(p.weapons.values().all(func(w): return w.slow == 1.0), "up again, and a gun still slow in his hand")],
	]
