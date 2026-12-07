class_name Band
extends Node2D
## A party's band (the map's "band": where it plays from, how far it's heard, and
## the dance floor before it; Puente de Plata's yard). Three of the townsfolk on
## stools ("role": "band": a fiddle, a guitar and a cornet) play the party's vals
## round and round from where they sit, heard by distance like any noise: loud by
## the bonfire, fainter over the yard and the forecourt, and gone well before the
## river. The town's own score keeps out of its way (Music.duck): the nearer the
## stranger to a band that's playing, the quieter it goes, and none at all within
## half the band's reach.
##
## The band plays while one of them's still in his seat playing. A scream, a killing
## in front of them or a shot they hear, and they're off into the big house like the
## guests, instruments and all; the music stops, and that's the end of it for the
## night. While it plays the saloon girls take the drunk men out on the floor (see
## Civilian, "the dance", and Enemy.would_dance). Kept to knobs, so another town's
## party could have a band.
##
## And while it plays it covers the stranger's shooting, some. A man within its reach
## hears a shot from only a third as far as he would (MUFFLE), with the fiddle and
## the cornet in his ears; and a shot in the band's reach, or one he hears there,
## might be any drunk loosing off at the sky: a "?", and in a while he wanders over
## to see (Enemy.puzzled), rather than the alarm. A shot well away from the band is
## heard as anywhere else, and one right beside a man (Enemy.WAKE_NEAR) is no drunk.

const TILE := 17.9          # px: a tile of the map's grid, on the ground
const VOLUME := -4.0        # dB: the band, sat right by it
const FADE := 0.6           # s: the tune dying away as they drop their instruments
const DUCK_IN := 0.5        # of its reach: within this the score's gone quiet altogether
const MUFFLE := 1.0 / 3.0   # of a shot's earshot, for a man listening within its reach

var game: Node
var spot := Vector2.ZERO    # where it plays from
var reach := 320.0          # px it's heard
var floor_at := Vector2.ZERO   # the dance floor's middle
var floor_r := 27.0         # px round it
var playing := true
var players: Array[Civilian] = []
var tune: AudioStreamPlayer2D


func setup(g: Node, d: Dictionary) -> void:
	game = g
	name = "Band"
	spot = Iso.to_screen(Vector2(d["x"], d["y"]))
	reach = float(d.get("r", 18.0)) * TILE
	var f: Array = d.get("floor", [d["x"], d["y"] + 2.0])
	floor_at = Iso.to_screen(Vector2(f[0], f[1]))
	floor_r = float(d.get("floor_r", 1.5)) * TILE
	for c: Civilian in g.civilians:
		if c.band:
			players.append(c)
	tune = AudioStreamPlayer2D.new()
	tune.name = "Tune"
	tune.position = spot
	tune.max_distance = reach
	tune.attenuation = 1.4   # (falls away quicker than a straight line: a yard's worth, not a valley's)
	tune.volume_db = VOLUME
	var vals: Dictionary = g.meta.get("music", {}).get(d.get("tune", "puente_vals"), {})
	if vals.has("path") and ResourceLoader.exists(vals["path"]):
		tune.stream = load(vals["path"])
	add_child(tune)
	if tune.stream:
		tune.play()


func _process(_delta: float) -> void:
	if playing and not _anyone_playing():
		stop()


## One of them in his seat with his instrument going.
func _anyone_playing() -> bool:
	for c in players:
		if c.alive and c.st == Civilian.St.IDLE and c.seated:
			return true
	return false


## The music stops for good: they've had a fright, or there's nobody left to play.
func stop() -> void:
	if not playing:
		return
	playing = false
	game.stats["band stopped"] = game.clock
	if tune.playing:
		var tw := create_tween()
		tw.tween_property(tune, "volume_db", -60.0, FADE)
		tw.tween_callback(tune.stop)


## How far the town's score keeps out of the band's way at `at`: 1 within half its
## reach, falling to 0 at the edge of it; 0 once it's stopped.
func duck(at: Vector2) -> float:
	if not playing:
		return 0.0
	var d := at.distance_to(spot)
	return clampf((reach - d) / (reach * (1.0 - DUCK_IN)), 0.0, 1.0)


## Whether a spot's near enough the band to be heard over it (and so near the floor
## to go out on it from).
func hears(at: Vector2) -> bool:
	return at.distance_to(spot) < reach


## How far off a shot is heard by a man at `at`: cut to a third within the band's
## reach while it plays.
func muffled(at: Vector2, radius: float) -> float:
	return radius * MUFFLE if playing and hears(at) else radius


## Whether a shot fired at `pos`, heard at `at`, might be a drunk's at the party.
func covers(pos: Vector2, at: Vector2) -> bool:
	return playing and (hears(pos) or hears(at))


## A place on the floor for a pair to turn, clear of the other pairs' (`taken`).
func floor_spot(dice: RandomNumberGenerator, taken: Array[Vector2]) -> Vector2:
	var best := floor_at
	var best_gap := -1.0
	for i in 8:
		var p := floor_at + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(0.0, floor_r)
		var gap := INF
		for t in taken:
			gap = minf(gap, p.distance_to(t))
		if gap > best_gap and game.is_free(p):
			best = p
			best_gap = gap
	return best
