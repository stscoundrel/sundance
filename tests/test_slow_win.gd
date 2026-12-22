extends SceneTree
## The slowed moments, and a town won or lost in the middle of one (the test yard, its
## gang parked out of the way):
##   standoff - won with the close-up of the stand-off still up: the slow motion ends
##              with it, and its eyes are gone.
##   dirt     - won in the slowed moment he goes down: that ends as well.
##   lost     - killed in it: his death keeps its own slowness, longer than the moment had left.
##   godot --headless --path . --fixed-fps 60 -s tests/test_slow_win.gd

var game: Node
var phase := 0
var frame := 0
var failures := 0
var step := ""
var since := 0.0   # real seconds since the end


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "test_yard")
	_start()


func _start() -> void:
	seed(23)
	if game:
		game.queue_free()
	Engine.time_scale = 1.0
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	frame = 0
	since = 0.0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.global_position = Iso.to_screen(Vector2(12, 12))
		for e in game.enemies:   # (out of the way, alive: or the yard's won)
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.global_position = Iso.to_screen(Vector2(1.5, 22.5))
		[_standoff, _dirt, _lost][phase].call()
	if frame <= 3:
		return false
	since += delta / maxf(Engine.time_scale, 0.01)
	if phase == 2:
		if since < 0.8:
			return false
		check(game.down_slow <= 0.0 and is_equal_approx(Engine.time_scale, 0.35), "his death's slowness cut short (%.2f)" % Engine.time_scale)
	else:
		if Engine.time_scale < 1.0 and since < 3.0:
			return false
		check(Engine.time_scale == 1.0, "still slowed %.1f s after the win (%.2f)" % [since, Engine.time_scale])
		check(since > 0.4, "the moment cut short by the win (%.2f s)" % since)
		check(game.state == "won" and game.closeup_left == 0.0, "not won, the close-up done (%s, %.2f)" % [game.state, game.closeup_left])
	phase += 1
	if phase < 3:
		_start()
		return false
	Engine.time_scale = 1.0
	print("slow win test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


func _standoff() -> void:
	step = "standoff"
	game.alerted_once = false
	game.on_enemy_alert(game.enemies[0], true)
	check(Engine.time_scale < 1.0 and game.closeup_left > 0.0, "no close-up")
	game.end_level(true, "THE TOWN IS QUIET")


func _down() -> void:
	game.player.hp = 1
	game.player.take_hit(2, Vector2.RIGHT, game.enemies[0])
	check(game.player.down and Engine.time_scale < 1.0, "not down in a slowed moment")


func _dirt() -> void:
	step = "dirt"
	_down()
	game.end_level(true, "THE TOWN IS QUIET")


func _lost() -> void:
	step = "lost"
	_down()
	game.player.die(Vector2.RIGHT, game.enemies[0])
	check(game.state == "lost", "not lost (%s)" % game.state)
