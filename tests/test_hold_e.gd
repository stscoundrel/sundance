extends SceneTree
## E held, and what the screen says of it (Hud.e_prompts), so he can see it's being
## done: at Puente de Plata a lantern, the strike leader's ropes and the powder at the
## pier; at San Miguel the noose.
##   offer  - in reach, not pressed: the key over it, what it does by the gun panel,
##            and no bar.
##   hold   - pressed: the bar starts, only ever grows, gets most of the way along,
##            and the line says he's at it. Done, the prompt's gone.
##   let go - released early: the bar's back to nothing, and it starts again from there.
##   godot --headless --path . --fixed-fps 60 -s tests/test_hold_e.gd

var game: Node
var frame := 0
var failures := 0
var queue := ["lantern", "powder", "ropes", "noose"]
var step := ""
var phase := ""
var t := 0.0
var mark := 0.0
var last := 0.0
const DOING := {"lantern": "putting the light out...", "powder": "setting the powder...", "ropes": "cutting him loose...",
	"noose": "cutting him loose..."}


func _initialize() -> void:
	for m in ["fixed_seed", "no_civilians", "no_alarm", "no_fireworks"]:
		Engine.set_meta(m, true)
	_town("puente")


func _town(level: String) -> void:
	if game:
		game.queue_free()
	Engine.set_meta("level", level)
	seed(31)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	frame = 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s, %s] %s" % [step, phase, msg])


## The prompt that's in reach, or nothing.
func _near() -> Dictionary:
	for e in game.hud.e_prompts():
		if e["near"]:
			return e
	return {}


func _stage() -> void:
	var p: Player = game.player
	match step:
		"lantern":
			for l in game.night.lights:
				if l["kind"] == "porch" and game.night.is_on(l):
					p.global_position = game.night.where(l) + Vector2(0, 6)
					break
		"powder":
			var pw: Powder = game.bridge.powder
			pw.take(p)
			p.box = pw
			p.anim_gun = "powder"   # (as Player._lifted leaves him)
			p.pose = "carry"
			p.global_position = pw.pier + Vector2(0, -10)
		"ropes":
			p.global_position = game.captive.man.global_position + Vector2(0, 20)
		"noose":
			p.global_position = game.hanging.trap + Vector2(0, 40)
	p.velocity = Vector2.ZERO


func _process(delta: float) -> bool:
	frame += 1
	t += delta
	if frame == 3:
		game.begin()
	if frame < 5 or game.state != "play" or game.clock < 1.0:
		return false
	if step == "":
		for e in game.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.global_position = Vector2(-2000 + e.get_index() * 30, 2000)
		step = queue.pop_front()
		phase = "offer"
		mark = t
		_stage()
		return false
	var e := _near()
	match phase:
		"offer":
			if t - mark < 0.2:
				return false
			check(not e.is_empty(), "nothing on the screen to say he can")
			if not e.is_empty():
				check(e["done"] == 0.0 and e["line"].begins_with("[hold E]"), "not pressed, and it says %s" % e)
			Input.action_press("knife")
			_next("early")
		"early":
			if t - mark < 0.3:
				return false
			check(not e.is_empty() and e["done"] > 0.1 and e["done"] < 0.9 and e["line"] == DOING[step], "0.3 s in: %s" % e)
			Input.action_release("knife")
			_next("let go")
		"let go":
			if t - mark < 0.1:
				return false
			check(not e.is_empty() and e["done"] == 0.0 and e["line"].begins_with("[hold E]"), "let go: %s" % e)
			Input.action_press("knife")
			last = 0.0
			_next("hold")
		"hold":
			if not e.is_empty() and t - mark < 5.0:
				check(e["done"] >= last and e["done"] <= 1.0, "the bar went from %.2f to %.2f" % [last, e["done"]])
				last = e["done"]
				return false
			check(e.is_empty(), "five seconds, and still at it")
			check(last > 0.9, "the bar only got to %.2f" % last)
			print("  %s: done in %.1f s" % [step, t - mark])
			Input.action_release("knife")
			if queue.is_empty():
				print("hold E test: ", "OK" if failures == 0 else "%d failures" % failures)
				quit(1 if failures else 0)
				return true
			step = ""
			if queue[0] == "noose":
				_town("town")
	return false


func _next(to: String) -> void:
	phase = to
	mark = t
