extends SceneTree
## The night (scripts/night.gd), the test yard after dark:
##   setup    - dark, no dawn coming; the man on his rounds has a lantern in his hand
##              (baked into his arm, swinging as he walks).
##   dark     - standing in the open dark, the stranger's seen only as near as a man's
##              near band, crouched or not; townsfolk the same.
##   lit      - a light on him and he's seen as far as by day; a muzzle flash lights
##              him a moment, and is gone; a lamp's light doesn't carry through a
##              building (and the look has the buildings' map to keep it off them).
##   dazzle   - a man standing in light sees less into the dark.
##   carrier  - his own lantern doesn't dazzle him: out in the dark it carries his eyes
##              further than a man's without one (a torch further still); stood in
##              someone else's light he's dazzled like anyone.
##   relight  - a lantern put out by hand (E held) and a man who sees it goes and
##              lights it again, a match struck.
##   smashed  - put out by hand and then its glass shot out, a porch lantern's left be.
##   drop     - the man with the lantern falls: it lies there lit by his body, lighting
##              it up for anyone; the stranger puts it out, and the body's dark again.
##   dawn     - the sun up: no dark left, seen as by day, the night not drawn.
##   godot --headless --path . --fixed-fps 60 -s tests/test_night.gd

var game: Node
var frame := 0
var failures := 0
var step := "setup"
var t := 0.0
var mark := 0.0
var carrier: Enemy
var watcher: Enemy
var lamp_l: Dictionary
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
	print("night: %s" % {"relit": game.stats.get("lights relit", 0), "out": game.stats.get("lights out", 0)})
	print("night test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true


func _kind(k: String) -> Enemy:
	for e in game.enemies:
		if e.kind == k:
			return e
	return null


## How well this man sees the stranger standing (or crouched) at `pos`, then the
## stranger's put back out of everyone's way (all in the frame: nobody thinks between).
func _vis(e: Enemy, pos: Vector2, low := false) -> float:
	game.player.global_position = pos
	var v: float = e.visibility_of(pos, low)
	game.player.global_position = SAFE
	return v


## A clear spot this far in front of him (rotating off his facing till the way's open).
func _ahead(e: Enemy, d: float) -> Vector2:
	for i in 12:
		var dir := e.facing.rotated((i / 2) * 0.08 * (1 if i % 2 == 0 else -1))
		var p := e.global_position + dir * d
		if game.line_of_sight(e.global_position, p, false):
			return p
	return e.global_position + e.facing * d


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
	if t > 90.0:
		check(false, "stuck in %s" % step)
		return _finish()
	var night: Night = game.night
	match step:
		"setup":
			check(night != null, "no night in a town that has one")
			if night == null:
				return _finish()
			check(night.dark_now() == 1.0, "not dark: %.2f" % night.dark_now())
			carrier = _kind("cowboy")
			watcher = _kind("jefe")
			check(not carrier.lamp.is_empty(), "the man on his rounds has no lantern")
			check(watcher.lamp.is_empty(), "a man at his post has a lantern")
			if carrier.has_anim("upper/lantern/aim"):   # (his body baked with one: it's in his arm)
				check(carrier.anim_gun == "lantern", "a lantern in his hand, not in his arm: %s" % carrier.anim_gun)
				check(carrier.lamp["lamp"] == null, "a drawn lantern as well as his own")
				check(carrier.has_anim("upper/lantern/swing"), "no swing to his lantern walking")
			for e in game.enemies:   # (only the one being looked at thinks, when he's asked to)
				e.process_mode = Node.PROCESS_MODE_DISABLED
			carrier.global_position = watcher.global_position + Vector2(0, -900)   # (his light well away)
			step = "dark"
		"dark":
			var far := _ahead(watcher, 150.0)
			var near := _ahead(watcher, 60.0)
			check(night.light_at(far) < Night.DIM, "the open yard's lit: %.2f" % night.light_at(far))
			check(_vis(watcher, far) == 0.0, "seen 150 px off in the dark")
			check(_vis(watcher, near) > 0.0, "not seen 60 px off in the dark")
			check(_vis(watcher, near, true) > 0.0, "not seen crouched 60 px off in the dark")
			var day_reach := watcher.view_range()
			check(day_reach > 150.0, "his day sight's short of 150: %.0f" % day_reach)
			var cv := Civilian.new()   # (only his eyes: never set up or put in the town)
			cv.game = game
			cv.position = watcher.global_position
			cv.facing = watcher.facing
			check(not cv.sees(far), "a townsman sees him 150 px off in the dark")
			check(cv.sees(near), "a townsman can't see him 60 px off")
			cv.free()
			step = "lit"
		"lit":
			var far := _ahead(watcher, 150.0)
			if mark == 0.0:
				var l: Dictionary = night._add({"kind": "test", "at": far, "r": Night.PORCH})
				check(night.light_at(far) > Night.LIT, "under a lantern, not lit: %.2f" % night.light_at(far))
				check(_vis(watcher, far) > 0.0, "standing in the light 150 px off, not seen")
				night.lights.erase(l)
				check(_vis(watcher, far) == 0.0, "the light gone, still seen")
				night.flash(far, "shot")
				flash_seen = _vis(watcher, far) > 0.0
				check(flash_seen, "his muzzle flash doesn't show him")
				mark = t
			elif t - mark > 0.3:
				check(_vis(watcher, far) == 0.0, "the flash has gone and he's still seen")
				check(night.lights.all(func(x): return x["kind"] != "flash"), "the flash is still on the list")
				var b: Dictionary = game.buildings[0]   # (a wall between: no light through it)
				var mid: Vector2 = Vector2((b["x0"] + b["x1"]) * 0.5, (b["y0"] + b["y1"]) * 0.5)
				var half: float = (b["x1"] - b["x0"]) * 0.5 + 1.5
				var one := Iso.to_screen(mid - Vector2(half, 0))
				var two := Iso.to_screen(mid + Vector2(half, 0))
				var wl: Dictionary = night._add({"kind": "test", "at": one, "r": 600.0})
				check(night.light_at(one) > Night.LIT, "under a big lamp, not lit")
				check(night.light_at(two) < Night.DIM, "a lamp's light carries through a building")
				night.lights.erase(wl)
				check(night._mat.get_shader_parameter("occ_on") == true, "no map of the buildings for the light")
				mark = 0.0
				step = "dazzle"
		"dazzle":
			var l: Dictionary = night._add({"kind": "test", "at": watcher.global_position, "r": Night.PORCH})
			check(night.dazzled(watcher.global_position), "standing under a lantern and not dazzled")
			check(is_equal_approx(watcher.dark_reach(), Enemy.NEAR * Night.DAZZLE), "dazzled, he sees %.0f into the dark" % watcher.dark_reach())
			var mid := _ahead(watcher, 85.0)
			check(night.light_at(mid) < Night.DIM, "85 px from the lantern, still lit: %.2f" % night.light_at(mid))
			check(_vis(watcher, mid) == 0.0, "dazzled, he still sees into the dark at 85 px")
			check(_vis(watcher, _ahead(watcher, 40.0)) > 0.0, "dazzled, he can't see what's in his own light")
			night.lights.erase(l)
			check(_vis(watcher, mid) > 0.0, "out of the light, he still can't see 85 px into the dark")
			step = "carrier"
		"carrier":
			check(not night.dazzled(carrier.global_position) or night.dazzle(carrier.global_position, carrier.lamp) == 1.0,
				"his own lantern dazzles him")
			check(is_equal_approx(carrier.dark_reach(), Night.CARRY_SEE), "with a lantern he sees %.0f into the dark" % carrier.dark_reach())
			var past := _ahead(carrier, 110.0)
			check(night.light_at(past) < Night.DIM, "110 px out, his lantern lights it: %.2f" % night.light_at(past))
			check(_vis(carrier, past) > 0.0, "with a lantern, he can't see 110 px into the dark")
			check(_vis(watcher, _ahead(watcher, 110.0)) == 0.0, "without one, he sees 110 px into the dark")
			var l: Dictionary = night._add({"kind": "test", "at": carrier.global_position, "r": Night.PORCH})
			check(is_equal_approx(carrier.dark_reach(), Enemy.NEAR * Night.DAZZLE), "under a porch lamp, a carrier sees %.0f into the dark" % carrier.dark_reach())
			night.lights.erase(l)
			var torch: Dictionary = night._add({"kind": "carried", "torch": true, "man": watcher, "r": Night.TORCH})
			watcher.lamp = torch   # (only his eyes: no flame in his hand)
			check(is_equal_approx(watcher.dark_reach(), Night.TORCH_SEE), "with a torch he sees %.0f into the dark" % watcher.dark_reach())
			watcher.lamp = {}
			night.lights.erase(torch)
			check(is_equal_approx(watcher.dark_reach(), Enemy.NEAR), "his torch gone, he sees %.0f into the dark" % watcher.dark_reach())
			step = "relight"
		"relight":
			if mark == 0.0:
				watcher.process_mode = Node.PROCESS_MODE_INHERIT
				var at := _ahead(watcher, 80.0)
				lamp_l = night._add({"kind": "dropped", "at": at, "r": Night.DROPPED})
				var hold := 0.0
				var done := false
				while hold < 2.0 and not done:
					night.dousing(at + Vector2(6, 0), 1.0 / 60.0)
					hold += 1.0 / 60.0
					done = lamp_l["out"]
				check(done, "E held beside it, the lantern's still lit")
				check(hold >= Night.DOUSE_T - 0.05, "out too soon: %.2f s" % hold)
				check(night.light_at(at) < Night.DIM, "put out, still lighting the ground")
				mark = t
			elif not lamp_l["out"]:
				check(game.stats.get("lights relit", 0) == 1, "lit, but not by a man")
				check(watcher.st != Enemy.St.COMBAT, "he went to war over a lantern")
				check(t - mark > Night.RELIGHT_T, "lit again too quick: %.1f s" % (t - mark))
				night.lights.erase(lamp_l)
				watcher.process_mode = Node.PROCESS_MODE_DISABLED
				step = "smashed"
				var porch: Dictionary = night._add({"kind": "porch", "at": _ahead(watcher, 80.0), "r": Night.PORCH,
					"item": {"state": 0}, "out": true})
				check(night.out_light_seen_by(watcher) == porch, "he doesn't see the porch lantern put out")
				porch["item"]["state"] = 1
				check(night.out_light_seen_by(watcher).is_empty(), "he'd go to light a lantern with its glass shot out")
				check(not night.is_on(porch), "a smashed lantern burning")
				night.lights.erase(porch)
				mark = 0.0
				step = "drop"
			elif t - mark > 30.0:
				check(false, "nobody went to light it again (watcher: %s %s)" % [watcher.st, watcher.errand])
				return _finish()
		"drop":
			if mark == 0.0:
				carrier.process_mode = Node.PROCESS_MODE_INHERIT
				carrier.die(Vector2.RIGHT)
				mark = t
			elif t - mark > 0.2:
				var l: Dictionary = {}
				for x in night.lights:
					if x.get("man") == carrier:
						l = x
				check(not l.is_empty() and l["kind"] == "dropped", "his lantern didn't fall with him")
				if l.is_empty():
					return _finish()
				check(carrier.lamp.is_empty(), "a dead man still holds his lantern")
				check(carrier.anim_gun != "lantern", "his arm still has the lantern he dropped")
				check(l["lamp"].get_parent() == game.world, "the fallen lantern isn't lying in the town")
				check(night.light_at(carrier.global_position) > Night.LIT, "his body isn't lit by it")
				var to: Vector2 = night.where(l)
				var hold := 0.0
				while not l["out"] and hold < 2.0:
					night.dousing(to, 1.0 / 60.0)
					hold += 1.0 / 60.0
				check(l["out"], "the fallen lantern won't go out")
				check(night.light_at(carrier.global_position) < Night.DIM, "put out, the body's still lit")
				mark = 0.0
				step = "dawn"
		"dawn":
			var far := _ahead(watcher, 150.0)
			night.dawn = Vector2(game.clock - 200.0, 60.0)
			check(night.dark_now() == 0.0, "the sun's up and it's still dark: %.2f" % night.dark_now())
			check(night.light_at(far) == 1.0, "by day, the yard's not lit")
			check(_vis(watcher, far) > 0.0, "by day, not seen 150 px off")
			night._process(0.0)
			check(not night.visible, "the night's still drawn by day")
			return _finish()
	return false
