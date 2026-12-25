extends SceneTree
## What the stranger sees in the dark (Night.sight_of, Actor.dark_seen), the test yard
## by night:
##   bands    - a man in the dark is seen near the stranger, a shape further out
##              (fading the further out he is), and nothing past that; the level's "see", the --night-see (its meta) and
##              a bad one, clouds over the moon shrinking both, the dawn widening them.
##   light    - a muzzle flash on him and he's seen from across the screen, and held a
##              moment after it's gone; then the dark has him again.
##   (the man drawn: off the screen nobody's eased, so the bands are made small to
##   keep him on it)
##   drawn    - eased into the band he's in: as a shape (half there halfway out), no cone and no outline through
##              a wall (it comes up as he's made out); gone, nothing; seen, all of him; his cigar's ember over the dark.
##   godot --headless --path . --fixed-fps 60 -s tests/test_night_sight.gd

var game: Node
var frame := 0
var failures := 0
var step := "bands"
var t := 0.0
var mark := 0.0
var man: Enemy
var flash_seen := false
const SAFE := Vector2(-2000, 2000)


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "test_yard_night")
	Engine.set_meta("no_alarm", true)
	seed(11)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _finish() -> bool:
	Engine.remove_meta("night_see")
	print("night sight test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


## What the stranger makes of the man, standing `d` px off.
func _tier(d: float) -> int:
	game.player.global_position = man.global_position + Vector2(d, 0)
	return game.night.sight_of(man, man.global_position)


## Till the man's eased into `want` (or `limit` s gone).
func _eased(want: float, limit := 1.0) -> bool:
	return is_equal_approx(man.dark_seen, want) or t - mark > limit


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
		game.player.global_position = SAFE
	if frame <= 3:
		return false
	t += delta
	if t < 5.0:
		return false   # (the opening)
	if t > 40.0:
		check(false, "stuck in %s" % step)
		return _finish()
	var night: Night = game.night
	match step:
		"bands":
			for e in game.enemies:   # (nobody thinks: only how they're drawn)
				e.process_mode = Node.PROCESS_MODE_DISABLED
				if man == null and e.lamp.is_empty() and night.drawn_light(e.global_position) < Night.DIM:
					man = e
			check(man != null, "nobody standing in the dark")
			if man == null:
				return _finish()
			for e in game.enemies:   # (the carrier's light well away from him)
				if not e.lamp.is_empty():
					e.global_position = man.global_position + Vector2(0, -900)
			check(night.see == Vector2(Night.SEE, Night.SEE_SHAPE), "not the night's own bands: %s" % night.see)
			check(_tier(100.0) == 2, "not seen 100 px off")
			check(_tier(200.0) == 1, "not a shape 200 px off")
			check(_tier(400.0) == 0, "something of him 400 px off")
			check(night.shape_fade(150.0) == 1.0 and night.shape_fade(215.0) == 0.5 and night.shape_fade(280.0) == 0.0,
				"a shape not fading out across its band: %.2f %.2f %.2f" % [night.shape_fade(150.0), night.shape_fade(215.0), night.shape_fade(280.0)])
			night.configure({"see": [60.0, 120.0]})   # (a level's own)
			check(night.see == Vector2(60, 120), "the level's \"see\" not taken: %s" % night.see)
			check(_tier(100.0) == 1, "the level's bands: not a shape 100 px off")
			Engine.set_meta("night_see", "250,500")   # (a --night-see, over the level's)
			night.configure({"see": [60.0, 120.0]})
			check(night.see == Vector2(250, 500), "the --night-see not taken: %s" % night.see)
			check(_tier(400.0) == 1, "the flag's bands: not a shape 400 px off")
			check(Night.parse_see("rubbish", Vector2(1, 2)) == Vector2(1, 2), "a bad --night-see taken")
			check(Night.parse_see("200,100", Vector2.ZERO) == Vector2(200, 200), "a shape band short of the seen one")
			Engine.remove_meta("night_see")
			night.configure({})
			night.moon = 0.5   # (clouds over it)
			check(_tier(100.0) == 1, "under cloud, still seen 100 px off")
			check(_tier(200.0) == 0, "under cloud, still a shape 200 px off")
			night.moon = 1.0
			var dawn := night.dawn
			night.dawn = Vector2(game.clock - 10.0, 100.0)   # (a tenth of the way up)
			check(night.see_now().x > Night.SEE, "the dawn coming and the bands no wider")
			night.dawn = Vector2(game.clock - 10.0, 5.0)   # (and up)
			check(_tier(2000.0) == 2, "by day, not seen across the town")
			night.dawn = dawn
			step = "light"
		"light":   # (from here on the bands drawn small, so he stays on the screen)
			night.see = Vector2(40.0, 80.0)
			check(_tier(150.0) == 0, "something of him 150 px off")
			mark = t
			step = "flash"
		"flash":
			if t - mark < 1.5:
				return false   # (the view come back to him)
			night.flash(man.global_position, "shot")
			check(_tier(150.0) == 2, "a muzzle flash on him and not seen past his bands")
			mark = t
			step = "held"
		"held":
			if t - mark < 0.05:
				return false
			if t - mark < Night.SEE_EASE + 0.1:
				return false
			if not flash_seen:
				flash_seen = true
				check(man.dark_seen == 2.0, "a flash on him and not drawn whole: %.2f" % man.dark_seen)
			if t - mark < Night.SEE_HOLD + 0.5:
				return false
			check(_tier(150.0) == 0, "the flash gone and still seen")
			mark = t
			step = "gone"
		"gone":
			game.player.global_position = man.global_position + Vector2(150, 0)
			if not _eased(0.0):
				return false
			check(man.dark_seen == 0.0, "not eased out of sight: %.2f" % man.dark_seen)
			check(man.cone.modulate.a == 0.0, "his cone shows, him gone")
			man.habits.puff_until = game.clock + 30.0   # (a cigar going)
			man.habits._light_ember()
			mark = t
			step = "shape"
		"shape":
			game.player.global_position = man.global_position + Vector2(60, 0)
			if not _eased(0.5):   # (halfway out across his shape band: half there)
				return false
			check(man.dark_seen == 0.5, "not eased into a shape half faded: %.2f" % man.dark_seen)
			check(man.cone.modulate.a == 0.0, "a shape with a cone")
			check(man.habits.ember.z_index == Night.Z + 1 and not man.habits.ember.z_as_relative, "his ember not over the dark")
			var mat := man.legs_spr.material as ShaderMaterial
			check(mat.get_shader_parameter("shaded") == 1.0 and mat.get_shader_parameter("fade") == 0.5, "not drawn as a shape half faded")
			if man.ghost:
				man.occluded = true
				man._sync_ghost()
				check(not man.ghost.visible, "a shape's outline through a wall")
				man.dark_seen = 1.4   # (on his way into sight: the outline comes up with him)
				man._sync_ghost()
				var outline := (man.ghost.get_child(0) as Sprite2D).material as ShaderMaterial
				check(man.ghost.visible and is_equal_approx(float(outline.get_shader_parameter("fade")), 0.4), "his outline not as faint as he is")
				man.dark_seen = 0.5
				man.occluded = false
				man._sync_ghost()
			mark = t
			step = "seen"
		"seen":
			game.player.global_position = man.global_position + Vector2(20, 0)
			if not _eased(2.0):
				return false
			check(man.dark_seen == 2.0, "not eased into sight: %.2f" % man.dark_seen)
			check(man.cone.modulate.a == 1.0, "no cone on a man seen")
			check(man.habits.ember.z_as_relative, "his ember still over the dark, him seen")
			var mat := man.legs_spr.material as ShaderMaterial
			check(mat.get_shader_parameter("shaded") == 0.0 and mat.get_shader_parameter("fade") == 1.0, "not drawn whole")
			return _finish()
	return false
