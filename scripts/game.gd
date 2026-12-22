extends Node2D
## Builds the town from data/town.json and assets/meta.json, owns the shared systems
## (physics queries, pathfinding, noise, bullets, effects, sound) and the match flow.

const LEVELS_PATH := "res://data/levels.json"
const HINTS_PATH := "res://data/hints.json"
const BUDGET := 12   # loadout points where a level names none: a good gun in each slot and a bandage
# The level picker's choice, kept over the scene reload that loads it; and where
# that reload lands ("brief" after a pick or riding on, "loadout" after a loss or starting over, "levels" after a restart).
static var chosen_level := ""
static var open_on := ""
var brief_at := 0   # when the briefing came up (wall clock: only for not reading past it on the same click)
static var ridden := {}         # the towns he's left quiet (the picker marks them), kept between sittings
static var _recalled := false   # what he chose last sitting taken from settings.json, once
var menu: Array[String] = []    # Esc's menu, while it's up (the town stands still under it)
var menu_pick := 0
var keys_open := false          # the menu's page of keys is up over it
var levels: Array = []          # the ones the picker shows
var level_entry: Dictionary = {}
var level_pick := 0             # the picker's cursor (past the towns: forgetting his record, then the way out)
var forget_armed := false       # "FORGET WHAT HE DID" taken once: again, and it's gone
var hints_armed := false        # "FORGET THE HINTS" the same
var posse_size := Posse.SIZE    # how few left before they band together (fewer, in a smaller gang)
const META_PATH := "res://assets/meta.json"
const ENEMIES_PATH := "res://data/enemies.json"
const POST_SHADER := preload("res://shaders/post.gdshader")
# The grade over the world, by the map's weather (post.gdshader's own defaults are the
# desert sun): Silencio's snow, cloud, cold and flat; the burial ground's low grey sky
# after the rain, the colour washed out of it.
const GRADES := {
	"snow": {"tint": Vector3(0.97, 1.0, 1.05), "sat": 0.62, "contrast": 0.94, "lift": 0.05},
	"grey": {"tint": Vector3(0.98, 0.99, 1.02), "sat": 0.6, "contrast": 1.02, "lift": 0.03},
}
const SUN := {"tint": Vector3(1.06, 0.99, 0.86), "sat": 0.86, "contrast": 1.08, "lift": 0.0}   # (post.gdshader's defaults: the desert sun)
const LOUD := ["colt", "coach", "rifle", "sharps", "howdah", "spencer", "musket", "bell", "boom", "firework"]
const WIND := Vector2(7, -2)   # px/s drift for smoke and dust
# How much of the town the screen shows. The art is drawn in whole screen pixels to a
# world pixel (never smeared between them), three at the least, the close, detailed
# view a 1280x720 window has always had; a bigger window shows more of the town, out
# to VIEW_CAP, and past that its pixels only grow (a monitor's size buys the stranger
# no more sight than this). The HUD is laid out on a 640x360 page, scaled whole too.
const VIEW_CAP := Vector2(860, 400)   # world pixels, the most anyone sees (wide for a 21:9 screen, 640x360 at 16:9)
const VIEW_ZOOM := 3                  # screen pixels a world pixel, at the least (bar tiny windows)
const HUD_PAGE := Vector2(640, 360)   # the HUD's own pixels, at the least

var meta: Dictionary
var enemy_data: Dictionary   # data/enemies.json: body templates, bandit types, palettes
var hints: Dictionary        # data/hints.json: what he's told when he's lost, and the first time things happen
var firsts: Firsts           # which of those first-time hints he's had (kept across sittings)
var blast_mine := false      # the blast going off now is one of the mines
var level: Dictionary
var size := 40

var world: Node2D
var decals: Decals
var brass: Brass   # the spent cases, where they fell
var rubble: Wounds.Rubble   # (what blasts knock out of the walls: not for sweeping)
var cone_layer: Node2D
var statics: Node2D
var ghost_layer: Node2D
var camera: Camera2D
var hud_layer: CanvasLayer
var hud: Hud
var post: ColorRect

var player: Player
var enemies: Array[Enemy] = []
var civilians: Array[Civilian] = []
var doors := PackedVector2Array()   # doorsteps townsfolk can run inside from
var fires: Array[Campfire] = []   # a snowbound town's campfires (see Campfire)
var night: Night = null           # a town after dark, its lights (a level's "night": see Night)
var band: Band = null             # a party's band, playing in the yard (the map's "band": see Band)
var turnout: Turnout = null       # a party's alarm in two steps (the map's "turnout": see Turnout)
var fireworks: Fireworks = null   # a party's fireworks, covering his shots while they go up (the map's "fireworks")
var river: River = null           # the river down the map, its ford and bridge (a level's "river": see River)
var houses: Array[Dictionary] = []   # a snowbound town's buildings with doors: {type, corner, doors, inside, in, chimney, windows}
var innocents := 0                  # townsfolk the hero has shot
var quiet_after := 45.0             # seconds without gunfire or a fight before the town stirs again
var last_gunfire := -1e9
var last_gunfire_at := Vector2.INF
var director: Director = null   # a level's waves, if it has any
var snowfall: Snowfall = null   # a snowy map's weather (see Snowfall), if it has any
var drifts: Drifts = null       # and the snow covering the dead (see Drifts)
var puddles: Puddles = null   # the rain's puddles (see Puddles), if it's raining
var footprints: Footprints = null   # and the tracks everyone leaves in its snow
var sight := 1.0                # of a man's sight the weather leaves him (Snowfall: snow, a squall)
var wind_player: AudioStreamPlayer
var music: Music = null   # the level's score, if levels.json gives it one (see Music)
var credits_music: AudioStreamPlayer = null   # the end credits' own piece, once they roll
var sun_wind: AudioStreamPlayer   # the wind, back as the funeral's rain clears (see Snowfall.clear)
var hanging: Hanging = null     # a man on the gallows to save, if the level has one
var captive: Captive = null     # a man tied to a pole, if the level has one
var cargo: Cargo = null         # the arms to be carried off, if the level has them (it's won at the wagon)
var mgun: MGun = null           # a machine gun for him, if the map has one
var minefield: Minefield = null # ground mined round his breastwork, and the plunger, if the map has them
var strongbox: Strongbox = null # the outlaws' gold to ride off with, if the map has it (Silencio); Puente de Plata's powder
var bridge: Bridge = null       # the bridge to blow, if the map has one (Puente de Plata: see Bridge)
var coffin: Coffin = null       # his own, at his funeral, with him in it (the map's "coffin")
var funeral: Funeral = null     # the burial as it runs, the sermon and the shovels (the map's "grave")
var arms: Arms = null           # where the funeral guests left their long guns (the map's "arms")
var deaths: PackedFloat32Array = []   # game.clock at each of the gang's dead, for "how fast are they falling"
# A big battle's smoke and chaos (the map's "haze": [range, spread]): the army's guns
# reach so far and throw so wide of what they would (the stranger's don't: he's seen
# it all before).
var haze := Vector2.ONE
# A gang with a coordinator (El General: "coordinator" in his type) fights to his
# orders while he lives: the alarm sends men out and falls back on a holdout. Down
# he goes, and it's over: no more orders, every man shaken, the faint-hearted run.
# (Each gang's own: see `gangs`. This is the one gang's, or the unnamed one's.)
var leaderless: bool:
	get: return gangs[""]["leaderless"]
	set(v): gangs[""]["leaderless"] = v
var flags: Array[Dictionary] = []   # colours lying in the dirt: {at, rec}
var said_line := false   # the level's line, said
const FLAG_SEEN := 300.0    # px: men this near see the colours go down (or up again)
const FLAG_RAISE := 340.0   # px: a regular this near runs to raise them
const FLAG_BREAKS := 0.4    # chance a leva who sees them go down loses heart
const GUN_FEAR_NEAR := 90.0 # px: men this near one the machine gun cuts down take fright
const GUN_FEAR_SEEN := 300.0   # px from the stranger: near enough for him to see it, on screen or not
var _quiet := 0.0
var graves := PackedVector2Array()
var to_mourn: Array[Dictionary] = []
var old_graves := PackedVector2Array()   # the long dead, for the families to go round
var open_graves: Array[Dictionary] = []  # graves being dug, each with its coffin waiting
const GRAVES := ["cross", "headstone", "headstone_b", "mound"]
const FLAT := ["stone_circle"]   # things on the ground people walk across, drawn under them
# Guns lying about: {kind, sprite, at, under (the body it fell with, or null),
# ammo (the cartridges dropped beside it: a Pickup, or null), ammo_kind, claimed_by,
# weapon (how it was left loaded, if known), his (the stranger put it down)}
var loose_guns: Array[Dictionary] = []
var at_feet: Dictionary = {}   # the gun the stranger's standing over, his to take (F)
# The gang's reserve, drinking in the den (the saloon) until the shooting comes close
# and loud enough (heat), or a runner fetches them. Silence the street first and
# they never come; once out, they have to die too.
const DEN_EAR := 450.0       # px from the den door: gunfire this close heats it up
const DEN_HEAT := 7.0        # this much heat (about a shot each) and out they come
const DEN_COOL := 0.25       # heat lost a second
const RUNNER_AFTER := 3.0    # seconds of fighting before someone runs for help
const RUNNER_CD := 15.0      # after a runner falls, before another goes
var den := {}
# Where the stranger has been shooting from: spots, each a cluster of the places he
# fired from (the corners of one small house count as one spot, as does turning
# from side to side). Bandits who've seen him peek out of one twice hold their aim
# on it; the kills from each are counted too.
const SPOT_SPAN := 90.0      # px from a spot's centre that still counts as it
const SPOT_LINK := 50.0      # or this close to any place he fired from there
const PEEK_GAP := 1.5        # s without a shot before the next one is a new peek
const SPOT_FORGET := 35.0    # s unused and the gang forgets it
const SPOT_HOT := 2          # peeks before they start watching it
const WATCHERS := 2          # at most this many on one spot; the rest keep moving
var fire_spots: Array[Dictionary] = []
# Dynamite: thrown at a firing spot the stranger has killed from, one stick at a time.
const DYN_KILLS := 2         # kills from one spot before it's worth a stick
const DYN_FRESH := 8.0       # s: he has to have fired from there this recently
const DYN_CD := 20.0         # s after a blast before anyone lights another
const THROW_MIN := 100.0     # px: never close enough to catch it himself
const THROW_MAX := 220.0
var lit: Array[Dynamite] = []
var pesos_heard: Array = []   # [{at, t}]: where money's fallen from the sky lately (see peso_landed)
var dyn_cd := 0.0
# Cover that wears: crates, barrels, coffins, troughs and wagons take the rounds that
# hit them, look shot up past half, and fall to a heap of boards (no longer cover,
# nor in anyone's way). A damaged trough leaks. Toughness decides which rounds go
# straight through (a Winchester through a crate, a Sharps through a barrel too).
const PROP_HP := {"crate": 9, "coffin": 8, "barrel": 12, "trough": 21, "wagon": 33, "wagon_over": 33, "covered_wagon": 33, "nest_x": 120, "nest_y": 120, "crate_stack": 16,
	"upturned_n": 7, "upturned_s": 7, "upturned_e": 7, "upturned_w": 7, "keg": 1, "dyn_crate": 1}
const PROP_TOUGH := {"crate": 1, "coffin": 1, "barrel": 2, "trough": 3, "wagon": 3, "wagon_over": 3, "covered_wagon": 3, "nest_x": 3, "nest_y": 3, "crate_stack": 2,
	"upturned_n": 1, "upturned_s": 1, "upturned_e": 1, "upturned_w": 1, "keg": 9, "dyn_crate": 9}
# Props that go up when hit (see Charge): anyone's round, or a blast close by.
const EXPLOSIVE := ["keg", "dyn_crate"]
const CHAIN := Vector2(0.15, 0.35)   # s: a keg in reach of a blast goes up this soon after
const WOUND_RAYS := 40               # rays fanned out from a blast to find the walls it marks
const RUNS_FROM := 2                 # rank: officers know a lit keg when they see one, and run
const SPOT_STICK := 0.35             # chance one of the rest sees the stranger's stick land in time
var charges: Array[Charge] = []
const BANDAGE_DROP := 0.2     # chance a dead man leaves a bandage he hadn't used
const PESO_DROP := 0.25       # chance a dead man's pockets give up a peso
const PESO_START := 3         # pesos the stranger rides in with
const PESO_EAR := 140.0       # px: how far off a peso's clink is heard
const PESO_SPOT := 120.0      # px: pesos landing this close together are the same trick
const PESO_MEMORY := 90.0     # s the gang remembers money falling from the sky there
const STICK_DROP := 0.5       # and the dynamite he hadn't thrown
var loot_rng := RandomNumberGenerator.new()
var peso_rng := RandomNumberGenerator.new()   # (the pesos: a dead man's, the clink of a tossed one)
var litter_rng := RandomNumberGenerator.new()   # (how last night's bottles lie)
var rise_rng := RandomNumberGenerator.new()     # (what they say when he gets up out of the dirt)
var scars: Array[Dictionary] = []   # damage for the mayor to tut over: {at, seen, prop}
# Blood trails: every drop a wounded man leaves. The gang can follow the stranger's.
const TRAIL_FRESH := 45.0   # s a drop stays a lead worth following
const TRAIL_SEE := 170.0    # px: a bandit notices a drop this close (in view)
const TRAIL_CLOSE := 70.0   # px: following a trail, he picks up the next drop this close anywhere round him
const DRAG_FRESH := 10.0    # s a dragged body's smear stays a lead (it's thin, and soaks into the dirt)
const DRAG_SEE := 80.0      # px: and a bandit has to be this near to notice it
var trails: Array[Dictionary] = []   # {at, t, player}
const CORNER_NEAR := 60.0   # px: how close to his spot the corner they shoot at must be
var blood_pools: Array[Dictionary] = []   # where bandits fell: {at, body, known (who's seen it bare)}
# Things gunfire breaks that are no cover at all: window panes, porch lanterns,
# tables of bottles, chairs, clay jars. Each hit moves one a look further gone.
const FRAGILE_R := {"olla": 5.0, "chair": 5.0, "table": 7.0, "lantern": 4.0, "coop": 9.0, "hencrate": 6.0,
	"sign": 7.0, "laundry": 6.0}
# Hanging signs swing when hit (a damped pendulum, a baked frame per angle); the
# third round parts a chain. Washing flaps; the first round holes it, the third
# tears it off the line.
const SIGN_REST := 3          # (frames: 7 angles of swing, then hanging askew)
const SIGN_STEP := 0.17       # rad between swing frames
const SIGN_K := 12.0          # pull back to the vertical (a swing of about two seconds)
const SIGN_DAMP := 1.4
const SIGN_KICK := 3.2        # rad/s a round sets it going
const SIGN_HITS := 3
const LAUNDRY_HITS := 3
var swinging: Array[Dictionary] = []   # signs on the move
var laundry: Array[Dictionary] = []
static var wind_rng := RandomNumberGenerator.new()   # (the breeze in the washing: the town's dice stay as seeded)
const HENS_IN := {"coop": 4, "hencrate": 3}   # shut in, till a round lets them out
const HENS_OUT := 2                           # pecking about each coop from the start
var hens: Array[Chicken] = []
var fragile: Array[Dictionary] = []   # {kind, at, state, last, sprite, body, (glass: a, b, z, shutter)}
var props: Array[Dictionary] = []   # {kind, sprite, body, g, fp, hp, state, cells, covers}
var _solid := {}                    # cell -> how many things block it   # {centre, points (newest first), peeks, kills, last_t}                # {door, sprite, squad, heat, rallied, cause, spawn_t, runner, runner_cd, fight_t, alarm}   # fresh graves: {at, mourners, done}
var verdict_t := 0.0                # a sin of his on screen for a moment ("AN INNOCENT"...)
var verdict_title := ""
var verdict_sub := ""
const GHOST_THREAT := Color(1.0, 0.36, 0.26, 0.5)   # a known bandit behind a building
const GHOST_TOWN := Color(0.86, 0.82, 0.72, 0.5)    # anyone else: townsfolk, or so they seem
var buildings: Array[Dictionary] = []
var placed: Array[Dictionary] = []   # every object put down from the map: {type, g, sprite, body, cells, covers}
var _chunk_groups := 0   # (the pieces of each long thing placed so far, counted)
var shutters: Array[Shutter] = []
var cover_points := PackedVector2Array()
var astar := AStarGrid2D.new()

var state := "title"   # title, levels, brief, loadout, play, won, lost, credits (after the funeral); riding (to riding_to) as the scene reloads
var credits: Credits = null   # the end credits, while they roll
var riding_to := ""
var built_from := 0   # wall clock as the town began to build (for the log's line only: see _log_load)
static var picked: Array[String] = ["colt", "coach"]   # the loadout screen's choice (a gun a slot at most), kept across restarts
var start_guns: Array = Player.ORDER   # what he rides in with (tests: all three)
static var kit: Array[String] = ["bandage", "dynamite"]   # the kit bought on the loadout screen, kept too
var start_kit: Array = []      # the kit he rides in with...
var kit_chosen := false        # ...once he's come through the loadout screen (tests keep the level's own)
var shake := 0.0
var hurt_fx := 0.0
var alerted_once := false
var player_fired := false
var title_t := 0.0
var closeup_left := 0.0   # seconds of the stand-off still to run, in unscaled frame time
const FINISHERS := 2      # at most this many walking up to finish the stranger off
var down_slow := 0.0      # the moment he goes down, slowed (unscaled seconds left)
var heart_t := 0.0
var finish_cd := 3.0
var last_twang := -100.0   # (game time: a wall clock here would let machine load decide the dice)
var end_time := 0
var start_time := 0

## Every sprite loaded, by path, kept across reloads (static): trying a town again, or
## riding to one that shares men with this, loads nothing twice. Each town lets go of
## what it doesn't use as it comes up (see _keep_sprites), so it never holds two towns.
static var _textures := {}
var _up_front := {}   # sprite_paths(), as a set: what tex() expects to have been asked for already
var _town_parts := {}   # town_parts(), worked out once a town
var late_sprites: Array[String] = []   # sprites asked for that weren't loaded up front (each a stall in play)
var tex_scale := 0.5   # sprites carry 2x detail; world units stay 32x16 per tile
var _streams := {}
var _args := {}
var _shot_done := false
var _rattled := false
# What the gang knows about the stranger: when anyone last saw him or heard him
# fire, and where. Covering fire needs a fresh reason; stale knowledge only earns
# the odd harassing shot, and then silence.
const FRESH := 5.0       # seconds a sighting stays a reason to suppress
const HARASS_UNTIL := 12.0
const HARASS_EVERY := 3.0
var clock := 0.0         # game time in seconds (physics frames, so tests can run fast)
var seen_at := -100.0
var seen_pos := Vector2.ZERO
var harass_cd := 0.0
var posse: Posse   # the last few bandits, once they band together
var stats := {}   # counts of AI events ("orders covering fire", "panic shot"...)


func _ready() -> void:
	built_from = Time.get_ticks_msec()
	Screen.open()   # (full screen, if that's how he left it)
	if not Engine.has_meta("fixed_seed"):   # tests seed the RNG themselves
		randomize()
		Shutter.rng.randomize()
		Chicken.rng.randomize()
		Smoulder.rng.randomize()
		Cargo.rng.randomize()
		Enemy.assault_rng.randomize()
		MGun.rng.randomize()
		Minefield.rng.randomize()
		Strongbox.rng.randomize()
		Snowfall.rng.randomize()
		Civilian.guest_rng.randomize()
		Civilian.party_rng.randomize()
		Civilian.dance_rng.randomize()
		Turnout.rng.randomize()
		Turnout.follow_rng.randomize()
		Fireworks.rng.randomize()
		Night.dawn_rng.randomize()
		Enemy.feud_rng.randomize()
		Enemy.gasp_rng.randomize()
		wind_rng.randomize()
		loot_rng.randomize()
		Enemy.rabble_rng.randomize()
		Enemy.return_rng.randomize()
		Enemy.schofield_rng.randomize()
		Enemy.henry_rng.randomize()
		Enemy.pump_rng.randomize()
		Enemy.champion_rng.randomize()
		Enemy.rollingblock_rng.randomize()
		Enemy.revolving_rng.randomize()
		Weapon.chain_rng.randomize()
		Weapon.rammer_rng.randomize()
		Wounds.rng.randomize()
		Civilian.rng.randomize()
		Civilian.flirt_rng.randomize()
		Civilian.wood_rng.randomize()
		Enemy.warm_rng.randomize()
		Charge.rng.randomize()
		Chicken.voice.randomize()
		Shutter.voice.randomize()
		litter_rng.randomize()
		rise_rng.randomize()
		Hanging.rng.randomize()
		Captive.rng.randomize()
		Brass.rng.randomize()
		Enemy.peso_rng.randomize()
		Enemy.habit_rng.randomize()
		Enemy.party_rng.randomize()
		Enemy.shelter_rng.randomize()
		Enemy.wake_rng.randomize()
		Coffin.rng.randomize()
		Arms.rng.randomize()
		peso_rng.randomize()
	else:
		Shutter.rng.seed = 7
		Chicken.rng.seed = 11
		Enemy.gasp_rng.seed = 13
		wind_rng.seed = 17
		loot_rng.seed = 19
		Enemy.rabble_rng.seed = 23
		Enemy.return_rng.seed = 29
		Enemy.schofield_rng.seed = 31
		Enemy.henry_rng.seed = 89
		Enemy.pump_rng.seed = 97
		Enemy.champion_rng.seed = 37
		Enemy.rollingblock_rng.seed = 41
		Enemy.revolving_rng.seed = 179
		Weapon.chain_rng.seed = 173
		Weapon.rammer_rng.seed = 181
		Wounds.rng.seed = 41
		Civilian.rng.seed = 43
		Civilian.flirt_rng.seed = 127
		Civilian.wood_rng.seed = 139
		Enemy.warm_rng.seed = 149
		Charge.rng.seed = 151
		Chicken.voice.seed = 157
		Shutter.voice.seed = 163
		litter_rng.seed = 47
		rise_rng.seed = 61
		Hanging.rng.seed = 53
		Brass.rng.seed = 73
		Captive.rng.seed = 59
		Smoulder.rng.seed = 67
		Cargo.rng.seed = 71
		Enemy.assault_rng.seed = 73
		MGun.rng.seed = 79
		Minefield.rng.seed = 83
		Strongbox.rng.seed = 101
		Snowfall.rng.seed = 103
		Civilian.guest_rng.seed = 163
		Enemy.feud_rng.seed = 107
		Enemy.peso_rng.seed = 109
		Enemy.habit_rng.seed = 131
		Enemy.party_rng.seed = 167
		Enemy.shelter_rng.seed = 137
		Enemy.wake_rng.seed = 149
		Coffin.rng.seed = 151
		Arms.rng.seed = 157
		peso_rng.seed = 113
		Night.rng.seed = 181
		River.rng.seed = 191
		Civilian.party_rng.seed = 197
		Civilian.dance_rng.seed = 199
		Turnout.rng.seed = 211
		Bridge.rng.seed = 229
		Turnout.follow_rng.seed = 223
		Fireworks.rng.seed = 227
		Night.dawn_rng.seed = 233
		Enemy.visit_rng.seed = 239
	_parse_args()
	_recall()
	_setup_input()
	meta = _load_json(META_PATH)
	enemy_data = _load_json(ENEMIES_PATH)
	hints = _load_json(HINTS_PATH)
	firsts = Firsts.new(hints["first"])
	_load_level()
	for path in sprite_paths():
		_up_front[path] = true
	_keep_sprites()
	size = int(level["size"])
	if level.has("haze"):
		haze = Vector2(level["haze"][0], level["haze"][1])
	tex_scale = float(meta.get("tex_scale", 1.0))
	_build_world()
	_spawn_actors()
	if level_entry.has("night"):
		night = Night.new()
		add_child(night)
		night.setup(self, level_entry["night"])
	if level.has("band"):
		band = Band.new()
		add_child(band)
		band.setup(self, level["band"])
	if level.has("turnout") and not Engine.has_meta("no_turnout"):
		turnout = Turnout.new()
		add_child(turnout)
		turnout.setup(self, level["turnout"])
	if level.has("fireworks") and not Engine.has_meta("no_fireworks"):
		fireworks = Fireworks.new()
		add_child(fireworks)
		fireworks.setup(self, level["fireworks"])
	if (level_entry.has("waves") and not Engine.has_meta("no_waves")) or level.has("sleepers") \
			or (level.has("camps") and not Engine.has_meta("no_camps")):   # (tests of the cargo leave the army out)
		director = Director.new()
		director.setup(self, level_entry.get("waves", []), level_entry.get("waves_from", "") == "first_shot")
		add_child(director)
	if DisplayServer.get_name() == "headless":
		get_tree().root.size = Vector2i(1280, 720)   # (no window to fit: a test plays in the one the game was made for)
	_build_overlay()
	start_time = Time.get_ticks_msec()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_setup_audio()
	for k in meta["sfx"]:
		_streams[k] = _takes(k)   # all up front: a first load mid-fight stalls the frame
	if DisplayServer.get_name() != "headless":
		for path in _up_front:   # the town's sprites too, for the same reason (a crate's wreck, a pool of blood...)
			tex(path)
	var wind := AudioStreamPlayer.new()   # (it and the rain are imported to loop: played again each time they ended, there was a hole in the air at every turn)
	wind.stream = load(meta["sfx"]["rain" if snowfall and snowfall.rain else "wind"])   # (the funeral's rain takes the wind's place)
	wind.volume_db = -12.0
	add_child(wind)
	wind.process_mode = Node.PROCESS_MODE_ALWAYS   # (it blows on under the menu)
	wind.play()
	wind_player = wind
	if snowfall and snowfall.clears:   # (the wind, back under the rain as it clears: see Snowfall)
		sun_wind = AudioStreamPlayer.new()
		sun_wind.stream = load(meta["sfx"]["wind"])
		sun_wind.volume_db = -80.0
		add_child(sun_wind)
		sun_wind.process_mode = Node.PROCESS_MODE_ALWAYS
		sun_wind.play()
	music = Music.make(self, level_entry.get("music", ""))
	if music:
		add_child(music)
	sfx("bell", null, -4.0, 0.0)
	if _args.has("guns"):
		start_guns = Array(_args["guns"].split(",")).filter(func(k): return Player.SLOT.has(k))
	if _args.has("credits") and chosen_level == "":   # debug: straight to the end credits (once: after them, the picker as usual)
		hud.hide_title()
		roll_credits("buried" if _args["credits"] == "buried" else "out")
	elif _args.has("skip-title"):
		begin()
	elif _args.has("freeze"):
		hud.hide_title()   # debug: look around town with everyone standing still
	elif open_on == "loadout":
		_to_loadout()
	elif open_on == "brief":
		_to_brief()
	elif open_on == "levels":
		_to_levels()
	open_on = ""
	if DisplayServer.get_name() != "headless":
		_log_load(Time.get_ticks_msec() - built_from)


## One line in the log (godot.log, in the user data folder) as each town comes up: the
## card, how long the town took, and the video memory it ended up holding. The Windows
## release once went down in every town but San Miguel and left nothing to say why; a
## crash now leaves the card and the memory just before it. (Wall clock: for the log only.)
func _log_load(ms: int) -> void:
	for i in 2:   # (the sprites reach the card over the next frame)
		await get_tree().process_frame
	print("Town up: %s on %s (%s): %.0f MB of sprites, %.0f MB of video memory in all, built in %d ms" % [
		level_entry["id"], RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(),
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, ms])


## Where the stranger's wanted ([world position, name] each), from whatever the level
## asks of him: the gallows, his partner, the carriers, the gold and his horse. The
## HUD points them out as he rides in, and while Tab's held.
func marks() -> Array:
	var out := []
	for o in [hanging, captive, cargo, strongbox, bridge]:
		if o:
			out.append_array(o.marks())
	return out


## How many of them he's still to deal with: those on their feet, and every man still
## to come down the roads (the funeral's weather clears as it falls: see Snowfall).
func gang_left() -> int:
	return alive_enemies() + (director.still_to_come() if director else 0)


## Few enough left, and no more coming: the last of them band together (see Posse).
func _maybe_posse() -> void:
	if posse == null and level.get("posse", true) and alive_enemies() <= posse_size and alive_enemies() > 0 \
			and (director == null or director.all_in()):   # (the funeral's: every faction's help in first)
		posse = Posse.new(self)
		posse.form()


## The game's first moment this sitting: the guns and kit he chose, the towns he
## left quiet and the town he rode to last, as he left them (Screen's settings.json,
## which a browser keeps in the page's own storage). Then a reload of the page or a
## start of the game picks up where he was. A --level on the command line still wins.
func _recall() -> void:
	if _recalled:
		return
	_recalled = true
	var d := Screen.kept()
	var guns: Array[String] = []
	for k in d.get("guns", []):
		if k is String and Player.SLOT.has(k) and not k in Player.TROPHIES \
				and guns.all(func(g): return Player.SLOT[g] != Player.SLOT[k]):   # (one a slot)
			guns.append(k)
	if not guns.is_empty():
		picked = guns
	if d.get("kit") is Array:
		kit.assign(d["kit"].filter(func(k): return k in ["bandage", "dynamite"]))
	for id in d.get("quiet", []):
		if id is String:
			ridden[id] = true
	if d.get("town") is String and not _args.has("level") and not _args.has("credits"):
		chosen_level = d["town"]


## What he's chosen, kept for next time (nothing under the tests: see Screen).
func _remember() -> void:
	Screen.keep({"guns": picked, "kit": kit, "quiet": ridden.keys(), "town": level_entry.get("id", "")})


## The level: the one the tests ask for, or named on the command line (--level=id),
## or picked last, or the first. A shuffled one deals its gang out over the map's
## guard posts, and a smaller or larger gang has a reserve and a posse to match.
func _load_level() -> void:
	var all: Array = _load_json(LEVELS_PATH)["levels"]
	levels = all.filter(func(l): return not l.get("hidden", false))
	var want: String = Engine.get_meta("level", chosen_level if chosen_level != "" else _args.get("level", "funeral" if _args.has("credits") else ""))
	level_entry = all[0]
	for l in all:
		if l["id"] == want:
			level_entry = l
	level_pick = maxi(0, levels.find(level_entry))
	level = _load_json(level_entry["map"])
	if level.has("skin"):   # Silencio's town is San Miguel's under snow: the same things, baked white on top
		for m in meta["objects"].values():
			var sk: Dictionary = m.get("skins", {}).get(level["skin"], {})
			for k in sk:
				m[k] = sk[k]
	if level_entry.has("count"):   # (dealt out once the town's built: see _spawn_actors)
		var n := int(level_entry["count"])
		var gang: Array = level["enemies"]
		posse_size = clampi(roundi(Posse.SIZE * n / float(gang.size())), 3, Posse.SIZE)
		if level.has("reserve"):
			var squad: Array = level["reserve"]["squad"]
			var k := clampi(roundi(squad.size() * n / float(gang.size())), 2, 8)
			level["reserve"]["squad"] = range(k).map(func(i): return squad[i % squad.size()])


## `n` bandits on the map's guard posts, the count the seed: the same count, the
## same town. The mix of men is the map's own gang scaled to `n` (one El Jefe,
## always), each put where he suits (the boss at the boss's post, those passing as
## townsfolk on a porch, riflemen with a view), and kept apart as far as the posts allow.
static func shuffled_gang(lv: Dictionary, n: int, usable := Callable()) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var classic: Array = lv["enemies"]
	var share := {}
	for e in classic:
		share[e["kind"]] = share.get(e["kind"], 0) + 1
	var kinds: Array = []
	var rest: Array = []   # [fraction left over, kind]
	for k in share:
		var want: float = share[k] * n / float(classic.size())
		if k == "jefe":
			want = 1.0
		for i in int(want):
			kinds.append(k)
		rest.append([want - int(want) + rng.randf() * 0.01, k])
	rest.sort_custom(func(a, b): return a[0] > b[0])
	var i := 0
	while kinds.size() < n:
		if rest[i % rest.size()][1] != "jefe":
			kinds.append(rest[i % rest.size()][1])
		i += 1
	kinds = kinds.slice(0, n)
	var order := {"boss": 0, "porch": 1, "lookout": 2}
	kinds.sort_custom(func(a, b): return order.get(_post_tag(a), 3) < order.get(_post_tag(b), 3))
	var posts: Array = lv["posts"].filter(func(p): return not usable.is_valid() or usable.call(p))
	for j in range(posts.size() - 1, 0, -1):   # shuffled by the count's own dice
		var k := rng.randi_range(0, j)
		var t = posts[j]
		posts[j] = posts[k]
		posts[k] = t
	var out: Array = []
	for kind in kinds:
		var tag := _post_tag(kind)
		var pick: Dictionary = {}
		for spacing in [6.0, 4.0, 2.0, 0.0]:
			for pass_ in 2:   # a post of his own kind first, then any (but the boss's or a porch)
				for p in posts:
					var fits: bool = p["tag"] == tag if pass_ == 0 else not p["tag"] in ["boss", "porch"]
					if fits and out.all(func(q): return Vector2(q["x"], q["y"]).distance_to(Vector2(p["x"], p["y"])) >= spacing):
						pick = p
						break
				if not pick.is_empty():
					break
			if not pick.is_empty():
				break
		if pick.is_empty():
			break   # (more bandits than posts)
		posts.erase(pick)
		var e: Dictionary = pick.duplicate()
		e.erase("tag")
		e["kind"] = kind
		out.append(e)
	return out


## A guard post a man can stand at (and walk, if it's a patrol): on open ground.
func usable_post(p: Dictionary) -> bool:
	var pts: Array = [[p["x"], p["y"]]] + p.get("patrol", [])
	return pts.all(func(q): return is_free(Iso.to_screen(Vector2(q[0], q[1]))))


static func _post_tag(kind: String) -> String:
	match kind:
		"jefe", "general":
			return "boss"
		"gambler", "saloon_girl":
			return "porch"
		"rifleman", "poacher", "tirador":
			return "lookout"
	return "street"


## The sprites loaded up front, before the stranger rides in, so none is first
## needed in the middle of a fight: the town's own ground, the bodies of everyone who
## might walk into it (town_templates), and all the small things every town shares
## (the props, the guns in the dirt, the blood, the cards). Another town's ground and
## another town's men stay on the disk: all of them at once came to 3.6 GB of video
## memory, more than many a card has.
func sprite_paths() -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for k in meta:
		if k != "chars" and not k.begins_with("ground"):
			_sprite_walk(meta[k], out, seen)
	_sprite_walk(_ground_meta(), out, seen)
	var fallen: String = level.get("ground", "ground") + "_fallen"   # (the river where a blown bridge was: see Bridge)
	if level.has("bridge") and meta.has(fallen):
		_sprite_walk(meta[fallen], out, seen)
	var parts := town_parts()
	for t in parts:
		for part in parts[t]:
			_sprite_walk(meta["chars"][t]["parts"][part], out, seen)
	return out


## The body templates anyone in this town might wear: the stranger's, then every sort
## of man or woman the town's data names anywhere (town_kinds), and any body it names
## outright (the train's dead, laid out in the dirt).
func town_templates() -> Array[String]:
	var out: Array[String] = [enemy_data["player"]["template"]]
	var named := {}
	_strings(level, named)
	_strings(level_entry, named)
	for k in town_kinds() + named.keys():
		var tpl: String = _kind_data(k).get("template", k)
		if meta["chars"].has(tpl) and not out.has(tpl):
			out.append(tpl)
	return out


## Every sort of man or woman the town's data names anywhere (its gang, townsfolk,
## reserves, the waves and camps, the guests, the hangman and his man, the briefing's
## who's who), and every sort those sorts name in turn. Too many costs a little
## memory; too few, a stall the first time he shows (tex warns of it).
func town_kinds() -> Array[String]:
	var types: Dictionary = enemy_data["types"]
	var civ: Dictionary = enemy_data["civilians"]["types"]
	var named := {}
	_strings(level, named)
	_strings(level_entry, named)
	var out: Array[String] = []
	var todo: Array = named.keys()
	while not todo.is_empty():
		var k: String = todo.pop_back()
		if out.has(k) or not (types.has(k) or civ.has(k)):
			continue
		out.append(k)
		var more := {}
		_strings(_kind_data(k), more)
		todo.append_array(more.keys().filter(func(m): return not out.has(m)))
	return out


func _kind_data(k: String) -> Dictionary:
	return enemy_data["types"].get(k, enemy_data["civilians"]["types"].get(k, {}))


# Which pose set a townsman's role has him in (Civilian.setup's anim_gun), by role.
const ROLE_SET := {"undertaker": "tools", "priest": "prayer", "mourner": "grief", "gunsmith": "smith",
	"mayor": "mayor", "carpenter": "carpentry", "sweeper": "broom", "henwife": "broom", "keeper": "keeper",
	"sister": "nun", "barber": "barber", "visitor": "grief", "digger": "spade", "woodcutter": "woodcut",
	"condemned": "bound", "leader": "mayor", "reveller": "glass", "waiter": "tray"}


## What a town loads of each body's sheet (template -> part names): the legs and
## deaths ("body"), and the part for every gun or pose set a man wearing it can come
## to hold in this town, and no other. The bake gives each body every gun its sorts
## carry anywhere (chars.template_guns): the company's men their torches and lanterns,
## the revolution's the rabble's horse pistols, and so on. Here it's only what this
## town's sorts carry (their loadouts and every choice in them, the Schofield for a
## Colt and the rest: Enemy.setup), the guns its waves hand out, the lanterns and
## torches of a night, the funeral's pistols and empty hands at the grave, and for the
## stranger every gun on his card, every gun the town's men can drop, the racks', and
## the revolver in his boot. tests/test_parts.gd holds it to what the men really
## carry in every town on the picker; a part missed still loads when it's first shown,
## with a warning (a stall: see tex).
func town_parts() -> Dictionary:
	if not _town_parts.is_empty():
		return _town_parts
	var guns := {}   # template -> {gun: true}
	var kinds := town_kinds()
	var placed: Array = level.get("enemies", [])
	var armed := {}   # the sorts a camp sends in, come armed for it (Director: "armed")
	for gang in level.get("camps", {}):
		for k in level["camps"][gang].get("kinds", []):
			armed[k] = true
	for k in kinds:
		if enemy_data["types"].has(k):
			var t := enemy_type(k)
			var mine := {}
			if level.has("arms") and not t.get("armed", false):
				_guest_guns(t, mine)
				if armed.has(k):
					_type_guns(t, mine)
			else:
				_type_guns(t, mine)
			_wants(guns, t["template"], mine.keys())
		else:
			var c: Dictionary = enemy_data["civilians"]["types"][k]
			var role: String = c.get("role", "")
			var sets: Array = ["unarmed"]   # (Civilian.setup: his hands his own again, whatever he was at)
			if role == "band":
				sets.append(c.get("instrument", "fiddle"))
			elif role == "carrier":
				for ld in [c.get("load", "case"), c.get("then", "")]:
					if ld != "":
						sets.append(Civilian.CARRY_SET.get(ld, ld))
			elif ROLE_SET.has(role):
				sets.append(ROLE_SET[role])
			_wants(guns, c["template"], sets)
	# the waves' own guns ("arms"), for whoever may walk in with them
	var sets_by_name: Dictionary = _load_json("res://data/levels.json").get("arms", {})
	var wave_kinds: Array = level.get("wave_kinds", {}).keys()
	if wave_kinds.is_empty():
		wave_kinds = placed.map(func(e): return e["kind"])
	for w in level_entry.get("waves", []):
		for gr in w["groups"]:
			var arms = gr.get("arms", w.get("arms", []))
			if arms is String:
				arms = sets_by_name[arms]
			for k in gr.get("kinds", wave_kinds):
				var t := enemy_type(k, {"loadouts": arms})
				var mine := {}
				for o in arms:
					_option_guns(t, o, mine)
				_wants(guns, t["template"], mine.keys())
	# a night's lanterns and torches (Night), and the funeral's empty hands at the grave
	for e in placed:
		var t := enemy_type(e["kind"], e)
		if level_entry.has("night"):
			if t.get("torch", false) or t.get("torches", false):
				_wants(guns, t["template"], ["torch"])
			if t.get("lantern", level_entry["night"].get("patrol_lanterns", true) and e.get("patrol", []).size() > 1):
				_wants(guns, t["template"], ["lantern"])
		if t.get("mourning", false):
			_wants(guns, t["template"], ["unarmed"])
	# the stranger: his card, whatever the town's men can drop, the racks, his boot
	var his: Array = level_entry.get("guns", [])
	if his.is_empty():
		for slot in Player.ORDER:
			his.append_array(Player.choices(slot))
	his = his + Player.BOOT_GUNS
	for tpl in guns:
		for g in guns[tpl]:
			if Weapon.DATA.has(g):
				his.append_array(Weapon.DATA[g].get("drops", [g]))
	if level.has("arms"):
		for place in Arms.KINDS:
			his.append_array(Arms.KINDS[place].keys())
	if level.has("mg"):
		his.append("mgun")
	if level.has("strongbox"):
		his.append("strongbox")
	if level.has("bridge"):
		his.append("powder")
	_wants(guns, enemy_data["player"]["template"], his)
	for tpl in town_templates():
		var have: Dictionary = meta["chars"][tpl]["parts"]
		_town_parts[tpl] = ["body"] + guns.get(tpl, {}).keys().filter(func(g): return have.has(g) and g != "body")
	return _town_parts


func _wants(guns: Dictionary, tpl: String, more: Array) -> void:
	if not guns.has(tpl):
		guns[tpl] = {}
	for g in more:
		guns[tpl][g] = true


## Every gun a man of type `t` can come out with (Enemy.setup): his loadout or any
## of his loadouts, a Schofield for a Colt and the rest, a gun hidden or a strongbox
## fetched, the colours.
func _type_guns(t: Dictionary, out: Dictionary) -> void:
	_option_guns(t, {"guns": t["loadout"]}, out)
	for o in t.get("loadouts", []):
		_option_guns(t, o, out)
	if t.get("concealed", false):
		out["unarmed"] = true
	if t.get("fetches", false):
		out["strongbox"] = true
	if t.get("flag", ""):
		out["banner"] = true
		out["navy"] = true


## A guest's at a town where they've left their long guns with the horses (the map's
## "arms": the funeral): only his pistol on him, or a Navy if he never carried one,
## and the one long gun he goes back for (Enemy.setup, "stowed"; Arms).
func _guest_guns(t: Dictionary, out: Dictionary) -> void:
	var all: Array = t["loadout"].duplicate()
	var options: Array = t.get("loadouts", [])
	for o in options:
		all.append_array(o["guns"])
	var longs := all.filter(func(g): return not g in Enemy.PISTOLS)
	if not longs.is_empty():
		out[longs[0]] = true
	if options.is_empty():
		options = [{"guns": t["loadout"]}]
	options = options.filter(func(o): return o["guns"][0] in Enemy.PISTOLS)
	if options.is_empty():
		var short: Array = t["loadout"].filter(func(g): return g in Enemy.PISTOLS)
		options = [{"guns": short if not short.is_empty() else ["navy"]}]
	for o in options:
		for g in o["guns"]:
			out[g] = true
			if g == "colt" and float(t.get("schofield", Enemy.SCHOFIELD)) > 0.0:
				out["schofield"] = true


func _option_guns(t: Dictionary, o: Dictionary, out: Dictionary) -> void:
	var guns: Array = o["guns"]
	for g in guns:
		out[g] = true
		if g == "colt" and float(t.get("schofield", Enemy.SCHOFIELD)) > 0.0:
			out["schofield"] = true
		if g == "rifle" and float(t.get("henry", Enemy.HENRY)) > 0.0:
			out["henry"] = true
		if g == "coach" and float(t.get("pump", 0.0)) > 0.0:
			out["spencer82"] = true
	var lone: bool = guns.size() == 1 and guns[0] in Enemy.PISTOLS
	if lone and float(o.get("champion", t.get("champion", 0.0))) > 0.0:
		out["champion"] = true
	if lone and float(o.get("rollingblock", t.get("rollingblock", 0.0))) > 0.0:
		out["rollingblock"] = true
	if (lone or (not guns.is_empty() and guns[0] == "coach")) and float(t.get("revolving", 0.0)) > 0.0:
		out["colt55"] = true


## The sprites kept from the last town that this one doesn't use go (the card frees
## them as the last reference does); those it shares stay loaded.
func _keep_sprites() -> void:
	for path in _textures.keys():
		if not _up_front.has(path):
			_textures.erase(path)


## Every string anywhere in `node`, keys and values both, into `out`.
static func _strings(node: Variant, out: Dictionary) -> void:
	if node is Dictionary:
		for k in node:
			out[k] = true
			_strings(node[k], out)
	elif node is Array:
		for v in node:
			_strings(v, out)
	elif node is String:
		out[node] = true


## The ground baked for this town (a map may bake its own; San Miguel's otherwise).
func _ground_meta() -> Dictionary:
	return meta.get(level.get("ground", "ground"), meta["ground"])


## The town's ground as the card takes it, [file, x in texels] each, laid side by side:
## one, or, for a ground wider than an older card can take (the funeral's, past 8192),
## strips of it (its "strips", with its whole "size").
func ground_strips() -> Array:
	var gm := _ground_meta()
	return gm.get("strips", [[gm.get("file", ""), 0]])


func _sprite_walk(node: Variant, out: Array[String], seen: Dictionary) -> void:
	if node is Dictionary:
		for v in node.values():
			_sprite_walk(v, out, seen)
	elif node is Array:
		for v in node:
			_sprite_walk(v, out, seen)
	elif node is String and node.begins_with("res://") and node.ends_with(".png") and not seen.has(node):
		seen[node] = true
		out.append(node)


## Glue and a brick-wall limiter on the master bus: gunfire can be mixed hot and
## stacked shots in a firefight stay punchy instead of clipping.
func _setup_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(bus) > 0:
		return
	var comp := AudioEffectCompressor.new()
	comp.threshold = -14.0
	comp.ratio = 3.0
	comp.attack_us = 2000.0
	comp.release_ms = 180.0
	comp.gain = 3.0
	AudioServer.add_bus_effect(bus, comp)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.3
	AudioServer.add_bus_effect(bus, lim)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var kv := s.split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


func tex(path: String) -> Texture2D:
	if not _textures.has(path):
		if not _up_front.is_empty() and not _up_front.has(path):
			push_warning("a sprite not loaded up front, loaded now: %s" % path)   # (a stall in play: see sprite_paths)
			late_sprites.append(path)
			var body := path.trim_prefix("res://assets/sprites/chars/").get_slice("/", 0)
			if Engine.has_meta("fixed_seed") and path.contains("/sprites/chars/") and _town_parts.has(body):
				# (a man of this town holding a gun it never loaded his poses for: town_parts
				# has a hole, and any test that walks into it fails, whatever it was testing;
				# a man the test brought in from another town only warns, as ever)
				print("FAIL: %s's poses not loaded up front in %s" % [path.trim_prefix("res://assets/sprites/chars/"), level_entry.get("id", "")])
		_textures[path] = load(path)
	return _textures[path]


# ------------------------------------------------------------------ input

func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"crouch": [KEY_C, KEY_CTRL], "reload": [KEY_R], "knife": [KEY_E], "bandage": [KEY_B], "throw": [KEY_G], "toss": [KEY_Q], "take": [KEY_F],
		"weapon_1": [KEY_1], "weapon_2": [KEY_2], "weapon_3": [KEY_3],
		"restart": [KEY_ENTER], "quit": [KEY_ESCAPE], "marks": [KEY_TAB],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var buttons := {"fire": MOUSE_BUTTON_LEFT, "alt": MOUSE_BUTTON_RIGHT}
	for action in buttons:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var mb := InputEventMouseButton.new()
		mb.button_index = buttons[action]
		InputMap.action_add_event(action, mb)


func _unhandled_input(event: InputEvent) -> void:
	var vp := get_viewport()   # (taken first: a pick that rides to another town takes the scene out of the tree at once)
	if event.is_action_pressed("quit"):
		_escape()
		vp.set_input_as_handled()
	elif state == "title" and (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		if Time.get_ticks_msec() - start_time > 600:
			_to_levels()
			vp.set_input_as_handled()
	elif state == "levels" and event.is_pressed():
		_levels_input(event)
		vp.set_input_as_handled()
	elif state == "loadout" and event.is_pressed():
		_loadout_input(event)
		vp.set_input_as_handled()
	elif state == "brief" and event.is_pressed() and (event is InputEventMouseButton or event is InputEventKey):
		if Time.get_ticks_msec() - brief_at > 400:   # (the click that picked the town isn't the one that reads past it)
			sfx("close", null, -8.0)
			_to_loadout()
		vp.set_input_as_handled()
	elif state == "credits" and event.is_pressed() and not event.is_echo() and (event is InputEventMouseButton or event is InputEventKey):
		credits_input()
		vp.set_input_as_handled()
	elif (state == "won" or state == "lost") and event.is_action_pressed("restart"):
		if credits_due():
			roll_credits()
		elif state == "lost":
			ride_to(level_entry["id"], "loadout")   # (straight back to the guns: try it another way)
		elif not next_level().is_empty():
			ride_to(next_level()["id"], "brief")
		else:
			ride_to(level_entry["id"], "levels")   # the last of them: choose where to ride
	elif event is InputEventMouseButton and event.pressed and player and state == "play":
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			player.wheel(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			player.wheel(-1)


func begin() -> void:
	if state != "title" and state != "loadout" and state != "levels":
		return
	if level_entry.has("guns") and not _args.has("guns") and start_guns == Player.ORDER:   # (his guns are the town's to give, unless a test gave him others)
		start_guns = level_entry["guns"].duplicate()
		start_kit = []
		kit_chosen = true
	if not start_guns.is_empty():
		player.arm(start_guns, level_entry.get("spares", true))
	if kit_chosen:
		player.bandages = 1 if "bandage" in start_kit else 0
		player.sticks = 1 if "dynamite" in start_kit else 0
	player.pesos = PESO_START
	state = "play"
	hud.hide_title()


## The title card gives way to choosing where to ride.
func _to_levels() -> void:
	state = "levels"
	hud.hide_title()


## Up and down (or W S) move the cursor, 1-9 or a click picks, Enter or Space
## takes the one under the cursor.
func _levels_input(event: InputEvent) -> void:
	if event is InputEventKey:
		match event.keycode:
			KEY_UP, KEY_W:
				level_pick = posmod(level_pick - 1, way_out() + 1)
				forget_armed = false
				hints_armed = false
				sfx("close", null, -14.0)
			KEY_DOWN, KEY_S:
				level_pick = posmod(level_pick + 1, way_out() + 1)
				forget_armed = false
				hints_armed = false
				sfx("close", null, -14.0)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				pick_level(level_pick)
			_:
				var i: int = event.keycode - KEY_1
				if i >= 0 and i < mini(9, levels.size()):
					pick_level(i)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var i: int = hud.level_hit(hud.get_local_mouse_position())
		if i >= 0:
			pick_level(i)


## What E does here besides the knife (hints.json's keys.e_also), by what the town
## has: the gallows, his partner's pole, the machine gun, the plunger, the gold, his coffin.
func e_also() -> Array:
	var has := {"gallows": hanging != null, "captive": captive != null and captive.hint == "captive",
		"captive_pole": captive != null and captive.hint == "captive_pole", "mgun": mgun != null,
		"plunger": minefield != null, "strongbox": strongbox != null and bridge == null, "coffin": coffin != null,
		"powder": bridge != null, "bridge_plunger": bridge != null, "lantern": night != null}
	var out := []
	for k in hints["keys"]["e_also"]:
		if has.get(k, false):
			out.append(hints["keys"]["e_also"][k])
	return out


## The picker's last row: after the towns, forgetting his record, forgetting the
## hints, then the way out. In a browser there's no way out to offer (quitting would
## only freeze the page): the tab's own close does that, so the hints row is the last.
func way_out() -> int:
	return levels.size() + (1 if in_browser() else 2)


## Played in a web page, not the installed game (the "web" meta plays at it in tests).
static func in_browser() -> bool:
	return OS.has_feature("web") or Engine.has_meta("web")


## This one: on to the guns if it's the town already loaded, else load it (the
## scene comes back up at the loadout). Under the towns, forgetting what he did (it
## asks again first), and leaving the game.
func pick_level(i: int) -> void:
	if i == levels.size():
		forget_record()
		return
	if i == levels.size() + 1:
		forget_hints()
		return
	if i >= levels.size() + 2:
		if not in_browser():
			get_tree().quit()
		return
	var l: Dictionary = levels[i]
	sfx("close", null, -8.0)
	if l["id"] == level_entry["id"]:
		_to_brief()
		return
	ride_to(l["id"], "brief")


## The scene comes back up with town `id`, at "brief", "loadout" or "levels". The
## riding card goes up first and is drawn before the reload starts, so the seconds a
## new town takes to load are spent looking at where he's going, not at a stuck frame.
func ride_to(id: String, at: String) -> void:
	if state == "riding":
		return
	get_tree().paused = false
	Engine.time_scale = 1.0
	chosen_level = id
	open_on = at
	riding_to = id
	Screen.keep({"town": id})   # (a reload of the page comes back to where he was riding)
	state = "riding"
	menu.clear()
	hud.hide_title()
	for i in 2:   # (one frame to draw the card, one for it to reach the screen)
		await get_tree().process_frame
	get_tree().reload_current_scene()


## The next town on the picker, or {} after the last (or a hidden one, in the tests).
func next_level() -> Dictionary:
	var i := levels.find(level_entry)
	return levels[i + 1] if i >= 0 and i + 1 < levels.size() else {}


## Esc goes back a step: the title to the picker, the guns to the picker, and the
## picker to its last row (leaving: Enter on it). In town it brings up the menu.
func _escape() -> void:
	match state:
		"title":
			_to_levels()
		"levels":
			if not in_browser():   # (no way out on a web page to send him to)
				level_pick = way_out()
			forget_armed = false
			hints_armed = false
			sfx("close", null, -14.0)
		"loadout", "brief":
			_to_levels()
			sfx("close", null, -14.0)
		"riding":
			pass   # (too late to turn back: he's on his way)
		"credits":
			ride_to(level_entry["id"], "levels")   # (enough of the names: choose where to ride)
		_:
			open_menu()


## The town stops where it is under the menu: back to it, the guns again, another
## town, or out of the game; after a win, on to the next town too.
func open_menu() -> void:
	menu.assign(["resume"])
	if state == "won" and not next_level().is_empty():
		menu.append("next")
	menu.append_array(["keys", "again", "levels"])
	if not in_browser():   # (leaving is the tab's to do in a browser)
		menu.append("quit")
	menu_pick = 0
	get_tree().paused = true
	sfx("close", null, -10.0)


func close_menu() -> void:
	menu.clear()
	keys_open = false
	get_tree().paused = false


## The menu's keys (the hud hands them on: the game's paused under it). Up and down
## and Enter, a number, or a click; Esc closes it.
func menu_input(event: InputEvent) -> void:
	if keys_open:   # (the page of keys: anything at all goes back to the menu)
		if event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton):
			keys_open = false
			sfx("close", null, -14.0)
		return
	if event.is_action_pressed("quit"):
		close_menu()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP, KEY_W:
				menu_pick = posmod(menu_pick - 1, menu.size())
				sfx("close", null, -14.0)
			KEY_DOWN, KEY_S:
				menu_pick = posmod(menu_pick + 1, menu.size())
				sfx("close", null, -14.0)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				menu_choose(menu[menu_pick])
			_:
				var i: int = event.keycode - KEY_1
				if i >= 0 and i < menu.size():
					menu_choose(menu[i])
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i: int = hud.menu_hit(hud.get_local_mouse_position())
		if i >= 0:
			menu_choose(menu[i])


func menu_choose(k: String) -> void:
	sfx("close", null, -8.0)
	match k:
		"resume":
			close_menu()
		"keys":
			keys_open = true
		"next":
			ride_to(next_level()["id"], "brief")
		"again":
			ride_to(level_entry["id"], "loadout")
		"levels":
			ride_to(level_entry["id"], "levels")
		"quit":
			if not in_browser():
				get_tree().quit()


## What Enter does at the end of a town, on the end screen's last line.
func onward() -> String:
	if credits_due():
		return "Enter: the credits      Esc: the menu"
	if state == "lost":
		return "Enter: ride it again      Esc: the menu"
	if next_level().is_empty():
		return "Enter: choose where to ride      Esc: the menu"
	return "Enter: ride on to %s      Esc: the menu" % next_level()["name"]


## The funeral's over, one way or the other: he broke out and every one of them is
## down, or the earth went in over him. Then the picture's over, and the credits
## roll (a death in the fight is only a death: he rides it again).
func credits_due() -> bool:
	return funeral != null and (state == "won" or state == "lost" and stats.get("buried", false))


## The names come up over the burial ground gone dark (see Credits), the last card
## the ending's own ("out" or "buried"; by default, how the funeral just ended).
func roll_credits(how := "") -> void:
	credits = Credits.make(how if how != "" else "out" if state == "won" else "buried")
	state = "credits"
	Engine.time_scale = 1.0
	if music:   # (the town's score gives way to the credits' own)
		music.fade_away()
		music = null
	credits_music = Music.credits(self)
	menu.clear()
	hud.show_message("", "")
	sfx("close", null, -8.0)


## A click or a key moves the credits on a card; once the last has been read, on
## to choosing where to ride.
func credits_input() -> void:
	if credits.next():
		return
	if credits.read():
		ride_to(level_entry["id"], "levels")


## A town he's chosen (or ridden on to) is told before he picks his guns: who hired
## him, the job, and who's who (the level's brief; hud._draw_brief). Starting it over
## or trying it again after a loss goes straight to the guns: he's heard it.
func _to_brief() -> void:
	if level_entry.get("brief", {}).get("who", []).is_empty():
		_to_loadout()
		return
	state = "brief"
	brief_at = Time.get_ticks_msec()
	hud.hide_title()


## The title card (or the level picker) gives way to choosing his guns.
## A town that hands him his guns (the burial ground: what's in the coffin with him)
## skips the choosing and rides straight in.
func _to_loadout() -> void:
	state = "loadout"
	if level_entry.has("guns"):
		begin()
		return
	_fit_budget()
	hud.hide_title()


## The points he has to spend on guns and kit: the level's, else BUDGET.
func budget() -> int:
	return int(level_entry.get("budget", BUDGET))


## The kit on sale: a bandage and a stick, in every town (the budget decides).
func kit_offered() -> Array:
	return Player.KIT.keys()


## What he's chosen costs: the guns, and the kit this level sells.
func spent() -> int:
	return Player.cost(picked, kit.filter(func(k): return k in kit_offered()))


## Whether he could swap what's in `slot` for `k` ("" to empty it) and stay in budget.
func affords(slot: String, k: String) -> bool:
	var now := picked_for(slot)
	var change := (Player.cost([k]) if k != "" else 0) - (Player.cost([now]) if now != "" else 0)
	return spent() + change <= budget()


## A choice kept from a richer level may cost more than this one gives: the dearest
## thing goes back first, kit before a gun of the same price, until it fits.
func _fit_budget() -> void:
	while spent() > budget():
		var dear := ""
		var price := -1
		for k in kit.filter(func(k): return k in kit_offered()):
			if Player.KIT[k] > price:
				dear = k
				price = Player.KIT[k]
		for k in picked:
			if Player.cost([k]) > price:
				dear = k
				price = Player.cost([k])
		if dear in kit:
			kit.erase(dear)
		else:
			picked.erase(dear)


## One gun a slot, or none. 1 2 3 (or a click on the card) goes through a slot's
## guns and then none; a click on a gun's name takes it, or puts it back if taken.
## Enter, Space or "ride in" starts with them.
func _loadout_input(event: InputEvent) -> void:
	var k := ""
	if event is InputEventKey:
		match event.keycode:
			KEY_1, KEY_2, KEY_3:
				k = "slot:" + Player.ORDER[event.keycode - KEY_1]
			KEY_B:
				k = "kit:bandage"
			KEY_G:
				k = "kit:dynamite"
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_ride_in()
				return
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var hit: String = hud.loadout_hit(hud.get_local_mouse_position())
		if hit == "ride":
			_ride_in()
			return
		k = hit
	_loadout_pick(k)


## `k`: a gun's name clicked, "slot:<slot>" to go on to that slot's next gun he can
## afford, or "kit:<thing>" to buy it or give it back. Too dear: a dry click.
func _loadout_pick(k: String) -> void:
	if k == "":
		return
	if k.begins_with("slot:"):
		var slot := k.trim_prefix("slot:")
		var options: Array = Player.choices(slot) + [""]
		var now := options.find(picked_for(slot))
		for step in range(1, options.size() + 1):
			var o: String = options[(now + step) % options.size()]
			if affords(slot, o):
				_take_for_slot(slot, o)
				break
	elif k.begins_with("kit:"):
		var thing := k.trim_prefix("kit:")
		if not thing in kit_offered():
			return
		if thing in kit:
			kit.erase(thing)
		elif spent() + Player.KIT[thing] <= budget():
			kit.append(thing)
		else:
			sfx("dry", null, -6.0)
			return
	elif k in picked:
		picked.erase(k)
	elif affords(Player.SLOT[k], k):
		_take_for_slot(Player.SLOT[k], k)
	else:
		sfx("dry", null, -6.0)
		return
	sfx("close", null, -10.0)


## The gun taken for this slot on the loadout screen, or "".
func picked_for(slot: String) -> String:
	for k in picked:
		if Player.SLOT.get(k, "") == slot:
			return k
	return ""


func _take_for_slot(slot: String, k: String) -> void:
	picked.erase(picked_for(slot))
	if k != "":
		picked.append(k)
	picked.sort_custom(func(a, b): return Player.ORDER.find(Player.SLOT[a]) < Player.ORDER.find(Player.SLOT[b]))


func _ride_in() -> void:
	if picked.is_empty():
		sfx("dry", null, -6.0)
		return
	start_guns = picked.duplicate()
	start_kit = kit.filter(func(k): return k in kit_offered())
	kit_chosen = true
	_remember()
	player.menu_click = true   # (a click on RIDE IN is the trigger's button too: it isn't his first shot)
	begin()


# ------------------------------------------------------------------ world

func _build_world() -> void:
	var gm := _ground_meta()
	for strip in ground_strips():
		var ground := Sprite2D.new()
		ground.texture = tex(strip[0])
		ground.centered = false
		ground.position = Vector2(gm["origin"][0] + float(strip[1]) * tex_scale, gm["origin"][1])
		ground.scale = Vector2.ONE * tex_scale
		ground.z_index = -20
		add_child(ground)

	decals = Decals.new()
	decals.z_index = -15
	add_child(decals)
	rubble = Wounds.Rubble.new()
	rubble.z_index = -14
	add_child(rubble)
	brass = Brass.new()
	brass.z_index = -14
	add_child(brass)
	cone_layer = Node2D.new()
	cone_layer.z_index = -10
	add_child(cone_layer)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	statics = Node2D.new()
	add_child(statics)
	ghost_layer = Node2D.new()
	ghost_layer.z_index = 40   # silhouettes of hidden characters, above everything in the world
	add_child(ghost_layer)

	astar.region = Rect2i(0, 0, size * 2, size * 2)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	if level.has("river"):
		river = River.new()
		add_child(river)
		river.setup(self, level["river"])

	for o in level["objects"]:
		var spr := _place_object(o["type"], Vector2(o["x"], o["y"]))
		var og := Vector2(o["x"], o["y"])
		if level.get("weather", "") == "snow" and meta["objects"][o["type"]].get("doors", []).size() > 0:
			_add_house(o["type"], og, spr)
		if o["type"] == "campfire":   # a fire laid by the posts, burning (each at its own stage: the map's "fuel")
			var fire := Campfire.new()
			var ffp: Array = meta["objects"]["campfire"]["footprint"]
			fire.setup(self, Iso.to_screen(og + Vector2(ffp[0], ffp[1]) * 0.5), o.get("end", ""), float(o.get("fuel", 1.0)),
					float(o.get("size", 1.0)))
			world.add_child(fire)
			fires.append(fire)
		if o.has("worn"):   # shot up before the stranger ever got here
			for prop in props:
				if prop["sprite"] == spr:
					prop["hp"] = 0 if int(o["worn"]) >= 2 else int(PROP_HP[prop["kind"]] * 0.5)
					_prop_state(prop, int(o["worn"]), true)
		if o.get("ours", false):   # the breastwork: the mines round it were laid to spare it
			for prop in props:
				if prop["sprite"] == spr:
					prop["ours"] = true
		if o["type"] == "open_grave":
			open_graves.append({"g": og, "sprite": spr, "at": Iso.to_screen(og + Vector2(1.1, 1.55)),
				"dug": 0.0, "filled": 0.0, "in": false, "done": false, "digger": null})
		elif o["type"] in GRAVES and _on_boot_hill(og):
			old_graves.append(Iso.to_screen(og + Vector2(0.25, 0.12)))
	_litter()
	for item in fragile:
		if item["kind"] == "coop":
			for i in HENS_OUT:
				_add_hen(item["at"], 34.0)

	# map boundary
	var edge := StaticBody2D.new()
	edge.collision_layer = Iso.LAYER_WALL
	edge.collision_mask = 0
	var corners := Iso.rect_poly(0.2, 0.2, size - 0.2, size - 0.2)
	for i in 4:
		var cs := CollisionShape2D.new()
		var seg := SegmentShape2D.new()
		seg.a = corners[i]
		seg.b = corners[(i + 1) % 4]
		cs.shape = seg
		edge.add_child(cs)
	statics.add_child(edge)

	# doorsteps, nudged onto open ground
	var hi := 0   # (the houses were added in the same order: theirs are these same doorsteps)
	for o in level["objects"]:
		var ds: Array = meta["objects"][o["type"]].get("doors", [])
		for i in ds.size():
			var p := Iso.to_screen(Vector2(o["x"] + ds[i][0], o["y"] + ds[i][1]))
			doors.append(p if is_free(p) else free_point_near(p, 20.0))
			if hi < houses.size():
				houses[hi]["doors"][i] = doors[doors.size() - 1]
		if not ds.is_empty() and hi < houses.size():
			hi += 1

	if den.has("sprite"):
		var d0: Array = meta["objects"][level["reserve"]["den"]]["doors"][0]
		var dp := Iso.to_screen(den["corner"] + Vector2(d0[0], d0[1]))
		den.merge({"door": dp if is_free(dp) else free_point_near(dp, 20.0), "squad": level["reserve"]["squad"],
			"heat": 0.0, "rallied": false, "cause": "", "spawn_t": -1.0, "runner": null, "runner_cd": 0.0,
			"fight_t": 0.0, "alarm": dp})
		for k in den["squad"]:
			warm_type(k)

	# keep only cover points that are reachable and off obstacles
	var good := PackedVector2Array()
	for p in cover_points:
		var c := _cell(p)
		if astar.is_in_boundsv(c) and not astar.is_point_solid(c):
			good.append(p)
	cover_points = good

	for i in (0 if level.get("weather", "") in ["snow", "grey"] else 5):   # (no tumbleweed blows through the snow, or the mud)
		var tw := Tumbleweed.new()
		tw.setup(self, Iso.to_screen(Vector2(randf_range(0, size), randf_range(0, size))))
		world.add_child(tw)

	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	# (the camera kept to the town's own ground: the funeral's is wider than San Miguel's)
	var origin := Vector2(gm["origin"][0], gm["origin"][1])
	var gsize: Vector2 = (Vector2(gm["size"][0], gm["size"][1]) if gm.has("size") else tex(gm["file"]).get_size()) * tex_scale
	camera.limit_left = int(origin.x)
	camera.limit_top = int(origin.y)
	camera.limit_right = int(origin.x + gsize.x)
	camera.limit_bottom = int(origin.y + gsize.y)


func _add_enemy(kind: String, pos: Vector2, patrol: PackedVector2Array, facing_deg: float, overrides := {}) -> Enemy:
	var en := Enemy.new()
	world.add_child(en)
	en.setup(self, kind, pos, patrol, facing_deg, overrides)
	if not gangs.has(en.gang):
		gangs[en.gang] = _gang_state()
	en.died.connect(_on_enemy_died)
	enemies.append(en)
	return en


## A building with a door, in a snowbound town: somewhere to get in out of a squall
## (Enemy._shelter), with a fire to light (Hearth).
func _add_house(type: String, g: Vector2, spr: Sprite2D) -> void:
	var m: Dictionary = meta["objects"][type]
	var fp := Vector2(m["footprint"][0], m["footprint"][1])
	var own: Array = shutters.slice(shutters.size() - m.get("shutters", []).size())
	var windows: Array = []
	for gl in m.get("glass", []):
		var i := int(gl.get("shutter", -1))
		windows.append({"span": gl["span"], "z": gl["z"], "shutter": own[i] if i >= 0 and i < own.size() else null})
	var doorsteps: Array = []
	for d in m["doors"]:
		doorsteps.append(Iso.to_screen(g + Vector2(d[0], d[1])))
	var c: Array = m.get("chimney", [])
	var h := {"type": type, "corner": g, "footprint": fp, "doors": doorsteps, "inside": Iso.to_screen(g + fp * 0.5), "in": 0,
		"chimney": Vector3(c[0], c[1], c[2]) if c.size() == 3 else Vector3.INF, "windows": windows}
	houses.append(h)
	var hearth := Hearth.new()
	hearth.setup(self, h, spr)
	spr.add_child(hearth)


func _place_object(type: String, g: Vector2) -> Sprite2D:
	var m: Dictionary = meta["objects"][type]
	var fp := Vector2(m["footprint"][0], m["footprint"][1])
	var spr := Sprite2D.new()
	spr.texture = tex(m["file"])
	spr.centered = false
	spr.position = Iso.to_screen(g + fp * 0.5)
	spr.scale = Vector2.ONE * tex_scale
	spr.offset = ((Iso.to_screen(g) - spr.position) / tex_scale - Vector2(m["anchor"][0], m["anchor"][1])).round()
	if type in FLAT:
		spr.z_index = -1   # low enough to walk over: under whoever's crossing it
	world.add_child(spr)
	if LongSprite.is_long(fp) and m["collide"] != "none" and not m.has("states") and not m.has("skins"):
		LongSprite.cut(spr, g, fp)
	if level.has("reserve") and type == level["reserve"]["den"] and not den.has("sprite") \
			and not Engine.has_meta("no_reserve"):   # (tests of the street fight leave them indoors)
		den["sprite"] = spr
		den["corner"] = g
	if m.has("shutters"):
		var paints: Array = meta["shutter_paint"][m["paint"]]
		var c: Array = paints[Shutter.rng.randi() % paints.size()]
		for s in m["shutters"]:
			var sh := Shutter.new()
			sh.setup(self, spr, m, s, g, Color(c[0] / 226.0, c[1] / 226.0, c[2] / 226.0))
			spr.add_child(sh)
			LongSprite.seat(spr, sh, LongSprite.SHUTTERS)
			shutters.append(sh)

	var made: Array[Shutter] = []
	for sh in shutters.slice(shutters.size() - m.get("shutters", []).size()):
		made.append(sh)
	_add_fixtures(m, spr, g, made)
	var collide: String = m["collide"]
	var rec := {"type": type, "g": g, "sprite": spr, "body": null, "cells": [], "covers": []}
	placed.append(rec)
	var prop := {}
	if m.get("fragile", false):
		var item := _add_fragile(type, Iso.to_screen(g + fp * 0.5), spr, m["states"].size(), FRAGILE_R[type])
		item["g"] = g
		item["hens"] = HENS_IN.get(type, 0)
		item["look0"] = [spr.texture, spr.offset]   # as it was, for whoever puts it right
	elif m.has("states"):
		prop = {"kind": type, "sprite": spr, "g": g, "fp": fp, "hp": PROP_HP[type], "state": 0,
			"cells": [], "covers": [], "body": null, "look0": [spr.texture, spr.offset]}
		props.append(prop)
	if collide != "none":
		var body := StaticBody2D.new()
		body.collision_layer = {"wall": Iso.LAYER_WALL, "cover": Iso.LAYER_COVER, "post": Iso.LAYER_POST}[collide]
		body.collision_mask = 0
		if collide == "wall":
			body.set_meta("building", spr)   # (for the bullet holes)
			body.set_meta("paint", m.get("paint", "wood"))
		for r in m["colliders"]:
			var x0: float = g.x + r[0]
			var y0: float = g.y + r[1]
			var x1: float = g.x + r[2]
			var y1: float = g.y + r[3]
			var poly := CollisionPolygon2D.new()
			poly.polygon = Iso.rect_poly(x0, y0, x1, y1)
			body.add_child(poly)
			var cells := _block_cells(x0, y0, x1, y1, 0.22)
			var covers: Array[Vector2] = []
			if collide != "post":
				covers = _add_cover_points(x0, y0, x1, y1, collide == "wall")
			rec["cells"].append_array(cells)
			rec["covers"].append_array(covers)
			if not prop.is_empty():
				prop["cells"].append_array(cells)
				prop["covers"].append_array(covers)
		statics.add_child(body)
		rec["body"] = body
		if not prop.is_empty():
			prop["body"] = body
			body.set_meta("prop", prop)
	if m["fade"]:
		if m.has("chunk") and int(m["chunk"][1]) == 0:
			_chunk_groups += 1   # a long thing's pieces fade as one (a boxcar, the engine)
		buildings.append({"sprite": spr, "x0": g.x, "y0": g.y, "x1": g.x + fp.x, "y1": g.y + fp.y,
			"group": _chunk_groups if m.has("chunk") else -buildings.size() - 1})
	return spr


func _block_cells(x0: float, y0: float, x1: float, y1: float, pad: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in range(int(floor((x0 - pad) * 2.0)), int(ceil((x1 + pad) * 2.0))):
		for j in range(int(floor((y0 - pad) * 2.0)), int(ceil((y1 + pad) * 2.0))):
			var c := Vector2i(i, j)
			if astar.is_in_boundsv(c):
				astar.set_point_solid(c, true)
				_solid[c] = _solid.get(c, 0) + 1
				out.append(c)
	return out


## Take a placed object out of the world's way (its collision, the cells it blocked,
## its cover) and, unless it's to go on being seen (a wagon driving off), its sprite.
func lift_object(rec: Dictionary, keep_sprite := false) -> void:
	if rec["body"] != null:
		rec["body"].queue_free()
		rec["body"] = null
		_unblock_cells(rec["cells"])
		rec["cells"] = []
		for p in rec["covers"]:
			cover_points.erase(p)
	if not keep_sprite and is_instance_valid(rec["sprite"]):
		rec["sprite"].queue_free()
	placed.erase(rec)


## The placed object of a kind with its corner nearest `g` (tiles), within `within`.
func placed_near(type: String, g: Vector2, within := 0.6) -> Dictionary:
	for rec in placed:
		if rec["type"] == type and rec["g"].distance_to(g) <= within:
			return rec
	return {}


## Free cells something no longer blocks (unless something else still does).
func _unblock_cells(cells: Array) -> void:
	for c in cells:
		_solid[c] = _solid.get(c, 1) - 1
		if _solid[c] <= 0:
			_solid.erase(c)
			astar.set_point_solid(c, false)


func _add_cover_points(x0: float, y0: float, x1: float, y1: float, wall: bool) -> Array[Vector2]:
	var o := 0.55
	var cx := (x0 + x1) * 0.5
	var cy := (y0 + y1) * 0.5
	var pts := [Vector2(cx, y0 - o), Vector2(cx, y1 + o), Vector2(x0 - o, cy), Vector2(x1 + o, cy)]
	if wall:
		pts += [Vector2(x0 - o, y0 - o), Vector2(x1 + o, y0 - o), Vector2(x0 - o, y1 + o), Vector2(x1 + o, y1 + o)]
	var out: Array[Vector2] = []
	for p in pts:
		cover_points.append(Iso.to_screen(p))
		out.append(Iso.to_screen(p))
	return out


func _spawn_actors() -> void:
	player = Player.new()
	world.add_child(player)
	var start := Vector2(level["player"]["x"], level["player"]["y"])
	if _args.has("at"):
		var xy: PackedStringArray = _args["at"].split(",")
		start = Vector2(float(xy[0]), float(xy[1]))
	player.setup(self, Iso.to_screen(start))
	player.sticks = int(level_entry.get("dynamite", 0))
	if level_entry.has("count"):
		level["enemies"] = shuffled_gang(level, int(level_entry["count"]), usable_post)
	for e in level["enemies"]:
		var patrol := PackedVector2Array()
		if e.has("patrol"):
			for p in e["patrol"]:
				patrol.append(Iso.to_screen(Vector2(p[0], p[1])))
		var overrides := {}
		for key in e:
			if not key in ["kind", "x", "y", "patrol", "facing"]:
				overrides[key] = e[key]
		_add_enemy(e["kind"], Iso.to_screen(Vector2(e["x"], e["y"])), patrol, e.get("facing", 90.0), overrides)
	if not Engine.has_meta("no_civilians"):
		for c in level.get("civilians", []):
			var cv := Civilian.new()
			world.add_child(cv)
			var overrides := {}
			for key in c:
				if not key in ["kind", "x", "y", "facing"]:
					overrides[key] = c[key]
			cv.setup(self, c["kind"], Iso.to_screen(Vector2(c["x"], c["y"])), c.get("facing", 90.0), overrides)
			cv.died.connect(_on_civilian_died)
			civilians.append(cv)
		# couples: the first of each pair leads, the other walks on his arm
		var couples := {}
		for cv in civilians:
			if cv.tdata.has("couple"):
				var k: Variant = cv.tdata["couple"]
				if couples.has(k):
					cv.partner = couples[k]
					couples[k].partner = cv
				else:
					couples[k] = cv
					cv.leads = true
	for d in level.get("dead", []):   # killed before he got here
		var body := Corpse.new()
		world.add_child(body)
		body.setup(self, d)
		lay_pool(body)
	for p in level.get("pickups", []):   # lying about for the taking
		_drop_ammo(p["kind"], Iso.to_screen(Vector2(p["x"], p["y"])))
	for d in level.get("smoke", []):
		var sm := Smoulder.new()
		sm.setup(self, d)
		add_child(sm)
	if level_entry.has("hanging") and not Engine.has_meta("no_hanging"):
		hanging = Hanging.new()
		hanging.setup(self, level_entry["hanging"])
		add_child(hanging)
	if level_entry.has("captive") and not Engine.has_meta("no_captive"):
		captive = Captive.new()
		captive.setup(self, level_entry["captive"])
		add_child(captive)
	if level.has("mg"):
		mgun = MGun.new()
		mgun.setup(self, Vector2(level["mg"][0], level["mg"][1]))
		world.add_child(mgun)
	if level.has("plunger"):
		minefield = Minefield.new()
		minefield.setup(self, level)
		world.add_child(minefield)
	if level.has("arms"):
		arms = Arms.new(self, level["arms"])
	if level.has("coffin"):
		coffin = Coffin.new()
		world.add_child(coffin)
		var nails := int(Engine.get_meta("nails", _args.get("nails", level.get("nails", Coffin.NAILS))))
		coffin.setup(self, Vector2(level["coffin"][0], level["coffin"][1]), nails)
		if not _args.has("at") and not Engine.has_meta("no_coffin"):   # (--at, or a test of the place: he's walking about)
			coffin.shut_in(player)
			if level.has("grave") and not Engine.has_meta("no_sermon"):   # (a test of the coffin alone: he can try the lid at once)
				funeral = Funeral.new()
				add_child(funeral)
				funeral.setup(self, coffin, Vector2(level["grave"][0], level["grave"][1]), _record())
	if level.has("strongbox"):
		strongbox = Strongbox.new()
		world.add_child(strongbox)
		strongbox.setup(self, Vector2(level["strongbox"][0], level["strongbox"][1]), Vector2(level["horse"][0], level["horse"][1]))
	if level.has("bridge"):
		bridge = Bridge.new()
		world.add_child(bridge)
		bridge.setup(self, level["bridge"])
	if level_entry.has("cargo") and level.has("cargo"):
		cargo = Cargo.new()
		add_child(cargo)
		cargo.setup(self, level_entry["cargo"])
	player.died.connect(_on_player_died)
	player.make_ghost(ghost_layer, Color(0.92, 0.95, 1.0, 0.6))
	for en in enemies:
		en.make_ghost(ghost_layer, GHOST_THREAT if en.revealed else GHOST_TOWN)
	for cv in civilians:
		cv.make_ghost(ghost_layer, GHOST_TOWN)
	camera.position = player.global_position


func _build_overlay() -> void:
	var post_layer := CanvasLayer.new()
	post_layer.layer = 5
	add_child(post_layer)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = POST_SHADER
	post.material = mat
	post_layer.add_child(post)
	for k in GRADES.get(level.get("weather", ""), {}):
		mat.set_shader_parameter(k, GRADES[level["weather"]][k])
	if level.get("weather", "") == "snow":
		snowfall = Snowfall.new()
		snowfall.setup(self)
		add_child(snowfall)
		footprints = Footprints.new()
		footprints.setup(self)
		add_child(footprints)
		drifts = Drifts.new()
		drifts.setup(self)
		add_child(drifts)
	elif level.get("rain", false):   # the funeral's rain: the squalls and the sight, none of the snow's
		snowfall = Snowfall.new()
		snowfall.setup(self, true)
		add_child(snowfall)
		puddles = Puddles.new()   # (and the water standing in the mud)
		puddles.setup(self)
		add_child(puddles)
		mat.set_shader_parameter("fog_col", Vector3(0.36, 0.38, 0.42))

	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS   # (the menu's drawn and heard over a paused town)
	add_child(hud_layer)
	hud = Hud.new()
	hud.game = self
	hud_layer.add_child(hud)
	fit_view()
	if not get_viewport().size_changed.is_connected(fit_view):
		get_viewport().size_changed.connect(fit_view)


## The camera's zoom and the HUD's scale for a window `px` big: whole numbers both,
## the zoom the least that keeps the view inside VIEW_CAP (but not under VIEW_ZOOM,
## unless the window's too small to show anything at that), the HUD the most that
## still fits its page.
static func view_fit(px: Vector2) -> Vector2i:
	var zoom := ceili(maxf(px.x / VIEW_CAP.x, px.y / VIEW_CAP.y))
	zoom = maxi(zoom, clampi(floori(px.y / 240.0), 1, VIEW_ZOOM))
	var page := maxi(1, floori(minf(px.x / HUD_PAGE.x, px.y / HUD_PAGE.y)))
	return Vector2i(zoom, page)


## The window's been opened or resized: zoom the camera and lay out the HUD to it.
func fit_view() -> void:
	if camera == null or hud == null:
		return
	var px := get_viewport_rect().size
	var fit := view_fit(px)
	camera.zoom = Vector2.ONE * fit.x
	hud_layer.scale = Vector2.ONE * fit.y
	get_viewport().oversampling_override = fit.y   # (the lettering drawn at the screen's own pixels, not blown up from the page's)
	hud.page = (px / fit.y).floor()
	(post.material as ShaderMaterial).set_shader_parameter("grain", hud.page)


## The world the camera shows this frame, grown by `margin` px: for looks only (what's
## worth redrawing: the snow, the prints, a man's breath, smoke off a chimney).
func view_rect(margin := 0.0) -> Rect2:
	var size := get_viewport_rect().size
	if camera == null:
		return Rect2(Vector2.ZERO, size).grow(margin)
	size /= camera.zoom
	return Rect2(camera.get_screen_center_position() - size * 0.5, size).grow(margin)


# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	_sway(delta)
	if state == "title":
		title_t += delta   # frame time, not the wall clock: a slow load doesn't skip the title
		if title_t > 5.5 and not _args.has("freeze"):
			_to_levels()
	if down_slow > 0.0:
		down_slow -= delta / maxf(Engine.time_scale, 0.01)
		if down_slow <= 0.0 and state != "lost":   # (won while it was slowed, it ends all the same; his death's slowness is its own)
			Engine.time_scale = 1.0
	if closeup_left > 0.0:
		closeup_left -= delta / maxf(Engine.time_scale, 0.01)
		if closeup_left <= 0.0:
			closeup_left = 0.0
			if state != "lost":
				Engine.time_scale = 1.0
			hud.hide_eyes()

	if player:
		var look := (get_global_mouse_position() - player.global_position) * 0.35
		var target := player.global_position + look.limit_length(130.0) + Vector2(0, -12)
		camera.position = camera.position.lerp(target, clamp(delta * 4.0, 0.0, 1.0))
	shake = max(0.0, shake - delta * 18.0)
	camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round()

	hurt_fx = max(0.0, hurt_fx - delta * 2.0)
	var mat := post.material as ShaderMaterial
	mat.set_shader_parameter("time_s", now / 1000.0)
	if snowfall:   # a squall: the white closing in, and the wind howling
		mat.set_shader_parameter("fog", snowfall.storm * (0.6 if snowfall.rain else 1.0))
		mat.set_shader_parameter("flash", snowfall.flash)
		wind_player.volume_db = (-14.0 + 10.0 * snowfall.storm + linear_to_db(maxf(0.001, snowfall.wet))) if snowfall.rain \
			else (-12.0 + 9.0 * snowfall.storm)
		if snowfall.clears and GRADES.has(level.get("weather", "")):   # the sky clearing: the grey going warm, towards the desert sun's (the shader's own)
			var g: Dictionary = GRADES[level["weather"]]
			var c: float = smoothstep(0.0, 1.0, snowfall.clear)
			mat.set_shader_parameter("tint", g["tint"].lerp(SUN["tint"], c))
			if sun_wind:
				sun_wind.volume_db = -12.0 + linear_to_db(maxf(0.001, snowfall.clear))
			for k in ["sat", "contrast", "lift"]:
				mat.set_shader_parameter(k, lerpf(g[k], SUN[k], c))
	if night:   # the colour going out of the world after dark, and back with the sun
		mat.set_shader_parameter("sat", lerpf(SUN["sat"], 0.62, night.dark_now()))
	mat.set_shader_parameter("hurt", hurt_fx)
	if player and player.down:
		# the colour going out of it as he bleeds, and his heart, slowing
		var bled: float = player.down_t / Player.STAND_BLEED
		mat.set_shader_parameter("desat", 0.35 + 0.5 * bled)
		heart_t -= delta
		if heart_t <= 0.0 and state == "play":
			heart_t = lerpf(0.9, 1.7, bled)
			sfx("heart", null, -4.0, 0.0)
			hurt_fx = maxf(hurt_fx, 0.45)
	elif state == "play" and player:
		mat.set_shader_parameter("desat", 0.0)
	if state == "lost":
		var t: float = clamp((now - end_time) / 1500.0, 0.0, 1.0)
		mat.set_shader_parameter("desat", t * 0.8)
		if now - end_time > 1500:
			Engine.time_scale = 1.0

	Puff.view = view_rect(160.0)   # (bursts reach out ~150 px from where they start)
	_update_fades(delta)
	_opening_line()
	if state == "play":
		for sh in shutters:
			sh.tick(delta)
	_maybe_screenshot(now)


## The level's line (its "line": the stranger's, from "Vamos a matar, compañeros"),
## said once, a moment into the fight, the title gone.
func _opening_line() -> void:
	if said_line or state != "play" or not level_entry.has("line"):
		return
	var l: Dictionary = level_entry["line"]
	if clock < float(l.get("at", 2.5)):
		return
	said_line = true
	if l.get("who", "stranger") == "stranger":
		player.say(l["text"])


func _update_fades(delta: float) -> void:
	if not player:
		return
	# A building fades when it hides the hero or when he's aiming at it. Anyone else
	# it hides shows through as a silhouette.
	var g := Iso.to_grid(player.global_position)
	var cursor := get_global_mouse_position()
	var targets := {}   # by group: one piece of a car seen through, the whole car
	for b in buildings:
		var behind: bool = g.x < b["x1"] and g.y < b["y1"] and not (g.x > b["x0"] and g.y > b["y0"])
		var hides_hero := behind and _covers(b, player.global_position)
		var target := 0.35 if hides_hero or (state == "play" and _covers_point(b, cursor)) else 1.0
		targets[b["group"]] = minf(targets.get(b["group"], 1.0), target)
	for b in buildings:
		var spr: Sprite2D = b["sprite"]
		spr.modulate.a = move_toward(spr.modulate.a, targets[b["group"]], delta * 4.0)
	_fade_frame += 1
	if _fade_frame % 3 != 0:
		return   # who's hidden behind what: 20 times a second is plenty for a silhouette
	var actors: Array = [player]
	actors.append_array(enemies)
	for c in civilians:
		if not c.gone():
			actors.append(c)
	for a in actors:
		a.occluded = false
		if not a.alive:
			continue
		var ag := Iso.to_grid(a.global_position)
		for b in buildings:
			var spr: Sprite2D = b["sprite"]
			if spr.modulate.a < 0.6:
				continue   # already see-through
			if ag.x < b["x1"] and ag.y < b["y1"] and not (ag.x > b["x0"] and ag.y > b["y0"]) \
					and _covers(b, a.global_position):
				a.occluded = true
				break


## Is this point on the building's artwork (not its shadow)?
func _covers_point(b: Dictionary, p: Vector2) -> bool:
	var spr: Sprite2D = b["sprite"]
	if not b.has("image"):
		b["image"] = spr.texture.get_image()
	var img: Image = b["image"]
	var ip := Vector2i(((p - (spr.position + spr.offset * tex_scale)) / tex_scale))
	return ip.x >= 0 and ip.y >= 0 and ip.x < img.get_width() and ip.y < img.get_height() \
		and img.get_pixelv(ip).a > 0.9


## Does the building's actual artwork (not its shadow) cover the hero's body?
func _covers(b: Dictionary, feet: Vector2) -> bool:
	var spr: Sprite2D = b["sprite"]
	if not b.has("image"):
		b["image"] = spr.texture.get_image()
	var img: Image = b["image"]
	var origin := spr.position + spr.offset * tex_scale
	for dy in [-4.0, -14.0, -26.0]:
		var p: Vector2 = ((feet + Vector2(0, dy)) - origin) / tex_scale
		var ip := Vector2i(p)
		if ip.x >= 0 and ip.y >= 0 and ip.x < img.get_width() and ip.y < img.get_height():
			if img.get_pixelv(ip).a > 0.9:
				return true
	return false


func _maybe_screenshot(now: int) -> void:
	if _shot_done or not _args.has("shot"):
		return
	if _args.has("alert") and state == "play" and not alerted_once and now - start_time > 800:
		on_enemy_alert(enemies[0], true)
	if _args.has("blow") and bridge != null and bridge.state != "down" and state == "play" \
			and now - start_time > float(_args["blow"]) * 1000.0:
		bridge._blow(player)   # (the back cover's bridge going up, as if he'd pushed the plunger)
	if _args.has("rattle") and state == "play" and now - start_time > 600 and not _rattled:
		_rattled = true
		for e in enemies:
			e.near_miss(player.global_position)
	if now - start_time > float(_args.get("shot-time", "2.5")) * 1000.0:
		_shot_done = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_args["shot"])
		get_tree().quit()


# ------------------------------------------------------------------ queries

var counts := {"rays": 0, "paths": 0, "path_us": 0}
var _fade_frame := 0
const PLANS_A_FRAME := 2   # hunts planned in one frame; the rest wait their turn (a frame or two)
var plans_left := PLANS_A_FRAME
var rescue_cd := 0.0
# The gang's alarm: sustained gunfire, men going down and survivors' news build it
# up, and the men far from the fight (who can't know where the stranger is) answer
# by stages: uneasy at their posts; then each group sends a pair to look (and more
# later); then, once a third of the gang is down, the rest fall back to a holdout
# away from the fight and dig in.
const UNEASY := 12.0
const SEND := 35.0
const SEND_EVERY := 30.0       # s before each group sends another pair
const FORTIFY_LOSS := 0.33     # of the gang down: time to fall back
const GROUP := 220.0           # px: men this close together are one post
const FAR := 350.0             # px from the fight: out of it
# Two gangs in one town (Silencio's hunters and outlaws: a type's "gang") keep
# each their own alarm, their own losses, their own holdout and their own head.
# Trouble at the other end of town puts a gang on edge, no more: it watches its
# own ground (OTHER_END: uneasy, never sending men out or falling back), and a
# leader's death breaks only his own. Everywhere else there's the one gang, "",
# whose state these names below are.
const OTHER_END := SEND - 5.0
var gangs := {"": _gang_state()}
var alarm_cd := 0.0
var alarm: float:
	get: return gangs[""]["alarm"]
	set(v): gangs[""]["alarm"] = v
var alarm_stage: int:
	get: return gangs[""]["stage"]
	set(v): gangs[""]["stage"] = v
var send_cd: float:
	get: return gangs[""]["send_cd"]
	set(v): gangs[""]["send_cd"] = v
var fallen: int:               # dead or downed
	get: return gangs[""]["fallen"]
	set(v): gangs[""]["fallen"] = v
var holdout: Dictionary:
	get: return gangs[""]["holdout"]
	set(v): gangs[""]["holdout"] = v


static func _gang_state() -> Dictionary:
	return {"alarm": 0.0, "stage": 0, "send_cd": 0.0, "fallen": 0, "holdout": {}, "leaderless": false,
		"seen": false, "his_guns": {}, "dug_in": false, "push_cd": 0.0}


## The gang a man's in ("" if the level has the one).
static func gang_of(a: Node) -> String:
	return a.gang if a is Enemy else ""


## The gang whose men are nearest this spot: whose trouble it is.
func gang_near(at: Vector2) -> String:
	var best := ""
	var best_d := INF
	for e in enemies:
		if e.alive and e.global_position.distance_to(at) < best_d:
			best_d = e.global_position.distance_to(at)
			best = e.gang
	return best


# ------------------------------------------------------------------ the truce

# Silencio's two gangs keep a truce till the thaw. Break it and they're at war: each
# shoots the other's men on sight and pushes for the middle of town (see
# Enemy._feuding), till a gang that's lost a third of its men falls back to its
# holdout and digs in. The stranger's still everyone's enemy. It isn't only a fight
# down main street: each gang's "lines" are its own edge of nobody's ground on main
# street and, round the backs, a flank on the north and the south streets, pushed
# deep towards the other gang's end; a gang sends its pushes up each in turn, so
# the fighting spreads, and one flank getting round can turn it.
#
# What breaks it: the outlaws missing their gold (it can only be the hunters), or a
# gang finding one of its own dead with a reason to think the others did it: he's
# lying on their ground (the map's "turf"), or he was shot with a gun only they
# carry and the gang hasn't seen the stranger with one, or nobody else is in town
# to have done it (they haven't seen the stranger at all). Seen, and with nothing
# pointing elsewhere, it's the stranger they blame. Trigger happy: once is enough.
# And the other gang's men seen on their ground with guns out (chasing the stranger
# in there, say): if the gang hasn't seen him, it can only be an attack.
var war := false
const DIG_IN := 0.33        # of a gang down: it falls back to its holdout and holds it
const PUSH_EVERY := 12.0    # s between a gang sending men up to the middle
const PUSH_MEN := 3


## Where a gang pushes up to, by turns: main street, then each flank (the map's
## "lines": one [x, y] or a list of them). `dice` picks one at random instead.
func war_line(g: String, dice: RandomNumberGenerator = null) -> Vector2:
	var lines: Array = level.get("lines", {}).get(g, [level["center"]["x"], level["center"]["y"]])
	if not lines[0] is Array:
		lines = [lines]
	var i := 0
	if dice:
		i = dice.randi_range(0, lines.size() - 1)
	else:
		i = gangs[g].get("push_i", 0) % lines.size()
		gangs[g]["push_i"] = i + 1
	return Iso.to_screen(Vector2(lines[i][0], lines[i][1]))


## Would these two shoot each other? Only at war, and of different gangs.
func at_war(a: Actor, b: Actor) -> bool:
	return war and is_instance_valid(a) and is_instance_valid(b) and a is Enemy and b is Enemy \
		and a.gang != b.gang and a.gang != "" and b.gang != ""


func other_gang(g: String) -> String:
	for o in level.get("gangs", []):
		if o != g:
			return o
	return ""


## Guns only this gang carries (what its men took the field with), not the other.
func gang_guns(g: String) -> Array:
	var mine := {}
	var theirs := {}
	for e in enemies:
		for k in e.loadout:
			if e.gang == g:
				mine[k] = true
			elif e.gang != "":
				theirs[k] = true
	return mine.keys().filter(func(k): return not theirs.has(k))


func on_turf(at: Vector2, g: String) -> bool:
	var r: Array = level.get("turf", {}).get(g, [])
	if r.is_empty():
		return false
	var gp := Iso.to_grid(at)
	return gp.x >= r[0] and gp.y >= r[1] and gp.x <= r[2] and gp.y <= r[3]


## A man of this gang has the stranger in sight: they know there's someone else in
## town now, and what he's carrying.
func gang_sees_him(g: String) -> void:
	var gs: Dictionary = gangs[g]
	gs["seen"] = true
	if player and player.weapon:
		gs["his_guns"][player.weapon.kind] = true


## One of their own found dead: whose doing was it?
func weigh_death(finder: Enemy, dead: Enemy) -> void:
	if war or not level.has("turf") or dead.gang == "" or finder.gang != dead.gang:
		return
	var g := dead.gang
	var them := other_gang(g)
	var gs: Dictionary = gangs[g]
	var why := ""
	if on_turf(dead.global_position, them):
		why = "the %s find their man dead on the %s' ground!  They blame the %s!" % [g, them, them]
	elif dead.killed_with in gang_guns(them) and not gs["his_guns"].has(dead.killed_with):
		why = "Shot with %s gun!  The %s blame the %s for murder!" % [
			"a hunter's" if them == "hunters" else "an outlaw's", g, them]
	elif not gs["seen"]:
		why = "Nobody else in town to do it!  The %s blame the %s for murder!" % [g, them]
	if why != "":
		stats["blamed"] = why
		start_war(why[0].to_upper() + why.substr(1))


## Men of one gang on the other's ground, hunting (fighting, searching, going to look,
## in a hurry about something), seen there by one of the other gang: if that gang
## hasn't seen the stranger, they've no idea who it is they're after. It's an attack.
func _trespass_tick() -> void:
	for h in enemies:
		if not h.alive or h.gang == "" or not (h.st in [Enemy.St.COMBAT, Enemy.St.SEARCH, Enemy.St.INVESTIGATE] or h.reaction != ""):
			continue
		var them := other_gang(h.gang)
		if them == "" or gangs[them]["seen"] or not on_turf(h.global_position, them):
			continue
		for o in enemies:
			if o.alive and o.gang == them and o.visibility_of(h.global_position, false) > 0.0:
				stats["blamed"] = "trespass"
				o.foe = h
				start_war("%s on the %s' ground, guns out!  The %s take it for an attack!" % [
					h.gang[0].to_upper() + h.gang.substr(1), them, them])
				return


func start_war(why: String) -> void:
	if war:
		return
	war = true
	stats["war"] = 1
	hud.banner(why)
	hud.toast("The truce is broken: the street war is on!")
	sfx("sting", null, -6.0, 0.0, Enemy.feud_rng)
	for g in gangs:
		gangs[g]["push_cd"] = 2.0
	var named: Array = level.get("gangs", [])
	for i in named.size():
		gangs[named[i]]["push_i"] = 1 + i   # (round a flank first, each gang its own: then main street)


## The war, every half second: a gang that's lost too many digs in; one that hasn't
## sends a few men up towards the middle of town.
func _war_tick(delta: float) -> void:
	for g in level.get("gangs", []):
		var gs: Dictionary = gangs[g]
		var men: Array = enemies.filter(func(e): return e.gang == g)
		var up: Array = men.filter(func(e): return e.alive and not e.downed and e.st != Enemy.St.COMBAT)
		if not gs["dug_in"] and gs["fallen"] >= maxi(3, ceili(men.size() * DIG_IN)):
			gs["dug_in"] = true
			var holdouts: Array = level.get("holdouts", []).filter(func(h): return h.get("gang", "") == g)
			if gs["holdout"].is_empty() and not holdouts.is_empty():
				var h: Dictionary = holdouts[0]
				gs["holdout"] = {"name": h["name"], "at": Iso.to_screen(Vector2(h["x"], h["y"])), "taken": []}
			if not gs["holdout"].is_empty():
				hud.banner("The %s fall back to the %s and dig in!" % [g, gs["holdout"]["name"]])
				for e in up:
					if e.alarm_role != "fortified":
						e.fortify(_holdout_spot(e, gs["holdout"]), Iso.to_screen(Vector2(level["center"]["x"], level["center"]["y"])))
			continue
		if gs["dug_in"]:
			continue
		gs["push_cd"] -= delta
		if gs["push_cd"] > 0.0:
			continue
		gs["push_cd"] = PUSH_EVERY
		var line := war_line(g)   # (where it goes up to: main street, or round a flank)
		var free: Array = up.filter(func(e): return e.foe == null and e.reaction == "" and e.alarm_role == "" \
			and not e.tdata.get("boss", false) and not e.kind in ["sharpshooter", "woodsman"])
		free.sort_custom(func(a, b): return a.global_position.distance_to(line) < b.global_position.distance_to(line))
		for e in free.slice(0, PUSH_MEN):
			e.start_investigate(free_point_near(line, 50.0, Enemy.feud_rng), true)


## Living men of this gang.
func alive_in(g: String) -> int:
	return enemies.filter(func(e): return e.alive and e.gang == g).size()

# (for tools/profile: how hard the queries are worked)


func ray(from: Vector2, to: Vector2, mask: int, exclude: Array[RID] = [], areas := false) -> Dictionary:
	counts["rays"] += 1
	var q := PhysicsRayQueryParameters2D.create(from, to, mask, exclude)
	q.collide_with_areas = areas
	q.collide_with_bodies = true
	return get_world_2d().direct_space_state.intersect_ray(q)


## True if `to` can be seen from `from`. Walls always block; low cover blocks only a
## crouched (or lying) target, and is ignored right next to the viewer.
func line_of_sight(from: Vector2, to: Vector2, target_low: bool) -> bool:
	var exclude: Array[RID] = []
	for i in 6:
		var hit := ray(from, to, Iso.LAYER_WALL | Iso.LAYER_COVER, exclude)
		if hit.is_empty():
			return true
		var col: CollisionObject2D = hit["collider"]
		if col.collision_layer & Iso.LAYER_WALL:
			return false
		var hp: Vector2 = hit["position"]
		if target_low and hp.distance_to(from) > 20.0:
			return false
		exclude.append(col.get_rid())
	return true


func clear_path(a: Vector2, b: Vector2) -> bool:
	var mask := Iso.LAYER_WALL | Iso.LAYER_COVER | Iso.LAYER_POST
	var side := (b - a).orthogonal().normalized() * 4.0
	return ray(a + side, b + side, mask).is_empty() and ray(a - side, b - side, mask).is_empty()


func _cell(p: Vector2) -> Vector2i:
	var g := Iso.to_grid(p) * 2.0
	return Vector2i(clampi(int(floor(g.x)), 0, size * 2 - 1), clampi(int(floor(g.y)), 0, size * 2 - 1))


func _cell_center(c: Vector2i) -> Vector2:
	return Iso.to_screen(Vector2(c.x + 0.5, c.y + 0.5) * 0.5)


func _nearest_free(c: Vector2i) -> Vector2i:
	if not astar.is_point_solid(c):
		return c
	for r in range(1, 8):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if abs(dx) != r and abs(dy) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if astar.is_in_boundsv(n) and not astar.is_point_solid(n):
					return n
	return c


## A walkable route. `avoid` is a list of routes to steer clear of: cells along them
## (away from both ends) cost more, so the pathfinder prefers another way round.
func find_path(from: Vector2, to: Vector2, avoid: Array = [], penalty := 3.5) -> PackedVector2Array:
	counts["paths"] += 1
	var a := _nearest_free(_cell(from))
	var b := _nearest_free(_cell(to))
	var touched: Array[Vector2i] = []
	for route in avoid:
		_weigh_route(route, from, to, touched, penalty)
	var t_path := Time.get_ticks_usec()
	var ids := astar.get_id_path(a, b)
	counts["path_us"] += Time.get_ticks_usec() - t_path
	for c in touched:
		astar.set_point_weight_scale(c, 1.0)
	var pts := PackedVector2Array()
	for id in ids:
		pts.append(_cell_center(id))
	if pts.size() > 0 and b == _cell(to):
		pts[pts.size() - 1] = to
	# string-pull: only the turns of the grid path matter; from each point we keep
	# going on to the next turn while it can be walked to directly (one pass, so a
	# long route costs a ray or two a turn, not a ray for every later point)
	var turns := PackedVector2Array()
	for k in pts.size():
		if k == 0 or k == pts.size() - 1:
			turns.append(pts[k])
		elif (pts[k] - pts[k - 1]).normalized().dot((pts[k + 1] - pts[k]).normalized()) < 0.99:
			turns.append(pts[k])
	var out := PackedVector2Array()
	var cur := from
	var i := 0
	while i < turns.size():
		var j := i
		while j + 1 < turns.size() and clear_path(cur, turns[j + 1]):
			j += 1
		out.append(turns[j])
		cur = turns[j]
		i = j + 1
	return out


func _weigh_route(route: PackedVector2Array, from: Vector2, to: Vector2, touched: Array[Vector2i], penalty: float) -> void:
	# the cells along it first (the samples overlap a lot), then each one weighed once
	var along := {}
	var prev := from
	for p in route:
		var steps := int(prev.distance_to(p) / 6.0) + 1
		for k in steps:
			var q := prev.lerp(p, float(k) / steps)
			if q.distance_to(from) < 40.0 or q.distance_to(to) < 50.0:
				continue
			along[_cell(q)] = true
		prev = p
	# a wide band, so a parallel lane down the same street still counts as taken
	var w := size * 2
	var seen := PackedByteArray()
	seen.resize(w * w)
	for c in along:
		for x in range(maxi(c.x - 3, 0), mini(c.x + 4, w)):
			for y in range(maxi(c.y - 3, 0), mini(c.y + 4, w)):
				if seen[x * w + y]:
					continue
				seen[x * w + y] = 1
				var n := Vector2i(x, y)
				if not astar.is_point_solid(n) and astar.get_point_weight_scale(n) < 2.0:
					astar.set_point_weight_scale(n, penalty)
					touched.append(n)


# Who is hunting the stranger, by which route: {target, path, hunter, role, at}.
var hunts: Array = []


## A bandit setting off after the stranger's last position. If comrades who set
## off from near him are already going in the way he would, he may (by his type's
## `flank` chance) go round to come in from another side, to a point just past the
## spot, cutting off the escape, rather than follow them in single file. Detours much
## longer than the straight route aren't worth it.
func plan_hunt(e: Enemy, target: Vector2) -> Dictionary:
	hunts = hunts.filter(func(h): return is_instance_valid(h["hunter"]) and h["hunter"].alive \
		and h["hunter"] != e and clock - float(h["at"]) < 12.0)
	var me := e.global_position
	var direct := find_path(me, target)
	var my_side := approach_dir(direct, target)
	var ahead := hunts.filter(func(h): return h["target"].distance_to(target) < 100.0 \
		and h["from"].distance_to(me) < 220.0 \
		and abs(my_side.angle_to(approach_dir(h["path"], target))) < deg_to_rad(50.0))
	var route := direct
	var role := "direct"
	var goal := target
	if not ahead.is_empty() and randf() < float(e.tdata.get("flank", 0.6)):
		goal = target - my_side.rotated(randf_range(-0.5, 0.5)) * 65.0   # the far side
		var g := Iso.to_grid(goal)
		if g.x < 1.0 or g.y < 1.0 or g.x > size - 1.0 or g.y > size - 1.0 or not is_free(goal):
			goal = free_point_near(goal, 30.0)
		var avoid: Array = [direct]
		for h in ahead:
			avoid.append(h["path"])
		# a gentle nudge first, then harder; only a way in from another side counts
		for penalty in [3.5, 9.0]:
			var round_ := find_path(me, goal, avoid, penalty)
			if abs(approach_dir(round_, target).angle_to(my_side)) > deg_to_rad(50.0) \
					and _length(me, round_) < _length(me, direct) * 1.8 + 60.0:
				route = round_
				role = "flank"
				break
		if role != "flank":
			goal = target
	hunts.append({"target": target, "from": me, "path": route, "hunter": e, "role": role, "at": clock})
	return {"path": route, "role": role, "goal": goal}


## The direction a route closes in on its target from.
func approach_dir(route: PackedVector2Array, target: Vector2) -> Vector2:
	for k in range(route.size() - 1, -1, -1):
		if route[k].distance_to(target) > 55.0:
			return (route[k] - target).normalized()
	return Vector2.ZERO


func _length(from: Vector2, route: PackedVector2Array) -> float:
	var total := 0.0
	var prev := from
	for p in route:
		total += prev.distance_to(p)
		prev = p
	return total


func free_point_near(p: Vector2, radius: float, dice: RandomNumberGenerator = null) -> Vector2:
	for i in 12:
		var q := p + (Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(radius * 0.3, radius) if dice
			else Vector2.from_angle(randf() * TAU) * randf_range(radius * 0.3, radius))
		var c := _cell(q)
		if not astar.is_point_solid(c):
			return q
	return p


func find_cover(from: Vector2, threat: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := 1e9
	for c in cover_points:
		var d := from.distance_to(c)
		if d > 170.0 or d >= bd or c.distance_to(threat) < 70.0:
			continue
		if line_of_sight(threat, c, true):
			continue
		bd = d
		best = c
	return best


func enemy_under(screen_point: Vector2) -> Enemy:
	var best: Enemy = null
	var bd := 1e9
	for e in enemies:
		if not e.alive and not e.downed:
			continue
		var d := e.global_position.distance_to(screen_point)
		if e.downed:   # lying in the dirt: anywhere along him
			var l: PackedVector2Array = e.lie_line()
			var p := screen_point + Vector2(0, 2)   # (the body has a little height to it)
			d = Geometry2D.get_closest_point_to_segment(p, l[0], l[1]).distance_to(p)
			if d > 9.0:
				continue
		elif not Rect2(e.global_position + Vector2(-8, -36), Vector2(16, 38)).has_point(screen_point):
			continue
		if d < bd:
			bd = d
			best = e
	return best


# ------------------------------------------------------------------ events

const FLANKS := [0.0, 0.7, -0.7, 1.2, -1.2, 0.35, -0.35, 0.95, -0.95]
var _flank_i := 0


## Flank angles handed out in turn, so bandits joining a fight fan out to the sides.
func next_flank() -> float:
	_flank_i += 1
	return FLANKS[(_flank_i - 1) % FLANKS.size()]


func ally_in_line(shooter: Enemy, a: Vector2, b: Vector2) -> bool:
	return blocking_ally(shooter, a, b) != null


## The comrade (or townsman) standing in the line of fire from a to b, if any.
func blocking_ally(shooter: Enemy, a: Vector2, b: Vector2) -> Actor:
	var people: Array[Actor] = []
	people.append_array(enemies)
	for c in civilians:
		if not c.gone():
			people.append(c)
	for e in people:
		if e == shooter or not e.alive:
			continue
		var p := Geometry2D.get_closest_point_to_segment(e.global_position, a, b)
		if p.distance_to(e.global_position) < 12.0 and p.distance_to(b) > 8.0:
			return e
	return null


## A reachable spot about `dist` away from the threat, for a bandit running off.
func point_away(from: Vector2, threat: Vector2, dist: float) -> Vector2:
	var away := (from - threat).normalized()
	if away == Vector2.ZERO:
		away = Vector2.from_angle(randf() * TAU)
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var p := from + away.rotated(a + randf_range(-0.2, 0.2)) * dist
		var g := Iso.to_grid(p)
		if g.x > 1.0 and g.y > 1.0 and g.x < size - 1.0 and g.y < size - 1.0 and is_free(p):
			return p
	return free_point_near(from, dist * 0.5)


## A cover point near `near` that hides a crouching man from `threat` but lets
## him shoot standing up: the place to duck behind and pop up from.
func find_fighting_cover(me: Vector2, threat: Vector2, near: Vector2, keep: Vector2, taken: Array) -> Vector2:
	var best := Vector2.INF
	var bd := 1e9
	for c in cover_points:
		var dt := c.distance_to(threat)
		if dt < keep.x * 0.8 or dt > keep.y * 1.2:
			continue
		var score := c.distance_to(near) + c.distance_to(me) * 0.5
		if score > 220.0 or score >= bd:
			continue
		var clash := false
		for o in taken:
			if o.distance_to(c) < 24.0:
				clash = true
				break
		if clash:
			continue
		if line_of_sight(threat, c, true) or not line_of_sight(c, threat, false):
			continue
		bd = score
		best = c
	return best


func taken_positions(except: Enemy) -> Array:
	var out := []
	for e in enemies:
		if e != except and e.alive and e.fight_pos != Vector2.INF:
			out.append(e.fight_pos)
	return out


func report_sighting(pos: Vector2) -> void:
	seen_at = clock
	seen_pos = pos


## The man the stranger's come to cut loose, if the level has one: the gallows' or
## the pole's (both take the knife the same way).
func rescue() -> Node:
	return hanging if hanging else captive


## Held to his place by a man to kill: the hangman at the lever, the captor counting.
func holding(e: Enemy) -> bool:
	return hanging != null and hanging.holds(e) or captive != null and captive.holds(e)


## The first-time hints that come with time in a town: Tab once he's had his look
## at where he's needed, the stick he's carrying, and (in a quiet town) the peso.
func _hint_times() -> void:
	if clock > 10.0 and not marks().is_empty():
		firsts.once("tab")
	if clock > 14.0 and player.sticks > 0:
		firsts.once("dynamite")
	if clock > 40.0 and player.pesos > 0 and not level_entry.get("action", false):
		firsts.once("peso")


## Seconds since anyone in the gang saw or heard the stranger.
func staleness() -> float:
	return clock - seen_at


func _physics_process(delta: float) -> void:
	if state != "play":
		return
	clock += delta
	_hint_times()
	plans_left = PLANS_A_FRAME
	rescue_cd -= delta
	if rescue_cd <= 0.0:
		rescue_cd = 0.5
		_send_rescuers()
	alarm_cd -= delta
	if alarm_cd <= 0.0:
		alarm_cd = 0.5
		_gang_alarm(0.5)
		if war:
			_war_tick(0.5)
		elif level.has("turf"):
			_trespass_tick()
	if player.down:
		finish_cd -= delta
		if finish_cd <= 0.0:
			finish_cd = 3.0
			call_finishers()
	verdict_t = maxf(0.0, verdict_t - delta)
	dyn_cd = maxf(0.0, dyn_cd - delta)
	_pick_up_guns()
	_update_den(delta)
	_quiet = clock - last_gunfire
	for e in enemies:
		if e.alive and e.st == Enemy.St.COMBAT:
			_quiet = 0.0
			break
	if posse:
		posse.update(delta)
	elif level.has("camps"):   # (the last of the help walking in, with few enough already left)
		_maybe_posse()
	# Knowledge gone stale: the shooting dies down to the odd harassing shot at his
	# last known position from one bandit at a time, then stops altogether.
	var stale := staleness()
	if stale < FRESH or stale > HARASS_UNTIL:
		return
	harass_cd -= delta
	if harass_cd > 0.0:
		return
	harass_cd = HARASS_EVERY * randf_range(0.8, 1.3)
	var shooters: Array[Enemy] = []
	for e in enemies:
		if e.alive and e.st == Enemy.St.COMBAT and e.reaction == "" and not e.weapon.is_reloading() \
				and e.global_position.distance_to(seen_pos) < e.weapon.d["range"] * 0.8 \
				and not ally_in_line(e, e.global_position, seen_pos) \
				and line_of_sight(e.global_position, seen_pos, false):
			shooters.append(e)
	if not shooters.is_empty():
		shooters.pick_random().harass(seen_pos)


func is_free(p: Vector2) -> bool:
	return not astar.is_point_solid(_cell(p))


## A townsfolk type, the same way; 'palettes_from' borrows a bandit type's palettes.
func civilian_type(kind: String, overrides := {}) -> Dictionary:
	var c: Dictionary = enemy_data["civilians"]
	var t: Dictionary = c["defaults"].duplicate(true)
	t.merge(c["types"][kind], true)
	t.merge(overrides, true)
	if t.has("palettes_from"):
		t["palettes"] = enemy_data["types"][t["palettes_from"]]["palettes"]
	return t


## Where a frightened townsman runs: the nearest doorway that doesn't take him
## towards the shooting, or the edge of town if that's nearer.
func refuge_for(from: Vector2, threat: Vector2) -> Vector2:
	var away := (from - threat).normalized()
	var best := Vector2.INF
	var best_score := INF
	var haven := Vector2.INF   # the sister in the chapel doorway, calling folk in
	for c in civilians:
		if c.sister and c.alive and c.st == Civilian.St.SHELTER:
			haven = c.home
	for d in doors:
		var to := d - from
		var score := to.length()
		if haven != Vector2.INF and d.distance_to(haven) < 30.0 and from.distance_to(d) < SANCTUARY:
			score -= 150.0
		if to.length() > 8.0 and to.normalized().dot(away) < -0.3 and threat.distance_to(d) < from.distance_to(d):
			score += 400.0   # past the gunman: only if there's nothing else
		score += maxf(0.0, 90.0 - threat.distance_to(d)) * 4.0
		if score < best_score:
			best_score = score
			best = d
	var g := Iso.to_grid(from)
	var edge := g
	var m := minf(minf(g.x, g.y), minf(size - g.x, size - g.y))
	if m == g.x:
		edge.x = 0.6
	elif m == g.y:
		edge.y = 0.6
	elif m == size - g.x:
		edge.x = size - 0.6
	else:
		edge.y = size - 0.6
	var e := Iso.to_screen(edge)
	if is_free(e) and from.distance_to(e) + maxf(0.0, 90.0 - threat.distance_to(e)) * 4.0 < best_score:
		return e
	return best if best != Vector2.INF else point_away(from, threat, 200.0)


const SANCTUARY := 300.0   # px: townsfolk this near the chapel run to the sister's door


## A sort of man who may only turn up later (in a wave, out of the den, from a camp):
## his body's pictures loaded now, while the town's being built. Left to the first of
## them walking in, a body's atlas is a tenth of a second off the middle of a fight.
func warm_type(kind: String) -> void:
	if not enemy_data["types"].has(kind):
		return
	var tpl: String = enemy_type(kind)["template"]
	for part in town_parts().get(tpl, []):
		tex(meta["chars"][tpl]["parts"][part]["atlas"])


## A bandit type: the defaults, then the type, then any per-placement overrides.
func enemy_type(kind: String, overrides := {}) -> Dictionary:
	var t: Dictionary = enemy_data["defaults"].duplicate(true)
	t.merge(enemy_data["types"][kind], true)
	t.merge(overrides, true)
	return t


## Seconds since the last shot, as long as nobody is fighting.
## The quiet business of a town that isn't at war (the saloon girls out to the men on
## guard; the calls of nature): not in a fight's towns (the level's "action": Cruz
## Verde, Paso Esperanza).
func flirting_ok() -> bool:
	return not level_entry.get("action", false) and not Engine.has_meta("no_flirts")


func quiet_for() -> float:
	return _quiet


## The dead bandit an undertaker sees to next, now claimed by him: the nearest one
## the padre has blessed, or else the nearest he isn't about to bless, or else any.
func claim_body(by: Civilian) -> Enemy:
	var best: Enemy = null
	var best_score := INF
	if level.get("boothills", []).is_empty():
		return null   # (a town with no boot hill: nowhere to take them)
	for e in enemies:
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
	dead.append_array(enemies)
	dead.append_array(civilians)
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
	for e in enemies:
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


## Their general down: the gang's lost its head.
func lose_the_head(who: Enemy) -> void:
	var gs: Dictionary = gangs[who.gang]
	if gs["leaderless"]:
		return
	gs["leaderless"] = true
	if who.gang == "":
		hud.banner("¡Mataron al general!  The garrison's lost its head!")
	else:
		hud.banner("%s is dead!  The %s have lost their head!" % [who.tdata["name"], who.gang])
	sfx("sting", null, -6.0, 0.0)
	stats["lost its head"] = stats.get("lost its head", 0) + 1
	for e in enemies:
		if e.alive and e != who and e.gang == who.gang:   # (the other gang's only glad of it)
			e.lose_heart()


## The machine gun's cut a man down: the men by him who the stranger can see take
## fright (only those: a rout starting somewhere off down the line where he can't
## see it would be no use to anyone). What he can see is the 1280x720 window's view
## round the middle of the screen, whatever the window: a big monitor shows more of
## the line, but doesn't break more of it.
func _gun_fright(at: Vector2) -> void:
	var seen := HUD_PAGE * 2.0 / VIEW_ZOOM
	var view := Rect2(camera.get_screen_center_position() - seen / 2.0, seen)
	for o in enemies:
		if o.alive and o.assault and not o.deserting and o.flag_at == Vector2.INF \
				and o.global_position.distance_to(at) < GUN_FEAR_NEAR \
				and (view.has_point(o.global_position) or (o.global_position.distance_to(player.global_position) < GUN_FEAR_SEEN
					and line_of_sight(player.global_position, o.global_position, false))):
			o.gun_fright(at)   # (on his screen, or near enough him to see plainly)


## A deserter off the edge of the map: gone, not dead (nobody to bury, no gun dropped).
func gone_off(e: Enemy) -> void:
	enemies.erase(e)
	if posse and posse.members.has(e):   # (out of the posse too: the next man leads, if it was him)
		posse.members.erase(e)
		if posse.leader == e:
			posse._pick_leader()
	e.set_physics_process(false)   # (out of the reckoning; freed at the frame's end)
	e.visible = false
	if e.ghost:
		e.ghost.queue_free()
	e.cone.queue_free()
	e.queue_free()


## Their capitán down: every man on the field shaken, the faint-hearted off; the
## companies still on the road haven't heard, and come on as before.
func _commander_down(who: Enemy) -> void:
	hud.banner("¡Mataron al capitán!  They've lost their commander!")
	sfx("sting", null, -6.0, 0.0)
	stats["commander down"] = stats.get("commander down", 0) + 1
	for e in enemies:
		if e.alive and e != who:
			e.lose_heart()


## The colours down in the dirt: a blow to every man who sees them go (the levas
## lose heart; the rest are shaken). The first time, the nearest regular runs to
## raise them again; the second, they stay down.
func _flag_down(bearer: Enemy) -> void:
	stats["colours down"] = stats.get("colours down", 0) + 1
	var at := bearer.global_position - bearer.facing * 8.0
	var fp: Array = meta["objects"]["flag_down"]["footprint"]
	_place_object("flag_down", Iso.to_grid(at) - Vector2(fp[0], fp[1]) * 0.5)
	flags.append({"at": at, "rec": placed[-1]})
	hud.toast("Their colours are down")
	for o in enemies:
		if o.alive and o != bearer and o.global_position.distance_to(at) < FLAG_SEEN:
			if o.kind == "leva" and Enemy.assault_rng.randf() < FLAG_BREAKS:
				o.lose_heart()   # (some of the levas: the rest stay, shaken)
			else:
				o.shaken = minf(1.0, o.shaken + 0.5)
	if bearer.has_meta("raised"):
		return   # (raised once, and down again: they stay down)
	var best: Enemy = null
	for o in enemies:
		if o.alive and o != bearer and o.tdata.get("flag", "") == "raise" and o.flag_at == Vector2.INF \
				and not o.posted() and o.reaction != "flee" and o.global_position.distance_to(at) < FLAG_RAISE \
				and (best == null or o.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = o
	if best:
		best.raise_flag(at)


## A man at the fallen colours: up they go, if they're still there.
func take_up_flag(o: Enemy) -> void:
	for f in flags:
		if f["at"].distance_to(o.global_position) < 24.0:
			flags.erase(f)
			lift_object(f["rec"])
			o.take_flag()
			stats["colours raised"] = stats.get("colours raised", 0) + 1
			for e in enemies:
				if e.alive and e != o and e.global_position.distance_to(o.global_position) < FLAG_SEEN:
					e.shaken = maxf(0.0, e.shaken - 0.3)
			return


## A free plot on boot hill, a little apart from the other new graves.
func grave_spot() -> Vector2:
	var r: Array = level["boothills"][0]
	var p := Vector2.ZERO
	for i in 30:
		p = Iso.to_screen(Vector2(randf_range(r[0] + 1.0, r[2] - 1.0), randf_range(r[1] + 1.0, r[3] - 1.0)))
		if not is_free(p):
			continue
		var apart := true
		for g in graves:
			apart = apart and g.distance_to(p) > 16.0
		if apart:
			break
	graves.append(p)
	return p


## The blood under a body, laid on the ground as he comes to rest and spreading a
## little. It's apart from the body's sprite, so it stays put if he's dragged off.
func lay_pool(a: Actor) -> void:
	var pools: Dictionary = meta.get("pools", {})
	if not pools.has(a._death):
		return
	var info: Dictionary = pools[a._death][Iso.dir8(a.facing)]
	var s := Sprite2D.new()
	s.texture = tex(info["file"])
	s.centered = false
	s.offset = -Vector2(info["anchor"][0], info["anchor"][1])
	s.position = a.global_position
	s.scale = Vector2.ONE * tex_scale * 0.4
	s.modulate.a = 0.0
	decals.add_child(s)
	if a is Enemy:
		blood_pools.append({"at": a.global_position, "body": a, "known": [], "sprite": s})
	var land := a.anim("full/" + a._death)
	var t: float = land["frames"][0].size() / float(land["fps"]) * 0.8
	var tw := create_tween()
	tw.tween_interval(t)
	tw.tween_property(s, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(s, "scale", Vector2.ONE * tex_scale, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Into the ground: the body's gone (no longer anything for the bandits to find)
## and a fresh cross marks the spot.
func bury(body: Actor, at: Vector2) -> void:
	body.visible = false
	body.set_meta("buried", true)
	body.remove_meta("claimed_by")
	stats["burials"] = stats.get("burials", 0) + 1
	fresh_grave(at)


## Last night's broken bottles (the level's "litter"), lying where they were dropped:
## green and brown glass and a dark stain of what was in them. On their own dice.
func _litter() -> void:
	for p in level.get("litter", []):
		var at := Iso.to_screen(Vector2(p[0], p[1]))
		var col: Color = [Color(0.4, 0.66, 0.4), Color(0.68, 0.44, 0.2), Color(0.86, 0.94, 0.98)][litter_rng.randi() % 3]
		decals.add(at + Vector2(litter_rng.randf_range(-3, 3), 2), litter_rng.randf_range(5.5, 7.5), Color(0.2, 0.12, 0.07, 0.4))
		for i in litter_rng.randi_range(8, 11):
			decals.add(at + Vector2(litter_rng.randf_range(-8, 8), litter_rng.randf_range(-4, 4)),
				litter_rng.randf_range(1.1, 1.9), Color(col.r, col.g, col.b, 0.95))


func _on_boot_hill(g: Vector2) -> bool:
	for r in level.get("boothills", []):
		if g.x >= r[0] and g.x <= r[2] and g.y >= r[1] and g.y <= r[3]:
			return true
	return false


## The grave digger's done: the pit filled in over the coffin, and a fresh grave.
func fill_grave(gr: Dictionary) -> void:
	gr["done"] = true
	gr["sprite"].visible = false
	stats["graves dug"] = stats.get("graves dug", 0) + 1
	fresh_grave(gr["at"])


## The coffin let down into the hole: the pit now shows its lid.
func lower_coffin(gr: Dictionary) -> void:
	gr["in"] = true
	var m: Dictionary = meta["objects"]["open_grave_in"]
	var spr: Sprite2D = gr["sprite"]
	spr.texture = tex(m["file"])
	spr.offset = ((Iso.to_screen(gr["g"]) - spr.position) / tex_scale - Vector2(m["anchor"][0], m["anchor"][1])).round()


## A heap of fresh earth with the cross at its head, unlike the old graves, and one
## for the mourners to come to.
func fresh_grave(at: Vector2) -> void:
	var g := Iso.to_grid(at)
	var mf: Array = meta["objects"]["mound"]["footprint"]
	_place_object("mound", g - Vector2(mf[0], mf[1]) * 0.5)
	var cf: Array = meta["objects"]["cross"]["footprint"]
	_place_object("cross", g - Vector2(mf[0] * 0.5 + cf[0] * 0.6, cf[1] * 0.5))
	to_mourn.append({"at": at, "mourners": 0, "done": false})


## The oldest fresh grave nobody has wept over yet, with room for one more at it
## (two at most), now hers to go to; or none.
func grave_to_mourn() -> Dictionary:
	for g in to_mourn:
		if not g["done"] and g["mourners"] < 2:
			g["mourners"] += 1
			return g
	return {}


func make_noise(pos: Vector2, radius: float, kind: String, source: Node) -> void:
	if kind == "revelry":   # a drunk's round at the sky at a party: a flash, and nobody minds
		if night:
			night.flash(pos, "shot")
		return
	if kind == "scream" and turnout and (turnout.in_party(pos) or turnout.in_party(source.global_position)):
		turnout.trouble(pos, "scream")   # (a guest crying murder: that's the party over)
	if kind in ["shot", "enemy_shot", "blast"]:
		last_gunfire = clock
		last_gunfire_at = pos
		for sh in shutters:
			sh.hear_shot(pos, radius)
		if den.has("door") and not den["rallied"] and pos.distance_to(den["door"]) < DEN_EAR:
			den["heat"] += 3.0 if kind == "blast" else 1.0
			den["alarm"] = pos
			if den["heat"] >= DEN_HEAT:
				rally("gunfire")
	if night and kind in ["shot", "enemy_shot"]:
		night.flash(pos, "shot")   # (the muzzle flash, lighting him and all round him a moment)
	if kind == "shot" and source == player:
		_note_fire(player.global_position)
	# a shot of his under the party's band might be any drunk's, and one as the
	# fireworks go up is one of them: it raises nothing by itself, and gives nothing
	# away but to whoever goes to see (see Band, Fireworks)
	var covered := kind == "shot" and band != null and band.playing and band.hears(pos)
	if kind == "shot" and source == player and fireworks and fireworks.going():
		covered = true   # (the fireworks' bangs: a man close by who saw him fire knows better, and fights: see Fireworks)
		stats["shots under fireworks"] = stats.get("shots under fireworks", 0) + 1
	if not covered:
		raise_alarm({"shot": 1.0, "enemy_shot": 0.3, "blast": 6.0}.get(kind, 0.0), pos)
	if kind == "shot":
		player_fired = true
		if not covered:
			report_sighting(pos)   # his muzzle flash and the crack give him away
	for e in enemies:
		if e.alive:
			e.hear(pos, radius, kind, source)
	for c in civilians:
		if c.alive:
			c.hear(pos, radius, kind, source)
	if kind in ["shot", "enemy_shot", "blast"]:
		for h in hens:
			if h.position.distance_to(pos) < radius * 0.7:
				h.scare(pos)


func alert_allies(caller: Enemy, radius: float, target: Vector2) -> void:
	for e in enemies:
		if e != caller and e.alive and e.gang == caller.gang and e.global_position.distance_to(caller.global_position) < radius:
			e.alert_to(target)


## The close-up is the stand-off moment: a bandit lays eyes on the stranger before a
## single shot has been fired. Alerts caused by the hero's own gunfire skip it.
func on_enemy_alert(e: Enemy, spotted: bool) -> void:
	if spotted and turnout and turnout.is_party_man(e):
		turnout.trouble(e.last_known, "spotted")   # (one of the party's on to him: they all are)
	var now := clock
	if not alerted_once and spotted and not player_fired:
		alerted_once = true
		Engine.time_scale = 0.3
		closeup_left = 1.7
		hud.show_eyes()
		sfx("sting", null, -2.0, 0.0)
		last_twang = now
	elif now - last_twang > 7.0:
		last_twang = now
		sfx("twang", null, -6.0, 0.0)


## His record from the other towns, for the sermon (see Funeral): what he did in the
## towns he's won (see Record), or one of the made-up ones (the tests' meta, or
## --record=NAME).
func _record() -> Dictionary:
	var r = Engine.get_meta("record", _args.get("record", ""))
	if r is Dictionary:
		return r
	return Funeral.RECORDS.get(r, {}) if r != "" else Record.merged(Record.towns())


## "FORGET WHAT HE DID": once to ask, twice to wipe every town's record (see Record).
## The picker's "FORGET THE HINTS": asked twice, like his record, then every
## first-time hint is told again.
func forget_hints() -> void:
	level_pick = levels.size() + 1
	if not hints_armed:
		hints_armed = true
		sfx("close", null, -8.0)
		return
	hints_armed = false
	firsts.forget()
	hud.toast("Forgotten. He'll be told again.")
	sfx("bell", null, -8.0, 0.0)


func forget_record() -> void:
	level_pick = levels.size()
	if not forget_armed:
		forget_armed = true
		sfx("close", null, -8.0)
		return
	forget_armed = false
	Record.forget()
	ridden.clear()   # (the towns' "quiet now" goes with the wins it marked)
	_remember()
	hud.toast("Forgotten. He rides in with a clean name.")
	sfx("bell", null, -8.0, 0.0)


## A town won: what he did in it, kept for his funeral (see Record). Not the funeral
## itself, nor the towns kept for the tests.
func _keep_record() -> void:
	if level.has("coffin") or level_entry.get("hidden", false):
		return
	var rec := {"innocents": innocents, "priests_dead": int(stats.get("priests dead", 0))}
	if hanging:
		rec["condemned"] = "hanged" if hanging.state in ["hanged", "shot"] else "saved"
	if captive:   # (each town's own man: Cruz Verde's captive, Puente de Plata's striker)
		rec[level_entry.get("captive", {}).get("record", "captive")] = "dead" if captive.state == "dead" else "saved"
	if cargo:
		rec["carriers_dead"] = cargo.lost_carriers
	var named: Array = level.get("gangs", [])
	if named.size() == 2:
		rec["silencio_wiped"] = alive_in(named[0]) == 0 and alive_in(named[1]) == 0
	if level_entry.has("wiped"):   # a town that counts it a sin to leave none of them (its "wiped": the record's key)
		rec[level_entry["wiped"]] = alive_enemies() == 0
	Record.keep(level_entry["id"], rec)


## One of his sins, on screen a moment: what it was, and who'll hear of it.
func verdict(title: String, sub: String) -> void:
	verdict_title = title
	verdict_sub = sub
	verdict_t = 3.5


## At the funeral: enough of them dead (Enemy.BATTLE) that it's plainly a battle.
func battle() -> bool:
	return level.has("arms") and deaths.size() >= Enemy.BATTLE


## How many of the gang have died in the last `secs` seconds.
func recent_deaths(secs: float) -> int:
	var n := 0
	for t in deaths:
		if clock - t <= secs:
			n += 1
	return n


func _on_enemy_died(e: Actor) -> void:
	var side := gang_of(e)
	gangs[side]["fallen"] += 1
	deaths.append(clock)
	e.set_meta("fell", deaths[-1])
	if battle():
		for o in enemies:   # (it's a battle now, not a funeral: the rest think of their long guns)
			if o.alive and o.st == Enemy.St.COMBAT:
				o.consider_arming()
	# a knife in the dark (Enemy.silent_death): nobody hears a thing, and only a man
	# who has him in view at the time knows it's happened; the rest find out from
	# the body
	var silent: bool = e is Enemy and e.silent_death
	var witnesses: Array = enemies.filter(func(o: Enemy) -> bool:   # (looked over the once: a ray each)
		return o.alive and o != e and o.global_position.distance_to(e.global_position) < 180.0 and \
			(o.visibility_of(e.global_position, false, false) > 0.0 if silent else true))
	if e.killer == player:
		stats["his kills"] = stats.get("his kills", 0) + 1
		if player.down:   # from the dirt: and a man coming to finish him, or an officer, is a blow to them
			stats["kills while down"] = stats.get("kills while down", 0) + 1
			e.set_meta("from_dirt", true)
			player.dropped_one()
			if e is Enemy and (e.finishing or e.rank >= 2):
				for o in enemies:
					if o.alive and o.global_position.distance_to(e.global_position) < 200.0:
						o.shaken = minf(1.0, o.shaken + 0.4)
	if not silent or not witnesses.is_empty():
		raise_alarm(5.0, e.global_position, side)
	if e is Enemy and e.tdata.get("coordinator", false):
		lose_the_head(e)
	elif e is Enemy and e.tdata.get("commander", false):
		_commander_down(e)
	if e is Enemy and e.carries_flag():
		_flag_down(e)
	if e is Enemy and e.killer == player and player.gun:
		_gun_fright(e.global_position)
	if e.has_meta("scout") and e.alarm_role == "scout":
		raise_alarm(10.0, e.global_position, side)   # sent to look, and never came back
		stats["scouts lost"] = stats.get("scouts lost", 0) + 1
	if e.killer == player and not spot_at(player.global_position).is_empty():
		spot_at(player.global_position)["kills"] += 1
	for o in witnesses:
		if o.alive:
			o.witness_death(e.global_position, e.killer.global_position if is_instance_valid(e.killer) and e.killer is Enemy else player.global_position, e)
	if e is Enemy and level.has("turf") and not war:   # one of theirs saw him go down: whose doing?
		for o in witnesses:
			if o.alive and o.gang == e.gang and line_of_sight(o.global_position, e.global_position, false):
				weigh_death(o, e)
				break
	for c in civilians:
		c.witness_death(e.global_position)
	if _args.has("bot"):
		print("%.1fs  %s down, %d left" % [(Time.get_ticks_msec() - start_time) / 1000.0, e.kind, alive_enemies()])
	_drop_kit(e)
	var ammo: String = e.weapon.ammo()
	if Pickup.AMOUNT.has(ammo):   # nothing to take from a derringer
		# (the poacher's Sharps rounds, new to the table, fall where he lies: no dice,
		# so the fights the tests replay stay as they were)
		var off := Vector2(3, 4) if ammo == "sharps" else Vector2(randf_range(-6, 6), 4)
		var p := _drop_ammo(ammo, e.global_position + off)
		for g in loose_guns:
			if g["under"] == e:
				g["ammo"] = p   # it goes with his gun
				g["ammo_kind"] = ammo
				break
	_maybe_posse()
	var coming: bool = den.has("door") and den["rallied"] and not den["squad"].is_empty() \
		or director != null and not director.done()   # (more on the way: it isn't over)
	if alive_enemies() == 0 and state == "play" and not coming and cargo == null and bridge == null:   # (the cargo's won at the wagon, the bridge back at the camp)
		state = "won"
		ridden[level_entry["id"]] = true
		_remember()
		_keep_record()
		end_time = Time.get_ticks_msec()
		hud.show_message("THE TOWN IS QUIET" if not player.down else "FROM THE DIRT", _tally().trim_suffix("   -   "), onward())
		sfx("win", null, -2.0, 0.0)


## Down but not dead, and on his feet again: he's not one of the fallen after all, nor
## one the stranger's put down, till he falls for good.
func not_dead_yet(e: Enemy) -> void:
	var gs: Dictionary = gangs[gang_of(e)]
	gs["fallen"] = maxi(0, gs["fallen"] - 1)   # (none, if a camp's men coming in started the count again)
	var i := deaths.find(e.get_meta("fell", -1.0))
	if i >= 0:
		deaths.remove_at(i)
	if e.killer == player:
		stats["his kills"] = stats.get("his kills", 0) - 1
		if e.has_meta("from_dirt"):
			stats["kills while down"] = stats.get("kills while down", 0) - 1
	e.remove_meta("from_dirt")


## The end screen's count: how many of them he put down (and how many of those from
## the dirt), and any townsfolk.
func _tally() -> String:
	var n: int = stats.get("his kills", 0)
	var line := "%d of the gang by your hand" % n if n > 0 else "not one of the gang by your hand"
	if stats.get("kills while down", 0) > 0:
		line += " (%d from the dirt%s)" % [stats["kills while down"], ", and up again" if stats.has("rose from the dirt") else ""]
	return line + "   -   " + (hanging.line() if hanging else "") + (captive.line() if captive else "") \
		+ (cargo.line() if cargo else "") + (strongbox.line() if strongbox else "") + (bridge.line() if bridge else "") \
		+ _innocents_line() + _padre_line()


## The sister took him in: nobody's saying more than that.
func _padre_line() -> String:
	return "the padre: in God's hands   -   " if stats.has("padre taken in") else ""


func _innocents_line() -> String:
	if innocents == 0:
		return ""
	return "innocents shot: %d   -   " % innocents


## A townsman down. If the hero did it, the town takes note (and so do we).
func _on_civilian_died(c: Actor) -> void:
	if c is Civilian and c.carried:
		spill_guns(c)
	var murder: bool = c.killer != null and c.killer.is_player
	if murder:
		innocents += 1
		stats["innocents"] = innocents
		verdict("AN INNOCENT", "the town will remember")
	if c is Civilian and c.priest:   # (however it came about: on his record, see Record)
		stats["priests dead"] = stats.get("priests dead", 0) + 1
	for o in civilians:
		if o != c:
			if murder:
				o.witness_murder(c.global_position)
			else:
				o.witness_death(c.global_position)


## A level won or lost by something other than the gang or the stranger dying (the
## cargo away, or nobody left to carry it).
func end_level(won: bool, title: String, sub := "") -> void:
	if state != "play":
		return
	state = "won" if won else "lost"
	end_time = Time.get_ticks_msec()
	if won:
		ridden[level_entry["id"]] = true
		_remember()
		_keep_record()
	else:
		Engine.time_scale = 0.35
	hud.show_message(title, sub if sub != "" else _tally().trim_suffix("   -   "), onward())
	sfx("win" if won else "lose", null, -2.0, 0.0)


func _on_player_died(_p: Actor) -> void:
	if state != "play":
		return
	state = "lost"
	end_time = Time.get_ticks_msec()
	Engine.time_scale = 0.35
	hud.show_message("ADIOS, AMIGO", _tally().trim_suffix("   -   "), onward(), why_dead())
	sfx("lose", null, -2.0, 0.0)


## How he died and one thing to try next time, in plain words: [cause, tip]. The
## tip is hints.json's rule that fits the most of what happened (see its _doc).
func why_dead() -> PackedStringArray:
	var d: Dictionary = player.death
	var how: String = d.get("how", "shot")
	var by: Actor = d.get("by")
	var cause := "Shot."
	match how:
		"bled":
			cause = "Bled out."
		"blast":
			cause = "Killed in a blast."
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
	for r in hints["death"]:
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


## The shot that should have killed him has put him down instead: the moment
## slowed, a sting, the gang calling it, and the boldest of them walking up.
func on_player_down(shooter: Actor) -> void:
	stats["last stand"] = 1
	hurt_fx = 1.0
	add_shake(6.0)
	sfx("sting", null, -2.0, 0.0)
	Engine.time_scale = 0.5
	down_slow = 0.6
	heart_t = 0.8
	hud.toast("Down! Drop three from the dirt, or B to bandage")
	var caller: Enemy = null
	for e in enemies:
		if e.alive and e.revealed and line_of_sight(e.global_position, player.global_position, false) and \
				(caller == null or e.global_position.distance_to(player.global_position) < caller.global_position.distance_to(player.global_position)):
			caller = e
	if caller:
		caller.say_line("down", ["¡Ya cayó!", "He's down!", "¡Lo tenemos!", "Finish him!"])
	call_finishers()


## Up out of the dirt with three of them lying round him: anyone who sees it loses
## his nerve a little, and the nearest says what they're all thinking.
func on_player_rise() -> void:
	stats["rose from the dirt"] = 1
	hud.toast("Up from the dirt")
	add_shake(3.0)
	sfx("sting", null, -4.0, 0.0, rise_rng)
	var caller: Enemy = null
	for e in enemies:
		e.finishing = false
		if e.alive and line_of_sight(e.global_position, player.global_position, false):
			e.shaken = minf(1.0, e.shaken + 0.5)
			if caller == null or e.global_position.distance_to(player.global_position) < caller.global_position.distance_to(player.global_position):
				caller = e
	if caller:
		caller.say_line("rise", ["¡No se muere!", "He's getting up!", "¡Es el diablo!", "Madre de Dios..."], rise_rng)


## The bold ones who can see him lying there walk up to finish it (no more than a
## couple at once; when one falls, another may try).
func call_finishers() -> void:
	if not player.down:
		return
	var n := enemies.filter(func(e): return e.alive and e.finishing).size()
	var near: Array = enemies.filter(func(e): return e.alive and not e.finishing and e.revealed and not e.panic \
		and e.st == Enemy.St.COMBAT and line_of_sight(e.global_position, player.global_position, false))
	near.sort_custom(func(a, b): return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	for e in near:
		if n >= FINISHERS:
			break
		if randf() < float(e.tdata["finish"]):
			e.finishing = true
			n += 1
			stats["walk up to finish"] = stats.get("walk up to finish", 0) + 1
			e.say_line("finish", ["Stay down, gringo.", "Adiós, amigo.", "¡Ahora sí!", "I'll do it."])


func on_player_hurt() -> void:
	if _args.has("bot"):
		print("%.1fs  hero hit, hp %d" % [(Time.get_ticks_msec() - start_time) / 1000.0, player.hp])
	hurt_fx = 1.0
	add_shake(4.0)
	if not player.down:
		firsts.once("hurt")


func alive_enemies() -> int:
	var n := 0
	for e in enemies:
		if e.alive:
			n += 1
	return n


# ------------------------------------------------------------------ effects

func add_shake(amount: float) -> void:
	shake = max(shake, amount)


func spawn_bullet(origin: Vector2, vel: Vector2, range_px: float, damage: int, shooter: Actor, height: float,
		pellet: bool, pierce := 0, own_cover := 26.0) -> void:
	var b := Bullet.new()
	b.setup(self, origin, vel, range_px, damage, shooter, height, pellet)
	b.pierce = pierce
	b.own_cover = own_cover
	var with := shooter.shooting_with() if shooter else null
	if with:   # (the Sharps: through a wall, and through a man)
		b.walls = with.d.get("walls", {})
		b.men = int(with.d.get("men", 0))
	world.add_child(b)


func muzzle_flash(holder: Actor, dir: Vector2) -> void:
	var m: Dictionary = meta["muzzle"]
	var s := Sprite2D.new()
	s.texture = tex(m["file"])
	s.hframes = int(m["frames"])
	s.frame = randi() % 2
	s.centered = true
	s.position = holder.global_position + Vector2(0, 1)
	s.scale = Vector2.ONE * tex_scale
	var tip: Vector2 = holder.muzzle_offset() + dir * 2.0
	s.offset = (tip / tex_scale).round()
	world.add_child(s)
	get_tree().create_timer(0.05, false).timeout.connect(s.queue_free)
	# Black powder: every shot leaves a cloud that hangs and drifts off on the wind.
	var puff := Puff.new()
	puff.position = holder.global_position + Vector2(0, 2)
	var base := tip + Vector2(0, -1)
	var n: int = holder.weapon.d.get("smoke", 9)
	var push: float = holder.weapon.d.get("smoke_push", 1.0)
	for i in n:
		var shade := randf_range(0.78, 0.95)
		puff.smoke(base + dir * randf_range(0, 8), dir.rotated(randf_range(-0.5, 0.5)) * randf_range(10, 50) * push + Vector2(0, -randf_range(2, 10)),
			randf_range(2.5, 4.5), randf_range(1.5, 3.0), Color(shade, shade * 0.97, shade * 0.93, 0.42), randf_range(2.5, 4.5),
			WIND + Vector2(randf_range(-3, 3), randf_range(-3, 0)))
	world.add_child(puff)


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
	var looks: Array = meta["guns"][kind]
	var g: Dictionary = looks[dice.randi() % looks.size()] if dice else looks.pick_random()
	var s := Sprite2D.new()
	s.texture = tex(g["file"])
	s.centered = false
	s.scale = Vector2.ONE * tex_scale
	s.offset = -Vector2(g["anchor"][0], g["anchor"][1])
	s.position = at
	world.add_child(s)
	var spr_offset := s.offset
	s.offset = spr_offset + Vector2(0, -fall / tex_scale)
	var tw := create_tween()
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
	p.setup(self, at, kind)
	world.add_child.call_deferred(p)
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


# ------------------------------------------------------------------ the den

func _update_den(delta: float) -> void:
	if not den.has("door"):
		return
	if den["rallied"]:
		_spill_out(delta)
		return
	den["heat"] = maxf(0.0, den["heat"] - DEN_COOL * delta)
	den["runner_cd"] = maxf(0.0, den["runner_cd"] - delta)
	var fighting := false
	for e in enemies:
		if e.alive and e.st == Enemy.St.COMBAT:
			fighting = true
			break
	den["fight_t"] = den["fight_t"] + delta if fighting else 0.0
	var r = den["runner"]
	if r != null and (not is_instance_valid(r) or not r.alive):
		den["runner"] = null
		den["runner_cd"] = RUNNER_CD
		r = null
	if r == null and fighting and den["fight_t"] > RUNNER_AFTER and den["runner_cd"] <= 0.0:
		_send_runner()


## Someone breaks off from the fight and runs for the saloon: the least use in it
## (the weak types first), nearest the door, and not the one with the stranger in
## his sights.
func _send_runner() -> void:
	var best: Enemy = null
	var best_score := INF
	for e in enemies:
		if not e.alive or e.st != Enemy.St.COMBAT or e.in_posse or e.rank >= 2 or e.sees_player or e.posted():
			continue
		var score: float = e.global_position.distance_to(den["door"])
		score += 0.0 if e.kind in ["bandido", "pistolero", "drunkard"] else 300.0
		if score < best_score:
			best_score = score
			best = e
	if best:
		den["runner"] = best
		best.run_for_help(den["door"])
		stats["runners"] = stats.get("runners", 0) + 1


## The reserve comes out: a shout from inside, the den's shutters slam, and a
## moment later they spill out of the door one after another, spoiling for a fight.
func rally(cause: String) -> void:
	if den.is_empty() or den["rallied"] or state != "play":
		return
	den["rallied"] = true
	den["cause"] = cause
	den["spawn_t"] = 2.5   # chairs scrape: a moment's warning
	if seen_pos != Vector2.ZERO and staleness() < 10.0:
		den["alarm"] = seen_pos
	for sh in shutters:
		if sh.get_parent() == den["sprite"] and not sh.shut:
			sh._slam_in(randf_range(0.0, 0.6))
	hud.banner("¡Vámonos, muchachos!  The saloon empties!")
	sfx("sting", null, -6.0, 0.0)
	stats["rally"] = cause


func _spill_out(delta: float) -> void:
	if den["squad"].is_empty() or state != "play":
		return
	den["spawn_t"] -= delta
	if den["spawn_t"] > 0.0:
		return
	den["spawn_t"] = 0.7
	var kind: String = den["squad"].pop_front()
	var door: Vector2 = den["door"]
	var at := door + Vector2(randf_range(-6.0, 6.0), randf_range(0.0, 6.0))
	var en := _add_enemy(kind, at, PackedVector2Array(), rad_to_deg((den["alarm"] - door).angle()))
	# after the fight: back out front of the den, each to his own spot, out in the
	# open towards where the trouble was (all on one, or one they can't reach, and
	# they'd jostle there for good, blocking the way past)
	var fwd: Vector2 = (den["alarm"] - door).normalized()
	var homes: Array = den.get_or_add("homes", [])
	var angles: Array = range(12).map(func(k): return k * TAU / 12.0)
	angles.sort_custom(func(a, b): return Vector2.from_angle(a).dot(fwd) > Vector2.from_angle(b).dot(fwd))
	en.home = door + fwd * 40.0
	var found := false
	for r in [36.0, 56.0, 76.0]:
		for a in angles:
			var spot: Vector2 = door + Vector2.from_angle(a) * r
			if is_free(spot) and clear_path(door, spot) and homes.all(func(h): return h.distance_to(spot) > 18.0):
				en.home = spot
				found = true
				break
		if found:
			break
	homes.append(en.home)
	en.enter_combat(den["alarm"], false, false)
	if randf() < 0.5:
		en.say_line("spot", ["¡Vámonos!"])
	stats["reinforcements"] = stats.get("reinforcements", 0) + 1


# ------------------------------------------------------------------ firing spots

func spot_at(at: Vector2) -> Dictionary:
	for s in fire_spots:
		if at.distance_to(s["centre"]) < SPOT_SPAN:
			return s
		for p in s["points"]:
			if at.distance_to(p) < SPOT_LINK:
				return s
	return {}


func _note_fire(at: Vector2) -> void:
	fire_spots = fire_spots.filter(func(s): return clock - s["last_t"] < SPOT_FORGET)
	var s := spot_at(at)
	if s.is_empty():
		s = {"centre": at, "points": [], "peeks": 0, "kills": 0, "last_t": -100.0}
		fire_spots.append(s)
	if clock - s["last_t"] > PEEK_GAP:
		s["peeks"] += 1
	s["last_t"] = clock
	var pts: Array = s["points"]
	for i in pts.size():
		if pts[i].distance_to(at) < 14.0:
			pts.remove_at(i)
			break
	pts.push_front(at)
	if pts.size() > 4:
		pts.pop_back()
	var c := Vector2.ZERO
	for p in pts:
		c += p
	s["centre"] = c / pts.size()


func spot_hot(s: Dictionary) -> bool:
	return s["peeks"] >= SPOT_HOT and clock - s["last_t"] < SPOT_FORGET


## A place for him to keep his gun on: the newest firing place he can see of a
## spot the stranger keeps shooting from, within his gun's reach, if the spot
## hasn't got its watchers already.
func watch_post(e: Enemy) -> Dictionary:
	var best: Dictionary = {}
	for s in fire_spots:
		if not spot_hot(s) or (not best.is_empty() and s["last_t"] < best["spot"]["last_t"]):
			continue
		var n := 0
		for o in enemies:
			n += 1 if o.alive and o != e and o.watch_spot == s else 0
		if n >= WATCHERS:
			continue
		for p in s["points"]:
			var d := e.global_position.distance_to(p)
			if d > 30.0 and d < e.weapon.d["range"] * 0.9 and line_of_sight(e.global_position, p, false):
				best = {"spot": s, "at": p}
				break
	return best


# ------------------------------------------------------------------ dynamite

## Where this bandit would throw a stick, or INF: the stranger was just seen at a
## spot he's killed from more than once and still fires from, in throwing range
## and with no wall in the way, and none of the gang standing near it. Only one
## stick lit at a time, and a while between blasts.
func dynamite_target(e: Enemy) -> Vector2:
	if Engine.has_meta("no_dynamite") or dyn_cd > 0.0 or not lit.is_empty() or staleness() > FRESH:
		return Vector2.INF
	var s := spot_at(seen_pos)
	if s.is_empty() or s["kills"] < DYN_KILLS or clock - s["last_t"] > DYN_FRESH:
		return Vector2.INF
	var d := e.global_position.distance_to(seen_pos)
	if d < THROW_MIN or d > THROW_MAX or not line_of_sight(e.global_position, seen_pos, false):
		return Vector2.INF
	for o in enemies:
		if o != e and o.alive and o.global_position.distance_to(seen_pos) < Dynamite.R + 12.0:
			return Vector2.INF
	return seen_pos


func light_stick(by: Enemy) -> Dynamite:
	var d := Dynamite.new()
	world.add_child(d)
	d.setup(self, by)
	lit.append(d)
	stats["dynamite lit"] = stats.get("dynamite lit", 0) + 1
	return d


## A peso of the stranger's comes down in the street with a clink, and lies there to
## be had. The nearest of the gang in earshot with nothing better to do goes for it
## (only the one); nobody near, and it's still his to pick up. The gang remembers
## money falling from the sky by the same spot (see Enemy.go_for_peso).
func peso_landed(at: Vector2) -> void:
	sfx("clink", at, -6.0, 0.08, peso_rng)
	stats["pesos tossed"] = stats.get("pesos tossed", 0) + 1
	var c := _drop_ammo("peso", at)
	c.set_meta("tossed", true)
	var taker: Enemy = null
	var best := PESO_EAR
	for e in enemies:
		var d := e.global_position.distance_to(at)
		if d < best and e.can_be_lured():
			best = d
			taker = e
	if taker == null:
		return
	var times := 0
	for h in pesos_heard:
		if clock - h["t"] < PESO_MEMORY and at.distance_to(h["at"]) < PESO_SPOT:
			times += 1
	pesos_heard.append({"at": at, "t": clock})
	taker.go_for_peso(c, times)


## It's down and fizzing: anyone close who knows what that is gets clear of it. One
## of their own, they all know; the stranger's, mostly only the officers see it in
## time (the rest blunder about, or spot it too late).
func stick_landed(d: Dynamite) -> void:
	var at := d.global_position
	var his: bool = d.by == player
	if player.gun and not his and player.global_position.distance_to(at) < Dynamite.R + 20.0:
		# bolted to the gun he'd never see it for the smoke: they shout it for him
		hud.banner("¡Dinamita! Off the gun, compañero!")
		sfx("sting", null, -4.0, 0.0)
	for e in enemies:
		if e.alive and e.global_position.distance_to(at) < Dynamite.R + 20.0:
			if not his or e.rank >= RUNS_FROM or loot_rng.randf() < SPOT_STICK:
				e.dodge(at, d.fuse)
	for c in civilians:
		if c.alive and c.global_position.distance_to(at) < Dynamite.R + 40.0:
			c.alarm(at, true)


## The bang. Everyone in reach not behind a wall is hurt (killed, near the middle),
## a crate or barrel between them and it taking some of it; cover nearby is blown
## apart (but a mine's spares the breastwork it was laid round); and the whole town
## hears it.
func blast(at: Vector2, by: Actor, r := Dynamite.R, core := Dynamite.CORE, mine := false) -> void:
	blast_mine = mine   # (for the length of the blast: whose death it is, if it's his)
	dyn_cd = DYN_CD
	if night:
		night.flash(at, "blast")
	stats["blasts"] = stats.get("blasts", 0) + 1
	var hurt: Array[Actor] = []
	hurt.append(player)
	hurt.append_array(enemies)
	hurt.append_array(civilians)
	for a in hurt:
		if not a.alive or not a.visible:
			continue
		var d := a.global_position.distance_to(at)
		if d > r or not line_of_sight(at, a.global_position, false):
			continue
		if captive and a == captive.man and d > Captive.BLAST_ON:
			continue   # (an old hand at this: only a stick right on top of him)
		var dmg := 8 if d < core else (3 if d < r * 0.7 else 1)
		if d >= core and not line_of_sight(at, a.global_position, true):
			dmg -= 2   # behind a crate: it takes the worst of it
		if dmg <= 0:
			continue
		var dir := (a.global_position - at).normalized() if d > 0.5 else Vector2.from_angle(randf() * TAU)
		a.blasted = true
		a.take_hit(dmg, dir, by)
		a.blasted = false
		if a.alive:
			a.stagger_t = maxf(a.stagger_t, 0.6)
		elif a != player:
			stats["blown up"] = stats.get("blown up", 0) + 1
	for prop in props:
		if prop["state"] >= 2 or (mine and prop.get("ours", false)):
			continue
		var d := maxf(0.0, prop_centre(prop).distance_to(at) - 8.0)
		if d < r and prop["kind"] in EXPLOSIVE:
			arm(prop, by, randf_range(CHAIN.x, CHAIN.y))   # the next one along goes up too
		elif d < r:
			hit_prop(prop, int(lerpf(40.0, 8.0, d / r)), 0, prop_centre(prop))
	if bridge:
		bridge.blasted(at, r, by)
	for item in fragile:
		var near: Vector2 = item["at"] + (at - item["at"]).normalized() * 6.0   # (the near side of a pane)
		if item["at"].distance_to(at) < r * 1.3 and line_of_sight(at, near, false):
			var sh = item.get("shutter")
			if sh == null or not sh.shut:
				while item["state"] < item["last"]:
					hit_fragile(item, item["at"])
	_wound_walls(at, r)
	for e in enemies:
		if e.alive and e.global_position.distance_to(at) < r * 2.2:
			e.shaken = minf(1.0, e.shaken + 0.3)
	var big := r / Dynamite.R
	_blast_fx(at, big)
	_scar(at, {})
	sfx("boom", at, 2.0 + 3.0 * (big - 1.0), 0.08)
	add_shake(lerpf(10.0, 2.0, clampf(player.global_position.distance_to(at) / 500.0, 0.0, 1.0)) * big)
	make_noise(at, 650.0 * big, "blast", by)


## The walls a blast reaches are marked for good where it struck them: soot, and
## close enough a hole knocked in them, the worse the bigger the bang. Only the faces
## you can see (as with the bullet holes), and nothing about the wall changes but
## its look. Rays fanned out along the ground find the nearest place on each face.
func _wound_walls(at: Vector2, r: float) -> void:
	var near := {}   # building wall face -> its nearest hit
	for i in WOUND_RAYS:
		var hit := ray(at, at + Vector2.from_angle(TAU * i / WOUND_RAYS) * r, Iso.LAYER_WALL)
		if hit.is_empty() or not hit["collider"].has_meta("building") or hit["normal"].y <= 0.05:
			continue
		var key := "%d %d" % [hit["collider"].get_instance_id(), signf(hit["normal"].x)]
		var d: float = hit["position"].distance_to(at)
		if not near.has(key) or d < near[key]["d"]:
			near[key] = {"d": d, "hit": hit}
	for key in near:
		var hit: Dictionary = near[key]["hit"]
		var col: Object = hit["collider"]
		var spr: Sprite2D = col.get_meta("building")
		var w: Wounds = spr.get_node_or_null("Wounds")
		if w == null:
			w = Wounds.new()
			w.name = "Wounds"
			w.setup(spr, tex_scale, col.get_meta("paint") == "adobe")
			spr.add_child(w)
			var over := 0   # (over its holes and shutters: a hole blown in a window; under its signs and lanterns)
			for i in spr.get_child_count():
				if spr.get_child(i) is Shutter or spr.get_child(i) is Holes:
					over = i + 1
			spr.move_child(w, over)
		var d: float = near[key]["d"]
		var size := ((1.0 - d / r) * 0.8 + 0.25) * r / Dynamite.R
		w.add(hit["position"] - spr.position, hit["normal"], size)
		if size >= Wounds.HOLE:
			rubble.heap(hit["position"], hit["normal"], minf(size, Wounds.BIGGEST), w.adobe)
		stats["walls wounded"] = stats.get("walls wounded", 0) + 1


## A keg or a crate of dynamite hit (by a round, or a blast nearby: then `delay`):
## it's going up, and nothing will stop it now. The officers know what a fizzing
## keg means and get clear; the rest of them blunder on; townsfolk run.
func arm(prop: Dictionary, by: Actor, delay := -1.0) -> void:
	if prop.get("lit", false) or prop["state"] >= 2:
		return
	prop["lit"] = true
	var c := Charge.new()
	world.add_child(c)
	c.setup(self, prop, by, delay)
	charges.append(c)
	stats["charges lit"] = stats.get("charges lit", 0) + 1
	var at := c.global_position
	var shouted := false
	for e in enemies:
		if not e.alive or e.global_position.distance_to(at) > c.r + 40.0:
			continue
		if e.rank >= RUNS_FROM:
			e.dodge(at, c.fuse, c.r)
			stats["officers clear"] = stats.get("officers clear", 0) + 1
		elif not shouted and c.fuse > 0.5 and randf() < 0.5:
			shouted = true   # (he knows what it is, for all the good it does him)
			e.say_line("powder", ["¡Pólvora!", "¡Dinamita!", "¡Cuidado!", "Powder!"])
	for cv in civilians:
		if cv.alive and cv.global_position.distance_to(at) < c.r + 60.0:
			cv.alarm(at, true)


## It goes up: the keg or crate is gone, and everything round it takes the blast.
func detonate(c: Charge) -> void:
	charges.erase(c)
	var prop := c.prop
	if prop.has("powder"):   # (Puente de Plata's charge: see Bridge)
		prop["powder"].went_up(c.by)
		return
	_prop_state(prop, 2)
	stats["kegs blown" if prop["kind"] == "keg" else "dynamite crates blown"] = \
		stats.get("kegs blown" if prop["kind"] == "keg" else "dynamite crates blown", 0) + 1
	blast(c.global_position, c.by, c.r, c.core)


func _blast_fx(at: Vector2, big := 1.0, dice: RandomNumberGenerator = null) -> void:
	var puff := Puff.new()
	puff.position = at
	puff.add(Vector2(0, -6), Vector2.ZERO, 0.12, 20.0, Color(1.0, 0.95, 0.72, 1.0), -60.0)   # the flash
	for i in int(16 * big):   # the fireball
		var v := Vector2.from_angle(_fx_r(dice, 0.0, 1.0) * TAU) * _fx_r(dice, 50, 150) * big
		puff.add(Vector2(_fx_r(dice, -4, 4), -_fx_r(dice, 2, 10)), Vector2(v.x, v.y * 0.5 - _fx_r(dice, 30, 90)),
			_fx_r(dice, 0.2, 0.45), _fx_r(dice, 3.0, 6.0), Color(1.0, _fx_r(dice, 0.5, 0.8), 0.18, 0.95), -9.0)
	for i in int(34 * big):   # dirt and splinters thrown up
		puff.add(Vector2(_fx_r(dice, -6, 6), -2), Vector2(_fx_r(dice, -130, 130), -_fx_r(dice, 80, 240)) * big,
			_fx_r(dice, 0.8, 1.5), _fx_r(dice, 0.8, 1.6), _fx_pick(dice, [Color(0.42, 0.31, 0.21), Color(0.3, 0.22, 0.15),
			Color(0.62, 0.48, 0.32)]), 0.0, 320.0)
	for i in int(30 * big):   # a grimy cloud that hangs and drifts
		var v := Vector2.from_angle(_fx_r(dice, 0.0, 1.0) * TAU) * _fx_r(dice, 15, 70) * big
		var shade := _fx_r(dice, 0.36, 0.56)
		puff.smoke(Vector2(_fx_r(dice, -12, 12), -_fx_r(dice, 2, 18)), Vector2(v.x, v.y * 0.5 - _fx_r(dice, 5, 30)),
			_fx_r(dice, 3.0, 5.5), _fx_r(dice, 2.5, 4.5), Color(shade, shade * 0.93, shade * 0.86, 0.4),
			_fx_r(dice, 1.5, 3.0), WIND + Vector2(_fx_r(dice, -3, 3), _fx_r(dice, -4, 0)))
	for i in 18:   # the dust ring rolling out along the street
		var a := TAU * i / 18.0
		puff.smoke(Vector2(cos(a), sin(a) * 0.5) * 6.0, Vector2(cos(a), sin(a) * 0.5) * _fx_r(dice, 90, 130) * big,
			_fx_r(dice, 1.5, 2.6), _fx_r(dice, 3.0, 5.0), Color(0.78, 0.65, 0.48, 0.45), 4.0, WIND * 0.5)
	world.add_child(puff)
	decals.add(at, 24.0 * big, Color(0.1, 0.08, 0.06, 0.5))   # scorched earth
	decals.add(at, 13.0 * big, Color(0.06, 0.05, 0.04, 0.65))
	for i in int(7 * big):
		decals.add(at + Vector2.from_angle(_fx_r(dice, 0.0, 1.0) * TAU) * _fx_r(dice, 14, 30) * big * Vector2(1, 0.5), _fx_r(dice, 2, 4),
			Color(0.08, 0.06, 0.05, 0.5))


## A blast's dice: its own, for one a test replays (the bridge), or the global ones.
func _fx_r(dice: RandomNumberGenerator, lo: float, hi: float) -> float:
	return dice.randf_range(lo, hi) if dice else randf_range(lo, hi)


func _fx_pick(dice: RandomNumberGenerator, from: Array) -> Variant:
	return from[dice.randi() % from.size()] if dice else from.pick_random()


# ------------------------------------------------------------------ cover that wears

func prop_centre(prop: Dictionary) -> Vector2:
	return Iso.to_screen(prop["g"] + prop["fp"] * 0.5)


## A round strikes a prop: it takes the damage, and its look changes as it goes.
## Returns true if the round carries on through (thin enough for the gun).
func hit_prop(prop: Dictionary, dmg: int, pierce: int, at: Vector2, by: Actor = null) -> bool:
	if prop["state"] >= 2:
		return true
	if prop["kind"] in EXPLOSIVE:   # not wear: one round and it's going up
		sfx("wood_hit", at, -6.0, 0.15)
		arm(prop, by)
		return false
	prop["hp"] -= dmg
	sfx("wood_hit", at, -6.0, 0.15)
	var full: int = PROP_HP[prop["kind"]]
	if prop["hp"] <= 0:
		_prop_state(prop, 2)
		return true
	if prop["state"] == 0 and prop["hp"] <= full * 0.55:
		_prop_state(prop, 1)
	return pierce >= PROP_TOUGH[prop["kind"]]


## `quiet`: as the level's laid out, so no sound and nothing counted.
func _prop_state(prop: Dictionary, n: int, quiet := false) -> void:
	prop["state"] = n
	var m: Dictionary = meta["objects"][prop["kind"]]
	var st: Dictionary = m["states"][n - 1]
	var spr: Sprite2D = prop["sprite"]
	var base := (Iso.to_screen(prop["g"]) - spr.position) / tex_scale
	spr.texture = tex(st["file"])
	spr.offset = (base - Vector2(st["anchor"][0], st["anchor"][1])).round()
	var c := prop_centre(prop)
	_scar(c, prop)
	if prop["kind"] == "trough":
		_leak(c + Vector2(0, 10), 14.0 if n == 1 else 24.0)   # the water's getting out, into the street
	if n == 2:
		# down to a heap of boards: no cover, nothing in anyone's way
		if not quiet:
			sfx("wood_break", c, -2.0, 0.1)
		if prop["body"]:
			prop["body"].queue_free()
			prop["body"] = null
		_unblock_cells(prop["cells"])
		for p in prop["covers"]:
			cover_points.erase(p)
		spr.z_index = -1   # it lies flat now: people walk over it
		if not quiet:
			stats["cover wrecked"] = stats.get("cover wrecked", 0) + 1
	elif not quiet:
		stats["cover damaged"] = stats.get("cover damaged", 0) + 1


## The cover the stranger's crouched behind, for a bandit to put rounds into: still
## standing, right by where he was last seen, and in view and reach of this man,
## with no more than two at it already.
func cover_to_break(e: Enemy, near: Vector2) -> Dictionary:
	for prop in props:
		if prop["state"] >= 2 or prop_centre(prop).distance_to(near) > Enemy.BREAK_NEAR:
			continue
		var c := prop_centre(prop)
		if e.global_position.distance_to(c) > e.weapon.d["range"] * 0.8 or not line_of_sight(e.global_position, c, false):
			continue
		var n := 0
		for o in enemies:
			n += 1 if o != e and o.alive and o.suppress_t > 0.0 and o.breaking == prop else 0
		if n < 2:
			return prop
	return {}


## A building's breakable fixtures: its glazed panes (drawn under its shutters,
## shown once shot out) and the lantern hung out front.
func _add_fixtures(m: Dictionary, spr: Sprite2D, corner: Vector2, made: Array[Shutter]) -> void:
	for gl in m.get("glass", []):
		var ov := _overlay(m, gl, spr)
		ov.visible = false   # (drawn over the shutters' frames: they hide it as they close)
		var item := _add_fragile("glass", Vector2.ZERO, ov, 1, 0.0)
		item["a"] = Iso.to_screen(corner + Vector2(gl["span"][0][0], gl["span"][0][1]))
		item["b"] = Iso.to_screen(corner + Vector2(gl["span"][1][0], gl["span"][1][1]))
		item["at"] = (item["a"] + item["b"]) * 0.5
		item["z"] = Vector2(gl["z"][0], gl["z"][1]) * Actor.PZ
		item["shutter"] = made[int(gl["shutter"])] if int(gl["shutter"]) < made.size() else null
		if item["shutter"]:
			item["shutter"].glass = ov
	for la in m.get("lanterns", []):
		var ov := _overlay(m, la, spr)
		_add_fragile("lantern", Iso.to_screen(corner + Vector2(la["at"][0], la["at"][1])), ov, 1, FRAGILE_R["lantern"])
	for sg in m.get("signs", []):
		var ov := _overlay(m, sg, spr)
		ov.frame = SIGN_REST
		var item := _add_fragile("sign", Iso.to_screen(corner + Vector2(sg["at"][0], sg["at"][1])), ov, 1, FRAGILE_R["sign"])
		item.merge({"swing": 0.0, "spin": 0.0, "hits": 0, "frame0": SIGN_REST, "look0": [ov.texture, ov.offset]})
	for la in m.get("laundry", []):
		var ov := _overlay(m, la, spr)
		var item := _add_fragile("laundry", Iso.to_screen(corner + Vector2(la["at"][0], la["at"][1])), ov, 2, FRAGILE_R["laundry"])
		item.merge({"hits": 0, "flap_t": 0.0, "frame0": 0, "look0": [ov.texture, ov.offset], "cloth": la["kind"]})
		laundry.append(item)


func _overlay(m: Dictionary, o: Dictionary, building: Sprite2D) -> Sprite2D:
	var ov := Sprite2D.new()
	ov.texture = tex(o["file"])
	ov.centered = false
	ov.hframes = int(o["frames"])
	ov.offset = building.offset + Vector2(m["anchor"][0] - o["anchor"][0], m["anchor"][1] - o["anchor"][1])
	building.add_child(ov)
	LongSprite.seat(building, ov, LongSprite.FIXTURES)
	return ov


func _add_fragile(kind: String, at: Vector2, spr: Sprite2D, last: int, radius: float) -> Dictionary:
	var item := {"kind": kind, "at": at, "state": 0, "last": last, "sprite": spr, "body": null}
	if radius > 0.0:
		_fragile_body(item, radius)
	fragile.append(item)
	return item


func _fragile_body(item: Dictionary, radius: float) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = Iso.LAYER_FRAGILE
	body.collision_mask = 0
	body.position = item["at"]
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius
	cs.shape = c
	body.add_child(cs)
	body.set_meta("fragile", item)
	statics.add_child(body)
	item["body"] = body


## A round strikes a wall: if that's a pane of glass at the height it flew (and
## the shutters aren't shut over it), the pane goes. True if the window took it.
func glass_hit(at: Vector2, height: float) -> bool:
	for item in fragile:
		if item["kind"] != "glass" or item["state"] > 0:
			continue
		var z: Vector2 = item["z"]
		if height < z.x - 3.0 or height > z.y + 3.0:
			continue
		if Geometry2D.get_closest_point_to_segment(at, item["a"], item["b"]).distance_to(at) > 6.0:
			continue
		var sh = item["shutter"]
		if sh != null and sh.shut:
			return true   # the shutters take it
		hit_fragile(item, at, height)
		return true
	return false


## A round into a building's wall leaves a hole in it for good, on the faces you can
## see (one turned away would never show it). False if it left none.
func wall_hole(col: Object, at: Vector2, height: float, normal: Vector2) -> bool:
	if not col.has_meta("building") or normal.y <= 0.05:
		return false
	var spr: Sprite2D = col.get_meta("building")
	var p := at - Vector2(0, height * 0.7) - spr.position
	var called := "Holes"
	var y := 0.0   # (a long building's are kept a strip at a time)
	if spr.has_meta("strips"):
		var i := LongSprite.strip_at(spr, p.x / tex_scale)
		called += str(i)
		y = LongSprite.strips(spr)[i]["y"] * tex_scale + LongSprite.HOLES
	var holes: Holes = spr.get_node_or_null(called)
	if holes == null:
		holes = Holes.new()
		holes.name = called
		holes.position.y = y / tex_scale
		holes.scale = Vector2.ONE / tex_scale
		if col.get_meta("paint") == "adobe":
			holes.rim = Color(0.92, 0.84, 0.7, 0.45)   # chipped plaster
		spr.add_child(holes)
		spr.move_child(holes, 0)   # (under its shutters, panes, lanterns and signs)
	holes.add(p - Vector2(0, y))
	return true


## Hit: one look further gone, with the glass, crockery or splinters to show it.
func hit_fragile(item: Dictionary, at: Vector2, height := -1.0) -> void:
	if item["state"] >= item["last"]:
		return
	if item["kind"] == "sign":
		_hit_sign(item, at)
		return
	if item["kind"] == "laundry":
		_hit_laundry(item, at)
		return
	item["state"] += 1
	var n: int = item["state"]
	var kind: String = item["kind"]
	var spr: Sprite2D = item["sprite"]
	match kind:
		"glass":
			spr.set_meta("broken", true)
			spr.visible = item["shutter"] == null or item["shutter"].frame <= 1
		"lantern":
			spr.frame = 1
		_:
			var st: Dictionary = meta["objects"][kind]["states"][n - 1]
			var base := (Iso.to_screen(item["g"]) - spr.position) / tex_scale
			spr.texture = tex(st["file"])
			spr.offset = (base - Vector2(st["anchor"][0], st["anchor"][1])).round()
	var h: float = height if height >= 0.0 else {"glass": 24.0, "lantern": 36.0, "table": 13.0, "chair": 8.0,
		"olla": 6.0, "coop": 10.0, "hencrate": 7.0}[kind]
	var ground: Vector2 = item["at"] + (Vector2(0, 4) if kind == "glass" else Vector2.ZERO)   # (glass: onto the porch)
	match kind:
		"glass", "lantern":
			_shards(ground, h, Color(0.82, 0.9, 0.96), 12)
			sfx("glass", at, -4.0, 0.12)
		"table":
			if n == 1:
				_shards(ground, h, Color(0.5, 0.7, 0.5), 10)   # the bottles
				sfx("glass", at, -4.0, 0.12)
				decals.add(ground + Vector2(4, 2), 4.0, Color(0.24, 0.14, 0.08, 0.4))   # whisky in the dirt
			else:
				impact(ground, h, Vector2.RIGHT.rotated(randf() * TAU), true, false)
				sfx("wood_break", at, -6.0, 0.1)
		"chair":
			impact(ground, h, Vector2.RIGHT.rotated(randf() * TAU), true, false)
			sfx("wood_break" if n == item["last"] else "wood_hit", at, -6.0, 0.12)
		"coop", "hencrate":
			impact(ground, h, Vector2.RIGHT.rotated(randf() * TAU), true, false)
			sfx("wood_break" if n == item["last"] else "wood_hit", at, -6.0, 0.12)
			feathers(ground, 10)
			if item.get("hens", 0) > 0:
				# out they burst, every which way, squawking
				sfx("squawk", ground, -4.0, 0.1)
				for i in item["hens"]:
					_add_hen(ground, 8.0).scare(at)
				stats["hens loose"] = stats.get("hens loose", 0) + item["hens"]
				item["hens"] = 0
		"olla":
			_shards(ground, h, Color(0.69, 0.38, 0.24), 12)
			sfx("crock", at, -4.0, 0.12)
			decals.add(ground + Vector2(0, 2), 7.0, Color(0.16, 0.12, 0.1, 0.35))   # the water in it
	if n >= item["last"] and item["body"]:
		item["body"].queue_free()
		item["body"] = null
	stats["broken"] = stats.get("broken", 0) + 1
	_scar(item["at"], item)


## A round through a hanging sign: it swings away from the shot, splinters flying;
## the third parts a chain and leaves it hanging from one corner.
func _hit_sign(item: Dictionary, at: Vector2) -> void:
	item["hits"] += 1
	var from: float = Iso.to_grid(at).y - Iso.to_grid(item["at"]).y   # (which side the round came in)
	item["spin"] += SIGN_KICK * (-1.0 if from > 0.0 else 1.0)
	if not item in swinging:
		swinging.append(item)
	impact(item["at"], 34.0, Vector2.RIGHT.rotated(randf() * TAU), true, false)
	if item["hits"] < SIGN_HITS:
		sfx("wood_hit", at, -6.0, 0.12)
		return
	item["state"] = 1
	item["sprite"].frame = SIGN_REST + 4   # (askew)
	swinging.erase(item)
	sfx("wood_break", at, -6.0, 0.1)
	_broken(item)


## A round through the washing: it jerks and flaps, holed; the third tears it off
## the line into the dirt.
func _hit_laundry(item: Dictionary, at: Vector2) -> void:
	item["hits"] += 1
	item["flap_t"] = 1.4
	sfx("tear", at, -10.0, 0.15)
	var puff := Puff.new()   # a wisp of lint
	puff.position = item["at"]
	for i in 4:
		puff.add(Vector2(0, -26), Vector2.RIGHT.rotated(randf() * TAU) * randf_range(10, 30), randf_range(0.4, 0.8),
			0.8, Color(0.93, 0.91, 0.86, 0.9), 0.0, 40.0)
	world.add_child(puff)
	if item["state"] == 0:
		item["state"] = 1
	if item["hits"] >= LAUNDRY_HITS:
		item["state"] = 2
		item["flap_t"] = 0.0
		item["sprite"].frame = 6
		_broken(item)


## Gone as far as it goes: no more to hit, and on the mayor's list.
func _broken(item: Dictionary) -> void:
	if item["body"]:
		item["body"].queue_free()
		item["body"] = null
	stats["broken"] = stats.get("broken", 0) + 1
	_scar(item["at"], item)


## Signs swinging back to rest, washing flapping (shot, or now and then in the breeze).
func _sway(delta: float) -> void:
	for i in range(swinging.size() - 1, -1, -1):
		var it: Dictionary = swinging[i]
		it["spin"] += (-SIGN_K * it["swing"] - SIGN_DAMP * it["spin"]) * delta
		it["swing"] = clampf(it["swing"] + it["spin"] * delta, -SIGN_STEP * 3.4, SIGN_STEP * 3.4)
		it["sprite"].frame = SIGN_REST + clampi(roundi(it["swing"] / SIGN_STEP), -3, 3)
		if absf(it["swing"]) < SIGN_STEP * 0.5 and absf(it["spin"]) < 0.25:   # (back on its rest frame)
			it["swing"] = 0.0
			it["sprite"].frame = SIGN_REST
			swinging.remove_at(i)
	for it in laundry:
		if it["state"] >= 2:
			continue
		var base: int = it["state"] * 3
		if it["flap_t"] <= 0.0 and wind_rng.randf() < delta * 0.06:
			it["flap_t"] = wind_rng.randf_range(0.8, 1.6) * -1.0   # (a gust: negative, a lazier flap)
		var t: float = it["flap_t"]
		if t > 0.0:
			it["flap_t"] = maxf(0.0, t - delta)
			it["sprite"].frame = base + 1 + int(t * 9.0) % 2
		elif t < 0.0:
			it["flap_t"] = minf(0.0, t + delta)
			it["sprite"].frame = base + 1 + int(-t * 3.0) % 2
		else:
			it["sprite"].frame = base


## Washing down in the dirt, or shot through: the nearest no one else is seeing to.
func laundry_job(by: Civilian) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for item in laundry:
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


## A hen near `at` (her own dice: the town's stay as seeded).
func _add_hen(at: Vector2, spread: float) -> Chicken:
	var p := at
	for i in 24:   # (wider and wider: a crate on a porch has the boards round it)
		var q := at + Vector2.from_angle(Chicken.rng.randf() * TAU) * Chicken.rng.randf_range(4.0, spread + i * 3.0)
		if is_free(q):
			p = q
			break
	var h := Chicken.new()
	world.add_child(h)
	h.setup(self, p)
	hens.append(h)
	return h


## A few feathers drifting down.
func feathers(at: Vector2, n: int) -> void:
	var puff := Puff.new()
	puff.position = at
	for i in n:
		var c: Color = [Color(0.94, 0.92, 0.88), Color(0.6, 0.36, 0.2), Color(0.25, 0.22, 0.22)][Chicken.rng.randi() % 3]
		puff.add(Vector2(Chicken.rng.randf_range(-4, 4), -Chicken.rng.randf_range(4, 12)),
			Vector2(Chicken.rng.randf_range(-25, 25), -Chicken.rng.randf_range(10, 40)), Chicken.rng.randf_range(1.6, 2.8),
			0.9, c, 0.0, 22.0, WIND * 0.7)
	world.add_child(puff)


func _shards(at: Vector2, height: float, col: Color, n: int) -> void:
	var puff := Puff.new()
	puff.position = at
	for i in n:
		puff.add(Vector2(randf_range(-2, 2), -height), Vector2(randf_range(-50, 50), -randf_range(10, 60)),
			randf_range(0.6, 1.1), randf_range(0.6, 1.1), col * randf_range(0.85, 1.15), 0.0, 300.0)
	world.add_child(puff)
	for i in 4:   # it stays where it fell, glinting
		decals.add(at + Vector2(randf_range(-7, 7), randf_range(-3, 4)), 0.7, Color(col.r, col.g, col.b, 0.8))


## A drop of blood where a wounded man is (or was a moment ago).
func drip(a: Actor, at: Vector2) -> void:
	decals.add(at + Vector2(randf_range(-2, 2), randf_range(-1, 1)), randf_range(1.3, 2.1), Color(0.42, 0.05, 0.04, 0.85), true)
	trails.append({"at": at, "t": clock, "player": a.is_player})
	if trails.size() > 400:
		trails.pop_front()


# ------------------------------------------------------------------ the gang's alarm

## `at`: where it happened, and `own`: whose trouble it is (else the gang nearest
## it); the other gang only gets uneasy over it.
func raise_alarm(amount: float, at := Vector2.INF, own := "?") -> void:
	if amount <= 0.0 or Engine.has_meta("no_alarm"):
		return
	if gangs.size() == 1:
		alarm += amount
		return
	var theirs := own if own != "?" else (gang_near(at) if at != Vector2.INF else "?")
	for g in gangs:
		var gs: Dictionary = gangs[g]
		if theirs == "?" or g == theirs:
			gs["alarm"] += amount
		elif gs["alarm"] < OTHER_END:
			gs["alarm"] = minf(gs["alarm"] + amount, OTHER_END)


## Men of this gang out of the fight, at their posts (or on their rounds) well away from it.
func _far_from_fight(g := "") -> Array:
	var out := []
	for e in enemies:
		if e.alive and e.gang == g and e.revealed and not e.in_posse and e.st in [Enemy.St.GUARD, Enemy.St.PATROL, Enemy.St.RETURN, Enemy.St.ERRAND] \
				and e.global_position.distance_to(seen_pos) > FAR:
			out.append(e)
	return out


func _gang_alarm(delta: float) -> void:
	for g in gangs:
		_one_gang_alarm(g, gangs[g], delta)


func _one_gang_alarm(g: String, gs: Dictionary, delta: float) -> void:
	if gs["leaderless"]:
		return   # nobody giving the orders now: every man for himself
	if quiet_for() > 30.0:
		gs["alarm"] = maxf(0.0, gs["alarm"] - 0.2 * delta)   # a long quiet: the nerves settle (a little)
	if gs["alarm"] < UNEASY or seen_pos == Vector2.ZERO:
		return
	var far := _far_from_fight(g)
	gs["stage"] = maxi(gs["stage"], 1)
	for e in far:
		e.get_uneasy(seen_pos)
	# losing badly: the rest fall back to a holdout away from the fight
	var holdouts: Array = level.get("holdouts", []).filter(func(h): return h.get("gang", g) == g)
	var men := enemies.filter(func(e): return e.gang == g).size()
	if gs["fallen"] >= maxi(3, ceili(men * FORTIFY_LOSS)) and not holdouts.is_empty():
		if gs["holdout"].is_empty():
			_pick_holdout(g, gs, holdouts)
		for e in far:
			if e.alarm_role != "fortified":   # (scouts back at their posts too)
				e.fortify(_holdout_spot(e, gs["holdout"]), seen_pos)
		gs["stage"] = 3
		return
	# a long fight: each post sends a pair to see what's going on
	gs["send_cd"] -= delta
	if gs["alarm"] >= SEND and gs["send_cd"] <= 0.0:
		gs["send_cd"] = SEND_EVERY
		gs["stage"] = 2
		for group in _posts(far.filter(func(e): return e.alarm_role != "turnout")):   # (a search party's sent already)
			if group.size() < 2:
				continue   # a man alone holds his post
			group.sort_custom(func(a, b): return a.global_position.distance_to(seen_pos) < b.global_position.distance_to(seen_pos))
			for e in group.slice(0, 2):
				e.scout(seen_pos + Vector2(randf_range(-50, 50), randf_range(-25, 25)))


## The men grouped by post: each with whoever's within GROUP of him.
func _posts(men: Array) -> Array:
	var left := men.duplicate()
	var out := []
	while not left.is_empty():
		var g := [left.pop_back()]
		var i := 0
		while i < g.size():
			for o in left.duplicate():
				if o.global_position.distance_to(g[i].global_position) < GROUP:
					g.append(o)
					left.erase(o)
			i += 1
		out.append(g)
	return out


func _pick_holdout(g: String, gs: Dictionary, holdouts: Array) -> void:
	var best: Dictionary = {}
	for h in holdouts:
		var at := Iso.to_screen(Vector2(h["x"], h["y"]))
		if best.is_empty() or at.distance_to(seen_pos) > best["at"].distance_to(seen_pos):
			best = {"name": h["name"], "at": at, "taken": []}
	gs["holdout"] = best
	if g == "" and _english(g):
		hud.banner("To the %s, boys!  They're falling back to the %s!" % [best["name"], best["name"]])
	elif g == "":
		hud.banner("¡Al %s, muchachos!  The gang falls back to the %s!" % [best["name"], best["name"]])
	else:
		hud.banner("The %s fall back to the %s!" % [g, best["name"]])
	stats["holdout"] = best["name"]


## Whether a gang calls out in English: most of its men have no Spanish (the silver company).
func _english(g: String) -> bool:
	var men := enemies.filter(func(e): return e.gang == g)
	return men.filter(func(e): return e.tdata.get("tongue", "") == "english").size() * 2 > men.size()


## A place at the holdout for him: cover near it nobody's taken, else open ground.
func _holdout_spot(e: Enemy, ho: Dictionary) -> Vector2:
	var at: Vector2 = ho["at"]
	var best := Vector2.INF
	for c in cover_points:
		if c.distance_to(at) < 150.0 and not c in ho["taken"] \
				and (best == Vector2.INF or c.distance_to(at) < best.distance_to(at)):
			best = c
	if best == Vector2.INF:
		best = free_point_near(at, 60.0)
	ho["taken"].append(best)
	return best


## A man running from the fight: the nearest of his comrades not in it (and not
## back towards the stranger) to run to with the news; or INF.
func comrades_to_tell(e: Enemy, threat: Vector2) -> Vector2:
	var away := (e.global_position - threat).normalized()
	var best := Vector2.INF
	var best_d := 700.0
	for o in enemies:
		if o == e or not o.alive or not o.revealed or o.st == Enemy.St.COMBAT or o.gang != e.gang:
			continue   # (the news is for his own: the other gang can find out for itself)
		var to: Vector2 = o.global_position - e.global_position
		var d := to.length()
		if d < best_d and d > 60.0 and to.normalized().dot(away) > -0.2:
			best_d = d
			best = o.global_position
	return best


## He's made it to them: they all know now.
func news(from: Enemy, threat: Vector2) -> void:
	raise_alarm(8.0, from.global_position, from.gang)
	for o in enemies:
		if o != from and o.alive and o.revealed and o.st != Enemy.St.COMBAT and o.gang == from.gang \
				and o.global_position.distance_to(from.global_position) < 160.0:
			o.get_uneasy(threat)
	stats["news brought"] = stats.get("news brought", 0) + 1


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


## Downed men nobody's gone for yet: the nearest comrade game for it goes (most
## will: they don't leave their own in the dirt).
func _send_rescuers() -> void:
	for d in enemies:
		if not d.downed or d.rescuer != null or d.medic != null or d.gasp != "":
			continue
		var best: Enemy = null
		var best_d := Enemy.RESCUE_NEAR
		for e in enemies:
			if not e.alive or e.reaction != "" or e.runner_to != Vector2.INF or e.stick or not e.revealed \
					or e.posted() or e.gang != d.gang or war:   # (his place is at the gallows, or the pole; the other gang leaves him there; the street war's too hot to go out into)
				continue
			var dist := e.global_position.distance_to(d.global_position)
			if dist < best_d:
				best_d = dist
				best = e
		if best and randf() < 0.9 - 0.4 * best.fear():
			best.start_rescue(d)


## The freshest drop of the stranger's blood this bandit can see, newer than the
## last one he followed (and not too old to be worth it); or none. Once he's on the
## trail he's reading the ground: drops close by count even outside his gaze.
## Where to put rounds at a man you can't see, from `from`: his spot itself if
## there's a view of it; else his freshest blood in view near it; else the nearest
## open ground by it that's in view (the corner he's behind, the edge of the doorway).
## INF if there's nothing within reach of him to aim at.
func corner_near(from: Vector2, spot: Vector2) -> Vector2:
	if line_of_sight(from, spot, false):
		return spot
	for i in range(trails.size() - 1, -1, -1):
		var d: Dictionary = trails[i]
		if clock - d["t"] > 4.0:
			break
		if d["player"] and d["at"].distance_to(spot) < CORNER_NEAR and line_of_sight(from, d["at"], false):
			return d["at"]
	var away := (from - spot).normalized()
	for r in [16.0, 28.0, 42.0, 58.0]:
		var best := Vector2.INF
		for k in 12:
			var p: Vector2 = spot + Vector2.from_angle(k * TAU / 12.0) * r
			if is_free(p) and line_of_sight(from, p, false) and \
					(best == Vector2.INF or (p - spot).dot(away) < (best - spot).dot(away)):
				best = p   # (of those, the furthest round towards him: the edge itself)
		if best != Vector2.INF:
			return best
	return Vector2.INF


## Blood on the ground can be made out here: by day anywhere, by night only in light
## (a lamp's, a fire's, the lantern or torch a man's carrying), never in the dark.
func blood_seen(at: Vector2) -> bool:
	return night == null or night.light_at(at) > Night.DIM


func trail_lead(e: Enemy, newer: float) -> Dictionary:
	var on_it := newer >= 0.0 and clock - newer < TRAIL_FRESH
	for i in range(trails.size() - 1, -1, -1):
		var d: Dictionary = trails[i]
		if d["t"] <= newer or clock - d["t"] > TRAIL_FRESH:
			break
		if not d["player"] or d.get("depth", 1.0) < Footprints.LEAD or d.get("wash", 0.0) > Snowfall.WASH_LEAD:
			continue   # (a print the snow's half filled is no lead, nor a drop the rain's half washed out)
		var drag: bool = d.get("drag", false)
		if drag and clock - d["t"] > DRAG_FRESH:
			continue
		if not blood_seen(d["at"]):
			continue
		var dist: float = e.global_position.distance_to(d["at"])
		if dist < (DRAG_SEE if drag else TRAIL_SEE) and e.visibility_of(d["at"], true, false) > 0.0:
			return d
		if on_it and dist < TRAIL_CLOSE and line_of_sight(e.global_position, d["at"], true):
			return d
	return {}


# ------------------------------------------------------------------ the town tidies up

const WOOD := ["crate", "barrel", "coffin", "trough", "wagon", "covered_wagon", "chair", "table", "coop", "hencrate", "sign",
	"crate_stack", "upturned_n", "upturned_s", "upturned_e", "upturned_w"]
const KEEPS := 160.0   # px round the saloon keeper's door: his tables and chairs, not the carpenter's
const SWEEP_R := 26.0  # px a sweeper's broom clears at a go
const STRAY := 80.0    # px from the nearest coop: a hen this far off wants shooing home
var sweeping := {}     # sweeper -> the spot he's sweeping


## Something broken for this man to put right, now his: the saloon keeper's own
## tables and chairs for him; anything wooden for the carpenter, the ones the mayor
## has tutted over first (like the undertaker and the padre's blessed), then the
## nearest.
func repair_job(by: Civilian) -> Dictionary:
	var keepers: Array = civilians.filter(func(c): return c.keeper and c.alive)
	var best: Dictionary = {}
	var best_d := INF
	for item in props + fragile:
		if item["state"] == 0 or not item["kind"] in WOOD:
			continue
		var f = item.get("fixer")
		if f != null and f != by and is_instance_valid(f) and f.alive and not f.gone():
			continue
		var at: Vector2 = item["at"] if item.has("at") else prop_centre(item)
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
	return item["at"] if item.has("at") else prop_centre(item)


## Somebody standing where it'll be put back: wait.
func in_the_way(item: Dictionary, by: Civilian) -> bool:
	if not item.has("hp"):
		return false   # nothing anyone could be stuck in
	var at := job_at(item)
	var all: Array = [player]
	all.append_array(enemies)
	all.append_array(civilians)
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
		item["hp"] = PROP_HP[item["kind"]]
		if was >= 2:
			_rebuild(item)
	elif item["body"] == null:
		_fragile_body(item, FRAGILE_R[item["kind"]])
	scars = scars.filter(func(s): return s["prop"] != item)
	stats["repaired"] = stats.get("repaired", 0) + 1


func _rebuild(prop: Dictionary) -> void:
	var m: Dictionary = meta["objects"][prop["kind"]]
	var g: Vector2 = prop["g"]
	var body := StaticBody2D.new()
	body.collision_layer = Iso.LAYER_COVER
	body.collision_mask = 0
	prop["cells"] = []
	for r in m["colliders"]:
		var poly := CollisionPolygon2D.new()
		poly.polygon = Iso.rect_poly(g.x + r[0], g.y + r[1], g.x + r[2], g.y + r[3])
		body.add_child(poly)
		prop["cells"].append_array(_block_cells(g.x + r[0], g.y + r[1], g.x + r[2], g.y + r[3], 0.22))
	for p in prop["covers"]:
		var c := _cell(p)
		if not astar.is_point_solid(c) and not p in cover_points:
			cover_points.append(p)
	body.set_meta("prop", prop)
	statics.add_child(body)
	prop["body"] = body


## The nearest mess for a sweeper (blood, glass, scorch, spilt water), not under a
## body still lying there and not where the other sweeper's at; or INF.
func dirt_job(by: Civilian) -> Vector2:
	var lying: Array = []
	var all: Array = []
	all.append_array(enemies)
	all.append_array(civilians)
	for a in all:
		if not a.alive and not a.has_meta("buried") and a.visible:
			lying.append(a.global_position)
	var others: Array = []
	for s in sweeping:
		if s != by and is_instance_valid(s) and s.alive:
			others.append(sweeping[s])
	var best := Vector2.INF
	var best_d := INF
	var spots: Array = decals.splats.map(func(s): return s[0])
	for c in decals.get_children():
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
	for pl in blood_pools:
		if pl["sprite"] == c:
			if not is_instance_valid(pl["body"]):
				return false   # (he got up, and ran off the map)
			var body: Enemy = pl["body"]
			return not body.alive and not body.has_meta("buried") and body.visible
	return false


## Swept into the dirt: every mark within a broom's reach, and the blood trail too.
func sweep_at(at: Vector2, by: Civilian) -> void:
	var n: int = decals.splats.size()
	decals.splats = decals.splats.filter(func(s): return s[0].distance_to(at) > SWEEP_R)
	for c in decals.get_children():
		if c.position.distance_to(at) < SWEEP_R and not _pool_waits(c):
			c.queue_free()
			n += 1
	trails = trails.filter(func(d): return d["at"].distance_to(at) > SWEEP_R)
	decals.queue_redraw()
	sweeping.erase(by)
	stats["swept"] = stats.get("swept", 0) + n - decals.splats.size()


## A hen astray (well away from any coop), for a hen woman to shoo home; now hers.
func stray_hen(by: Civilian) -> Chicken:
	var best: Chicken = null
	var best_d := INF
	for h in hens:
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
	for item in fragile:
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
	if coop["state"] == 0 and coop["hens"] < HENS_IN["coop"]:
		coop["hens"] += 1
		hens.erase(h)
		h.queue_free()
		stats["hens cooped"] = stats.get("hens cooped", 0) + 1
	else:
		h.home = coop["at"]   # she pecks about it from now on
		stats["hens home"] = stats.get("hens home", 0) + 1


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


## A puddle spreading from a holed trough over a few seconds.
func _leak(at: Vector2, r: float) -> void:
	var wet := Color(0.13, 0.15, 0.18, 0.42)
	for i in 5:
		var tw := create_tween()
		tw.tween_interval(i * 1.2)
		tw.tween_callback(func(): decals.add(at + Vector2(randf_range(-8, 8), i * 2.5), r * (0.5 + 0.2 * i), wet))


## The stranger walks over a gun for a slot he hasn't filled: it's his. One for a
## slot he has is a swap he has to mean (F): the gun he could take glints, and the
## HUD names it. The cartridges lying by it are his to pick up as usual.
func _pick_up_guns() -> void:
	var g: Dictionary = player.gun_at_feet() if player.alive and not player.down else {}
	if (g.is_empty() or g.get("his", false)) and arms and player.alive and not player.down:
		var o := arms.offer(player.global_position)   # (a long gun in a saddle, a wagon or a rack: his to take, F,
		if not o.is_empty():                          # before the one he's just put down)
			g = o
	if g != at_feet:
		if not at_feet.is_empty() and is_instance_valid(at_feet["sprite"]):
			at_feet["sprite"].modulate = Color.WHITE
		at_feet = g
	if g.is_empty() or g.has("place"):
		return
	if not Player.SLOT[g["kind"]] in player.owned and not g.get("his", false):
		_take_up(g)
		return
	g["sprite"].modulate = Color(1, 1, 1).lerp(Color(1.9, 1.6, 1.0), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008))


## F: the gun at his feet into his hand, and his own in that slot left lying there.
func swap_gun() -> void:
	if at_feet.is_empty() or not player.alive or player.down:
		return
	if at_feet.has("place"):
		arms.hand_over(at_feet)
		at_feet = {}
	elif loose_guns.has(at_feet):
		_take_up(at_feet)


func _take_up(g: Dictionary) -> void:
	var k: String = g["kind"]
	var bandolier := 0
	var ammo = g["ammo"]   # (his cartridges by him: off his belt with the gun)
	if ammo != null and is_instance_valid(ammo) and not ammo.is_queued_for_deletion():
		bandolier = Pickup.AMOUNT[ammo.kind]
		player.belt[ammo.kind] = player.belt.get(ammo.kind, 0) + bandolier
		ammo.queue_free()
	loose_guns.erase(g)
	g["sprite"].queue_free()
	at_feet = {}
	var says := receive_gun(k, g.get("weapon"), g["at"], "picked up")
	if bandolier > 0:
		says += "  +%d" % bandolier
	hud.toast(says)
	stats["guns picked up"] = stats.get("guns picked up", 0) + 1


## Gun `k` into his hand, loaded as `w` (null: a dead man's, part fired), and his own
## in that slot down in the dirt at `at`, as loaded as it was; the line to toast.
## `how` he came by it; `dice` for which way the old one lies, if not the town's own.
func receive_gun(k: String, w: Weapon, at: Vector2, how: String, dice: RandomNumberGenerator = null) -> String:
	var old: Weapon = player.take_up(k, w)
	var nw: Weapon = player.weapons[Player.SLOT[k]]
	var says := "%s  %s  [%d]" % [nw.d["name"], how, Player.ORDER.find(Player.SLOT[k]) + 1]
	if old:
		var left := _place_gun(old.kind, at, 6.0, dice)
		var keep := Weapon.new(old.kind, null)
		keep.copy_load(old)
		left["weapon"] = keep
		left["his"] = true
		says = "%s  for the %s" % [nw.d["name"], old.d["name"]]
		stats["guns swapped"] = stats.get("guns swapped", 0) + 1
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
	stats["guns gathered"] = stats.get("guns gathered", 0) + 1


## The gunsmith goes down with an armful: it all spills round him, cartridges too.
func spill_guns(c: Civilian) -> void:
	for item in c.carried:
		var at := c.global_position + Vector2.from_angle(randf() * TAU) * randf_range(6.0, 16.0)
		var g := _place_gun(item["kind"], at, 14.0)
		if item["ammo_kind"] != "":
			g["ammo_kind"] = item["ammo_kind"]
			g["ammo"] = _drop_ammo(item["ammo_kind"], at + Vector2(randf_range(-5, 5), 4))
	c.carried.clear()


## Animation events: brass flicking out of a Winchester or Colt, shells out of a
## shotgun's barrels; and (from the gun itself) a Schofield's whole cylinder, `n` of them,
## thrown out together and dropping round his feet. Where they land they stay (`brass`).
func anim_event(a: Actor, ev: String, n := 1) -> void:
	if ev == "brass" and a.weapon and a.weapon.action == "lever" and not a.weapon.ejecting:
		return   # working the lever on an empty chamber: nothing to throw out
	var puff := Puff.new()
	puff.position = a.global_position + Vector2(0, 2)
	puff.keep = brass
	var at: Vector2 = a.muzzle_offset() - a.facing * 6.0
	var side := a.facing.orthogonal()
	if ev == "dump":   # out of the gun held up at his chest, straight down round his boots
		var gun := Vector2(a.facing.x * 4.0, -a.gun_height() * 0.8)
		for i in n:
			puff.case(gun + Vector2(randf_range(-1.5, 1.5), randf_range(-1, 1)),
				Vector2(randf_range(-18, 18), -randf_range(0, 15)), randf_range(2.2, 3.0),
				Color(0.9, 0.72, 0.3).darkened(randf_range(0.0, 0.25)), 900.0, Brass.rng.randf_range(-3.0, 3.0))
		world.add_child(puff)
		return
	if ev == "brass" and a.weapon and a.weapon.d.get("pump", false):   # the Spencer's: straight up out of the frame
		puff.case(at + Vector2(0, -2), Vector2(Brass.rng.randf_range(-12, 12), -Brass.rng.randf_range(70, 95)),
			Brass.rng.randf_range(1.5, 2.5), Color(0.72, 0.16, 0.12), 200.0, Brass.rng.randf_range(-6.0, 5.0))
		world.add_child(puff)
		return
	if ev == "shells":   # a shell out of each barrel: two from a double gun, one from the Champion
		n = a.weapon.barrels.size() if a.weapon and not a.weapon.barrels.is_empty() else 2
	for i in n:
		var c := Color(0.72, 0.16, 0.12) if ev == "shells" else Color(0.9, 0.72, 0.3)
		puff.case(at, side * randf_range(15, 35) * (1 if randf() < 0.5 else -1) + Vector2(0, -randf_range(25, 45)),
			randf_range(1.5, 2.5), c, 200.0, Brass.rng.randf_range(-6.0, 5.0))
	world.add_child(puff)


func impact(pos: Vector2, height: float, vel: Vector2, wall: bool, hole := true) -> void:
	var puff := Puff.new()
	var back := -vel.normalized()
	if wall:
		# Splinters and plaster fly off, a dust cloud hangs, and a hole stays in the wall.
		puff.position = pos + Vector2(0, 6)
		var at := Vector2(0, -height * 0.7 - 6)
		for i in 7:
			puff.add(at, back.rotated(randf_range(-0.9, 0.9)) * randf_range(30, 80) + Vector2(0, -randf_range(10, 40)),
				randf_range(0.5, 0.9), randf_range(0.8, 1.2), Color(0.86, 0.74, 0.56), 0.0, 220.0)
		for i in 5:
			puff.smoke(at, back.rotated(randf_range(-0.6, 0.6)) * randf_range(8, 25), randf_range(1.0, 1.8),
				randf_range(1.5, 2.5), Color(0.84, 0.72, 0.56, 0.5), 5.0, WIND * 0.5)
		puff.add(at, back * 20.0, 0.07, 1.6, Color(1, 0.92, 0.6, 1))
		if hole:   # (not in a prop: it'll change, or be gone)
			puff.mark(at, 25.0, 1.4, Color(0.13, 0.09, 0.07, 0.95))
		if randf() < 0.3:
			sfx("ricochet", pos, -8.0, 0.15)
	else:
		# Dirt kicked up where the round strikes the street.
		puff.position = pos
		for i in 9:
			puff.add(Vector2.ZERO, Vector2(randf_range(-18, 18), -randf_range(40, 95)), randf_range(0.5, 0.9),
				randf_range(0.8, 1.3), Color(0.42, 0.31, 0.21), 0.0, 230.0)
		for i in 5:
			puff.smoke(Vector2(randf_range(-2, 2), -randf_range(0, 3)), Vector2(randf_range(-10, 10), -randf_range(6, 18)),
				randf_range(1.0, 2.0), randf_range(1.5, 2.5), Color(0.8, 0.66, 0.48, 0.5), 5.0, WIND * 0.5)
		decals.add(pos, 1.3, Color(0.27, 0.19, 0.13, 0.7))
	world.add_child(puff)


func blood(pos: Vector2, dir: Vector2, height: float) -> void:
	var puff := Puff.new()
	puff.position = pos + Vector2(0, 1)
	for i in 8:
		puff.add(Vector2(0, -height * 0.8), dir.rotated(randf_range(-0.6, 0.6)) * randf_range(20, 60) + Vector2(0, -randf_range(0, 20)),
			randf_range(0.25, 0.5), randf_range(0.8, 1.6), Color(0.55, 0.06, 0.04, 1.0), 0.0, 120.0)
	world.add_child(puff)
	for i in 3:
		decals.add(pos + dir * randf_range(4, 18) + Vector2(randf_range(-4, 4), randf_range(-2, 2)), randf_range(1.0, 2.5), Color(0.38, 0.05, 0.04, 0.85), true)


## A sound and its alternative takes (name_2 ... name_5).
func _takes(name: String) -> Array[AudioStream]:
	var takes: Array[AudioStream] = [load(meta["sfx"][name])]
	for i in range(2, 6):
		var k := "%s_%d" % [name, i]
		if meta["sfx"].has(k):
			takes.append(load(meta["sfx"][k]))
	return takes


## `dice`: for a sound the seeded tests never had, its own dice rather than the global ones.
func sfx(name: String, pos: Variant = null, vol := 0.0, pitch_var := 0.06, dice: RandomNumberGenerator = null) -> void:
	if not _streams.has(name):
		_streams[name] = _takes(name)
	var takes: Array = _streams[name]
	var stream: AudioStream = takes[dice.randi() % takes.size()] if dice else takes.pick_random()
	var pitch := 1.0 + (dice.randf_range(-pitch_var, pitch_var) if dice else randf_range(-pitch_var, pitch_var))
	var p: Node
	if pos == null:
		var ap := AudioStreamPlayer.new()
		ap.stream = stream
		ap.volume_db = vol
		ap.pitch_scale = pitch
		p = ap
	else:
		var ap2 := AudioStreamPlayer2D.new()
		ap2.stream = stream
		ap2.volume_db = vol
		ap2.pitch_scale = pitch
		ap2.position = pos
		if name in LOUD:
			# gunfire carries right across town
			ap2.max_distance = 4000.0
			ap2.attenuation = 0.5
		else:
			ap2.max_distance = 1200.0
			ap2.attenuation = 1.2
		p = ap2
	if get_tree().paused:
		p.process_mode = Node.PROCESS_MODE_ALWAYS   # (a click on the menu, heard)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
