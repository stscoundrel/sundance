extends SceneTree
## Long buildings (the fort's walls and gates, the barracks) drawn in strips, each
## sorted by the ground it stands on, so nobody's cut in half by the end of a wall:
##   order    - a man stood close by any of their faces, at either end or the middle,
##              is drawn over the ones he's in front of and under the ones he's behind.
##   whole    - the strips make up the picture, no gap and no overlap, and a square
##              building's still the one sprite.
##   walls    - a bullet hole, a blast's soot and the shutters sit over the strip
##              they're on, and under a man in front of it.
##   godot --headless --path . --fixed-fps 60 -s tests/test_long_sprites.gd

var game: Node
var frame := 0
var failures := 0
var step := ""


func _initialize() -> void:
	for m in ["fixed_seed", "no_hanging", "no_captive", "no_civilians"]:
		Engine.set_meta(m, true)
	Engine.set_meta("level", "cruz_verde")
	seed(5)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: [%s] %s" % [step, msg])


## Where each strip under a man's body (his middle, and `w` px either side) comes in the order.
func _strips_at(spr: Sprite2D, at: Vector2, w: float) -> Array[float]:
	var out: Array[float] = []
	for x in [-w, 0.0, w]:
		var i := LongSprite.strip_at(spr, (at.x + x - spr.position.x) / spr.scale.x)
		out.append(spr.position.y + LongSprite.strips(spr)[i]["y"] * spr.scale.y)
	return out


func _order(rec: Dictionary) -> void:
	step = "order"
	var spr: Sprite2D = rec["sprite"]
	var g: Vector2 = rec["g"]
	var f: Array = game.meta["objects"][rec["type"]]["footprint"]
	var fp := Vector2(f[0], f[1])
	const OFF := 0.4   # tiles: as near as he gets to a wall
	for t in [0.0, 0.1, 0.5, 0.9, 1.0]:
		for at in [Vector2(fp.x * t, fp.y + OFF), Vector2(fp.x + OFF, fp.y * t)]:
			var p := Iso.to_screen(g + at)
			for y in _strips_at(spr, p, 5.0):
				check(p.y > y, "%s: in front of it at %s, he's drawn behind (%.1f, the strip %.1f)" % [rec["type"], at, p.y, y])
		for at in [Vector2(fp.x * t, -OFF), Vector2(-OFF, fp.y * t)]:
			var p := Iso.to_screen(g + at)
			if p.x < Iso.to_screen(g + Vector2(0, fp.y)).x + 5.0 or p.x > Iso.to_screen(g + Vector2(fp.x, 0)).x - 5.0:
				continue   # (past its end on the screen: nothing of it to be behind)
			for y in _strips_at(spr, p, 5.0):
				check(p.y < y, "%s: behind it at %s, he's drawn in front (%.1f, the strip %.1f)" % [rec["type"], at, p.y, y])


func _whole(rec: Dictionary) -> void:
	step = "whole"
	var spr: Sprite2D = rec["sprite"]
	var x := spr.offset.x
	for s in LongSprite.strips(spr):
		check(s["x0"] == x and s["x1"] > x, "%s: a strip from %.0f, the last ended at %.0f" % [rec["type"], s["x0"], x])
		x = s["x1"]
	check(x == spr.offset.x + spr.texture.get_size().x, "%s: the strips stop short of its edge" % rec["type"])
	check(spr.y_sort_enabled and spr.self_modulate.a == 0.0, "%s: drawn whole as well" % rec["type"])


func _walls(rec: Dictionary) -> void:
	step = "walls"
	var spr: Sprite2D = rec["sprite"]
	var g: Vector2 = rec["g"]
	for x in [0.5, 4.0, 7.5]:
		var foot := Iso.to_screen(g + Vector2(x, 1.0))
		check(game.breakables.wall_hole(rec["body"], foot, 20.0, Vector2(-0.447, 0.894)), "no hole %.1f along the wall" % x)
		var i := LongSprite.strip_at(spr, (foot.x - spr.position.x) / spr.scale.x)
		var h: Holes = spr.get_node_or_null("Holes%d" % i)
		check(h != null, "no holes kept on strip %d" % i)
		if h:
			var shown: Vector2 = h.global_transform * h.pts[h.pts.size() - 1]
			check(shown.distance_to(foot - Vector2(0, 14.0)) < 0.1, "a hole at %s shows at %s" % [foot - Vector2(0, 14.0), shown])
			check(h.global_position.y > _strips_at(spr, foot, 0.0)[0] and h.global_position.y < foot.y, "the hole's under the wall, or over a man in front")
	game._wound_walls(Iso.to_screen(g + Vector2(4.0, 1.6)), Dynamite.R)
	var w: Wounds = spr.get_node_or_null("Wounds")
	check(w != null and w.marks.size() == LongSprite.strips(spr).size(), "the soot isn't on every strip")
	if w:
		var origin: Vector2 = w.marks[0].global_position
		for m in w.marks:
			check(m.global_position.distance_to(spr.position) < 0.1, "the soot's shifted on a strip (%s, %s)" % [m.global_position, origin])


func _shutters() -> void:
	step = "shutters"
	var n := 0
	for sh in game.shutters:
		var spr: Sprite2D = sh.get_parent()
		if not spr.has_meta("strips"):
			continue
		n += 1
		var x: float = sh.offset.x + sh.texture.get_size().x / sh.hframes * 0.5
		var y: float = LongSprite.strips(spr)[LongSprite.strip_at(spr, x)]["y"]
		check(sh.position.y > y, "the barracks' shutter's behind its wall")
		check(sh.global_position.y < sh.at.y, "the barracks' shutter's over a man at the window")
	check(n > 0, "no shutters on the barracks")


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 3:
		return false
	var kinds := {}
	for rec in game.placed:
		if rec["sprite"].has_meta("strips") and not kinds.has(rec["type"]):
			kinds[rec["type"]] = rec
			_order(rec)
			_whole(rec)
	step = "kinds"
	for k in ["wall_x8", "wall_x4", "wall_y8", "wall_y4", "gate_x", "gate_y", "barracks", "casa_grande"]:
		check(kinds.has(k), "%s isn't drawn in strips" % k)
	for rec in game.placed:
		if rec["type"] in ["chapel", "cantina", "adobe_a", "bastion"]:
			check(rec["sprite"].self_modulate.a == 1.0 and not rec["sprite"].has_meta("strips"), "%s is cut, and needn't be" % rec["type"])
	_walls(kinds["wall_x8"])
	_shutters()
	print("long sprites test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true
