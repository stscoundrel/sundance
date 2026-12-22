extends SceneTree
## The baked sounds themselves (tools/gen_assets.py sfx):
##   loops  - the wind and the rain go round without a hole in the air: they're
##            imported to loop, not played again each time they've ended.
##   bell   - both strokes of the church bell die away, neither cut dead with a click,
##            and the file ends on silence.
##   guitar - the same for every string in the win, the loss, the sting and the twang.
##   godot --headless --path . --fixed-fps 60 -s tests/test_sounds.gd

const CLICK := 3.0   # times the sound around it: a note cut dead stood out 4 to 150 times, one let ring about 1

var failures := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: " + msg)


func _initialize() -> void:
	for name in ["wind", "rain"]:
		var s: AudioStreamWAV = load("res://assets/sfx/%s.wav" % name)
		check(s.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the %s doesn't loop" % name)
		check(absf(s.loop_end - s.get_length() * s.mix_rate) < 2.0, "the %s turns round at %d of %d samples" % [name, s.loop_end, int(s.get_length() * s.mix_rate)])
	# where each note's samples run out
	_rings("bell", [5.0, 6.4])
	_rings("twang", [2.2])
	_rings("sting", [2.4])
	_rings("win", [3.0, 3.06, 3.12, 3.18])
	_rings("lose", [2.6, 3.0, 3.4])
	print("sounds test: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)


func _rings(name: String, ends: Array) -> void:
	var s := AudioStreamWAV.load_from_file("res://assets/sfx/%s.wav" % name)   # (the bake as it is, not packed for the game)
	var x := PackedFloat32Array()
	for i in s.data.size() / 2:
		x.append(s.data.decode_s16(i * 2) / 32768.0)
	for t in ends:
		var c := click(x, int(round(t * s.mix_rate)))
		check(c < CLICK, "%s clicks at %.2f s, %.1f times the sound around it" % [name, t, c])
	var tail := 0.0
	for i in range(x.size() - 200, x.size()):
		tail = maxf(tail, absf(x[i]))
	check(tail < 0.002, "%s stops while it's still sounding: %.4f" % [name, tail])


## How far the sharpest corner in the wave at `at` stands out from the sound around it.
func click(x: PackedFloat32Array, at: int) -> float:
	var here := 0.0
	var around: Array[float] = []
	for i in range(at - 2200, at + 2200):
		var corner := absf(x[i + 2] - 2.0 * x[i + 1] + x[i])
		if absi(i - at) < 30:
			here = maxf(here, corner)
		elif absi(i - at) > 60:
			around.append(corner)
	around.sort()
	return here / maxf(around[int(around.size() * 0.995)], 0.00001)
