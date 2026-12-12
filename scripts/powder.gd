class_name Powder
extends Strongbox
## Puente de Plata's charge (the map's "bridge": "powder"): a crate of the company's
## own dynamite, stacked by the powder hut's door at their bridgehead for the morning's
## blasting up at the mine. The stranger takes it up as he'd take Silencio's gold (E,
## a second bent to it), in both arms, slow, no gun, and lets it fall to draw; and he
## sets it at the middle pier from the ford, in the water under the deck: E held there
## a few seconds, wedging it against the stones and hooking up the wire the miners
## ran to it. Lying anywhere, set or not, it's dynamite like any other: a round into
## it, or a blast close by, and it burns a few seconds and goes up. At the pier that
## brings the bridge down as surely as the plunger; anywhere else the job goes up
## with it. In his arms a round finds him first.

const SET_T := 3.0          # s at the pier, E held, setting it and hooking up the wire
const PIER_REACH := 22.0    # px from his feet to the pier's foot: near enough to set it
const HIT_R := 7.0          # px: a round this near the crate's middle is into it

var bridge: Node            # (Bridge)
var pier := Vector2.ZERO    # where it's set, at the middle pier's foot
var set_t := 0.0            # E held at the pier so far
var placed := false         # set at the pier, wired
var lit := false            # burning: nothing stops it now
var body: StaticBody2D      # what a round hits


func setup_powder(g: Node, b: Node, at: Vector2, pier_at: Vector2) -> void:
	game = g
	bridge = b
	var m: Dictionary = g.meta["objects"]["dyn_crate"]
	var fp := Vector2(m["footprint"][0], m["footprint"][1])
	home = Iso.to_screen(at + fp * 0.5)
	pier = pier_at
	horse = Vector2.INF   # (no riding off with this one)
	global_position = home
	sprite = Sprite2D.new()
	sprite.texture = g.tex(m["file"])
	sprite.centered = false
	sprite.scale = Vector2.ONE * g.tex_scale
	sprite.offset = ((Iso.to_screen(at) - home) / g.tex_scale - Vector2(m["anchor"][0], m["anchor"][1])).round()
	add_child(sprite)
	body = StaticBody2D.new()
	body.collision_layer = Iso.LAYER_FRAGILE
	body.collision_mask = 0
	body.top_level = true
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = HIT_R
	cs.shape = c
	body.add_child(cs)
	body.set_meta("powder", self)
	add_child(body)
	body.global_position = global_position


## (The Bridge points the way, not the crate.)
func marks() -> Array:
	return []


func status() -> Array:
	return []


func line() -> String:
	return ""


func can_take(p: Vector2) -> bool:
	return not placed and not lit and super.can_take(p)


func take(a: Actor) -> void:
	super.take(a)
	set_t = 0.0
	body.set_deferred("collision_layer", 0)   # (in his arms: a round finds him first)


func put_down(at: Vector2) -> void:
	super.put_down(at)
	set_t = 0.0
	body.set_deferred("collision_layer", Iso.LAYER_FRAGILE)
	body.global_position = global_position


## In the ford by the middle pier, the crate in his arms.
func can_set(p: Vector2) -> bool:
	return holder != null and not placed and p.distance_to(pier) < PIER_REACH and game.river != null and game.river.wading(p)


## E held at the pier: true once it's wedged in and wired.
func setting(delta: float) -> bool:
	if set_t == 0.0:
		game.sfx("wood_hit", global_position, -16.0, 0.1, rng)
	set_t += delta
	if set_t < SET_T:
		return false
	set_t = 0.0
	var by := holder
	holder = null
	placed = true
	global_position = pier
	sprite.visible = true
	body.set_deferred("collision_layer", Iso.LAYER_FRAGILE)
	body.global_position = global_position
	game.sfx("cock", global_position, -8.0, 0.02, rng)   # (the wire made fast on its terminal)
	game.stats["powder set"] = game.clock
	bridge.powder_set(by)
	return true


## A round into it, or a blast close by: it catches, and burns down to the bang.
func shot(by: Actor, delay := -1.0) -> void:
	if lit or holder != null:
		return
	lit = true
	game.stats["powder shot"] = game.clock
	game.sfx("wood_hit", global_position, -6.0, 0.15, rng)
	var c := Charge.new()
	game.world.add_child(c)
	c.setup(game, {"kind": "dyn_crate", "g": Iso.to_grid(global_position), "fp": Vector2.ZERO, "powder": self}, by, delay)
	game.charges.append(c)
	for cv in game.civilians:
		if cv.alive and cv.global_position.distance_to(global_position) < c.r + 60.0:
			cv.alarm(global_position, true)


## Burned down (Charge, through game.detonate).
func went_up(by: Actor) -> void:
	sprite.visible = false
	body.set_deferred("collision_layer", 0)
	away = true   # (gone: nothing to take up, set or count)
	bridge.powder_up(global_position, by, placed)


func _physics_process(_delta: float) -> void:
	if away or placed:
		return
	if holder:
		var gone: bool = not is_instance_valid(holder) or not holder.alive
		if not gone and holder is Player:
			gone = holder.down or holder.box != self
		if gone:
			if is_instance_valid(holder) and holder.alive and holder.box == self:
				holder.set_box_down()
			if holder != null:
				put_down(holder.global_position if is_instance_valid(holder) else global_position)
		else:
			global_position = holder.global_position
			body.global_position = global_position
