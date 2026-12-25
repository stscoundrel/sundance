class_name Endings
extends RefCounted
## How a town ends for him: won, lost, or shut in the ground. The end screen's words
## (the tally of the gang by his hand, and after a loss how he died and one thing to
## try next time), what's kept of a town he's won for his funeral (see Record), what
## Enter does from there, and once the funeral's over, the credits.
##
## The game's `state` says which it is ("won", "lost", then "credits"); the first
## ending to come stands.

var game: Node
var credits: Credits = null   # the end credits, while they roll
var credits_music: AudioStreamPlayer = null   # the end credits' own piece, once they roll
var end_time := 0


func _init(g: Node) -> void:
	game = g


## The last of the gang down, and nothing else in this town to be won.
func town_quiet() -> void:
	game.state = "won"
	game.front.ridden[game.level_entry["id"]] = true
	game.front._remember()
	_keep_record()
	end_time = Time.get_ticks_msec()
	game.hud.show_message("THE TOWN IS QUIET" if not game.player.down else "FROM THE DIRT", _tally().trim_suffix("   -   "), onward())
	game.sfx("win", null, -2.0, 0.0)


## A level won or lost by something other than the gang or the stranger dying (the
## cargo away, or nobody left to carry it).
func end_level(won: bool, title: String, sub := "") -> void:
	if game.state != "play":
		return
	game.state = "won" if won else "lost"
	end_time = Time.get_ticks_msec()
	if won:
		game.front.ridden[game.level_entry["id"]] = true
		game.front._remember()
		_keep_record()
	else:
		Engine.time_scale = 0.35
	game.hud.show_message(title, sub if sub != "" else _tally().trim_suffix("   -   "), onward())
	game.sfx("win" if won else "lose", null, -2.0, 0.0)


func _on_player_died(_p: Actor) -> void:
	if game.state != "play":
		return
	game.state = "lost"
	end_time = Time.get_ticks_msec()
	Engine.time_scale = 0.35
	game.hud.show_message("ADIOS, AMIGO", _tally().trim_suffix("   -   "), onward(), why_dead())
	game.sfx("lose", null, -2.0, 0.0)


## A town won: what he did in it, kept for his funeral (see Record). Not the funeral
## itself, nor the towns kept for the tests.
func _keep_record() -> void:
	if game.level.has("coffin") or game.level_entry.get("hidden", false):
		return
	var rec := {"innocents": game.innocents, "priests_dead": int(game.stats.get("priests dead", 0))}
	if game.hanging:
		rec["condemned"] = "hanged" if game.hanging.state in ["hanged", "shot"] else "saved"
	if game.captive:   # (each town's own man: Cruz Verde's captive, Puente de Plata's striker)
		rec[game.level_entry.get("captive", {}).get("record", "captive")] = "dead" if game.captive.state == "dead" else "saved"
	if game.cargo:
		rec["carriers_dead"] = game.cargo.lost_carriers
	var named: Array = game.level.get("gangs", [])
	if named.size() == 2:
		rec["silencio_wiped"] = game.alive_in(named[0]) == 0 and game.alive_in(named[1]) == 0
	if game.level_entry.has("wiped"):   # a town that counts it a sin to leave none of them (its "wiped": the record's key)
		rec[game.level_entry["wiped"]] = game.alive_enemies() == 0
	Record.keep(game.level_entry["id"], rec)


## The end screen's count: how many of them he put down (and how many of those from
## the dirt), and any townsfolk.
func _tally() -> String:
	var n: int = game.stats.get("his kills", 0)
	var line := "%d of the gang by your hand" % n if n > 0 else "not one of the gang by your hand"
	if game.stats.get("kills while down", 0) > 0:
		line += " (%d from the dirt%s)" % [game.stats["kills while down"], ", and up again" if game.stats.has("rose from the dirt") else ""]
	return line + "   -   " + (game.hanging.line() if game.hanging else "") + (game.captive.line() if game.captive else "") \
		+ (game.cargo.line() if game.cargo else "") + (game.strongbox.line() if game.strongbox else "") + (game.bridge.line() if game.bridge else "") \
		+ _innocents_line() + _padre_line()


## The sister took him in: nobody's saying more than that.
func _padre_line() -> String:
	return "the padre: in God's hands   -   " if game.stats.has("padre taken in") else ""


func _innocents_line() -> String:
	if game.innocents == 0:
		return ""
	return "innocents shot: %d   -   " % game.innocents


## How he died and one thing to try next time, in plain words: [cause, tip]. The
## tip is hints.json's rule that fits the most of what happened (see its _doc).
func why_dead() -> PackedStringArray:
	var d: Dictionary = game.player.death
	var how: String = d.get("how", "shot")
	var by: Actor = d.get("by")
	var cause := "Shot."
	match how:
		"bled":
			cause = "Bled out."
		"blast":
			cause = "Killed in a blast."
		"drowned":
			cause = "The ice went from under you."
		"own_blast":
			cause = "Caught in your own blast."
		"own_mines":
			cause = "Caught in your own mines."
		"chainfire":
			cause = "Your revolving shotgun went off all at once."
		"finished":
			cause = "Finished off by %s while you were down." % _who(by) if by else "Finished off while you were down."
		_:
			if d.get("many", false):
				cause = "Shot down with several of them firing on you."
			elif by:
				cause = "Shot by %s%s." % [_who(by), {"close": ", up close", "long": ", from long range"}.get(d.get("range", ""), "")]
	var kind: String = by.weapon.kind if by and by.weapon else ""
	var best: Dictionary = {}
	var score := -1
	for r in game.hints["death"]:
		var n := 0
		var fits := true
		for k in ["how", "guns", "range", "many"]:
			if not r.has(k):
				continue
			var ok: bool
			match k:
				"how": ok = r["how"] == how
				"guns": ok = kind in r["guns"]
				"range": ok = r["range"] == d.get("range", "")
				"many": ok = r["many"] == d.get("many", false)
			fits = fits and ok
			n += 1
		if fits and n > score:
			best = r
			score = n
	return PackedStringArray([cause, best.get("tip", "")])


## A man by his type's name, as you'd say it: "a rifleman", "an old timer", "El Jefe".
func _who(a: Actor) -> String:
	var name: String = a.tdata.get("name", "") if "tdata" in a else ""
	if name == "":
		return "one of them"
	if name.begins_with("El ") or name.begins_with("The "):
		return name
	return ("an " if name.to_lower()[0] in "aeiou" else "a ") + name.to_lower()


## What Enter does at the end of a town, on the end screen's last line.
func onward() -> String:
	if credits_due():
		return "Enter: the credits      Esc: the menu"
	if game.state == "lost":
		return "Enter: ride it again      Esc: the menu"
	if game.front.next_level().is_empty():
		return "Enter: choose where to ride      Esc: the menu"
	return "Enter: ride on to %s      Esc: the menu" % game.front.next_level()["name"]


## The funeral's over, one way or the other: he broke out and every one of them is
## down, or the earth went in over him. Then the picture's over, and the credits
## roll (a death in the fight is only a death: he rides it again).
func credits_due() -> bool:
	return game.funeral != null and (game.state == "won" or game.state == "lost" and game.stats.get("buried", false))


## The names come up over the burial ground gone dark (see Credits), the last card
## the ending's own ("out" or "buried"; by default, how the funeral just ended).
func roll_credits(how := "") -> void:
	credits = Credits.make(how if how != "" else "out" if game.state == "won" else "buried")
	game.state = "credits"
	Engine.time_scale = 1.0
	if game.music:   # (the town's score gives way to the credits' own)
		game.music.fade_away()
		game.music = null
	credits_music = Music.credits(game)
	game.front.menu.clear()
	game.hud.show_message("", "")
	game.sfx("close", null, -8.0)


## A click or a key moves the credits on a card; once the last has been read, on
## to choosing where to ride.
func credits_input() -> void:
	if credits.next():
		return
	if credits.read():
		game.ride_to(game.level_entry["id"], "levels")
