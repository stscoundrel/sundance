extends SceneTree
## A rocket's light in a bandit's cone (VisionCone._sky_band, Night.skylight), the
## test yard by night:
##   dark     - no rocket up: the cone's drawn as ever, nothing of the band past his
##              dark band, and nothing for the cones to ask about.
##   signal   - a signal rocket bursts over the yard ahead of him: its light is up,
##              the spot 150 px ahead's lit as by day and he'd see the stranger
##              standing there, and his cone draws its strong band out over it.
##   out      - the stars burnt down: the light's gone and so is the band.
##   firework - a firework bursting ahead of him does the same.
##   godot --headless --path . --fixed-fps 60 -s tests/test_rocket_cone.gd

var game: Node
var frame := 0
var failures := 0
var step := "dark"
var t := 0.0
var mark := 0.0
var watcher: Enemy
var ahead := Vector2.ZERO
var sky: Dictionary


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
	print("rocket cone test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


## A clear spot this far in front of him (rotating off his facing till the way's open).
func _ahead(e: Enemy, d: float) -> Vector2:
	for i in 12:
		var dir := e.facing.rotated((i / 2) * 0.08 * (1 if i % 2 == 0 else -1))
		var p := e.global_position + dir * d
		if game.line_of_sight(e.global_position, p, false):
			return p
	return e.global_position + e.facing * d


## Whether he'd see the stranger standing at `pos` (put back out of the way after).
func _sees(pos: Vector2) -> bool:
	var was: Vector2 = game.player.global_position
	game.player.global_position = pos
	var v: float = watcher.visibility_of(pos, false)
	game.player.global_position = was
	return v > 0.0


func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.begin()
		game.player.hp = 100000
	if frame <= 3:
		return false
	t += delta
	if t < 5.0:
		return false   # (the opening)
	if t > 40.0:
		check(false, "stuck in %s" % step)
		return _finish()
	var night: Night = game.night
	if watcher == null:
		for e in game.enemies:
			if e.kind == "jefe":
				watcher = e
		for e in game.enemies:   # (nobody thinks: the cone's refreshed here)
			e.process_mode = Node.PROCESS_MODE_DISABLED
			if e != watcher:
				e.global_position += Vector2(0, -900)   # (their lanterns well away)
		game.player.global_position = watcher.global_position - watcher.facing * 30.0   # (behind him, the view on him)
		ahead = _ahead(watcher, 150.0)
		mark = t
	watcher.cone.refresh()
	match step:
		"dark":
			if t - mark < 0.5:
				return false
			check(night.skies().is_empty(), "a rocket's light up with none sent")
			check(night.skylight(ahead) == 0.0, "the yard's lit from the sky: %.2f" % night.skylight(ahead))
			check(not _sees(ahead), "seen 150 px off in the dark")
			check(not watcher.cone._lit, "the cone draws a rocket's light with none up")
			sky = night.rocket(watcher.global_position + Vector2(-200, 0), ahead)
			mark = t
			step = "signal"
		"signal":
			if t - mark < Night.Rocket.RISE + 0.5:
				check(t - mark > Night.Rocket.RISE or not watcher.cone._lit, "the band out before the rocket's burst")
				return false
			check(not night.skies().is_empty(), "the rocket's burst and no light from it")
			check(night.skylight(ahead) >= Night.LIT, "under the burst, not lit as by day: %.2f" % night.skylight(ahead))
			check(_sees(ahead), "lit by the rocket 150 px off, not seen")
			check(watcher.cone._lit, "the cone doesn't show the rocket's light")
			mark = t
			step = "out"
		"out":
			if night.is_on(sky):
				return false
			if t - mark < 0.2:
				return false
			check(night.skies().is_empty(), "the stars burnt down and still a light")
			check(not _sees(ahead), "the rocket's gone and still seen 150 px off")
			check(not watcher.cone._lit, "the cone still shows a rocket that's burnt down")
			night.rocket(watcher.global_position + Vector2(-200, 0), ahead, Color(0.9, 0.2, 0.3))
			mark = t
			step = "firework"
		"firework":
			if t - mark < Night.Rocket.FW_RISE + 0.6:   # (past the bang's flash, its stars' light)
				return false
			check(night.skylight(ahead) >= Night.LIT, "under the firework, not lit: %.2f" % night.skylight(ahead))
			check(watcher.cone._lit, "the cone doesn't show the firework's light")
			return _finish()
	return false
