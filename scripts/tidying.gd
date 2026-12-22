class_name Tidying
extends RefCounted
## The town putting itself right after a fight: what's broken and who's seeing to it
## (the carpenter, the saloon keeper his own tables, the washing its owner), the messes
## for the sweepers, the damage for the mayor to tut over, hens to be shooed home. It
## hands out the jobs, each to one pair of hands, and does what's done when the work is;
## the working itself is the townsfolk's (see Civilian).

const WOOD := ["crate", "barrel", "coffin", "trough", "wagon", "covered_wagon", "chair", "table", "coop", "hencrate", "sign",
	"crate_stack", "upturned_n", "upturned_s", "upturned_e", "upturned_w"]
const KEEPS := 160.0   # px round the saloon keeper's door: his tables and chairs, not the carpenter's
const SWEEP_R := 26.0  # px a sweeper's broom clears at a go
const STRAY := 80.0    # px from the nearest coop: a hen this far off wants shooing home

var game: Node
var scars: Array[Dictionary] = []   # damage for the mayor to tut over: {at, seen, prop}
var sweeping := {}     # sweeper -> the spot he's sweeping


func _init(g: Node) -> void:
	game = g


## Something broken for this man to put right, now his: the saloon keeper's own
## tables and chairs for him; anything wooden for the carpenter, the ones the mayor
## has tutted over first (like the undertaker and the padre's blessed), then the
## nearest.
func repair_job(by: Civilian) -> Dictionary:
	var keepers: Array = game.civilians.filter(func(c): return c.keeper and c.alive)
	var best: Dictionary = {}
	var best_d := INF
	for item in game.breakables.props + game.breakables.fragile:
		if item["state"] == 0 or not item["kind"] in WOOD:
			continue
		var f = item.get("fixer")
		if f != null and f != by and is_instance_valid(f) and f.alive and not f.gone():
			continue
		var at: Vector2 = item["at"] if item.has("at") else game.breakables.prop_centre(item)
		var his: bool = keepers.any(func(k): return k.home.distance_to(at) < KEEPS) and item["kind"] in ["table", "chair"]
		if by.keeper != his or (by.keeper and by.home.distance_to(at) >= KEEPS):
			continue
		var d := by.global_position.distance_to(at)
		if not by.keeper and scars.any(func(s): return s["prop"] == item and s["seen"]):
			d -= 100000.0   # on the mayor's list
		if d < best_d:
			best_d = d
			best = item
	if not best.is_empty():
		best["fixer"] = by
	return best


func job_at(item: Dictionary) -> Vector2:
	return item["at"] if item.has("at") else game.breakables.prop_centre(item)


## Somebody standing where it'll be put back: wait.
func in_the_way(item: Dictionary, by: Civilian) -> bool:
	if not item.has("hp"):
		return false   # nothing anyone could be stuck in
	var at := job_at(item)
	var all: Array = [game.player]
	all.append_array(game.enemies)
	all.append_array(game.civilians)
	return all.any(func(a): return a != by and a.alive and a.visible and a.global_position.distance_to(at) < 18.0)


## Good as new: its old look back, and (a wreck) solid again, cover again.
func repair(item: Dictionary) -> void:
	var was: int = item["state"]
	var spr: Sprite2D = item["sprite"]
	spr.texture = item["look0"][0]
	spr.offset = item["look0"][1]
	spr.z_index = 0
	if item.has("frame0"):   # (a sign rehung, the washing pegged out again)
		spr.frame = item["frame0"]
		item["hits"] = 0
	item["state"] = 0
	item["fixer"] = null
	if item.has("hp"):
		item["hp"] = game.breakables.PROP_HP[item["kind"]]
		if was >= 2:
			_rebuild(item)
	elif item["body"] == null:
		game.breakables._fragile_body(item, game.breakables.FRAGILE_R[item["kind"]])
	scars = scars.filter(func(s): return s["prop"] != item)
	game.stats["repaired"] = game.stats.get("repaired", 0) + 1


func _rebuild(prop: Dictionary) -> void:
	var m: Dictionary = game.meta["objects"][prop["kind"]]
	var g: Vector2 = prop["g"]
	var body := StaticBody2D.new()
	body.collision_layer = Iso.LAYER_COVER
	body.collision_mask = 0
	prop["cells"] = []
	for r in m["colliders"]:
		var poly := CollisionPolygon2D.new()
		poly.polygon = Iso.rect_poly(g.x + r[0], g.y + r[1], g.x + r[2], g.y + r[3])
		body.add_child(poly)
		prop["cells"].append_array(game._block_cells(g.x + r[0], g.y + r[1], g.x + r[2], g.y + r[3], 0.22))
	for p in prop["covers"]:
		var c: Vector2i = game._cell(p)
		if not game.astar.is_point_solid(c) and not p in game.cover_points:
			game.cover_points.append(p)
	body.set_meta("prop", prop)
	game.statics.add_child(body)
	prop["body"] = body


## Washing down in the dirt, or shot through: the nearest no one else is seeing to.
func laundry_job(by: Civilian) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for item in game.breakables.laundry:
		if item["state"] == 0:
			continue
		var f = item.get("fixer")
		if f != null and f != by and is_instance_valid(f) and f.alive and not f.gone():
			continue
		var d := by.global_position.distance_to(item["at"])
		if d < best_d:
			best_d = d
			best = item
	if not best.is_empty():
		best["fixer"] = by
	return best


## The nearest mess for a sweeper (blood, glass, scorch, spilt water), not under a
## body still lying there and not where the other sweeper's at; or INF.
func dirt_job(by: Civilian) -> Vector2:
	var lying: Array = []
	var all: Array = []
	all.append_array(game.enemies)
	all.append_array(game.civilians)
	for a in all:
		if not a.alive and not a.has_meta("buried") and a.visible:
			lying.append(a.global_position)
	var others: Array = []
	for s in sweeping:
		if s != by and is_instance_valid(s) and s.alive:
			others.append(sweeping[s])
	var best := Vector2.INF
	var best_d := INF
	var spots: Array = game.decals.splats.map(func(s): return s[0])
	for c in game.decals.get_children():
		if not _pool_waits(c):
			spots.append(c.position)
	for p in spots:
		var d: float = by.global_position.distance_to(p)
		if d >= best_d:
			continue
		if lying.any(func(b): return b.distance_to(p) < 24.0) or others.any(func(o): return o.distance_to(p) < 60.0):
			continue
		best_d = d
		best = p
	if best != Vector2.INF:
		sweeping[by] = best
	return best


## A bandit's blood pool, its man not yet in the ground: lying by it still, or being
## hauled off. The sweepers leave it till the undertaker's done with him.
func _pool_waits(c: Node) -> bool:
	for pl in game.blood_pools:
		if pl["sprite"] == c:
			if not is_instance_valid(pl["body"]):
				return false   # (he got up, and ran off the map)
			var body: Enemy = pl["body"]
			return not body.alive and not body.has_meta("buried") and body.visible
	return false


## Swept into the dirt: every mark within a broom's reach, and the blood trail too.
func sweep_at(at: Vector2, by: Civilian) -> void:
	var n: int = game.decals.splats.size()
	game.decals.splats = game.decals.splats.filter(func(s): return s[0].distance_to(at) > SWEEP_R)
	for c in game.decals.get_children():
		if c.position.distance_to(at) < SWEEP_R and not _pool_waits(c):
			c.queue_free()
			n += 1
	game.trails = game.trails.filter(func(d): return d["at"].distance_to(at) > SWEEP_R)
	game.decals.queue_redraw()
	sweeping.erase(by)
	game.stats["swept"] = game.stats.get("swept", 0) + n - game.decals.splats.size()


## A hen astray (well away from any coop), for a hen woman to shoo home; now hers.
func stray_hen(by: Civilian) -> Chicken:
	var best: Chicken = null
	var best_d := INF
	for h: Chicken in game.breakables.hens:
		if h.herder != null and h.herder != by and is_instance_valid(h.herder) and h.herder.alive and not h.herder.gone():
			continue
		var coop := coop_for(h.position)
		if coop.is_empty() or h.position.distance_to(coop["at"]) < STRAY:
			continue
		var d := by.global_position.distance_to(h.position)
		if d < best_d:
			best_d = d
			best = h
	if best:
		best.herder = by
	return best


## The coop a hen there belongs back in: the nearest one standing, or any.
func coop_for(at: Vector2) -> Dictionary:
	var best: Dictionary = {}
	for item in game.breakables.fragile:
		if item["kind"] != "coop":
			continue
		if best.is_empty() or (item["state"] == 0 and best["state"] != 0) \
				or (item["state"] == best["state"] and at.distance_to(item["at"]) < at.distance_to(best["at"])):
			best = item
	return best


## Shooed all the way home: in through the hatch, or (no room, or the coop's in
## pieces) she pecks about outside it.
func hen_home(h: Chicken, coop: Dictionary) -> void:
	h.herder = null
	if coop["state"] == 0 and coop["hens"] < game.breakables.HENS_IN["coop"]:
		coop["hens"] += 1
		game.breakables.hens.erase(h)
		h.queue_free()
		game.stats["hens cooped"] = game.stats.get("hens cooped", 0) + 1
	else:
		h.home = coop["at"]   # she pecks about it from now on
		game.stats["hens home"] = game.stats.get("hens home", 0) + 1


## Fresh damage (or worse damage to a wreck he's already seen) for the mayor.
func _scar(at: Vector2, prop: Dictionary) -> void:
	for s in scars:
		if not prop.is_empty() and s["prop"] == prop:
			s["seen"] = false
			return
	scars.append({"at": at, "seen": false, "prop": prop})


## The nearest damage the mayor hasn't looked at yet, now looked at; or none.
func scar_to_survey(from: Vector2) -> Dictionary:
	var best: Dictionary = {}
	for s in scars:
		if not s["seen"] and (best.is_empty() or from.distance_to(s["at"]) < from.distance_to(best["at"])):
			best = s
	if not best.is_empty():
		best["seen"] = true
	return best
