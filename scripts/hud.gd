class_name Hud
extends Control
## Portrait and health, the gun's state (Colt cylinder, coach gun barrels, Yellow Boy
## tube), bandit count, crosshair, title card, the eyes close-up and end messages.

const BRASS := Color(0.84, 0.68, 0.3)
const BRASS_DARK := Color(0.45, 0.34, 0.14)
const SHELL := Color(0.72, 0.16, 0.12)
const LEAD := Color(0.66, 0.67, 0.7)
const LEAD_LIT := Color(0.9, 0.9, 0.92)
const INK := Color(0.93, 0.86, 0.7)
const PANEL := Color(0.08, 0.05, 0.04, 0.78)

const BANNER_SIZE := 10
const BANNER_PAD := 12.0      # px of the band's red either side of its words
const BANNER_MARGIN := 40.0   # px of the page kept clear either side of the band
const PAGE := Vector2(640, 360)   # the page it was laid out on; a bigger screen's spare room goes round it

var game: Node
var page := PAGE   # the screen in HUD pixels (game.fit_view): the page, or more
var font: Font
var small: Font
var title_alpha := 1.0
var title_fading := false
var eyes_on := false
var eyes_t := 0.0
var message := ""
var sub := ""
var hint := ""   # the end screen's way on (Enter: the next town...)
var why := PackedStringArray()   # how he died and a tip, under the title (game.endings.why_dead)
var hint_line := ""   # a first-time hint (game.firsts), low in the middle for a few seconds
var hint_t := 0.0
const HINT_FOR := 6.0
var msg_t := 0.0
var banner_text := ""
var banner_t := 0.0
var toast_text := ""
var toast_t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Rockwell", "American Typewriter", "Georgia", "Serif"])
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.hinting = TextServer.HINTING_NONE
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO   # (or each letter's width is rounded, and the words run together)
	font = sf
	small = ThemeDB.fallback_font


func hide_title() -> void:
	title_fading = true


func show_eyes() -> void:
	eyes_on = true
	eyes_t = 0.0


func hide_eyes() -> void:
	eyes_on = false


## A warning under the bandit count for a few seconds (the saloon empties).
func banner(t: String) -> void:
	banner_text = t
	banner_t = 4.0


## A line above the gun panel for a moment ("picked up").
func toast(t: String) -> void:
	toast_text = t
	toast_t = 3.0


func show_message(m: String, s: String, h := "", w := PackedStringArray()) -> void:
	message = m
	sub = s
	hint = h
	why = w
	msg_t = 0.0


## Alt+Enter (or F11, Cmd+Ctrl+F) goes full screen or back, from anywhere, paused or
## not: heard here first, so the Enter in it never rides in, restarts or picks a town.
func _input(event: InputEvent) -> void:
	if Screen.is_toggle(event):
		Screen.toggle()
		get_viewport().set_input_as_handled()


## While Esc's menu is up the game is paused and hears nothing: its keys come here
## (this layer runs on) and go back to it.
func _unhandled_input(event: InputEvent) -> void:
	if game.front.menu.is_empty():
		return
	game.front.menu_input(event)
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var real: float = delta / max(Engine.time_scale, 0.01)
	if title_fading:
		title_alpha = max(0.0, title_alpha - real * 1.5)
	if eyes_on:
		eyes_t += real
	if message != "":
		msg_t += real
	toast_t = maxf(0.0, toast_t - real)
	_next_hint(real)
	banner_t = maxf(0.0, banner_t - real)
	_keep_stills()
	if game.state == "credits":
		game.endings.credits.step(real)
	queue_redraw()


## The red band the banner's told on: 340 across as it always was, wider for a longer
## line, and past the page's width less a margin either side, the line broken over two
## (or more) and the band as deep as they are, so no word ever runs off its ends.
func _banner_box() -> Rect2:
	var most := page.x - 2.0 * BANNER_MARGIN
	var w := clampf(font.get_string_size(banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, BANNER_SIZE).x + 2.0 * BANNER_PAD, 340.0, most)
	var lines := font.get_multiline_string_size(banner_text, HORIZONTAL_ALIGNMENT_CENTER, w - 2.0 * BANNER_PAD, BANNER_SIZE)
	var extra := maxf(0.0, lines.y - font.get_height(BANNER_SIZE))   # (each line past the first)
	return Rect2(page.x / 2 - w / 2, 24, w, 18 + extra)


func _text(pos: Vector2, s: String, sz: int, c: Color, f: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var fnt := f if f else small
	draw_string(fnt, pos + Vector2(1, 1), s, align, width, sz, Color(0, 0, 0, c.a * 0.8))
	draw_string(fnt, pos, s, align, width, sz, c)


func _draw() -> void:
	var p: Player = game.player
	if p == null:
		return
	if game.state == "credits":
		_draw_credits(game.endings.credits)
		return
	if game.coffin and game.coffin.inside:
		_draw_coffin()
	if title_alpha < 1.0:
		_draw_enemy_marks()
		_draw_his_line()
		_draw_status(p)
		_draw_weapon(p)
		_draw_crosshair(p)
	if game.verdict_t > 0.0:
		_draw_verdict()
	if eyes_on:
		_draw_eyes()
	if message != "":
		_draw_message()
	if title_alpha > 0.0:
		_draw_title()
	if game.state == "riding":
		_draw_riding()
	elif game.state == "loadout":
		_draw_loadout(p)
	elif game.state == "brief":
		_draw_brief()
	elif game.state == "levels":
		_draw_levels()
	if not game.front.menu.is_empty():
		if game.front.keys_open:
			_draw_keys()
		else:
			_draw_menu()


## A line said, in a bubble over a head (screen space), fading out at the end.
func _bubble(head: Vector2, text: String, t: float) -> void:
	var y := head.y
	var a: float = clamp(t * 2.0, 0.0, 1.0)
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var r := Rect2(head.x - sz.x / 2 - 4, y - 22, sz.x + 8, 14)
	draw_rect(r, Color(0.95, 0.9, 0.78, 0.9 * a))
	draw_rect(r, Color(0.2, 0.12, 0.08, a), false, 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(head.x - 3, y - 8), Vector2(head.x + 3, y - 8), Vector2(head.x, y - 4)]), Color(0.95, 0.9, 0.78, 0.9 * a))
	draw_string(font, Vector2(r.position.x + 4, y - 11), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.25, 0.08, 0.05, a))


## The stranger's own line, when he has one: over his head like anyone's.
func _draw_his_line() -> void:
	var p: Player = game.player
	if p == null or p.shout_t <= 0.0 or not p.alive:
		return
	var to_local := get_global_transform_with_canvas().affine_inverse()
	_bubble(to_local * (p.get_global_transform_with_canvas() * Vector2(0, -16 if p.down else -40)), p.shout, p.shout_t)


## "!" / "?" markers, suspicion bars and shouted lines above the bandits' (and
## townsfolk's) heads, drawn here in screen space so the text stays crisp.
func _draw_enemy_marks() -> void:
	var to_local := get_global_transform_with_canvas().affine_inverse()
	var people: Array = []
	people.append_array(game.enemies)
	people.append_array(game.civilians)
	for e in people:
		var down: bool = e is Enemy and e.downed
		var cut_off: bool = e is Civilian and e.last_words and e.shout_t > 0.0
		if not (e.alive or down or cut_off) or (e is Civilian and e.gone()):
			continue
		var head: Vector2 = to_local * (e.get_global_transform_with_canvas() * Vector2(0, -16 if down else -40))
		if head.x < -50 or head.x > page.x + 50 or head.y < -20 or head.y > page.y + 20:
			continue
		var y := head.y
		if e.shout_t > 0.0:   # (a voice carries in the dark, seen or not)
			_bubble(head, e.shout, e.shout_t)
			y -= 16
		if e.dark_seen < 1.5:
			continue   # after dark, a shape or nothing to the stranger: nothing over his head
		if e is Civilian:
			if e.st == Civilian.St.SNITCH and e.told_t <= 0.0:
				_text(Vector2(head.x - 3, y - 6), "!", 14, Color(0.95, 0.95, 0.85), font)   # off to tell them
			continue
		if e == game.player.knife_cand:
			_draw_knife_mark(Vector2(head.x, y - 4), game.player.knife_silent)
			y -= 12
		if not e.revealed:
			continue   # passing as townsfolk: nothing gives him away
		if e.marker_t > 0.0 and e.marker != "":
			var talk: bool = e.marker == "..."   # (a word with a mate at a party: nothing to do with him)
			if not talk:
				game.firsts.once("wary" if e.marker == "?" else "seen")   # (the first he sees over a man's head)
			var c := Color(0.9, 0.86, 0.78, 0.8) if talk else (Color(1, 0.85, 0.3) if e.marker == "?" else Color(1, 0.25, 0.15))
			_text(Vector2(head.x - 3, y - 6), e.marker, 14, c, font)
		elif e.suspicion > 0.02 and e.st != Enemy.St.COMBAT:
			draw_rect(Rect2(head.x - 8, y - 6, 16, 3), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(head.x - 8, y - 6, 16 * e.suspicion, 3), Color(1, 0.8, 0.3))


## Over the man the knife would go for: a pale blade for a quiet takedown, a red
## one for a rush (he'll shoot if he can).
func _draw_knife_mark(at: Vector2, quiet: bool) -> void:
	var c := Color(0.93, 0.9, 0.82) if quiet else Color(1, 0.3, 0.2)
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 160.0)
	c.a = pulse
	draw_colored_polygon(PackedVector2Array([at + Vector2(-5, 3), at + Vector2(5, -7), at + Vector2(6, -6), at + Vector2(-3, 4)]), c)
	draw_line(at + Vector2(-6, 1), at + Vector2(-2, 5), Color(0.45, 0.3, 0.18, pulse), 2.0)   # guard and grip


func _draw_status(p: Player) -> void:
	draw_set_transform(Vector2(0, page.y - PAGE.y))   # (kept to the bottom-left corner)
	draw_rect(Rect2(6, 310, 44, 44), PANEL)
	var face: String = game.meta["ui"].get("portraits", {}).get(game.level_entry.get("id", ""), game.meta["ui"]["portrait"])   # dressed as he is here
	draw_texture_rect(game.tex(face), Rect2(8, 312, 40, 40), false)
	draw_rect(Rect2(6, 310, 44, 44), Color(0.5, 0.36, 0.2), false, 1.0)
	for i in p.max_hp:
		var r := Rect2(54 + i * 7, 344, 5, 8)
		draw_rect(r, Color(0.1, 0.06, 0.05, 0.85))
		if i < p.hp:
			draw_rect(r.grow(-1), Color(0.75, 0.12, 0.08))
	# bandages: a white roll each, after the bars
	var bx := 54 + p.max_hp * 7 + 5
	for i in p.bandages:
		draw_rect(Rect2(bx + i * 9, 345, 7, 6), Color(0.92, 0.9, 0.84))
		draw_line(Vector2(bx + i * 9 + 2, 345), Vector2(bx + i * 9 + 2, 351), Color(0.7, 0.66, 0.6), 1.0)
	# and a red stick for each of dynamite he carries (G)
	var sx := bx + p.bandages * 9 + (4 if p.bandages > 0 else 0)
	for i in p.sticks:
		draw_rect(Rect2(sx + i * 6, 343, 4, 9), Color(0.7, 0.14, 0.1))
		draw_rect(Rect2(sx + i * 6, 346, 4, 1), Color(0.85, 0.78, 0.6))
		draw_line(Vector2(sx + i * 6 + 2, 343), Vector2(sx + i * 6 + 3, 341), Color(0.25, 0.2, 0.15), 1.0)
	# and his silver (Q): a coin each
	var cx := sx + p.sticks * 6 + (5 if p.sticks > 0 else 1)
	for i in p.pesos:
		draw_circle(Vector2(cx + i * 7, 348), 2.6, Color(0.78, 0.78, 0.74))
		draw_circle(Vector2(cx + i * 7 - 0.7, 347.3), 0.9, Color(1, 1, 0.95))
	if p.bandage_t >= 0.0:
		var f: float = p.bandage_t / (Player.STAND_BANDAGE_T if p.down else Player.BANDAGE_T)
		_text(Vector2(54, 338), "BANDAGING", 8, INK)
		draw_rect(Rect2(104, 332, 40, 5), Color(0.1, 0.06, 0.05, 0.85))
		draw_rect(Rect2(105, 333, 38 * f, 3), Color(0.92, 0.9, 0.84))
	elif p.medic and p.medic.alive and p.medic.st == Civilian.St.TREAT:   # the barber at work on him
		_text(Vector2(54, 338), "PATCHING UP", 8, INK)
		draw_rect(Rect2(114, 332, 40, 5), Color(0.1, 0.06, 0.05, 0.85))
		draw_rect(Rect2(115, 333, 38 * (1.0 - p.medic.work_t / Civilian.TREAT_T), 3), Color(0.92, 0.9, 0.84))
	elif p.down:   # the last stand: his blood running out, a bar draining
		var left: float = 1.0 - p.down_t / Player.STAND_BLEED
		var pulse := 0.7 + 0.3 * sin(Time.get_ticks_msec() / 140.0)
		_text(Vector2(54, 338), "BLEEDING OUT", 8, Color(1, 0.35, 0.25, pulse))
		draw_rect(Rect2(116, 332, 40, 5), Color(0.1, 0.06, 0.05, 0.85))
		draw_rect(Rect2(117, 333, 38 * left, 3), Color(0.75, 0.12, 0.08))
		# and a notch for each man dropped from the dirt: three and he's up
		for i in Player.STAND_RISE:
			var r := Rect2(162 + i * 8, 332, 5, 5)
			draw_rect(r, Color(0.1, 0.06, 0.05, 0.85))
			if i < p.dirt_drops:
				draw_rect(r.grow(-1), Color(0.92, 0.9, 0.84))
	elif p.crouched:
		_text(Vector2(54, 338), "CROUCHED", 8, INK)
	draw_set_transform(Vector2.ZERO)
	var n: int = game.alive_enemies()
	var label := "%s  %d" % [game.level.get("foe_count", "BANDITS"), n]   # (a map may name its own: FEDERALES)
	if game.level.has("gangs"):   # two gangs, a count each (Silencio: HUNTERS 12   OUTLAWS 16)
		label = "     ".join(game.level["gangs"].map(func(g): return "%s  %d" % [g.to_upper(), game.alive_in(g)]))
	_text(Vector2(0, 16), label, 12, INK, font, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	var lines := status_lines()
	var y0 := _banner_box().end.y + 8.0 if banner_t > 0.0 else 30.0
	for i in lines.size():
		_text(Vector2(0, y0 + i * 14), lines[i][0], 8, lines[i][1], null, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	if game.director:
		_draw_waves(game.director)
	if game.cargo:
		_draw_cargo(game.cargo)
	_draw_marks()
	for e in e_prompts():   # (over the arrows: the key's what he needs to see)
		_draw_e(e)
	_draw_hint()
	_draw_man(p)
	_draw_plunger(p)
	if banner_t > 0.0:
		var a := clampf(banner_t, 0.0, 1.0)
		var box := _banner_box()
		draw_rect(box, Color(0.3, 0.05, 0.03, 0.7 * a))
		var c := Color(1, 0.8, 0.45, a)
		var at := Vector2(box.position.x + BANNER_PAD, 37)
		var w := box.size.x - 2.0 * BANNER_PAD
		draw_multiline_string(font, at + Vector2(1, 1), banner_text, HORIZONTAL_ALIGNMENT_CENTER, w, BANNER_SIZE, -1, Color(0, 0, 0, a * 0.8))
		draw_multiline_string(font, at, banner_text, HORIZONTAL_ALIGNMENT_CENTER, w, BANNER_SIZE, -1, c)


## The next wave's countdown under the bandit count, and, once word has come of
## them (and while they walk in), which way: a mark at the road, or at the edge of
## the screen pointing to it.
func _draw_waves(d: Director) -> void:
	var roads: Array = d.warned_from()
	for r in d.arriving_from():
		if not r in roads:
			roads.append(r)
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 180.0)
	for r in roads:
		_pointer(r["at"], r["name"].to_upper(), Color(1, 0.55, 0.3, pulse), Color(1, 0.8, 0.45, pulse))
	var taken := []
	for r in d.runners():   # (a man running for help: always shown, he's the one to stop)
		_pointer(r[0], r[1], Color(1, 0.35, 0.25, pulse), Color(1, 0.8, 0.45, pulse), true, true, taken)


## An arrow at a place in the world (or, off screen, on the edge pointing out to
## it), named.
## With `taken` (the labels already drawn this frame), a label that would land on one
## steps down below it, and its own place is added.
func _pointer(world_at: Vector2, name: String, col: Color, ink: Color, above := false, plate := false, taken: Array = []) -> void:
	var to_local := get_global_transform_with_canvas().affine_inverse()
	var view := get_viewport().get_canvas_transform()
	var mid := page / 2
	var at: Vector2 = to_local * (view * world_at)
	var inset := Rect2(24, 66, page.x - 48, page.y - 124)   # (clear of the count, the banner and the countdown)
	var dir := (at - mid).normalized()
	var tip := at
	if not inset.has_point(at):   # off screen: on the edge, pointing out to it
		var k := INF
		for axis in 2:
			if absf(dir[axis]) > 0.001:
				var lim: float = (inset.end[axis] if dir[axis] > 0.0 else inset.position[axis]) - mid[axis]
				k = minf(k, lim / dir[axis])
		tip = mid + dir * k
	elif above:
		dir = Vector2.DOWN   # on screen: over it, pointing down
		tip = at + Vector2(0, -30)
	var side := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([tip + dir * 8.0, tip - dir * 4.0 + side * 6.0, tip - dir * 4.0 - side * 6.0]), col)
	var at_label := tip - dir * 14.0
	var w := small.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 8.0
	var box := Rect2(at_label + Vector2(-w / 2, -7), Vector2(w, 13))
	for r in taken:
		if box.intersects(r):
			box.position.y = r.end.y + 1
	at_label.y = box.position.y + 7
	taken.append(box)
	if plate:   # (dark under it: brass on the sand or the snow is hard to read)
		draw_rect(box, Color(PANEL, PANEL.a * ink.a))
	_text(at_label + Vector2(-60, 3), name, 8, ink, null, HORIZONTAL_ALIGNMENT_CENTER, 120)


const MARKS_FROM := 1.0   # game seconds in: the opening's arrows come up...
const MARKS_TILL := 9.0   # ...and are gone (the last second fading)


## Arrows to what the town asks of him (game.marks): as he rides in, so a new hand
## knows which way to go, and whenever Tab's held. On game time, so a test sees them.
func _draw_marks() -> void:
	var a := marks_alpha(game.clock, Input.is_action_pressed("marks"))
	if a <= 0.0 or game.state != "play":
		return
	var taken := []
	for m in game.marks():
		_pointer(m[0], m[1], Color(0.95, 0.75, 0.35, a), Color(1, 0.88, 0.6, a), true, true, taken)


## How plain the arrows are `t` game seconds in: a second fading in, the opening's
## few seconds, a second fading out; full while Tab's held.
func marks_alpha(t: float, held: bool) -> float:
	if held:
		return 1.0
	if t < MARKS_FROM or t >= MARKS_TILL:
		return 0.0
	return minf(minf(t - MARKS_FROM, MARKS_TILL - t), 1.0)


## The first-time hints, one at a time while he's in town (not over the end screen or
## the menu, which hold them back): the next waiting one once the last has had its
## few seconds.
func _next_hint(real: float) -> void:
	if game.state != "play" or not game.front.menu.is_empty() or message != "" or game.firsts == null:
		return
	hint_t = maxf(0.0, hint_t - real)
	if hint_t <= 0.0:
		hint_line = game.firsts.next()
		hint_t = HINT_FOR if hint_line != "" else 0.0


func _draw_hint() -> void:
	if hint_t <= 0.0 or game.state != "play" or not game.front.menu.is_empty():
		return
	var a := minf(minf(hint_t, HINT_FOR - hint_t) * 2.0, 1.0)   # (half a second in, half out)
	var w := small.get_string_size(hint_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 16.0
	var r := Rect2(page.x / 2 - w / 2, page.y - 92, w, 18)
	draw_rect(r, Color(PANEL, PANEL.a * a))
	draw_rect(r, Color(BRASS, 0.6 * a), false, 1.0)
	_text(Vector2(0, r.position.y + 13), hint_line, 10, Color(1, 0.88, 0.6, a), null, HORIZONTAL_ALIGNMENT_CENTER, page.x)


## The cargo's count under the bandit count; with it all in, the wagon marked.
func _draw_cargo(c: Cargo) -> void:
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 180.0)
	if c.done and game.state == "play":
		_pointer(c.wagon_at(), "THE WAGON", Color(1, 0.55, 0.3, pulse), Color(1, 0.8, 0.45, pulse), true)


func _draw_weapon(p: Player) -> void:
	# his guns by key: the one in hand outlined, ones he hasn't got dark
	for i in Player.ORDER.size():
		var k: String = Player.ORDER[i]
		var r := slot_box(i)
		r.position += page - PAGE
		var have: bool = k in p.owned
		draw_rect(r, PANEL if have else Color(0.08, 0.05, 0.04, 0.35))
		draw_rect(r, BRASS if k == p.current else (Color(0.5, 0.36, 0.2) if have else Color(0.3, 0.24, 0.18, 0.5)), false, 1.0)
		_text(r.position + Vector2(3, 9), str(i + 1), 8, INK if have else Color(INK, 0.3))
	if toast_t > 0.0:
		_text(Vector2(0, page.y - 74), toast_text, 8, Color(0.95, 0.75, 0.35, clampf(toast_t, 0.0, 1.0)), null, HORIZONTAL_ALIGNMENT_RIGHT, page.x - 6)
	_draw_take(p)
	draw_set_transform(page - PAGE)   # (kept to the bottom-right corner)
	if p.gun:
		_draw_mgun(p.gun)
		draw_set_transform(Vector2.ZERO)
		return
	var w := p.weapon
	var box := Rect2(510, 304, 124, 50)
	draw_rect(box, PANEL)
	draw_rect(box, Color(0.5, 0.36, 0.2), false, 1.0)
	_text(Vector2(516, 316), w.d["name"], 8, INK)
	var c := Vector2(536, 336)
	match w.action:
		"revolver" when w.d.get("twin", false):
			# a pair: the left gun's cylinder on the left, the right's on the right (the
			# even chambers), each turned to its next chamber; the one to fire next is
			# the one cocked
			for h in 2:
				var mine: Array[int] = []
				for i in range(h, w.chambers.size(), 2):
					mine.append(w.chambers[i])
				var nxt := w.cur if w.cur % 2 == h else (w.cur + 1) % w.chambers.size()
				_draw_cylinder(c + Vector2(26 if h == 0 else -8, 1), mine, nxt / 2, w.cocked and w.cur % 2 == h)
		"revolver":
			_draw_cylinder(c + Vector2(0, 1), w.chambers, w.cur, w.cocked)
		"breech":
			var n := w.barrels.size()
			for i in n:
				_draw_bore(c + Vector2(-8 * (n - 1) + i * 16, 0), bore(w, i))
		"lever":
			var ch := Rect2(c.x - 14, c.y - 8, 5, 16)
			draw_rect(ch, BRASS if w.chambered else Color(0.1, 0.1, 0.1))
			draw_rect(Rect2(ch.position.x, ch.position.y - 2, 5, 3), Color(0.5, 0.45, 0.4) if w.chambered else Color(0.1, 0.1, 0.1))
			for i in w.cap():
				var r := Rect2(c.x - 6 + i * 4, c.y - 6, 3, 12)
				draw_rect(r, BRASS if i < w.tube else Color(0.12, 0.1, 0.08))
	var at := 4 if w.action == "lever" else (96 if w.d.get("twin", false) else 70)
	_text(Vector2(box.position.x + at, box.position.y + 47), "+%d" % w.reserve, 8, INK)
	var st := w.status()
	if st != "":
		_text(step_at(st), st, 8, Color(1, 0.8, 0.4))
	if w.kind == "colt" and w.fanning:
		_text(Vector2(box.position.x + 66, box.position.y + 34), "FANNING", 8, Color(1, 0.5, 0.3))
	draw_set_transform(Vector2.ZERO)


## The little box for his gun in slot `i`, over the panel's right end (on the page).
static func slot_box(i: int) -> Rect2:
	return Rect2(592 + i * 14, 290, 11, 11)


## Where the line for what his hands are at ("LOADING") starts: over the panel, ending
## short of the slot boxes, however long it is.
static func step_at(line: String) -> Vector2:
	var wide := ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	return Vector2(slot_box(0).position.x - 5 - ceilf(wide), 300)


## What's to be seen down a barrel: a "shell" or the "spent" one, or in a gun loaded
## from the muzzle the lead itself, a "ball" or a load of "shot". There's no case left
## in one of those once it's fired: the bore's as "empty" as before the powder goes in.
static func bore(w: Weapon, i: int) -> String:
	if not w.d.get("muzzle", false):
		return ["empty", "shell", "spent"][w.barrels[i]]
	if w.barrels[i] != 1:
		return "empty"
	return "shot" if int(w.d["pellets"]) > 1 else "ball"


## One barrel end on, with what's in it (see `bore`).
func _draw_bore(pos: Vector2, holds: String) -> void:
	draw_circle(pos, 8, Color(0.22, 0.22, 0.24))
	draw_circle(pos, 6, Color(0.04, 0.04, 0.04))
	match holds:
		"shell":
			draw_circle(pos, 6, BRASS)
			draw_circle(pos, 4.5, SHELL)
		"spent":
			draw_circle(pos, 6, BRASS_DARK)
			draw_circle(pos, 3, Color(0.05, 0.04, 0.03))
		"ball":
			draw_circle(pos, 5, LEAD)
			draw_circle(pos + Vector2(-1.5, -1.5), 1.5, LEAD_LIT)
		"shot":
			draw_circle(pos, 1.7, LEAD_LIT)
			for i in 6:
				draw_circle(pos + Vector2.from_angle(i * TAU / 6) * 3.9, 1.7, LEAD)


## A revolver's cylinder seen from behind: its chambers (1 live, 2 fired, 0 empty)
## with `top` under the hammer, and the hammer, bright when it's cocked.
func _draw_cylinder(c: Vector2, chambers: Array[int], top: int, cocked: bool) -> void:
	var n := chambers.size()
	draw_circle(c, 15, Color(0.2, 0.2, 0.22))
	draw_circle(c, 3, Color(0.12, 0.12, 0.13))
	for i in n:
		var pos := c + Vector2.from_angle(-PI / 2 + i * TAU / n) * 9.5
		match chambers[(top + i) % n]:
			1:
				draw_circle(pos, 3.5, BRASS)
				draw_circle(pos, 1.3, BRASS_DARK)
			2:
				draw_circle(pos, 3.5, BRASS_DARK)
				draw_circle(pos, 2.0, Color(0.05, 0.04, 0.03))
			_:
				draw_circle(pos, 3.5, Color(0.04, 0.04, 0.04))
	var hammer := Color(0.8, 0.8, 0.82) if cocked else Color(0.35, 0.35, 0.38)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -18), c + Vector2(3, -18), c + Vector2(0, -14)]), hammer)   # (its nose in the rim, clear of the gun's name above)


## What the town asks of him, and how it stands, a line each under the count (stacked
## there by _draw_status): the hour of the hanging, the man counting over his
## partner, the bridge, the loading, the gold and the truce, the next band and how many are
## left, and the help on its way. [text, colour] each; a test reads them as they are.
func status_lines() -> Array:
	var out := []
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 120.0)
	var hot := Color(1, 0.35, 0.25, pulse)
	var h: Hanging = game.hanging
	if h:
		match h.state:
			"waiting":
				var t := maxf(0.0, h.seconds_left())
				out.append(["HANGING AT NOON  %d:%02d" % [int(t) / 60, int(t) % 60], Color(1, 0.8, 0.45) if t < 60.0 else Color(INK, 0.8)])
			"lever":
				out.append(["THE HANGMAN'S AT THE LEVER!", hot])
			"hanging":
				out.append(["HE'S HANGING  -  SHOOT THE ROPE", hot])
	var cap: Captive = game.captive
	if cap:
		var t := cap.seconds_left()
		if t >= 0.0:
			out.append(["%s: %s  %d" % ["THE GUARD" if cap.state == "guard" else cap.boss_name, cap.threat, ceili(t)], hot])
		elif cap.dawn_left() >= 0.0:   # (told they'll shoot him at first light: how long he has)
			var dl := ceili(cap.dawn_left())
			out.append(["%s  %d:%02d" % [cap.dawn_where, dl / 60, dl % 60], Color(1, 0.8, 0.45) if dl > 30 else hot])
		elif cap.state == "tied" and not cap.roused:
			out.append([cap.where, Color(INK, 0.8)])
	var br: Bridge = game.bridge
	if br:
		var job: Array = br.status()
		if not job.is_empty():
			out.append([job[0], Color(1, 0.8, 0.45, pulse) if job[1] else Color(INK, 0.8)])
	var c: Cargo = game.cargo
	if c:
		if c.done:
			out.append(["ALL LOADED  -  GET TO THE WAGON", Color(1, 0.8, 0.45, pulse)])
		else:
			out.append(["LOADED  %d / %d     CARRIERS  %d" % [c.loaded, c.goal, c.carriers_alive()], Color(INK, 0.85)])
	if game.level.has("gangs"):   # (Silencio: the truce, then the gold, on one line)
		var truce := "THE TRUCE IS BROKEN" if game.truce.war else "THE TRUCE HOLDS"
		var gold: Array = game.strongbox.status() if game.strongbox else []
		if gold.is_empty():
			out.append([truce, Color(1, 0.45, 0.35) if game.truce.war else Color(INK, 0.8)])
		else:
			out.append([truce + "     " + gold[0], Color(1, 0.8, 0.45, pulse) if gold[1] else (Color(1, 0.45, 0.35) if game.truce.war else Color(INK, 0.8))])
	var d: Director = game.director
	if d:
		var t := d.next_in()
		if t >= 0.0:
			var left: int = d.bands_left()
			out.append(["MORE COMING  %d:%02d     %d %s LEFT" % [int(t) / 60, int(t) % 60, left, "BAND" if left == 1 else "BANDS"],
				Color(1, 0.8, 0.45) if not d.warned_from().is_empty() else Color(INK, 0.8)])
		for line in d.help_coming():
			out.append([line, Color(1, 0.8, 0.45)])
	return out


## What E held would do from where he stands, and how far he's got with it: the ropes
## off a tied man, the powder set at the pier, a lantern put out. Each {at (over it, in
## the world), near (in reach: else only a faint box, to say it's meant for him), done
## (0 to 1: E's down and he's at it), line (told by the gun panel)}; a test reads them.
func e_prompts() -> Array:
	var out := []
	var p: Player = game.player
	if game.state != "play" or not p.alive:
		return out
	for r in [game.hanging, game.captive]:
		if r == null or not r.man.alive or not r.man.bound:
			continue
		var close: bool = r.can_cut(p.global_position)
		if close or p.global_position.distance_to(r.man.global_position) <= 140.0:
			var f: float = r.cut_t / r.CUT_T if close else 0.0
			out.append({"at": r.man.global_position + r.man.lift + Vector2(0, -36), "near": close, "done": f,
				"line": "cutting him loose..." if f > 0.0 else "[hold E]  cut him loose"})
	if p.box is Powder and p.box.can_set(p.global_position):
		var f: float = p.box.set_t / Powder.SET_T
		out.append({"at": p.global_position + Vector2(0, -42), "near": true, "done": f,
			"line": "setting the powder..." if f > 0.0 else "[hold E]  set the powder"})
	var n: Night = game.night
	if n and p.knife_cand == null and n.dark_now() >= 0.3:   # (not while the knife has a man)
		var l: Dictionary = n.douse_target(p.global_position)
		if not l.is_empty():
			var up := -48.0 if l["kind"] == "porch" else -14.0   # (hung under the awning, or lying in the dirt)
			var f: float = n.douse_t / Night.DOUSE_T
			out.append({"at": n.where(l) + Vector2(0, up), "near": true, "done": f,
				"line": "putting the light out..." if f > 0.0 else "[hold E]  put the light out"})
	return out


## The key in its box over what it's for, breathing till he presses it. Held, it's gone
## down (lit up, the letter dark) and a bar over it fills till the thing's done.
func _draw_e(e: Dictionary) -> void:
	var to_local := get_global_transform_with_canvas().affine_inverse()
	var at: Vector2 = to_local * (get_viewport().get_canvas_transform() * e["at"])
	var gold := Color(0.95, 0.75, 0.35)
	var key := Rect2(at + Vector2(-6, -7), Vector2(12, 12))
	if e["done"] > 0.0:
		draw_rect(key, gold)
		draw_string(small, at + Vector2(-6, 3), "E", HORIZONTAL_ALIGNMENT_CENTER, 12, 8, Color(0.12, 0.07, 0.05))
		draw_rect(Rect2(at + Vector2(-16, -15), Vector2(32, 6)), Color(0.1, 0.06, 0.05, 0.9))
		draw_rect(Rect2(at + Vector2(-15, -14), Vector2(30.0 * minf(e["done"], 1.0), 4)), gold)
	else:
		var a := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 150.0) if e["near"] else 0.4
		draw_rect(key, Color(0.12, 0.07, 0.05, 0.75 * a))
		draw_rect(key, Color(gold, a), false, 1.0)
		_text(at + Vector2(-6, 3), "E", 8, Color(gold, a), null, HORIZONTAL_ALIGNMENT_CENTER, 12)
	if e["near"]:
		_text(Vector2(0, page.y - 74), e["line"], 8, gold, null, HORIZONTAL_ALIGNMENT_RIGHT, page.x - 6)


## On the machine gun: its name, and the belt as a strip of brass running out.
func _draw_mgun(g: MGun) -> void:
	var box := Rect2(510, 304, 124, 50)
	draw_rect(box, PANEL)
	draw_rect(box, Color(0.5, 0.36, 0.2), false, 1.0)
	_text(Vector2(516, 316), "COLT-BROWNING M1895", 8, INK)
	var left := float(g.belt) / MGun.BELT
	draw_rect(Rect2(516, 326, 112, 8), Color(0.12, 0.1, 0.08))
	draw_rect(Rect2(516, 326, 112 * left, 8), BRASS if g.belt > 0 else Color(0.3, 0.2, 0.15))
	_text(Vector2(516, 348), "%d IN THE BELT" % g.belt if g.belt > 0 else "THE BELT'S SPENT", 8,
		INK if g.belt > 25 else Color(1, 0.4, 0.3))


## E by the machine gun: get on it.
func _draw_man(p: Player) -> void:
	var g: MGun = game.mgun
	if g == null or p.gun or game.state != "play" or not g.can_man(p.global_position):
		return
	_text(Vector2(0, page.y - 74), "[E]  the Colt-Browning (%d in the belt)" % g.belt, 8, Color(0.95, 0.75, 0.35), null,
		HORIZONTAL_ALIGNMENT_RIGHT, page.x - 6)


## E by the blasting machine: every charge round the breastwork, once.
func _draw_plunger(p: Player) -> void:
	var m: Minefield = game.minefield
	if m == null or p.gun or game.state != "play" or not m.can_push(p.global_position):
		return
	_text(Vector2(0, page.y - 74), "[E]  the plunger (%d charges, all at once)" % m.charges(), 8, Color(0.95, 0.75, 0.35), null,
		HORIZONTAL_ALIGNMENT_RIGHT, page.x - 6)


## The gun at his feet he could swap for (F): its name and what's in it, there being
## no telling one from another in a heap of the dead.
func _draw_take(p: Player) -> void:
	var g: Dictionary = game.guns.at_feet
	if g.is_empty() or game.state != "play" or toast_t > 0.0:
		return
	var slot: String = Player.SLOT[g["kind"]]
	var name: String = Weapon.DATA[g["kind"]]["name"]
	var w = g.get("weapon")
	var held := "%d loaded" % w.loaded() if w else "part fired"
	var line := "[F]  %s  (%s)" % [name, held]
	if slot in p.owned:
		line += "  for your %s" % p.weapons[slot].d["name"]
	_text(Vector2(0, page.y - 74), line, 8, Color(0.95, 0.75, 0.35), null, HORIZONTAL_ALIGNMENT_RIGHT, page.x - 6)


func _draw_crosshair(p: Player) -> void:
	if game.state != "play":
		return
	var m := get_local_mouse_position().round()
	var col := Color(1, 0.3, 0.2) if p.aim_target else Color(0.98, 0.94, 0.82)
	# the spread at the mouse, two-thirds of it as it falls on the screen (as it's
	# always been drawn), the same at any window size
	var r: float = clamp(p.spread_radius() * game.camera.zoom.x / game.hud_layer.scale.x * 2.0 / 3.0, 3.0, 60.0)
	draw_arc(m, r, 0, TAU, 24, Color(col, 0.55), 1.0)
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(m + d * 2, m + d * 5, col, 1.0)
	if p.weapon.is_reloading():
		_text(m + Vector2(-20, 16), "RELOADING", 8, Color(1, 0.8, 0.4))
	elif p.weapon.needs_reload():
		_text(m + Vector2(-14, 16), "EMPTY - R", 8, Color(1, 0.5, 0.3))


func _draw_eyes() -> void:
	var a: float = clamp(eyes_t * 6.0, 0.0, 1.0)
	var bar: float = (page.y / 2 - 64) * a
	draw_rect(Rect2(0, 0, page.x, bar), Color.BLACK)
	draw_rect(Rect2(0, page.y - bar, page.x, bar), Color.BLACK)
	var slide := (1.0 - a) * page.x
	var band := Rect2(floorf((page.x - PAGE.x) / 2) + slide, page.y / 2 - 64, PAGE.x, 128)   # (the strip as drawn, black either side)
	draw_rect(Rect2(slide, band.position.y, page.x, band.size.y), Color(0, 0, 0, a))
	draw_texture_rect(game.tex(game.meta["ui"]["eyes"]), band, false, Color(1, 1, 1, a))


## Inside his coffin: the nails still holding the lid, and what to do about them
## (the world's in plain view: a dark box over it only lost the player his bearings).
## At the funeral the padre's still speaking until the Amen (E hurries him), the nails
## going in as he names each sin; then the lid, or the lid that won't give, and the
## earth going in over him.
func _draw_coffin() -> void:
	var c: Coffin = game.coffin
	var f: Funeral = game.funeral
	var n: int = c.nails if (f and not c.can_hammer) or c.locked() else c.nails_left()
	var row := "NAILS  " + " ".join(PackedStringArray(Array(range(n)).map(func(_i): return "|"))) if n > 0 else "THE LID"
	var hint := "In your coffin.  E: hammer at the lid"
	if not c.can_hammer:
		hint = "The padre is speaking.  E: hurry him on"
	elif c.locked():
		row = "THE LID WON'T GIVE"
		hint = "%d nails in it" % c.nails
	var y := page.y - 64
	_text(Vector2(0, y), row, 10, Color(0.85, 0.75, 0.55, 0.9), font, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	_text(Vector2(0, y + 14), hint, 8, Color(INK, 0.8), null, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	if f and f.phase == "fill":   # (the earth going in: how long he has)
		var w := 120.0
		var r := Rect2(floorf((page.x - w) / 2), y + 22, w, 4)
		draw_rect(r, Color(0, 0, 0, 0.5))
		draw_rect(Rect2(r.position, Vector2(w * f.filled(), 4)), Color(0.45, 0.32, 0.22, 0.95))


## A sin of his, the moment it's done: a townsman shot ("AN INNOCENT"), a wounded man
## finished in the dirt, a man shot dragging his wounded (see game.verdict).
func _draw_verdict() -> void:
	var a: float = clamp(game.verdict_t, 0.0, 1.0)
	_text(Vector2(0, 52), game.verdict_title, 14, Color(0.9, 0.3, 0.22, a), font, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	_text(Vector2(0, 64), game.verdict_sub, 8, Color(INK, a * 0.9), null, HORIZONTAL_ALIGNMENT_CENTER, page.x)


func _draw_message() -> void:
	var a: float = clamp(msg_t * 1.5, 0.0, 1.0)
	var y := floorf(page.y / 2)
	var more := 30.0 if why.size() >= 2 else 0.0   # (how he died, and a tip, between the title and the tally)
	draw_rect(Rect2(0, y - 40, page.x, 84 + more), Color(0, 0, 0, 0.6 * a))
	_text(Vector2(0, y), message, 26, Color(0.95, 0.75, 0.35, a), font, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	if more > 0.0:
		_text(Vector2(0, y + 20), why[0], 10, Color(INK, a), font, HORIZONTAL_ALIGNMENT_CENTER, page.x)
		_text(Vector2(0, y + 34), why[1], 8, Color(1, 0.88, 0.6, a), null, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	_text(Vector2(0, y + 20 + more), sub, 8, Color(INK, a * (0.7 if more > 0.0 else 1.0)), null, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	if hint != "" and game.front.menu.is_empty():
		var b := Color(0.95, 0.75, 0.35, a * (0.7 + 0.3 * sin(Time.get_ticks_msec() / 300.0)))
		_text(Vector2(0, y + 36 + more), hint, 10, b, font, HORIZONTAL_ALIGNMENT_CENTER, page.x)


# ------------------------------------------------------------------ levels

## Where the menus' page sits: in the middle of the screen.
func menu_at() -> Vector2:
	return ((page - PAGE) / 2).floor()


const ROW := Rect2(150, 86, 340, 30)   # (six towns and the way-out row, clear of the keys line at the foot)


func _row(i: int) -> Rect2:
	return Rect2(ROW.position + Vector2(0, i * (ROW.size.y + 6)), ROW.size)


## Which level row is under the cursor on the picker, or -1 (past the towns,
## forgetting his record, forgetting the hints and the way out, side by side on the
## last row).
func level_hit(pos: Vector2) -> int:
	for i in game.front.way_out() + 1:
		if _pick_rect(i).has_point(pos - menu_at()):
			return i
	return -1


## Picker row `i`: a town's, or one of the three under them (a row wider than the
## towns', so their names fit).
func _pick_rect(i: int) -> Rect2:
	var n: int = game.levels.size()
	if i < n:
		return _row(i)
	var r := _row(n).grow_individual(50, 0, 50, 0)
	var cols: int = game.front.way_out() - n + 1   # (two in a browser: no way out)
	var w: float = (r.size.x - 10 * (cols - 1)) / cols
	return Rect2(r.position + Vector2((i - n) * (w + 10), 4), Vector2(w, 20))


func _draw_levels() -> void:
	draw_rect(Rect2(Vector2.ZERO, page), Color(0.03, 0.02, 0.02, 0.86))
	var over := level_hit(get_local_mouse_position())
	draw_set_transform(menu_at())
	_text(Vector2(0, 50), "WHERE TO, STRANGER?", 20, Color(0.95, 0.75, 0.35), font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	_text(Vector2(0, 70), "Pick where to ride.", 8,
		Color(0.8, 0.74, 0.62), null, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	var mouse := get_local_mouse_position() - menu_at()
	for i in game.levels.size():
		var l: Dictionary = game.levels[i]
		var r := _row(i)
		var on: bool = i == game.front.level_pick or i == over
		draw_rect(r, Color(0.16, 0.1, 0.07, 0.95) if on else PANEL)
		draw_rect(r, BRASS if on else Color(0.3, 0.22, 0.15), false, 2.0 if i == game.front.level_pick else 1.0)
		_text(r.position + Vector2(10, 13), "[%d]  %s" % [i + 1, l["name"]], 12, Color(0.95, 0.75, 0.35) if on else INK, font)
		_text(r.position + Vector2(36, 25), l.get("note", ""), 8, Color(INK, 0.85 if on else 0.55))
		var price := "HIS COLTS" if l.has("guns") else "%d POINTS" % int(l.get("budget", game.BUDGET))   # (no choosing: see game.begin)
		_text(r.position + Vector2(0, 13), price, 8,
			Color(0.95, 0.75, 0.35) if on else Color(INK, 0.6), font, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10)
		if game.front.ridden.has(l["id"]):
			_text(r.position + Vector2(0, 13), "quiet now", 8, Color(0.6, 0.78, 0.5, 0.9 if on else 0.6), null, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 70)
	for i in range(game.levels.size(), game.front.way_out() + 1):
		var q := _pick_rect(i)
		var qon: bool = game.front.level_pick == i or over == i
		var label := "LEAVE THE TERRITORY"
		if i == game.levels.size():
			label = "SURE? ENTER AGAIN" if game.front.forget_armed else "FORGET WHAT HE DID"
		elif i == game.levels.size() + 1:
			label = "SURE? ENTER AGAIN" if game.front.hints_armed else "FORGET THE HINTS"
		draw_rect(q, Color(0.16, 0.1, 0.07, 0.95) if qon else PANEL)
		draw_rect(q, BRASS if qon else Color(0.3, 0.22, 0.15), false, 2.0 if game.front.level_pick == i else 1.0)
		_text(Vector2(q.position.x, q.position.y + 14), label, 10, Color(0.95, 0.75, 0.35) if qon else Color(INK, 0.6),
			font, HORIZONTAL_ALIGNMENT_CENTER, q.size.x)
	_text(Vector2(0, 340), "up / down and Enter, a number, or a click" + ("" if game.in_browser() else "      Esc: the way out"), 8, Color(INK, 0.5), null, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	draw_colored_polygon(PackedVector2Array([mouse, mouse + Vector2(0, 11), mouse + Vector2(3, 8), mouse + Vector2(7, 8)]), BRASS)
	draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ brief

const BRIEF_ROW := Rect2(110, 132, 420, 44)   # who's who: the first row; the rest follow under it
const STILL_W := 26.0                          # room for one man's still in a row
const STORY_W := 470.0

var stills: Array[Node2D] = []   # the men on the card, a row's at a time (sprites: drawn over the page)


func _brief_row(i: int) -> Rect2:
	return Rect2(BRIEF_ROW.position + Vector2(0, i * (BRIEF_ROW.size.y + 4)), BRIEF_ROW.size)


## Where he's riding, while the town loads: its name, and the picker's line about it.
func _draw_riding() -> void:
	draw_rect(Rect2(Vector2.ZERO, page + Vector2(8, 8)), Color(0.03, 0.02, 0.02, 1.0))   # (over the odd pixel the page rounds short of the window)
	var l: Dictionary = {}
	for e in game.levels:
		if e["id"] == game.riding_to:
			l = e
	if l.is_empty() and game.riding_to == game.level_entry["id"]:
		l = game.level_entry   # (a hidden town of the tests, ridden again)
	draw_set_transform(menu_at())
	_text(Vector2(0, 160), "RIDING TO", 10, Color(0.8, 0.74, 0.62), font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	_text(Vector2(0, 186), l.get("name", "").to_upper(), 20, Color(0.95, 0.75, 0.35), font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	_text(Vector2(0, 206), l.get("note", ""), 9, Color(0.8, 0.74, 0.62), null, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	draw_set_transform(Vector2.ZERO)


## The story so far (who's paying him this time), the job, and who's who, each row
## with a still of the men it means. Before the guns, so he picks for the job.
func _draw_brief() -> void:
	draw_rect(Rect2(Vector2.ZERO, page), Color(0.03, 0.02, 0.02, 0.96))
	var b: Dictionary = game.level_entry.get("brief", {})
	draw_set_transform(menu_at())
	_text(Vector2(0, 40), game.level_entry["name"].to_upper(), 20, Color(0.95, 0.75, 0.35), font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	_text(Vector2(0, 57), "%s.  One stranger." % odds(), 10, INK, font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	var lines: PackedStringArray = wrapped(b.get("story", ""), STORY_W, 9)
	for i in lines.size():
		_text(Vector2(0, 76 + i * 12), lines[i], 9, Color(0.8, 0.74, 0.62), null, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	_text(Vector2(0, 120), job(), 10, Color(0.95, 0.75, 0.35), font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	var who: Array = b.get("who", [])
	for i in who.size():
		var r := _brief_row(i)
		draw_rect(r, PANEL)
		draw_rect(r, Color(0.3, 0.22, 0.15), false, 1.0)
		var x: float = r.position.x + 12 + STILL_W * who[i]["kinds"].size()
		_text(Vector2(x, r.position.y + 17), who[i]["name"].to_upper(), 10, Color(0.95, 0.75, 0.35), font)
		var said: PackedStringArray = wrapped(who[i]["line"], r.end.x - x - 10, 8)
		for j in said.size():
			_text(Vector2(x, r.position.y + 30 + j * 10), said[j], 8, INK)
	_text(Vector2(0, 340), "Enter or a click: on to the guns      Esc: back", 8, Color(INK, 0.5), null, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	draw_set_transform(Vector2.ZERO)


## Who he's up against, counted ("26 bandits", "15 revolutionaries", "The army on its
## way"; Silencio's two gangs each): the level's cast, under its name on the briefing.
func odds() -> String:
	if game.level.has("gangs"):   # Silencio: "12 hunters, 16 outlaws"
		return ", ".join(game.level["gangs"].map(func(g): return "%d %s" % [game.alive_in(g), g]))
	var n: int = game.enemies.size() + (game.director.indoors() if game.director else 0)
	var cast: String = game.level_entry.get("brief", {}).get("cast", "%d bandits")
	return cast % n if cast.contains("%d") else cast


## `t` broken into lines no wider than `w` at size `sz` (the small face).
func wrapped(t: String, w: float, sz: int) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in t.split(" ", false):
		var tried: String = word if line == "" else line + " " + word
		if line != "" and small.get_string_size(tried, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w:
			out.append(line)
			line = word
		else:
			line = tried
	if line != "":
		out.append(line)
	return out


## The card's men stand while it's up, and go with it.
func _keep_stills() -> void:
	if game.state != "brief":
		if not stills.is_empty():
			for n in stills:
				n.queue_free()
			stills.clear()
		return
	if stills.is_empty():
		for row in game.level_entry.get("brief", {}).get("who", []):
			for k in row["kinds"]:
				stills.append(_still(k))
	var n := 0
	var who: Array = game.level_entry["brief"]["who"]
	for i in who.size():
		var r := _brief_row(i)
		for j in who[i]["kinds"].size():
			stills[n].position = menu_at() + Vector2(r.position.x + 10 + STILL_W * (j + 0.5), r.end.y - 4)
			n += 1


## A man of type `kind` (a bandit's or a townsman's) standing, three-quarters to us,
## in his own colours with his first gun up: legs and upper body as he's drawn in town.
func _still(kind: String) -> Node2D:
	var t: Dictionary = game.enemy_type(kind) if game.enemy_data["types"].has(kind) else game.civilian_type(kind)
	var tpl: String = t["template"]
	var cd: Dictionary = game.meta["chars"][tpl]
	var pals: Array = t.get("palettes", [])
	var mat := Actor.painted(game, pals[int(t.get("palette", 0)) % pals.size()] if not pals.is_empty() else {})
	var gun: String = t["loadout"][0] if t.has("loadout") else ("bound" if t.get("role", "") == "condemned" else "unarmed")
	var anims: Dictionary = cd["anims"]
	var legs: Dictionary = anims["legs/idle"]
	var up: Dictionary = anims.get("upper/%s/aim" % gun, anims.get("upper/unarmed/aim", {}))
	if up.is_empty():   # (a townsman stands his own way: the mayor's thumbs in his vest, the padre at prayer)
		for k in anims:
			if k.begins_with("upper/") and k.ends_with("/aim"):
				up = anims[k]
				break
	var man := Node2D.new()
	for part in [[legs, 0.0], [up, (float(cd["h_ref"]) - float(legs["hip"][0])) * Actor.PZ]]:
		if part[0].is_empty():
			continue
		var fr: Array = part[0]["frames"][1][0]   # (facing down and to the right, at us)
		var spr := Sprite2D.new()
		spr.centered = false
		spr.region_enabled = true
		var sheet: String = fr[6] if fr.size() > 6 else part[0].get("part", "body")   # (the legs on the body's part, his gun on its own)
		spr.texture = game.tex(cd["parts"][sheet]["atlas"])
		spr.material = mat
		spr.region_rect = Rect2(fr[0], fr[1], fr[2], fr[3])
		spr.offset = Vector2(fr[4], fr[5])
		spr.scale = Vector2.ONE * game.tex_scale
		spr.position = Vector2(0, part[1])
		man.add_child(spr)
	add_child(man)
	return man


# ------------------------------------------------------------------ loadout

const CARD_W := 186.0
const GUN_TEXELS := 2.0         # the card's gun art is baked at its size on the card, two texels a point (gen_assets UI_PIX)
const CARD := Vector2(31, 84)   # the first card's corner; the others follow 10 px apart
const GUN_ROW := 11.0           # a gun's line on a card
const OPTION_Y := 100.0         # the top of a card's first gun to pick from
const KIT_NAME := {"bandage": "A BANDAGE  [B]", "dynamite": "A STICK OF DYNAMITE  [G]"}
const SLOT_NAME := {"colt": "SIDEARM", "coach": "SHOTGUN", "rifle": "RIFLE"}
const BLURB := {"colts": "twelve, right and left, slow to load", "colt": "six, quick to load, fanned", "buntline": "six, long reach, slow to come up",
	"schofield": "six, all out and in at once",
	"walker": "six heavy balls, loud, an age to load",
	"navy": "six, weak, slow to load",
	"howdah": "two big rounds, or both at once",
	"derringer": "two shots, close enough to touch",
	"pistola": "one ball, then the ramrod", "coach": "two barrels, or both at once",
	"spencer82": "six, a stiff slide",
	"sawnoff": "two short barrels, murder up close",
	"champion": "one barrel, reaches further",
	"colt55": "five, an age to load, may all go off",
	"escopeta": "one barrel, a long reload", "rifle": "thirteen, a quick lever",
	"henry": "fifteen, loaded at the muzzle",
	"spencer": "seven, lever and hammer", "springfield": "one hard shot, slow to load",
	"rollingblock": "one hard shot, short, quick to load", "remington": "one hard shot, far, quick to load",
	"sharps": "one shot, furthest, through a wall"}


## A slot's card. They all stand as tall as the longest list of guns needs, so a
## new gun grows the cards and pushes the kit and RIDE IN down rather than
## disappearing under them.
func _card(i: int) -> Rect2:
	var rows := 0
	for slot in Player.ORDER:
		rows = maxi(rows, Player.choices(slot).size())
	return Rect2(CARD.x + i * (CARD_W + 10), CARD.y, CARD_W, OPTION_Y + rows * GUN_ROW + 6)


## A gun's line on card `i`: its name, with the price just right of it.
func _option(i: int, j: int) -> Rect2:
	var r := _card(i)
	return Rect2(r.position.x + 18, r.position.y + OPTION_Y + j * GUN_ROW, CARD_W - 40, GUN_ROW)


## The kit's boxes under the outer cards, and RIDE IN between them.
func _kit_box(k: String) -> Rect2:
	var r := _card(0 if k == "bandage" else 2)
	return Rect2(r.position.x, r.end.y + 8, CARD_W, 26)


func _ride() -> Rect2:
	return Rect2(PAGE.x / 2 - 70, _card(1).end.y + 8, 140, 26)


## What's under the cursor on the loadout screen: a gun's name, a slot's card
## ("slot:colt"), a piece of kit ("kit:bandage"), "ride", or nothing. `pos` is on the
## screen; the cards are on the page.
func loadout_hit(pos: Vector2) -> String:
	pos -= menu_at()
	for i in Player.ORDER.size():
		var slot: String = Player.ORDER[i]
		var options := Player.choices(slot)
		for j in options.size():
			if _option(i, j).has_point(pos):
				return options[j]
		if _card(i).has_point(pos):
			return "slot:" + slot
	for k in game.front.kit_offered():
		if _kit_box(k).has_point(pos):
			return "kit:" + k
	return "ride" if _ride().has_point(pos) else ""


func _draw_loadout(_p: Player) -> void:
	draw_rect(Rect2(Vector2.ZERO, page), Color(0.03, 0.02, 0.02, 0.86))
	draw_set_transform(menu_at())
	_text(Vector2(0, 40), "CHOOSE YOUR IRONS", 20, Color(0.95, 0.75, 0.35), font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	_text(Vector2(0, 56), "One gun a slot, or none, as far as your money goes. Any other you'll have to take off a dead man.", 8,
		Color(0.8, 0.74, 0.62), null, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	var left: int = game.front.budget() - game.front.spent()
	_text(Vector2(0, 75), "%s:  %d OF %d POINTS LEFT" % [game.level_entry["name"].to_upper(), left, game.front.budget()], 10,
		Color(0.95, 0.75, 0.35) if left > 0 else Color(INK, 0.6), font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	var mouse := get_local_mouse_position() - menu_at()
	for i in Player.ORDER.size():
		var slot: String = Player.ORDER[i]
		var k: String = game.front.picked_for(slot)
		var on := k != ""
		var r := _card(i)
		draw_rect(r, Color(0.16, 0.1, 0.07, 0.95) if on else PANEL)
		draw_rect(r, BRASS if on else (Color(0.5, 0.36, 0.2) if r.has_point(mouse) else Color(0.3, 0.22, 0.15)), false, 2.0 if on else 1.0)
		_text(Vector2(r.position.x, r.position.y + 14), "%s  [%d]" % [SLOT_NAME[slot], i + 1], 10,
			Color(0.95, 0.75, 0.35) if on else Color(INK, 0.5), font, HORIZONTAL_ALIGNMENT_CENTER, CARD_W)
		if on:
			var t: Texture2D = game.tex(game.meta["ui"]["guns"][k])
			var sz := t.get_size() / GUN_TEXELS
			draw_texture_rect(t, Rect2(r.position + Vector2(CARD_W / 2 - sz.x / 2, 47 - sz.y / 2), sz), false)
			_text(Vector2(r.position.x, r.position.y + 78), Weapon.DATA[k]["name"], 8, INK, null, HORIZONTAL_ALIGNMENT_CENTER, CARD_W)
			_text(Vector2(r.position.x, r.position.y + 90), BLURB[k], 8, Color(0.8, 0.74, 0.62), null, HORIZONTAL_ALIGNMENT_CENTER, CARD_W)
		else:
			_text(Vector2(r.position.x, r.position.y + 78), "NONE", 8, Color(INK, 0.45), null, HORIZONTAL_ALIGNMENT_CENTER, CARD_W)
		var options := Player.choices(slot)
		for j in options.size():
			var o: String = options[j]
			var orr := _option(i, j)
			var col := Color(0.95, 0.75, 0.35) if o == k else (INK if orr.has_point(mouse) else Color(INK, 0.5))
			if o != k and not game.front.affords(slot, o):
				col = Color(INK, 0.18)   # too dear, with what else he's taken
			if o == k:   # the marker just left of the centred name, never eating into it
				var w := small.get_string_size(Weapon.DATA[o]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
				_text(Vector2(orr.get_center().x - w / 2 - 9, orr.position.y + 9), ">", 8, col)
			_text(Vector2(orr.position.x, orr.position.y + 9), Weapon.DATA[o]["name"], 8, col,
				null, HORIZONTAL_ALIGNMENT_CENTER, orr.size.x)
			_text(Vector2(orr.end.x, orr.position.y + 9), str(Player.cost([o])), 8, col, null, HORIZONTAL_ALIGNMENT_RIGHT, 16)
	for kk in game.front.kit_offered():
		var kr := _kit_box(kk)
		var has: bool = kk in game.front.kit
		var can: bool = has or left >= Player.KIT[kk]
		draw_rect(kr, Color(0.16, 0.1, 0.07, 0.95) if has else PANEL)
		draw_rect(kr, BRASS if has else (Color(0.5, 0.36, 0.2) if kr.has_point(mouse) and can else Color(0.3, 0.22, 0.15)), false, 2.0 if has else 1.0)
		var kc := Color(0.95, 0.75, 0.35) if has else (Color(INK, 0.6) if can else Color(INK, 0.18))
		_text(Vector2(kr.position.x + 8, kr.position.y + 17), ("> " if has else "") + KIT_NAME[kk], 8, kc, null, HORIZONTAL_ALIGNMENT_LEFT, kr.size.x - 30)
		_text(Vector2(kr.position.x, kr.position.y + 17), str(Player.KIT[kk]), 8, kc, null, HORIZONTAL_ALIGNMENT_RIGHT, kr.size.x - 8)
	var ready: bool = not game.front.picked.is_empty()
	var ride := _ride()
	draw_rect(ride, Color(0.22, 0.12, 0.08, 0.95) if ready else PANEL)
	draw_rect(ride, BRASS if ready and ride.has_point(mouse) else Color(0.5, 0.36, 0.2), false, 1.0)
	_text(Vector2(ride.position.x, ride.position.y + 18), "RIDE IN  [Enter]", 12,
		Color(0.95, 0.75, 0.35) if ready else Color(INK, 0.35), font, HORIZONTAL_ALIGNMENT_CENTER, ride.size.x)
	_text(Vector2(ride.position.x, ride.end.y + 12), "Esc: another town", 8, Color(INK, 0.45), null, HORIZONTAL_ALIGNMENT_CENTER, ride.size.x)
	# the mouse is hidden in town; here it gets a small brass pointer
	draw_colored_polygon(PackedVector2Array([mouse, mouse + Vector2(0, 11), mouse + Vector2(3, 8), mouse + Vector2(7, 8)]), BRASS)
	draw_set_transform(Vector2.ZERO)


func _draw_title() -> void:
	var a := title_alpha
	draw_rect(Rect2(Vector2.ZERO, page), Color(0.03, 0.02, 0.02, a))
	draw_set_transform(Vector2(0, menu_at().y))
	var t: Texture2D = game.tex(game.meta["ui"]["title"])
	var sz := t.get_size()
	sz *= game.tex_scale
	draw_texture_rect(t, Rect2(Vector2(round(page.x / 2 - sz.x / 2), 110), sz), false, Color(1, 1, 1, a))
	_text(Vector2(0, 100), "~ un western all'italiana ~", 10, Color(0.85, 0.7, 0.5, a), font, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	# The whole game's, not a town's: the town is picked after this, and its odds, job
	# and who's who come on its briefing.
	_text(Vector2(0, 200), "One stranger. Five towns. Whoever pays.", 12, Color(INK, a), font, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	var lines := [
		"WASD move   MOUSE aim   LMB fire   RMB fan the hammer / both barrels   C crouch   R reload   1 2 3 guns   Tab where to go",
		"E knife, drag a body (hold), cut a man loose, use   B bandage   G dynamite   Q toss a peso   F take a gun   Esc menu",
		"Stay out of their sight and crouch behind cover: a man who sees you shouts for the rest.",
	]
	for i in lines.size():
		_text(Vector2(0, 244 + i * 14), lines[i], 8, Color(0.8, 0.74, 0.62, a), null, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	_text(Vector2(0, 320), "click to choose where to ride", 10, Color(0.95, 0.75, 0.35, a * (0.6 + 0.4 * sin(Time.get_ticks_msec() / 300.0))), font, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	draw_set_transform(Vector2.ZERO)
	# The release build carries its tag (the pipeline writes it in), so a bug report says which
	# stranger it was; a build from the editor has none and says nothing.
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	if version != "":
		_text(Vector2(0, 14), "v" + version, 8, Color(0.6, 0.5, 0.4, a * 0.8), null, HORIZONTAL_ALIGNMENT_RIGHT, page.x - 6)


# ------------------------------------------------------------------ credits

# How each kind of line on a credits card is set: [size, colour, the title font or
# the small one, the room it takes].
const CREDIT_STYLE := {
	"role": [10, Color(0.8, 0.74, 0.62), true, 18.0],
	"cast": [12, Color(0.8, 0.74, 0.62), true, 22.0],
	"name": [20, Color(0.95, 0.75, 0.35), true, 26.0],
	"film": [10, INK, false, 15.0],
	"line": [12, INK, true, 18.0],
	"end": [30, Color(0.95, 0.75, 0.35), true, 34.0],
	"gap": [0, INK, false, 12.0],   # (nothing: the space between two credits on one card)
}
const CREDIT_DARK := 0.86   # of the burial ground blacked out behind the names


## A card of the end credits (see Credits), in the middle of the page over the
## burial ground gone nearly black; the way on under the last once it's read.
func _draw_credits(c: Credits) -> void:
	draw_rect(Rect2(Vector2.ZERO, page + Vector2(8, 8)), Color(0.03, 0.02, 0.02, CREDIT_DARK))
	var a := c.alpha()
	var card := c.card()
	if card.get("title", false):
		var tx: Texture2D = game.tex(game.meta["ui"]["title"])
		var sz: Vector2 = tx.get_size() * game.tex_scale
		draw_texture_rect(tx, Rect2((page / 2 - sz / 2).round(), sz), false, Color(1, 1, 1, a))
	else:
		var lines: Array = card["lines"]
		var tall := 0.0
		for l in lines:
			tall += CREDIT_STYLE[l[0]][3]
		var y := floorf(page.y / 2 - tall / 2)
		for l in lines:
			var st: Array = CREDIT_STYLE[l[0]]
			y += st[3]
			if l[1] == "":
				continue
			_text(Vector2(0, y - st[3] * 0.25), l[1], st[0], Color(st[1], a), font if st[2] else null, HORIZONTAL_ALIGNMENT_CENTER, page.x)
	if c.read():
		var b := Color(0.95, 0.75, 0.35, 0.6 + 0.4 * sin(Time.get_ticks_msec() / 300.0))
		_text(Vector2(0, page.y - 24), "Enter: choose where to ride", 10, b, font, HORIZONTAL_ALIGNMENT_CENTER, page.x)


# ------------------------------------------------------------------ menu

## What the stranger's here to do, in a plain line (the level's brief): on the
## briefing and the Esc menu, so nobody rides in not knowing what wins it.
func job() -> String:
	return game.level_entry.get("brief", {}).get("job", "Kill the whole gang.")


const MENU_ROW := Rect2(220, 130, 200, 22)
const MENU_NAME := {"resume": "BACK TO IT", "next": "RIDE ON TO %s", "keys": "THE KEYS", "again": "START THIS TOWN OVER",
	"levels": "ANOTHER TOWN", "quit": "LEAVE THE TERRITORY"}


func _menu_row(i: int) -> Rect2:
	return Rect2(MENU_ROW.position + Vector2(0, i * (MENU_ROW.size.y + 6)), MENU_ROW.size)


## Which of Esc's menu's choices is under the cursor, or -1.
func menu_hit(pos: Vector2) -> int:
	for i in game.front.menu.size():
		if _menu_row(i).has_point(pos - menu_at()):
			return i
	return -1


func _menu_name(k: String) -> String:
	if k == "next":
		return MENU_NAME[k] % game.front.next_level()["name"].to_upper()
	if k == "resume" and game.state != "play":
		return "BACK"
	return MENU_NAME[k]


const KEY_COL := [70.0, 340.0]   # the keys page's two columns: where each starts
const KEY_W := 60.0              # the key's own width, before what it does


## The Esc menu's page of keys (hints.json's keys), in two columns of groups; under
## the knife, what E does in this town besides (game.e_also).
func _draw_keys() -> void:
	draw_rect(Rect2(Vector2.ZERO, page), Color(0.03, 0.02, 0.02, 0.88))
	draw_set_transform(menu_at())
	_text(Vector2(0, 48), "THE KEYS", 20, Color(0.95, 0.75, 0.35), font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	for col in key_rows():
		for r in col:
			if r[0] == "#":
				_text(Vector2(r[2], r[3]), r[1], 10, Color(0.95, 0.75, 0.35), font)
			else:
				_text(Vector2(r[2], r[3]), r[0], 8, INK, font)
				_text(Vector2(r[2] + KEY_W, r[3]), r[1], 8, Color(0.8, 0.74, 0.62))
	_text(Vector2(0, 340), "any key or a click: back to the menu", 8, Color(INK, 0.5), null, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	draw_set_transform(Vector2.ZERO)


## The keys page laid out: per column, rows of [key, what, x, y]; a group's name is
## a row of its own with "#" for its key. A test reads it as it is.
func key_rows() -> Array:
	var cols := [[], []]
	var y := [80.0, 80.0]
	for g in game.hints["keys"]["groups"]:
		var c: int = g["col"]
		var x: float = KEY_COL[c]
		cols[c].append(["#", g["name"], x, y[c]])
		y[c] += 14.0
		var rows: Array = g["rows"].map(func(r): return [r[0], r[1]])
		if g["name"] == "QUIET WORK":
			for line in game.e_also():
				rows.append(["E", line])
		for r in rows:
			cols[c].append([r[0], r[1], x, y[c]])
			y[c] += 12.0
		y[c] += 10.0
	return cols


func _draw_menu() -> void:
	draw_rect(Rect2(Vector2.ZERO, page), Color(0.03, 0.02, 0.02, 0.7))
	var over := menu_hit(get_local_mouse_position())
	draw_set_transform(menu_at())
	_text(Vector2(0, 96), game.level_entry["name"].to_upper(), 20, Color(0.95, 0.75, 0.35), font, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	_text(Vector2(0, 114), job(), 8, Color(0.8, 0.74, 0.62), null, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)   # (what he came for, should he have lost the thread)
	for i in game.front.menu.size():
		var r := _menu_row(i)
		var on: bool = i == game.front.menu_pick or i == over
		draw_rect(r, Color(0.16, 0.1, 0.07, 0.95) if on else PANEL)
		draw_rect(r, BRASS if on else Color(0.3, 0.22, 0.15), false, 2.0 if i == game.front.menu_pick else 1.0)
		_text(Vector2(r.position.x, r.position.y + 15), "%s  [%d]" % [_menu_name(game.front.menu[i]), i + 1], 10,
			Color(0.95, 0.75, 0.35) if on else INK, font, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_text(Vector2(0, 340), "up / down and Enter, a number, or a click      Esc: back", 8, Color(INK, 0.5), null, HORIZONTAL_ALIGNMENT_CENTER, PAGE.x)
	var mouse := get_local_mouse_position() - menu_at()
	draw_colored_polygon(PackedVector2Array([mouse, mouse + Vector2(0, 11), mouse + Vector2(3, 8), mouse + Vector2(7, 8)]), BRASS)
	draw_set_transform(Vector2.ZERO)
