class_name LooseGuns
extends RefCounted
## Guns lying in the dirt, and what else falls with a dead man: how each lands, whose it
## is to take up (the stranger's by walking over it, or F for a swap; the gunsmith's,
## once nobody's lying on it), and the cartridges, bandages, sticks and pesos by it.

const BANDAGE_DROP := 0.2     # chance a dead man leaves a bandage he hadn't used
const PESO_DROP := 0.25       # chance a dead man's pockets give up a peso
const STICK_DROP := 0.5       # and the dynamite he hadn't thrown

var game: Node
var loot_rng := RandomNumberGenerator.new()
var peso_rng := RandomNumberGenerator.new()   # (the pesos: a dead man's, the clink of a tossed one)
# Guns lying about: {kind, sprite, at, under (the body it fell with, or null),
# ammo (the cartridges dropped beside it: a Pickup, or null), ammo_kind, claimed_by,
# weapon (how it was left loaded, if known), his (the stranger put it down)}
var loose_guns: Array[Dictionary] = []
var at_feet: Dictionary = {}   # the gun the stranger's standing over, his to take (F)


func _init(g: Node) -> void:
	game = g


## A dead man's gun falls from his hand and lands in the dirt beside him (or a
## living one throws his empty long gun down).
func drop_gun(a: Actor) -> void:
	var drops: Array = a.weapon.d.get("drops", [a.weapon.kind])
	for kind in drops:
		var side := a.facing.orthogonal() * randf_range(-10.0, 10.0) - a.facing * randf_range(2.0, 8.0)
		var g := _place_gun(kind, a.global_position + side + Vector2(0, 2), a.gun_height())
		g["under"] = null if a.alive else a
		if drops.size() == 1:   # loaded as he left it (a pair: some of each fired off, picked up)
			var w := Weapon.new(kind, null)
			w.copy_load(a.weapon)
			g["weapon"] = w


func _place_gun(kind: String, at: Vector2, fall: float, dice: RandomNumberGenerator = null) -> Dictionary:
	var looks: Array = game.meta["guns"][kind]
	var g: Dictionary = looks[dice.randi() % looks.size()] if dice else looks.pick_random()
	var s := Sprite2D.new()
	s.texture = game.tex(g["file"])
	s.centered = false
	s.scale = Vector2.ONE * game.tex_scale
	s.offset = -Vector2(g["anchor"][0], g["anchor"][1])
	s.position = at
	game.world.add_child(s)
	var spr_offset := s.offset
	s.offset = spr_offset + Vector2(0, -fall / game.tex_scale)
	var tw := game.create_tween()
	tw.tween_property(s, "offset", spr_offset, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var gun := {"kind": kind, "sprite": s, "at": at, "under": null, "ammo": null, "ammo_kind": "", "claimed_by": null}
	loose_guns.append(gun)
	return gun


## Cartridges for the stranger's guns, dropped by the dead (or spilled).
## What else he had on him for the stranger to take: now and then the bandage he
## never used, and the stick of dynamite he never threw (most of the time). Its own
## dice, so the fights the tests replay stay as they were.
func _drop_kit(e: Actor) -> void:
	if not e is Enemy:
		return
	if e.bandages > 0 and loot_rng.randf() < BANDAGE_DROP:
		_drop_ammo("bandage", e.global_position + Vector2(loot_rng.randf_range(-8, 8), 6))
	if e.sticks > 0 and e.stick == null and loot_rng.randf() < STICK_DROP:
		_drop_ammo("dynamite", e.global_position + Vector2(loot_rng.randf_range(-8, 8), -2))
	if peso_rng.randf() < PESO_DROP:
		_drop_ammo("peso", e.global_position + Vector2(peso_rng.randf_range(-8, 8), 2))


func _drop_ammo(kind: String, at: Vector2) -> Pickup:
	var p := Pickup.new()
	p.setup(game, at, kind)
	game.world.add_child.call_deferred(p)
	return p


## A gun the gunsmith may have: not lying under a body still waiting on the
## undertaker (once he's buried or dragged off, it's free), and nobody else's.
func gun_free(g: Dictionary, by: Civilian) -> bool:
	var who = g["claimed_by"]
	if who != null and who != by and is_instance_valid(who) and who.alive and who.gun == g:
		return false
	var under = g["under"]
	return under == null or not is_instance_valid(under) or under.has_meta("buried") \
		or under.global_position.distance_to(g["at"]) > 40.0


## The nearest free gun (within `within` of `from`, if given), now claimed by him.
func claim_gun(by: Civilian, from: Vector2, within := INF) -> Dictionary:
	var best: Dictionary = {}
	var best_d := within
	for g in loose_guns:
		var d: float = from.distance_to(g["at"])
		if d < best_d and gun_free(g, by):
			best_d = d
			best = g
	if not best.is_empty():
		best["claimed_by"] = by
	return best


## The stranger walks over a gun for a slot he hasn't filled: it's his. One for a
## slot he has is a swap he has to mean (F): the gun he could take glints, and the
## HUD names it. The cartridges lying by it are his to pick up as usual.
func _pick_up_guns() -> void:
	var g: Dictionary = game.player.gun_at_feet() if game.player.alive and not game.player.down else {}
	if (g.is_empty() or g.get("his", false)) and game.arms and game.player.alive and not game.player.down:
		var o: Dictionary = game.arms.offer(game.player.global_position)   # (a long gun in a saddle, a wagon or a rack: his to take, F,
		if not o.is_empty():                          # before the one he's just put down)
			g = o
	if g != at_feet:
		if not at_feet.is_empty() and is_instance_valid(at_feet["sprite"]):
			at_feet["sprite"].modulate = Color.WHITE
		at_feet = g
	if g.is_empty() or g.has("place"):
		return
	if not Player.SLOT[g["kind"]] in game.player.owned and not g.get("his", false):
		_take_up(g)
		return
	g["sprite"].modulate = Color(1, 1, 1).lerp(Color(1.9, 1.6, 1.0), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008))


## F: the gun at his feet into his hand, and his own in that slot left lying there.
func swap_gun() -> void:
	if at_feet.is_empty() or not game.player.alive or game.player.down:
		return
	if at_feet.has("place"):
		game.arms.hand_over(at_feet)
		at_feet = {}
	elif loose_guns.has(at_feet):
		_take_up(at_feet)


func _take_up(g: Dictionary) -> void:
	var k: String = g["kind"]
	var bandolier := 0
	var ammo = g["ammo"]   # (his cartridges by him: off his belt with the gun)
	if ammo != null and is_instance_valid(ammo) and not ammo.is_queued_for_deletion():
		bandolier = Pickup.AMOUNT[ammo.kind]
		game.player.belt[ammo.kind] = game.player.belt.get(ammo.kind, 0) + bandolier
		ammo.queue_free()
	loose_guns.erase(g)
	g["sprite"].queue_free()
	at_feet = {}
	var says := receive_gun(k, g.get("weapon"), g["at"], "picked up")
	if bandolier > 0:
		says += "  +%d" % bandolier
	game.hud.toast(says)
	game.stats["guns picked up"] = game.stats.get("guns picked up", 0) + 1


## Gun `k` into his hand, loaded as `w` (null: a dead man's, part fired), and his own
## in that slot down in the dirt at `at`, as loaded as it was; the line to toast.
## `how` he came by it; `dice` for which way the old one lies, if not the town's own.
func receive_gun(k: String, w: Weapon, at: Vector2, how: String, dice: RandomNumberGenerator = null) -> String:
	var old: Weapon = game.player.take_up(k, w)
	var nw: Weapon = game.player.weapons[Player.SLOT[k]]
	var says := "%s  %s  [%d]" % [nw.d["name"], how, Player.ORDER.find(Player.SLOT[k]) + 1]
	if old:
		var left := _place_gun(old.kind, at, 6.0, dice)
		var keep := Weapon.new(old.kind, null)
		keep.copy_load(old)
		left["weapon"] = keep
		left["his"] = true
		says = "%s  for the %s" % [nw.d["name"], old.d["name"]]
		game.stats["guns swapped"] = game.stats.get("guns swapped", 0) + 1
	return says


## Picked up: off the ground, and the cartridges lying with it go too.
func take_gun(g: Dictionary) -> void:
	loose_guns.erase(g)
	g["sprite"].queue_free()
	var ammo = g["ammo"]
	if ammo != null and is_instance_valid(ammo):
		ammo.queue_free()
	else:
		g["ammo_kind"] = ""   # the stranger already had those
	game.stats["guns gathered"] = game.stats.get("guns gathered", 0) + 1


## The gunsmith goes down with an armful: it all spills round him, cartridges too.
func spill_guns(c: Civilian) -> void:
	for item in c.carried:
		var at := c.global_position + Vector2.from_angle(randf() * TAU) * randf_range(6.0, 16.0)
		var g := _place_gun(item["kind"], at, 14.0)
		if item["ammo_kind"] != "":
			g["ammo_kind"] = item["ammo_kind"]
			g["ammo"] = _drop_ammo(item["ammo_kind"], at + Vector2(randf_range(-5, 5), 4))
	c.carried.clear()


## A downed man's own gun, back in his hand (if it's still lying by him).
func take_back_gun(e: Enemy) -> void:
	for g in loose_guns:
		if g["under"] == e:
			loose_guns.erase(g)
			g["sprite"].queue_free()
			var ammo = g.get("ammo")
			if ammo != null and is_instance_valid(ammo):
				ammo.queue_free()
			return
