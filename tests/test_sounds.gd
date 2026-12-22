extends SceneTree
## The baked sounds themselves (tools/gen_assets.py sfx):
##   loops  - the wind and the rain go round without a hole in the air: they're
##            imported to loop, not played again each time they've ended.
##   godot --headless --path . --fixed-fps 60 -s tests/test_sounds.gd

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
	print("sounds test: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)
