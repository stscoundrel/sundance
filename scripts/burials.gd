class_name Burials
extends RefCounted
## The dead and the ground they go in: whose body is whose to see to (the padre's to
## bless, the undertaker's to measure and haul, or the stranger's to drag out of sight),
## the plots on boot hill, the graves dug and filled, and which of them still wants
## somebody weeping over it.

const GRAVES := ["cross", "headstone", "headstone_b", "mound"]

var game: Node
var graves := PackedVector2Array()
var to_mourn: Array[Dictionary] = []
var old_graves := PackedVector2Array()   # the long dead, for the families to go round
var open_graves: Array[Dictionary] = []  # graves being dug, each with its coffin waiting


func _init(g: Node) -> void:
	game = g


## The dead bandit an undertaker sees to next, now claimed by him: the nearest one
## the padre has blessed, or else the nearest he isn't about to bless, or else any.
func claim_body(by: Civilian) -> Enemy:
	var best: Enemy = null
	var best_score := INF
	if game.level.get("boothills", []).is_empty():
		return null   # (a town with no boot hill: nowhere to take them)
	for e: Enemy in game.enemies:
		if e.alive or e.downed or e.dying() or e.has_meta("buried") or _held(e, "claimed_by") or e.has_meta("dragged"):
			continue
		var score := by.global_position.distance_to(e.global_position)
		if not e.has_meta("blessed"):
			score += 2.0e6 if _held(e, "blessing_by") else 1.0e6   # anywhere in town, the blessed come first
		if score < best_score:
			best_score = score
			best = e
	if best:
		best.set_meta("claimed_by", by)
	return best


## The nearest of the dead the padre hasn't blessed yet, townsfolk or bandit.
func blessing_for(by: Civilian) -> Actor:
	var dead: Array[Actor] = []
	dead.append_array(game.enemies)
	dead.append_array(game.civilians)
	var best: Actor = null
	var best_d := INF
	for a in dead:
		if a.alive or (a is Enemy and a.downed) or a.dying() or a.has_meta("buried") or a.has_meta("blessed") \
				or _held(a, "blessing_by") or in_hand(a):
			continue
		var d := by.global_position.distance_to(a.global_position)
		if d < best_d:
			best_d = d
			best = a
	if best:
		best.set_meta("blessing_by", by)
	return best


## Someone (still about, still on it) has this body.
func _held(a: Actor, key: String) -> bool:
	if not a.has_meta(key):
		return false
	var who: Civilian = a.get_meta(key)
	return who != null and who.alive and who.body == a


## The undertaker already has his tape on him, or has him in tow.
## A dead man within reach for the stranger to haul off (not one being buried).
func body_to_drag(from: Vector2, reach: float) -> Enemy:
	var best: Enemy = null
	var best_d := reach
	for e: Enemy in game.enemies:
		if e.alive or e.downed or e.dying() or e.has_meta("buried") or in_hand(e):
			continue
		var d := e.global_position.distance_to(from)
		if d < best_d:
			best_d = d
			best = e
	return best


func in_hand(a: Actor) -> bool:
	if not a.has_meta("claimed_by"):
		return false
	var who: Civilian = a.get_meta("claimed_by")
	return who != null and who.alive and who.body == a and who.st in [Civilian.St.MEASURE, Civilian.St.DRAG]


## A free plot on boot hill, a little apart from the other new graves.
func grave_spot() -> Vector2:
	var r: Array = game.level["boothills"][0]
	var p := Vector2.ZERO
	for i in 30:
		p = Iso.to_screen(Vector2(randf_range(r[0] + 1.0, r[2] - 1.0), randf_range(r[1] + 1.0, r[3] - 1.0)))
		if not game.is_free(p):
			continue
		var apart := true
		for g in graves:
			apart = apart and g.distance_to(p) > 16.0
		if apart:
			break
	graves.append(p)
	return p


## Into the ground: the body's gone (no longer anything for the bandits to find)
## and a fresh cross marks the spot.
func bury(body: Actor, at: Vector2) -> void:
	body.visible = false
	body.set_meta("buried", true)
	body.remove_meta("claimed_by")
	game.stats["burials"] = game.stats.get("burials", 0) + 1
	fresh_grave(at)


func _on_boot_hill(g: Vector2) -> bool:
	for r in game.level.get("boothills", []):
		if g.x >= r[0] and g.x <= r[2] and g.y >= r[1] and g.y <= r[3]:
			return true
	return false


## The grave digger's done: the pit filled in over the coffin, and a fresh grave.
func fill_grave(gr: Dictionary) -> void:
	gr["done"] = true
	gr["sprite"].visible = false
	game.stats["graves dug"] = game.stats.get("graves dug", 0) + 1
	fresh_grave(gr["at"])


## The coffin let down into the hole: the pit now shows its lid.
func lower_coffin(gr: Dictionary) -> void:
	gr["in"] = true
	var m: Dictionary = game.meta["objects"]["open_grave_in"]
	var spr: Sprite2D = gr["sprite"]
	spr.texture = game.tex(m["file"])
	spr.offset = ((Iso.to_screen(gr["g"]) - spr.position) / game.tex_scale - Vector2(m["anchor"][0], m["anchor"][1])).round()


## A heap of fresh earth with the cross at its head, unlike the old graves, and one
## for the mourners to come to.
func fresh_grave(at: Vector2) -> void:
	var g := Iso.to_grid(at)
	var mf: Array = game.meta["objects"]["mound"]["footprint"]
	game._place_object("mound", g - Vector2(mf[0], mf[1]) * 0.5)
	var cf: Array = game.meta["objects"]["cross"]["footprint"]
	game._place_object("cross", g - Vector2(mf[0] * 0.5 + cf[0] * 0.6, cf[1] * 0.5))
	to_mourn.append({"at": at, "mourners": 0, "done": false})


## The oldest fresh grave nobody has wept over yet, with room for one more at it
## (two at most), now hers to go to; or none.
func grave_to_mourn() -> Dictionary:
	for g in to_mourn:
		if not g["done"] and g["mourners"] < 2:
			g["mourners"] += 1
			return g
	return {}
