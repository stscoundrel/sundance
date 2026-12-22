class_name Weapon
extends RefCounted
## Period-authentic firearms, described by data. "pierce" is how much wood a round
## goes through: 1 a crate or coffin (the Winchester), 2 a barrel too (the Sharps). Three kinds of action:
##   revolver - Colt Single Action Army: six chambers, cocked per shot, gate loading.
##              A pair ("twin") holds twelve, fired right hand, left hand, in turn.
##              The old cap-and-ball Navy loads each chamber from the front: slow.
##              The Schofield ("topbreak") breaks open and dumps all six at once.
##              And the Colt revolving shotgun: five chambers of shot, loaded
##              like the Navy, and now and then they all go off at once ("chainfire").
##   lever    - Winchester 1866: tube magazine, a lever stroke between shots. The
##              Spencer too: a smaller tube, and the hammer thumbed back as well.
##              The Henry: a longer tube, filled from the front ("open"/"close").
##              And the Spencer 1882 shotgun ("pump"): the slide worked instead of
##              a lever, and run dry it wants two strokes to bring a shell up.
##   breech   - everything that opens to load: coach gun, sawn-off, derringer, Sharps,
##              howdah. And, near enough, the muzzle-loaders (Springfield rifle-musket,
##              escopeta): one charge, the "open/eject/insert/close" steps being the
##              cartridge torn open, the powder poured, the ramrod, the cap.
##              Barrel count, timings and sounds come from the data below.

enum S { READY, CYCLE, OPEN, EJECT, INSERT, CLOSE }

const TUBE_CAP := 12   # plus one in the chamber (a lever gun's "tube" may hold another number)
# For breech guns, open/eject/insert/close are [seconds, sound]; "hammer" means the
# hammer is thumbed back after each shot; "volley" lets the right trigger fire every
# loaded barrel at once. "points": what the stranger's gun costs on the loadout
# screen, out of the level's budget (0 for junk, 4 for a good cartridge revolver, 3
# for the old Walker; a long gun that puts lead out fast costs a point more than its
# like in the holster, 6 for the Winchester and the Spencer pump; the single shots
# stay cheap, they make him pay in time instead).
const DATA := {
	"colt": {"name": "COLT SINGLE ACTION ARMY", "points": 4, "action": "revolver", "damage": 2, "speed": 650.0,
		"range": 380.0, "spread": 2.2, "pellets": 1, "noise": 380.0, "sfx": "colt", "cycle": 0.32,
		"shake": 2.0, "smoke": 9, "eject": [0.36, "eject"], "insert": [0.5, "shell_in"],
		"status": {"cycle": "COCKING", "open": "HALF-COCK, GATE OPEN", "close": "GATE CLOSED, COCKING"}},
	# Colt "Buntline": the Single Action with a twelve-inch barrel, a gun for a man who
	# takes his time. It reaches further and throws tighter than the Colt, the long
	# barrel giving the round its speed, but it comes up slow and cocks slow, and it
	# can't be fanned. The same .45 rounds, loaded the same way, by the gate. The
	# bounty hunters' Buntline man carries it; the stranger can take it off him.
	"buntline": {"name": "COLT BUNTLINE", "points": 4, "action": "revolver", "damage": 2, "speed": 760.0,
		"range": 480.0, "spread": 1.1, "pellets": 1, "noise": 390.0, "sfx": "colt", "cycle": 0.5,
		"shake": 2.2, "smoke": 10, "ammo": "colt", "eject": [0.36, "eject"], "insert": [0.5, "shell_in"],
		"status": {"cycle": "COCKING", "open": "HALF-COCK, GATE OPEN", "close": "GATE CLOSED, COCKING"}},
	# Smith & Wesson Schofield: a top-break. Unlatched, the barrel swings down and the
	# extractor throws out all six at once, spent and live alike (the live ones are
	# lost in the dirt); then six go in quick, no turning the cylinder to each. No
	# topping up a round or two, then. The hump-backed grip sits oddly in the hand:
	# a little wilder than the Colt. Takes the same .45 rounds.
	"schofield": {"name": "SCHOFIELD", "points": 4, "action": "revolver", "topbreak": true, "damage": 2, "speed": 640.0,
		"range": 370.0, "spread": 3.0, "pellets": 1, "noise": 380.0, "sfx": "colt", "cycle": 0.34,
		"shake": 2.0, "smoke": 9, "ammo": "colt", "open": [0.6, "break_open"], "eject": [0.4, "eject"],
		"insert": [0.33, "shell_in"], "close": [0.45, "close"],
		"status": {"cycle": "COCKING", "open": "BROKEN OPEN", "close": "LATCHED, COCKING"}},
	"rifle": {"name": "WINCHESTER 1866", "points": 6, "action": "lever", "damage": 2, "pierce": 1, "speed": 900.0, "range": 620.0,
		"spread": 0.6, "pellets": 1, "noise": 480.0, "sfx": "rifle", "cycle": 0.45, "shake": 2.5, "smoke": 11,
		"status": {"cycle": "LEVER", "open": "LOADING GATE", "close": ""}},
	# Henry 1860, the Winchester's forerunner: the same rounds and near enough the same
	# gun, but worse to live with. Fourteen in the tube under the barrel and one up,
	# and no gate in the side to load them by: he turns the sleeve at the muzzle,
	# pushes the follower to the top and drops them in at the front, so a round or
	# two in a hurry costs nearly as much as the lot. A cruder lever, slower to work.
	# And nothing to hold it by but the barrel: fire it fast and the heat in his
	# fingers ("hot", a shot's worth) throws his aim off until it cools.
	"henry": {"name": "HENRY 1860", "points": 5, "action": "lever", "tube": 14, "damage": 2, "pierce": 1, "speed": 880.0,
		"range": 600.0, "spread": 0.7, "pellets": 1, "noise": 480.0, "sfx": "rifle", "cycle": 0.55, "shake": 2.5,
		"smoke": 11, "ammo": "rifle", "hot": 0.3, "open": [1.1, "gate"], "insert": [0.35, "shell_in"],
		"close": [0.9, "close"],
		"status": {"cycle": "LEVER", "open": "SLEEVE TURNED", "close": "SLEEVE CLOSED"}},
	"coach": {"name": "COACH GUN  10 GA", "points": 4, "action": "breech", "barrels": 2, "volley": true,
		"damage": 1, "speed": 520.0, "range": 175.0, "spread": 9.0, "pellets": 9, "noise": 460.0,
		"sfx": "coach", "cycle": 0.2, "shake": 4.0, "smoke": 20, "smoke_push": 1.5,
		"open": [0.4, "break_open"], "eject": [0.35, "eject"], "insert": [0.42, "shell_in"], "close": [0.35, "close"],
		"status": {"cycle": "", "open": "BREAKING OPEN", "close": "CLOSING"}},
	# Spencer 1882, the first slide-action shotgun: five shells in the tube under the
	# barrel and one up, which no other scattergun comes near. But the slide is
	# heavy and stiff, slower between shots than any lever, and run dry the carrier
	# has dropped: the first stroke only lifts it, the second chambers. The empties
	# go straight up out of the top of the frame. A 12 bore, a little tighter than
	# the coach gun and with no barrels to loose together. Takes the coach gun's shells.
	"spencer82": {"name": "SPENCER 1882 PUMP", "points": 6, "action": "lever", "pump": true, "tube": 5,
		"damage": 1, "speed": 520.0, "range": 195.0, "spread": 7.5, "pellets": 8, "noise": 460.0,
		"sfx": "coach", "cycle": 0.85, "shake": 4.0, "smoke": 20, "smoke_push": 1.5, "ammo": "coach",
		"insert": [0.45, "shell_in"],
		"status": {"cycle": "PUMP", "open": "LOADING PORT", "close": ""}},
	# A double gun with the barrels and the stock cut down: easy to carry under a coat,
	# useless past a few paces and murder inside them. Takes the coach gun's shells.
	"sawnoff": {"name": "SAWN-OFF 12 GA", "points": 1, "action": "breech", "barrels": 2, "volley": true,
		"damage": 1, "speed": 480.0, "range": 115.0, "spread": 15.0, "pellets": 9, "noise": 470.0,
		"sfx": "coach", "cycle": 0.2, "shake": 4.0, "smoke": 22, "smoke_push": 1.7, "ammo": "coach",
		"open": [0.32, "break_open"], "eject": [0.3, "eject"], "insert": [0.38, "shell_in"], "close": [0.3, "close"],
		"status": {"cycle": "", "open": "BREAKING OPEN", "close": "CLOSING"}},
	# Colt Model 1855 revolving shotgun: the Navy's idea made a long gun, five chambers
	# of shot in a cylinder as big as a fist. Five shots as quick as the side hammer
	# comes back, more than any scattergun but the Spencer pump; but each chamber is
	# powder, wad and shot rammed with the lever and a cap on the nipple, so an empty
	# one wants the best part of a quarter-minute to fill. And the old fault of the
	# cap-and-ball: now and then the flash of one jumps to the rest ("chainfire": the
	# chance a shot), every loaded chamber goes off together in a wild blast, and the
	# hand out on the fore-end in front of the cylinder is burnt. The revolution's
	# surplus. Takes the Navy's powder.
	"colt55": {"name": "COLT REVOLVING SHOTGUN", "points": 5, "action": "revolver", "chambers": 5,
		"chainfire": 0.025, "damage": 1, "speed": 520.0, "range": 200.0, "spread": 7.0, "pellets": 8,
		"noise": 460.0, "sfx": "coach", "cycle": 0.42, "shake": 3.8, "smoke": 22, "smoke_push": 1.5,
		"ammo": "powder", "open": [0.5, "gate"], "eject": [0.3, "gate"], "insert": [1.8, "ram"], "close": [0.6, "cock"],
		"status": {"cycle": "COCKING", "open": "POWDER AND SHOT", "close": "CAPPED"}},
	# Johnson & Bye Champion (1879): the cheap single-barrel break-open gun every
	# hardware store sold. One long choked barrel throws the shot tighter and further
	# than the coach gun, and the side lever snaps it open quick for the next shell;
	# but it's one shot, and the hammer to thumb back. Takes the coach gun's shells.
	"champion": {"name": "CHAMPION 12 GA", "points": 2, "action": "breech", "barrels": 1, "hammer": true,
		"damage": 1, "speed": 560.0, "range": 240.0, "spread": 5.5, "pellets": 9, "noise": 450.0,
		"sfx": "coach", "cycle": 0.3, "shake": 3.5, "smoke": 18, "smoke_push": 1.5, "ammo": "coach",
		"open": [0.3, "break_open"], "eject": [0.3, "eject"], "insert": [0.4, "shell_in"], "close": [0.3, "cock"],
		"status": {"cycle": "COCKING", "open": "SNAPPED OPEN", "close": "CLOSING"}},
	# A pair of Colts, one in each hand. Chambers alternate between the guns, so the
	# left is already cocked as the right fires; reloading is one gun at a time: the
	# left put away while the right is loaded, then the right put away and the left
	# drawn ("swap"), and a round goes in slower than a Colt's with a second gun at
	# his hip to mind, so the twelve take well over twice as long as one Colt's six. The dearest gun
	# on the stranger's card; a dead gunslinger leaves his as two Colts ("drops").
	"colts": {"name": "PAIR OF COLTS", "points": 7, "action": "revolver", "twin": true, "chambers": 12, "damage": 2,
		"speed": 650.0, "range": 340.0, "spread": 3.0, "pellets": 1, "noise": 380.0, "sfx": "colt",
		"cycle": 0.16, "shake": 2.0, "smoke": 9, "ammo": "colt", "drops": ["colt", "colt"],
		"eject": [0.36, "eject"], "insert": [0.6, "shell_in"], "swap": [1.6, "gate"],
		"status": {"cycle": "COCKING", "open": "HALF-COCK, GATE OPEN", "close": "GATE CLOSED, COCKING"}},
	# Colt Navy 1851, cap-and-ball: no cartridges. Each chamber takes powder, a ball
	# rammed home with the loading lever and a cap on the nipple, so a reload takes
	# an age. A little weaker, and a fog of black powder smoke. The bandidos' gun.
	"navy": {"name": "COLT NAVY 1851", "points": 2, "action": "revolver", "damage": 1, "speed": 600.0, "range": 330.0,
		"spread": 3.2, "pellets": 1, "noise": 360.0, "sfx": "colt", "cycle": 0.38, "shake": 2.0, "smoke": 15,
		"smoke_push": 1.2, "eject": [0.2, "gate"], "insert": [1.5, "shell_in"], "ammo": "powder",
		"status": {"cycle": "COCKING", "open": "POWDER AND BALL", "close": "CAPPED"}},
	# Colt Walker 1847: the Navy's big grandfather, made for the Texas Rangers and the
	# war with Mexico, four and a half pounds of iron and sixty grains of powder behind
	# every ball. The hardest-hitting revolver there is: a heavy man down with one, El
	# Jefe with two. But it's a cannon to carry: two hands to hold it up, slow to cock,
	# loud as a rifle, a cloud of smoke like a shotgun's, and each chamber charged and
	# rammed slower even than the Navy's. Old enough now to come cheaper than a good
	# cartridge Colt. And the loading lever under the barrel was never latched well:
	# now and then the kick drops it ("rammer"), the rammer jams the cylinder, and he
	# must knock it back up before he can cock for the next.
	"walker": {"name": "COLT WALKER 1847", "points": 3, "action": "revolver", "damage": 3, "speed": 700.0,
		"range": 360.0, "spread": 2.6, "pellets": 1, "noise": 470.0, "sfx": "walker", "cycle": 0.55,
		"shake": 3.6, "smoke": 26, "smoke_push": 1.6, "ammo": "powder", "rammer": 0.15,
		"eject": [0.22, "gate"], "insert": [1.8, "ram"],
		"status": {"cycle": "COCKING", "open": "POWDER AND BALL", "close": "CAPPED", "rammer": "RAMMER DOWN"}},
	# Spencer 1860 carbine, the revolution's cast-off repeater: seven rounds in a tube
	# through the butt, and between shots both the lever and the hammer to work.
	# Slower than the Winchester and fewer rounds, with a heavier, slower bullet.
	"spencer": {"name": "SPENCER CARBINE", "points": 4, "action": "lever", "tube": 7, "damage": 2, "pierce": 1, "speed": 820.0,
		"range": 540.0, "spread": 0.9, "pellets": 1, "noise": 480.0, "sfx": "spencer", "cycle": 0.85, "shake": 2.8,
		"smoke": 14, "smoke_push": 1.1, "insert": [0.5, "shell_in"],
		"status": {"cycle": "LEVER, HAMMER", "open": "MAGAZINE OUT", "close": ""}},
	# Springfield Model 1861 rifle-musket: a fine gun, a .58 Minie ball that carries far
	# and hits hard, but a muzzle-loader. Bite the paper cartridge, pour, ram the ball
	# home, cap the nipple. Good in good hands; the revolution's aren't always.
	"springfield": {"name": "SPRINGFIELD 1861", "points": 2, "action": "breech", "barrels": 1, "hammer": true, "muzzle": true,
		"damage": 3, "pierce": 1, "speed": 950.0, "range": 700.0, "spread": 0.5, "pellets": 1, "noise": 560.0,
		"sfx": "musket", "cycle": 0.5, "shake": 4.0, "smoke": 24, "smoke_push": 1.6,
		"open": [1.0, "gate"], "eject": [1.1, "pour"], "insert": [3.4, "ram"], "close": [1.2, "cock"], "ammo": "powder",
		"status": {"cycle": "COCKING", "open": "CARTRIDGE TORN", "close": "CAPPED"}},
	# A Remington Rolling Block carbine somebody took a saw to: the stock cut back to a
	# grip, the barrel short of the fore-end, so it rides under a coat. A big .50
	# round that still hits like a rifle, and the block rolls back for the next one
	# quicker than anything else single-shot; but there's nothing left to aim it with,
	# and nothing much past pistol range. The Sharps' cartridges fit it.
	"rollingblock": {"name": "CUT-DOWN ROLLING BLOCK", "points": 1, "action": "breech", "barrels": 1, "hammer": true,
		"damage": 2, "speed": 800.0, "range": 320.0, "spread": 2.6, "pellets": 1, "noise": 520.0,
		"sfx": "sharps", "cycle": 0.35, "shake": 3.5, "smoke": 14, "smoke_push": 1.2, "ammo": "sharps",
		"open": [0.25, "lever"], "eject": [0.25, "eject"], "insert": [0.4, "shell_in"], "close": [0.25, "lever"],
		"status": {"cycle": "COCKING", "open": "BLOCK ROLLED BACK", "close": "BLOCK UP"}},
	# The Remington Rolling Block as the federal army carries it: the full rifle, a
	# long barrel and a full stock, one big round at a time. The block rolls back
	# under the thumb and the next goes in as quick as anything single-shot, so a
	# steady man keeps up a fire with it; it reaches as far as the Springfield and
	# throws less wide. Same rounds as the Sharps, for now.
	"remington": {"name": "REMINGTON ROLLING BLOCK", "points": 3, "action": "breech", "barrels": 1, "hammer": true,
		"damage": 3, "pierce": 1, "speed": 950.0, "range": 680.0, "spread": 0.6, "pellets": 1, "noise": 540.0,
		"sfx": "sharps", "cycle": 0.35, "shake": 4.0, "smoke": 16, "smoke_push": 1.3, "ammo": "sharps",
		"open": [0.3, "lever"], "eject": [0.3, "eject"], "insert": [0.5, "shell_in"], "close": [0.3, "lever"],
		"status": {"cycle": "COCKING", "open": "BLOCK ROLLED BACK", "close": "BLOCK UP"}},
	# Escopeta: an old single-barrel percussion fowling piece, the peon's gun. Powder,
	# wad, shot, wad, all rammed down from the front: one shot and he'll want his pistol.
	"escopeta": {"name": "ESCOPETA", "points": 0, "action": "breech", "barrels": 1, "hammer": true, "muzzle": true,
		"damage": 1, "speed": 470.0, "range": 150.0, "spread": 11.0, "pellets": 8, "noise": 470.0,
		"sfx": "coach", "cycle": 0.4, "shake": 3.5, "smoke": 26, "smoke_push": 1.8,
		"open": [1.0, "pour"], "eject": [1.2, "pour"], "insert": [4.0, "ram"], "close": [1.2, "cock"], "ammo": "powder",
		"status": {"cycle": "COCKING", "open": "POWDER", "close": "CAPPED"}},
	# Pistola: an old single-shot percussion horse pistol (a Model 1842, or the like),
	# smoothbore and muzzle-loaded: one big soft ball that wanders, then powder, ball
	# and ramrod all over again. The last men in from the roads carry them.
	"pistola": {"name": "HORSE PISTOL", "points": 0, "action": "breech", "barrels": 1, "hammer": true, "muzzle": true,
		"damage": 1, "speed": 520.0, "range": 260.0, "spread": 4.5, "pellets": 1, "noise": 420.0,
		"sfx": "colt", "cycle": 0.4, "shake": 2.5, "smoke": 18, "smoke_push": 1.3,
		"open": [0.9, "pour"], "eject": [1.0, "pour"], "insert": [3.2, "ram"], "close": [1.0, "cock"], "ammo": "powder",
		"status": {"cycle": "COCKING", "open": "POWDER", "close": "CAPPED"}},
	# Empty hands: townsfolk. Never fires; drops nothing.
	"unarmed": {"name": "", "action": "none", "damage": 0, "speed": 0.0, "range": 0.0, "spread": 0.0,
		"pellets": 0, "noise": 0.0, "sfx": "", "cycle": 0.0, "shake": 0.0, "smoke": 0, "drops": [],
		"status": {"cycle": "", "open": "", "close": ""}},
	# Remington double derringer: two stacked barrels, cocked per shot, short and weak.
	# Two shots for a man close enough to touch, and then the barrels flipped up.
	"derringer": {"name": "REMINGTON DERRINGER", "points": 0, "action": "breech", "barrels": 2, "hammer": true,
		"damage": 1, "speed": 550.0, "range": 160.0, "spread": 3.0, "pellets": 1, "noise": 280.0,
		"sfx": "derringer", "cycle": 0.4, "shake": 1.0, "smoke": 4, "smoke_push": 0.6,
		"open": [0.35, "gate"], "eject": [0.35, "eject"], "insert": [0.42, "shell_in"], "close": [0.3, "cock"],
		"status": {"cycle": "COCKING", "open": "BARRELS UP", "close": "CLOSING"}},
	# Sharps 1874 buffalo rifle: one round, falling block, hits like a train, long reload.
	# The big .50 goes through a wall ("walls": the most of each kind, in tiles, a
	# round gets through): a mud-brick wall, a boxcar's planks, the corner of a house,
	# never a whole house; a little spent coming out, and only the one wall. And on
	# through a man ("men") into the one behind him, a point the weaker. Anyone's
	# Sharps, the poacher's too. A point dearer than the other single shots.
	"sharps": {"name": "SHARPS 1874", "points": 4, "walls": {"adobe": 1.0, "wood": 2.5}, "men": 1, "action": "breech", "barrels": 1, "hammer": true,
		"damage": 3, "pierce": 2, "speed": 1100.0, "range": 820.0, "spread": 0.3, "pellets": 1, "noise": 600.0,
		"sfx": "sharps", "cycle": 0.45, "shake": 4.0, "smoke": 16, "smoke_push": 1.3,
		"open": [0.4, "lever"], "eject": [0.35, "eject"], "insert": [0.55, "shell_in"], "close": [0.35, "lever"],
		"status": {"cycle": "COCKING", "open": "BLOCK DOWN", "close": "BLOCK UP"}},
	# Howdah pistol: a two-barrel .577 made for tigers, old-fashioned even now. It hits
	# like a rifle and doesn't reach like one, and both barrels go at once if he likes.
	"howdah": {"name": "HOWDAH PISTOL .577", "points": 1, "action": "breech", "barrels": 2, "hammer": true, "volley": true,
		"damage": 2, "speed": 520.0, "range": 230.0, "spread": 2.8, "pellets": 1, "noise": 520.0,
		"sfx": "howdah", "cycle": 0.38, "shake": 3.5, "smoke": 14, "smoke_push": 1.2,
		"open": [0.4, "break_open"], "eject": [0.35, "eject"], "insert": [0.45, "shell_in"], "close": [0.35, "close"],
		"status": {"cycle": "COCKING", "open": "BREAKING OPEN", "close": "CLOSING"}},
}

var kind: String
var d: Dictionary
var action: String
var holder: Actor
var state := S.READY
var timer := 0.0
# Spare rounds. The stranger's come out of his belt (Player.belt, by ammo()), so
# two guns of his that take the same share them, and a gun he drops leaves them
# with him; anyone else's are the gun's own.
var _reserve := 0
var reserve: int:
	get:
		return holder.belt.get(ammo(), 0) if holder is Player else _reserve
	set(v):
		if holder is Player:
			holder.belt[ammo()] = v
		else:
			_reserve = v
var stop_requested := false
var reload_idx := 0
var slow := 1.0   # every action takes this much longer (the stranger shooting from the dirt)

# Revolver: 0 empty, 1 live, 2 spent. `cur` is the chamber under the hammer.
var chambers: Array[int] = [1, 1, 1, 1, 1, 1]
var cur := 0
var cocked := true
var fanning := false
var hand := 0   # the hand that fired last: 0 right, 1 left (a pair of guns)
var swap_due := false   # a pair being loaded: the left gun's turn is still to come
# Breech guns, same encoding per barrel.
var barrels: Array[int] = []
# Lever action.
var tube := TUBE_CAP   # (set to the gun's own cap())
var chambered := true
var ejecting := false   # this lever stroke throws out a fired case
# A pump gun fired empty ("pump"): the carrier's down, and the next stroke with a
# shell in the tube is two (one long cycle, "racking").
var dry := false
var racking := false
# A barrel held bare in the hand ("hot"): 0 cool, 1 too hot to hold steady.
const COOL := 0.15   # of it a second, off
const HOT_SPREAD := 1.0   # as much again on the spread, at its hottest
var heat := 0.0
# Chainfire's dice (the revolving shotgun's), apart from the rest of the fight.
static var chain_rng := RandomNumberGenerator.new()
# The Walker's loading lever dropped by the kick ("rammer"): this shot's cocking
# waits on him knocking it back up under the barrel. Its own dice.
var rammer_down := false
static var rammer_rng := RandomNumberGenerator.new()
const RAMMER_T := 0.8   # s more than a cocking, to see to it
const CHAIN_SPREAD := 14.0   # degrees more, every chamber at once out of a jumping gun


func _init(k: String, h: Actor) -> void:
	kind = k
	d = DATA[k]
	action = d["action"]
	holder = h
	chambers.resize(int(d.get("chambers", 6)))
	chambers.fill(1)
	for i in int(d.get("barrels", 0)):
		barrels.append(1)
	tube = cap()


## As a dead man left it: some of it fired off.
func part_spent() -> void:
	match action:
		"revolver":
			for i in chambers.size():
				if randf() < 0.5:
					chambers[i] = 2
		"breech":
			for i in barrels.size():
				if randf() < 0.5:
					barrels[i] = 2
		"lever":
			tube = randi_range(0, cap())


## As another left it: the same chambers, barrels or tube loaded and fired. A revolver
## dropped with its hammer down (between shots, or its gate open) is cocked as it's
## taken up, on the chamber the cocking would have brought round.
func copy_load(o: Weapon) -> void:
	chambers = o.chambers.duplicate()
	cur = (o.cur + 1) % chambers.size() if action == "revolver" and o.state == S.CYCLE else o.cur
	cocked = true
	barrels = o.barrels.duplicate()
	tube = o.tube
	chambered = o.chambered
	dry = o.dry


## What it's loaded with: the cartridges (or powder and ball) on a belt.
func ammo() -> String:
	return d.get("ammo", kind)


## Rounds a lever gun's tube holds.
func cap() -> int:
	return int(d.get("tube", TUBE_CAP))


## A shotgun: a hip-carried scattergun throwing a fistful of shot.
func is_shotgun() -> bool:
	return int(d["pellets"]) > 1


func is_reloading() -> bool:
	return state in [S.OPEN, S.EJECT, S.INSERT, S.CLOSE]


func can_fire() -> bool:
	if state != S.READY:
		return false
	match action:
		"revolver":
			return cocked and chambers[cur] == 1
		"breech":
			return barrels.has(1)
		"none":
			return false
		_:
			return chambered


func needs_reload() -> bool:
	match action:
		"none":
			return false
		"revolver":
			return not chambers.has(1)
		"breech":
			return not barrels.has(1)
		_:
			return not chambered and tube == 0


func loaded() -> int:
	match action:
		"revolver":
			return chambers.count(1)
		"breech":
			return barrels.count(1)
		_:
			return tube + (1 if chambered else 0)


func status() -> String:
	var st: Dictionary = d["status"]
	match state:
		S.CYCLE:
			return st["rammer"] if rammer_down else st["cycle"]
		S.OPEN:
			return st["open"]
		S.EJECT:
			return "EJECTING"
		S.INSERT:
			return "LOADING"
		S.CLOSE:
			return st["close"]
	return ""


## Left trigger. Pressing it during a reload stops the reload after the current round.
func trigger() -> void:
	if is_reloading():
		stop_requested = true
		return
	if state != S.READY:
		return
	match action:
		"revolver":
			if cocked:
				_colt_fire(false)
		"breech":
			var i := barrels.find(1)
			if i < 0:
				_dry()
				return
			barrels[i] = 2
			_shoot(1)
			_cycle(d["cycle"])
		"lever":
			if chambered:
				chambered = false
				dry = d.get("pump", false) and tube == 0
				_shoot(1)
				_cycle(d["cycle"])
				ejecting = true   # the lever throws out the spent case
				_snd("lever")
			else:
				# empty chamber: the hammer falls on nothing and he works the lever
				# anyway, chambering a round if there is one; no case comes out
				if tube == 0:
					_snd("dry", 2.0)
				_work()


## Right trigger: every loaded barrel at once, on guns that allow it.
func alt_trigger() -> void:
	if not d.get("volley", false) or state != S.READY:
		return
	var n := barrels.count(1)
	if n == 0:
		_dry()
		return
	for i in barrels.size():
		if barrels[i] == 1:
			barrels[i] = 2
	_shoot(n)
	_cycle(d["cycle"] * 2.0)


## A round loosed at the sky, for the noise and the nerve of it: spent, no bullet.
## A round at the sky: "enemy_shot" in a fight, "revelry" at a party (nobody minds).
func salute(noise := "enemy_shot") -> void:
	if state != S.READY:
		return
	match action:
		"revolver":
			if not cocked or chambers[cur] != 1:
				return
			chambers[cur] = 2
			cocked = false
		"breech":
			var i := barrels.find(1)
			if i < 0:
				return
			barrels[i] = 2
		_:
			return
	holder.game.muzzle_flash(holder, Vector2.UP)
	_snd(d["sfx"])
	holder.game.make_noise(holder.global_position, d["noise"], noise, holder)
	_cycle(d["cycle"])


func start_reload() -> bool:
	if state != S.READY or reserve <= 0:
		return false
	match action:
		"revolver":
			if not chambers.has(0) and not chambers.has(2):
				return false
		"breech":
			if not barrels.has(0) and not barrels.has(2):
				return false
		"lever":
			if tube >= cap():
				return false
	stop_requested = false
	reload_idx = 0
	if d.get("twin", false):   # (the swap only if both guns want loading)
		swap_due = _hand_wants(0) and _hand_wants(1)
	state = S.OPEN
	if holder.has_method("on_reload"):
		holder.on_reload()
	match action:
		"revolver" when d.has("open"):
			timer = d["open"][0]
			cocked = false
			_snd(d["open"][1])
		"revolver":
			timer = 0.35
			cocked = false
			_snd("gate")
		"breech":
			timer = d["open"][0]
			_snd(d["open"][1])
		"lever" when d.has("open"):
			timer = d["open"][0]
			_snd(d["open"][1])
		_:
			timer = 0.25
	timer *= slow
	return true


## Cancel everything instantly (weapon switch, death).
func abort() -> void:
	if is_reloading():
		state = S.READY
		if action == "revolver":
			cocked = true
	fanning = false


func update(delta: float) -> void:
	heat = maxf(0.0, heat - COOL * delta)
	if state != S.READY:
		var was := timer
		timer -= delta
		if racking and was > d["cycle"] * slow and timer <= d["cycle"] * slow:
			_snd("lever")   # the second stroke
		if timer <= 0.0:
			_advance()
	if action == "revolver" and fanning and state == S.READY and cocked:
		_colt_fire(true)


func _advance() -> void:
	match state:
		S.CYCLE:
			state = S.READY
			if action == "revolver":
				cur = (cur + 1) % chambers.size()
				cocked = true
				rammer_down = false
				if not fanning:
					_snd("cock", -2.0)
			elif action == "breech" and d.get("hammer", false) and barrels.has(1):
				_snd("cock", -4.0)
			elif action == "lever" and not chambered and tube > 0 and not (dry and not racking):
				tube -= 1
				chambered = true
				dry = false
			racking = false
		S.OPEN, S.EJECT, S.INSERT:
			_reload_step()
		S.CLOSE:
			state = S.READY
			if action == "revolver":
				cocked = true
				var n := chambers.size()
				for i in n:
					if chambers[(cur + i) % n] == 1:
						cur = (cur + i) % n
						break
			elif action == "lever" and not chambered and tube > 0:
				_work()


func _reload_step() -> void:
	if stop_requested:
		_close()
		return
	match action:
		"revolver" when d.get("topbreak", false):
			if chambers.has(1) or chambers.has(2):   # out they all come: the live ones too
				if reload_idx == 0:
					var out := chambers.size() - chambers.count(0)
					chambers.fill(0)
					cur = 0
					_step(S.EJECT, d["eject"][0], d["eject"][1])
					var g = holder.get("game") if holder else null
					if g and g.has_method("anim_event"):   # all of them in the dirt at once
						g.anim_event(holder, "dump", out)
					return
			var i := chambers.find(0)
			if i >= 0 and reserve > 0:
				chambers[i] = 1
				reserve -= 1
				reload_idx += 1
				_step(S.INSERT, d["insert"][0], d["insert"][1])
				return
		"revolver":
			var twin: bool = d.get("twin", false)
			while reload_idx < chambers.size():
				# a pair: the right gun's six (the even chambers), then the left's
				var c := (reload_idx * 2 % chambers.size() + reload_idx * 2 / chambers.size()) if twin \
					else (cur + reload_idx) % chambers.size()
				if twin and swap_due and reload_idx == chambers.size() / 2:
					swap_due = false
					_step(S.OPEN, d["swap"][0], d["swap"][1])
					return
				if chambers[c] == 2:
					chambers[c] = 0
					var ej: Array = d.get("eject", [0.26, "eject"])
					_step(S.EJECT, ej[0], ej[1])
					return
				if chambers[c] == 0 and reserve > 0:
					chambers[c] = 1
					reserve -= 1
					reload_idx += 1
					var ins: Array = d.get("insert", [0.36, "shell_in"])
					_step(S.INSERT, ins[0], ins[1])
					return
				reload_idx += 1
		"breech":
			if barrels.has(2):
				for i in barrels.size():
					if barrels[i] == 2:
						barrels[i] = 0
				_step(S.EJECT, d["eject"][0], d["eject"][1])
				return
			var i := barrels.find(0)
			if i >= 0 and reserve > 0:
				barrels[i] = 1
				reserve -= 1
				_step(S.INSERT, d["insert"][0], d["insert"][1])
				return
		"lever":
			if tube < cap() and reserve > 0:
				tube += 1
				reserve -= 1
				var ins: Array = d.get("insert", [0.4, "shell_in"])
				_step(S.INSERT, ins[0], ins[1])
				return
	_close()


## Whether one of a pair's guns (0 right, 1 left) has a spent or empty chamber.
func _hand_wants(h: int) -> bool:
	for i in range(h, chambers.size(), 2):
		if chambers[i] != 1:
			return true
	return false


func _step(s: S, t: float, snd: String) -> void:
	state = s
	timer = t * slow
	_snd(snd)


func _close() -> void:
	state = S.CLOSE
	match action:
		"revolver" when d.has("close"):
			timer = d["close"][0]
			_snd(d["close"][1])
		"revolver":
			timer = 0.3
			_snd("cock")
		"breech":
			timer = d["close"][0]
			_snd(d["close"][1])
		"lever" when d.has("close"):
			timer = d["close"][0]
			_snd(d["close"][1])
		_:
			timer = 0.15
	timer *= slow


## A lever (or slide) worked with nothing in the chamber to throw out, bringing one
## up from the tube if there is one: the stroke doubled on a pump gun run dry.
func _work() -> void:
	racking = dry and tube > 0
	_cycle(d["cycle"] * (2.0 if racking else 1.0))
	ejecting = false
	_snd("lever")


func _cycle(t: float) -> void:
	state = S.CYCLE
	timer = t * slow


## The hero's own gun is heard up close at full volume; a bandit's is placed in the
## world and fades with distance.
func _snd(name: String, vol := 0.0) -> void:
	if holder.is_player:
		holder.game.sfx(name, null, vol, 0.04)
	else:
		holder.game.sfx(name, holder.global_position, vol - 3.0)


func _dry() -> void:
	_snd("dry", 2.0)
	_cycle(0.15)


func _colt_fire(fan: bool) -> void:
	if d.get("twin", false):
		hand = cur % 2   # even chambers are the right gun's, odd the left's
	if chambers[cur] == 1 and d.has("chainfire") and chambers.count(1) > 1 \
			and chain_rng.randf() < float(d["chainfire"]):   # (the last one has nothing to jump to)
		_chainfire()
	elif chambers[cur] == 1:
		chambers[cur] = 2
		_shoot(1, 11.0 if fan else 0.0)
		rammer_down = d.has("rammer") and rammer_rng.randf() < float(d["rammer"])
	else:
		_snd("dry", 2.0)
	cocked = false
	_cycle(0.12 if fan else d["cycle"] + (RAMMER_T if rammer_down else 0.0))
	if rammer_down:
		_snd("rammer")


## The flash of one chamber jumping to the rest: every loaded one goes off at once,
## wide and wild, and the hand out in front of the cylinder is burnt.
func _chainfire() -> void:
	var n := chambers.count(1)
	for i in chambers.size():
		if chambers[i] == 1:
			chambers[i] = 2
	_shoot(n, CHAIN_SPREAD)
	holder.chain_burn()


func _shoot(mult: int, extra_spread := 0.0) -> void:
	var h := holder
	var dir := h.facing
	var spread := deg_to_rad(d["spread"] * h.accuracy_mult() * (1.0 + heat * HOT_SPREAD) + extra_spread)
	heat = minf(1.0, heat + float(d.get("hot", 0.0)))
	var n: int = d["pellets"] * mult
	var origin := h.global_position + dir * 5.0
	for i in n:
		var a: float
		var rng: float = d["range"] * h.range_mult()
		if d["pellets"] == 1:
			a = clamp(randfn(0.0, spread * 0.5), -spread * 1.5, spread * 1.5)
		else:
			a = randf_range(-spread, spread) * (1.25 if mult > 1 else 1.0)
			rng *= randf_range(0.75, 1.1)
		h.game.spawn_bullet(origin, dir.rotated(a) * d["speed"] * randf_range(0.93, 1.05), rng,
			d["damage"], h, h.gun_height(), d["pellets"] > 1, int(d.get("pierce", 0)))
	h.game.muzzle_flash(h, dir)
	h.play_action("fire_l" if hand == 1 else "fire")
	_snd(d["sfx"], 2.0 if mult > 1 else 0.0)
	h.game.make_noise(h.global_position, d["noise"], "shot" if h.is_player else "enemy_shot", h)
	h.on_fired(d["shake"] * minf(mult, 2.5))   # (a chainfire's five shake no worse than a big volley)
