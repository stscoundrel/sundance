extends SceneTree
## The banner's red band (Hud._banner_box) fits what it tells, on the page as laid out
## (640 across) and on a wider screen's:
##   short - 340 across as it always was, the words inside it.
##   long  - wider for a longer line, never past the page less its margins.
##   wrap  - longer than the page will take: broken over lines, the band as deep as
##           they are, and the status lines pushed down under it.
##   godot --headless --path . --fixed-fps 60 -s tests/test_banner.gd

const SHORT := "The trap's gone! Shoot the rope!"
const LONG := "A whistle from the yard: the music's stopped, and the party's turning out with torches."
const WRAP := "The company's powder is round the river side of their hut, past the bridge. Set it on the middle pier, from the ford. Then get back across to the plunger in the rocks before the guard comes round."

var game: Node
var frame := 0
var failures := 0


func _initialize() -> void:
	Engine.set_meta("fixed_seed", true)
	Engine.set_meta("level", "test_yard")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: %s" % msg)


## The band for `s` on a page `w` across, and that its words fit inside it.
func _fits(s: String, w: float) -> Rect2:
	var hud = game.hud
	hud.page = Vector2(w, 360)
	hud.banner(s)
	var box: Rect2 = hud._banner_box()
	var inner: float = box.size.x - 2.0 * hud.BANNER_PAD
	var size: Vector2 = hud.font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, inner, hud.BANNER_SIZE)
	check(size.x <= inner + 0.5, "%.0f px of words in a band %.0f across (page %d): %s" % [size.x, inner, w, s.left(24)])
	check(box.position.x >= hud.BANNER_MARGIN - 0.5 and box.end.x <= w - hud.BANNER_MARGIN + 0.5,
		"the band runs off the page's margins (page %d): %s" % [w, box])
	check(box.size.y >= size.y - 2.0, "%.0f px of lines in a band %.0f deep" % [size.y, box.size.y])
	return box


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 3:
		return false
	for w in [640.0, 900.0]:
		var s := _fits(SHORT, w)
		check(is_equal_approx(s.size.x, 340.0), "a short line's band is %.0f across, not 340" % s.size.x)
		check(is_equal_approx(s.size.y, 18.0), "a short line's band is %.0f deep, not 18" % s.size.y)
		var l := _fits(LONG, w)
		check(l.size.x > 340.0, "a long line's band no wider than a short one's (page %d)" % w)
		var wr := _fits(WRAP, w)
		check(wr.size.y > 18.0, "a line too long for the page isn't broken (page %d)" % w)
	print("banner test: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
	return true
