class_name Sound
extends RefCounted
## The town's noises: every shot, clink and cry played where it happens (`sfx`, a take
## of each at random), gunfire carrying right across town and the rest only so far;
## the wind that blows the whole time, and the rain that takes its place. What the gang
## makes of a noise is the game's (`make_noise`); the score is Music's.

const LOUD := ["colt", "coach", "rifle", "sharps", "howdah", "spencer", "musket", "bell", "boom", "firework"]

var game: Node
var _streams := {}
var wind_player: AudioStreamPlayer
var sun_wind: AudioStreamPlayer   # the wind, back as the funeral's rain clears (see Snowfall.clear)


func _init(g: Node) -> void:
	game = g


## Glue and a brick-wall limiter on the master bus: gunfire can be mixed hot and
## stacked shots in a firefight stay punchy instead of clipping.
func _setup_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(bus) > 0:
		return
	var comp := AudioEffectCompressor.new()
	comp.threshold = -14.0
	comp.ratio = 3.0
	comp.attack_us = 2000.0
	comp.release_ms = 180.0
	comp.gain = 3.0
	AudioServer.add_bus_effect(bus, comp)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.3
	AudioServer.add_bus_effect(bus, lim)


## The wind (or the rain), blowing from the first moment to the last.
func _start_wind() -> void:
	var wind := AudioStreamPlayer.new()   # (it and the rain are imported to loop: played again each time they ended, there was a hole in the air at every turn)
	wind.stream = load(game.meta["sfx"]["rain" if game.snowfall and game.snowfall.rain else "wind"])   # (the funeral's rain takes the wind's place)
	wind.volume_db = -12.0
	game.add_child(wind)
	wind.process_mode = Node.PROCESS_MODE_ALWAYS   # (it blows on under the menu)
	wind.play()
	wind_player = wind
	if game.snowfall and game.snowfall.clears:   # (the wind, back under the rain as it clears: see Snowfall)
		sun_wind = AudioStreamPlayer.new()
		sun_wind.stream = load(game.meta["sfx"]["wind"])
		sun_wind.volume_db = -80.0
		game.add_child(sun_wind)
		sun_wind.process_mode = Node.PROCESS_MODE_ALWAYS
		sun_wind.play()


## A sound and its alternative takes (name_2 ... name_5).
func _takes(name: String) -> Array[AudioStream]:
	var takes: Array[AudioStream] = [load(game.meta["sfx"][name])]
	for i in range(2, 6):
		var k := "%s_%d" % [name, i]
		if game.meta["sfx"].has(k):
			takes.append(load(game.meta["sfx"][k]))
	return takes


## `dice`: for a sound the seeded tests never had, its own dice rather than the global ones.
func sfx(name: String, pos: Variant = null, vol := 0.0, pitch_var := 0.06, dice: RandomNumberGenerator = null) -> void:
	if not _streams.has(name):
		_streams[name] = _takes(name)
	var takes: Array = _streams[name]
	var stream: AudioStream = takes[dice.randi() % takes.size()] if dice else takes.pick_random()
	var pitch := 1.0 + (dice.randf_range(-pitch_var, pitch_var) if dice else randf_range(-pitch_var, pitch_var))
	var p: Node
	if pos == null:
		var ap := AudioStreamPlayer.new()
		ap.stream = stream
		ap.volume_db = vol
		ap.pitch_scale = pitch
		p = ap
	else:
		var ap2 := AudioStreamPlayer2D.new()
		ap2.stream = stream
		ap2.volume_db = vol
		ap2.pitch_scale = pitch
		ap2.position = pos
		if name in LOUD:
			# gunfire carries right across town
			ap2.max_distance = 4000.0
			ap2.attenuation = 0.5
		else:
			ap2.max_distance = 1200.0
			ap2.attenuation = 1.2
		p = ap2
	if game.get_tree().paused:
		p.process_mode = Node.PROCESS_MODE_ALWAYS   # (a click on the menu, heard)
	game.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
