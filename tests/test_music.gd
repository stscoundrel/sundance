extends SceneTree
## The towns' scores:
##   quiet  - in a quiet Silencio only the snow (the ground of it) plays, come up
##            to full; its three layers are all loaded, looping, playing together.
##   unease - a gang on edge brings the unease layer in; it lingers after.
##   fight  - a man in a fight brings the fight in, and unease with it; once it's
##            over the fight lingers a while, then goes, unease after it.
##   lost   - when the stranger's dead the whole score fades, the ground too.
##   fort   - Cruz Verde asleep plays only the tension; the shooting
##            starts and the tension gives way to the battle, back once it's long over.
##   town   - San Miguel's tension and battle, the same parts as Cruz Verde's.
##   night  - Puente de Plata's night, unease and fight; the band's vals baked to
##            loop; away from the band, the night plays in full.
##   train  - Paso Esperanza's pieces: nothing till he rides in, then the build; the
##            first soldier on the map brings the call and the action; won, the win;
##            his death fades it all.
##   funeral - the march from the moment he's in the box; his first blow on a nailed
##            lid brings the suspense; the lid off, the rise (straight from the march
##            with no nails); buried, the tolling, which his death doesn't fade.
##   godot --headless --path . --fixed-fps 60 -s tests/test_music.gd

var game: Node
var frame := 0
var failures := 0
var step := ""
var t := 0.0
var town := "silencio"


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("no_civilians", true)
	Engine.set_meta("no_captive", true)
	_ride("silencio")


func _ride(id: String) -> void:
	town = id
	Engine.set_meta("level", id)
	seed(5)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	frame = 0
	t = 0.0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


func _process(delta: float) -> bool:
	frame += 1
	if frame == 2 and (town == "train" or town == "funeral"):
		step = town
		check(game.music != null and game.music.piece == "" and not game.music.player.playing,
			"the %s's music plays before he's ridden in" % town)
	if frame == 3:
		game.begin()
	if frame <= 3:
		return false
	t += delta
	if t < 4.0:
		return false
	var m: Music = game.music
	step = town
	check(m != null, "%s has no score" % town)
	if m == null:
		quit(1)
		return true
	if town == "train":
		_train(m)
		game.queue_free()
		Engine.remove_meta("no_civilians")   # (the padre and the carpenter are townsfolk)
		_ride("funeral")
		return false
	if town == "funeral":
		_funeral(m)
		print("music test: %s" % ("OK" if failures == 0 else "%d FAILURES" % failures))
		quit(failures)
		return true
	check(m.stream.stream_count == m.roles.size() and m.player.playing, "not playing all its layers")
	for i in m.roles.size():
		var o: AudioStreamOggVorbis = m.stream.get_sync_stream(i)
		check(o != null and o.loop, "layer %d doesn't loop" % i)
	if town == "silencio":
		step = "quiet"
		check(Array(m.roles) == ["always", "unease", "fight"], "Silencio's layers: %s" % [m.roles])
		check(m.level["always"] > 0.99 and m.level["unease"] == 0.0 and m.level["fight"] == 0.0,
			"the quiet town's not snow alone: %s" % m.level)
		check(m.sense() == [false, false], "trouble in a quiet town: %s" % [m.sense()])
		_layers(m)
		game.queue_free()
		_ride("cruz_verde")
		return false
	if town == "cruz_verde":
		_fort(m)
		game.queue_free()
		_ride("san_miguel")
		return false
	if town == "puente":
		step = "night"
		check(Array(m.roles) == ["calm", "unease", "fight"], "Puente de Plata's layers: %s" % [m.roles])
		check(m.level["calm"] > 0.99 and m.level["fight"] == 0.0, "the quiet night isn't the night alone: %s" % m.level)
		check(m.ducked < 0.01, "ducked by a band he's nowhere near")
		var vals: Dictionary = game.meta["music"].get("puente_vals", {})
		check(vals.has("path") and (load(vals["path"]) as AudioStreamOggVorbis).loop, "the band's vals isn't baked to loop")
		game.queue_free()
		_ride("train")
		return false
	step = "town"
	check(Array(m.roles) == ["calm", "fight"], "San Miguel's layers: %s" % [m.roles])
	check(m.level["calm"] > 0.99 and m.level["fight"] == 0.0, "the held town isn't the tension: %s" % m.level)
	game.queue_free()
	_ride("puente")
	return false


## The rules, fed by hand: what each layer heads for, and how long it stays.
func _layers(m: Music) -> void:
	step = "unease"
	var g: String = game.gang_alarm.gangs.keys().filter(func(k): return k != "")[0]
	game.gang_alarm.gangs[g]["alarm"] = game.gang_alarm.UNEASY + 1.0
	check(m.sense()[0] and not m.sense()[1], "a gang on edge isn't uneasy: %s" % [m.sense()])
	game.gang_alarm.gangs[g]["alarm"] = 0.0
	m.decide(0.25, true, false, "play")
	check(m.want["unease"] == 1.0 and m.want["fight"] == 0.0, "unease isn't coming: %s" % m.want)
	m.fade(2.0)
	check(m.level["unease"] > 0.4 and m.level["unease"] < 0.6, "unease came in at the wrong pace: %s" % m.level)
	m.decide(Music.LINGER["unease"] - 1.0, false, false, "play")
	check(m.want["unease"] == 1.0, "unease didn't linger")
	m.decide(2.0, false, false, "play")
	check(m.want["unease"] == 0.0, "unease never went")

	step = "fight"
	var e: Enemy = game.enemies[0]
	e.st = Enemy.St.COMBAT
	check(m.sense()[1], "a man in a fight isn't a fight")
	e.st = Enemy.St.PATROL
	m.decide(0.25, false, true, "play")
	check(m.want["fight"] == 1.0 and m.want["unease"] == 1.0, "the fight didn't bring both: %s" % m.want)
	m.fade(Music.RISE["fight"] + 0.1)
	check(m.level["fight"] == 1.0, "the fight didn't come up: %s" % m.level)
	m.decide(Music.LINGER["fight"] + 0.5, false, false, "play")
	check(m.want["fight"] == 0.0 and m.want["unease"] == 1.0, "the fight should go before the unease: %s" % m.want)

	step = "lost"
	m.decide(0.25, false, false, "lost")
	check(m.want.values().all(func(v): return v == 0.0), "the score plays on over his body: %s" % m.want)
	m.fade(10.0)
	check(m.level.values().all(func(v): return v == 0.0), "it didn't fade: %s" % m.level)
	m.decide(0.25, false, false, "won")
	check(m.want["always"] == 1.0 and m.want["fight"] == 0.0, "a won town isn't the ground alone: %s" % m.want)


func _fort(m: Music) -> void:
	step = "fort"
	check(Array(m.roles) == ["calm", "fight"], "Cruz Verde's layers: %s" % [m.roles])
	check(m.level["calm"] > 0.99 and m.level["fight"] == 0.0, "the sleeping fort isn't the tension alone: %s" % m.level)
	game.last_gunfire = game.clock
	check(m.sense()[1], "a shot fired isn't a fight")
	game.last_gunfire = game.clock - Music.SHOTS_HEARD - 1.0
	check(not m.sense()[1], "an old shot's still a fight")
	m.decide(0.25, false, true, "play")
	m.fade(Music.FALL["calm"] + 0.1)
	check(m.level["calm"] == 0.0 and m.level["fight"] == 1.0, "the shooting didn't bring the battle in: %s" % m.level)
	m.decide(Music.LINGER["fight"] + 0.5, false, false, "play")
	check(m.want["calm"] == 1.0 and m.want["fight"] == 0.0, "the tension isn't back after the fight: %s" % m.want)


func _train(m: Music) -> void:
	step = "train"
	var names := []
	for i in m.pieces.clip_count:
		names.append(String(m.pieces.get_clip_name(i)))
		var o: AudioStreamOggVorbis = m.pieces.get_clip_stream(i)
		check(o.loop == (names[i] in ["hold", "action"]), "%s loops wrong" % names[i])
		var beats_long := o.beat_count * 60.0 / o.bpm
		check(absf(o.get_length() - beats_long) < 0.01 if o.loop else o.get_length() >= beats_long - 0.01,
			"%s isn't its beats long: %.3f s" % [names[i], o.get_length()])
	check(names == ["build", "hold", "call", "action", "won"], "the pieces: %s" % [names])
	check(m.piece == "build" and m.player.playing, "the build isn't playing: %s" % m.piece)
	check(not m.army_in(), "the army's in already, %.1f s in" % t)
	m.step_pieces("play", {"army": true})
	check(m.piece == "call", "the army's in and no call: %s" % m.piece)
	m.step_pieces("won", {"army": true, "won": true})
	check(m.piece == "won", "won, and no win: %s" % m.piece)
	m.piece = "call"
	m.step_pieces("lost", {"army": true})
	check(m.piece == "lost", "dead, and it plays on: %s" % m.piece)


func _funeral(m: Music) -> void:
	step = "funeral"
	var names := []
	for i in m.pieces.clip_count:
		names.append(String(m.pieces.get_clip_name(i)))
	check(names == ["march", "suspense", "brink", "rise", "fight", "won", "buried"], "the pieces: %s" % [names])
	check(m.piece == "march" and m.player.playing, "no march at his funeral: %s" % m.piece)
	var now := m.happenings()
	check(game.coffin.inside and not now["blow"] and not now["burst"] and not now["buried"],
		"something's happened already: %s" % now)
	m.step_pieces("play", {"blow": true})
	check(m.piece == "suspense", "his blow on the lid brought no suspense: %s" % m.piece)
	m.step_pieces("play", {"blow": true})
	check(m.piece == "suspense", "a second blow moved it on: %s" % m.piece)
	m.step_pieces("play", {"blow": true, "burst": true})
	check(m.piece == "rise", "out of the box, and no rise: %s" % m.piece)
	m.step_pieces("won", {"blow": true, "burst": true, "won": true})
	check(m.piece == "won", "won, and no win: %s" % m.piece)
	step = "no nails"
	m.piece = "march"
	m.step_pieces("play", {"blow": true, "burst": true})
	check(m.piece == "rise", "straight out should be straight to the rise: %s" % m.piece)
	step = "buried"
	m.piece = "suspense"
	m.step_pieces("lost", {"blow": true, "buried": true})
	check(m.piece == "buried", "buried, and no tolling: %s" % m.piece)
	step = "shot"
	m.piece = "rise"
	m.step_pieces("lost", {"blow": true, "burst": true})
	check(m.piece == "lost", "shot dead in the fight, and it plays on: %s" % m.piece)
