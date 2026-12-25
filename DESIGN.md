# Sundance — Design Document

An isometric, pixel-art spaghetti western. One gunslinger, one dusty border town,
a gang of bandits. Built in Godot 4.

## Inspiration

The films:

- **Sergio Leone** — the stare-down, extreme close-ups of eyes, bleached skies,
  long dusters, wide-brimmed hats, ponchos, cigarillos, the church bell.
- **Sergio Corbucci** — mud, grime and brutality. Bleak frontier towns, coffins,
  gangs marked by red scarves, short merciless gunfights.
- **Sergio Sollima** — the Mexican border, revolutionaries and bounty hunters,
  bandoliers, sombreros, sun-baked adobe.

The games (the end credits thank the films and the music; the games are named here):

- **Commandos / Desperados (90s–early 2000s)** — 2:1 isometric pixel art,
  visible enemy vision cones, stealth into firefight.
- **Outlaws (LucasArts, 1997)** — a western shooter played like a spaghetti western,
  with a score to match. Guns of the period, loaded a round at a time.
- **Hidden & Dangerous (1999, 2003)** — behind the lines with the real guns of the
  day. One or two hits kill, either way: go quiet, or go loud and live with it.
- **Assault Trooper (Juha Kauppinen, 1997)** — an isometric action classic of the 90s
  Finnish game scene, a shareware DOS game: choose the mission, kit out your
  mercenaries, kill every enemy. Sundance's loop is the same: a town, the guns, the gang.

## Core loop (v1)

Mode **Eliminate all enemies**. The player starts at the edge of town.
Bandits patrol and guard. Pick them off quietly or start a shootout.
Win when every bandit is dead, lose when the hero dies. Restart instantly.
A level can add someone to save on top of that (San Miguel's hanging, Cruz
Verde's prisoner, below): he can die and the fight goes on, but the end card says
the stranger failed him.

## Levels

After the title card comes the level picker (San Miguel, Cruz Verde, Paso Esperanza, Silencio, Puente de
Plata and A Good Man Never Dies: five towns and the burial ground; the shuffled
San Miguels, the night's trial run and the wave test are hidden, kept for the tests) ("Where to, stranger?"; up/down and
Enter, a number or a click), then its briefing (below), then the loadout. The levels are listed in
`data/levels.json`, each a map (a town file) and, optionally, a **count**: with one,
the gang is shuffled. Each map carries **guard posts** (San Miguel has 64, written by
`tools/make_town.py`: its own gang's 25 and more spread along the streets, alleys
and yards, none in sight of where the stranger rides in), tagged for who suits them:
`boss`, `porch` (those passing as townsfolk), `lookout` (riflemen), `street`,
`alley`, `yard`. A shuffled level deals `count` men out over them with the count as
the seed, so the same count is always the same town (adding posts reshuffles them,
which is fine). The mix is the map's own gang scaled to the count, always one El
Jefe; each man goes to a post of his kind, kept six tiles from the others where the
posts allow it, and posts on blocked ground are passed over. A smaller or bigger gang
scales its saloon reserve (2 to 8) and the size it bands into a posse (3 to 7). The
hand-drawn San Miguel stays first in the list, unshuffled: the tests and the tuning
lean on it. Picking another level reloads the scene with it, at its briefing.

**Loading.** The game boots into San Miguel (the title stands over it), so every other
town is a scene reload. A town's sprites are loaded up front (`sprite_paths()`), not
when first needed mid-fight: its own ground, the bodies of everyone who might walk into
it, and the small things every town shares (props, guns, blood, cards; about 100 MB).
The bodies are `town_templates()`: the stranger's, then every sort the town's data names
anywhere (gang, townsfolk, reserve, waves, camps, guests, the hangman and his man, the
briefing), and every sort those name in turn. A sprite asked for that wasn't loaded up
front still loads, with a warning: a stall in play, and a hole in that list.

Of each body only the parts of its sheet the town can use (`town_parts()`; the sheet's
parts: see Animation): the legs and deaths, and a part for each gun or pose set a man
wearing it can come to hold there. That's his sort's loadouts and every choice in them
(a Schofield for a Colt, a Champion slung behind a lone pistol, the Colt revolving
shotgun), the guns the town's waves hand out, a night's lanterns and torches, a
townsman's pose set (and his empty hands), and at the funeral a guest's pistol and the
one long gun he goes back for, unless a camp sends his sort in armed. The stranger's are
every gun on his card (only the pair of Colts at the funeral), the revolver in his boot,
every gun the town's men can drop or the racks hold, the machine gun, the strongbox and
the powder. A body's every gun anywhere stays on the disk: Cruz Verde's company men
don't bring Puente's lanterns. `tests/test_parts.gd` holds the list to what the men really
carry in every town on the picker (re-rolling every sort through `Enemy.setup`), and
under the tests a body's part shown that its town didn't load prints a FAIL, so any test
that walks into a hole fails with it. Loading
everything for every town came to 3.6 GB of video memory, the likely reason the Windows
release went no further than San Miguel; now it's about 1.3 GB (Silencio) to 2.6 GB (the
funeral, whose guests are everyone).

Loaded sprites are kept across reloads (a static cache), and each town lets go of what
it doesn't use as it comes up, so it never holds two towns at once. Trying a town again
loads nothing (under a second); riding to another loads only the men it doesn't share
(one and a half to three seconds, was six or seven). While the scene reloads, the riding
card ("RIDING TO", the town, its picker note) stands over it, and Esc can't turn him back.
Loading the next town in the background while its briefing is read was tried on paper and
dropped: the old town would still be holding its sprites, two towns at once, the very
thing that broke the Windows release, and nearly all of a town's men are asked for as it's
built anyway (the reserve and guests stand ready from the start).

A body's sheet keeps each drawing once: frames already came trimmed to the figure and
shelf-packed, but a third of a big sheet was frames drawn exactly alike (a pose held, a
loop's frame repeated, the same aim in two anims). The bake (`chars.pack`) points those
at the one on the sheet, each keeping its own offset; the game reads the frames as it
always did. The stranger's sheet went from 11007 rows to 6766.

The grounds alone are compressed on the card (DXT1 on the desktop, a sixth of plain
colour; their import has `compress/mode=2`, which the bake sets): sand and snow grain
lose next to nothing at the size they're seen, where a body's outlines and the props'
would smear, so those stay lossless. A ground wider than an older (DX10-era) card takes,
8192, is baked in strips (`"strips"` and its whole `"size"` in the meta) laid edge to
edge (`ground_strips()`): the funeral's, in two. A town's sprites now come to about 0.9 GB
(Silencio) to 1.7 GB (the funeral), San Miguel 1.5, up in three to four and a half seconds.

Split into parts (2026-12-13), by test_ride's count: San Miguel 1657 MB (was 1704), Cruz
Verde 1381 (1363), Paso Esperanza 973 (999), Silencio 965 (975), Puente de Plata 1092
(1119), the funeral 1915 (1996). Less than it might seem: the same bake gave the bodies
the party's poses (a drink, a dance, a word) that the sheets before had gone without, and
the stranger, the biggest sheet, carries most of his card in every town.

Then the slot maps went, the same day. Each body sheet had a same-size map beside it
saying which palette slot each pixel was, and the card held it at four bytes a pixel (it
widens grey), as much as the picture itself. But a body's pixels are only ever clear,
its shadow (alpha 96) or the figure, fully opaque, and only the figure has a slot: so the
figure's alpha now carries it, 255 less the slot (`chars.slotted`; the palette shader
reads it back and draws him opaque). Lossless, and the same picture to the pixel. Every
town came to about half: San Miguel 890 MB, Cruz Verde 752, Paso Esperanza 548, Silencio
532, Puente de Plata 611, the funeral 1027 (1113 once the silver company came to it, a
fifth faction among the guests).

So it can't creep back: test_ride fails any town whose sprites come to more than
`BUDGET_MB` (2000, by its count, a shade over what a window measures; room on a 4 GB card),
and every town that comes up in a window writes a line to the log (`godot.log` in the user
data folder): the card, the sprites' and all the video memory it ended up holding, and how
long it took to build (`_log_load`). A crash on someone else's machine leaves that behind.
Baking at 2x rather than 3x would have cut it by more than half again, but was left: at the
3x zoom of 720p and 1080p, a 3x bake puts one texel on one screen pixel, and 2x would draw
every other texel a pixel wider.

**What he's told.** The title card is the whole game's, not a town's: "One stranger.
Five towns. Whoever pays.", the keys, a line of stealth advice, and "click to choose
where to ride". Each picker row has a short note saying what kind of fight it is,
and its `"brief"` in levels.json says the rest. `job` is the level's goal in
one plain line, said the way a man would tell him, not as a rule list (Cruz Verde's: "Free the
prisoner at the well, then hold the fort against every band. He will be executed if
you are too slow."). It's on the briefing card in brass and under the town's name in
the Esc menu (`hud.job()`; with no brief, "Kill the whole gang."). `cast` names who
he's up against, under the town's name on the briefing ("15 revolutionaries.  One
stranger."; "The army on its way"; Silencio counts its two gangs: `hud.odds()`).
`tests/test_levels.gd` checks every town has a job and that it fits the page.

**The briefing** (`Front._to_brief`, `hud._draw_brief`; `tests/test_briefing.gd`). A
town picked on the picker, or ridden on to after a win, comes up on a card before
the guns, so the job is known before the guns are picked. Starting it over, or trying
again after a loss, goes straight to the guns: he's heard it. Esc goes back to the
picker; Enter or a click goes on, though not the same click that picked the town
(400 ms). The card has the town's name and its odds, its `story` (who's paying him this time),
the job in brass, then two to four rows of who's who (`who`: a `name`, a `line`, and
the `kinds` it means, bandit or townsfolk types), each with a still of every kind in
it. The stills are Sprite2Ds on the HUD, built from the type's body, first palette
and first gun, standing three-quarters to us (`hud._still`; the paint shared with
`Actor.painted`). A townsman's body stands in its own pose (the mayor's, the padre's
prayer). A town without a `who` (the test yard) goes straight to the guns.

**Where to go** (`game.marks`, `hud._draw_marks`; `tests/test_marks.gd`). From a
second into a town till nine (game time: a second fading in, one out), and whenever
Tab's held, an arrow points out what the town asks of him, named on a dark plate so
it reads on sand and snow: THE GALLOWS (San Miguel, till the man's saved or gone),
YOUR PARTNER (Cruz Verde, till he's loose or dead), THE CARRIERS (Paso Esperanza, at
the comandante by the cab, till it's all loaded and the wagon has its own arrow),
THE GOLD and YOUR HORSE (Silencio; the gold only while it isn't in his arms). Each
objective says its own (`marks()` on Hanging, Captive, Cargo and Strongbox). The
arrows are the waves' (`_pointer`): over the place when it's on screen, on the edge
pointing out to it when it isn't; a label that would land on another steps down
below it. The funeral has none: he starts in the coffin, and the grave is the scene.

**Why he lost** (`Player._note_death`, `Endings.why_dead`, `data/hints.json`;
`tests/test_defeat.gd`). Under "ADIOS, AMIGO", in plain words, how he died and one
thing to try next time, above the tally. The player notes it as he dies, before
dying tidies it away: a blast (his own stick or keg, his own mines, theirs), bleeding
out in his last stand, a round while he was down ("finished"), or a round; who fired
it, near or far (under 80 px "up close", past 420 "from long range"; no yards), and
whether three or more had found him in the last five seconds. The cause line names
the man by his type, as you'd say it ("Shot by a red scarf, up close.", "Finished
off by El Jefe while you were down.", "Bled out."; `Endings._who`). The tip is the rule
in hints.json that fits the most of it (how, the killer's gun, range, many), the
first on a tie, the last a catch-all; nothing random. A loss of another kind (the
carriers gone, buried at the funeral) already says why in its title.

**First-time hints** (`scripts/firsts.gd`, hints.json's `first`, `hud._draw_hint`;
`tests/test_hints.gd`). The first time each comes up, a plain line low in the middle
of the screen on a dark plate, for six seconds: Tab, ten seconds into a town with
somewhere to go; the first "?" over a man on screen (`wary`: he's noticed something)
and the first "!" (`seen`); his first wound (B); his first quiet kill (drag a body,
hold E); his first last stand (it jumps the queue); a town where he carries a stick
(G); forty seconds into a quiet town (Q, the peso). One at a time, held back under
the end screen and the menu, and told only once shown. What he's been told is kept
in user://hints.json across sittings (under `fixed_seed` nothing is, but a test's own
`hints_file`), until the picker's FORGET THE HINTS, asked twice like his record. The
picker's last row is three wide now: forget what he did, forget the hints, leave.

**The banner** (`hud.banner`): a line told once, 4 s, in gold on a red band under the
count. The band is 340 px across for a short line and wider for a long one, up to the
page less 40 px either side (`Hud._banner_box`); a line longer than that is broken
over two or more and the band deepens to hold them, the status lines going down
under it, so no word runs off its ends (`tests/test_banner.gd`).

**E held** (`hud.e_prompts`; `tests/test_hold_e.gd`). What takes a moment with E down
(a tied man's ropes, 1 s; a lantern put out, 0.7 s; the powder set at the pier, 3 s) has
the key in a box over it once he's in reach, and what it does by the gun panel. Held,
the key lights up, a bar over it fills and the line says he's at it ("cutting him
loose..."); let go early and it's empty again. (Taking hold of a body has none: a third
of a second, and he's hauling.)

**Under the count** (`hud.status_lines`; `tests/test_goals.gd`). Where the town's
goal stands, a line each, stacked under the count (and the banner, when one's up):
the hour of the hanging; at Cruz Verde, "YOUR PARTNER IS AT THE WELL" till the first
shot, then whoever's counting over him; the loading; Silencio's truce, shown always
("THE TRUCE HOLDS", red once broken: in the chaos a one-time banner is easy to miss),
with where the gold is on the same line (`Strongbox.status`: in the livery, in his
arms to the horse, lying in the snow, a trapper taking it home); the next band, with
how many are left ("MORE COMING 0:30     4 BANDS LEFT"; a band that only comes for a
stranger who's whole counts only while he is, `Director.bands_left`); and help on its way
("HELP FOR THE FEDERALES 0:24", `Director.help_coming`). A man running for help
has a red arrow on him, always ("RUNNER: BANDIDOS", `Director.runners`). The counts
name who they are: REVOLUTIONARIES at Cruz Verde, MOURNERS at the funeral (the
map's `foe_count`, written by its make_*.py).

The five towns and the funeral make one run: the stranger is a gun for hire and takes whoever's
money is on offer. San Miguel's mayor pays him to end the gang, who are hanging the
one villager who stood up to them. At Cruz Verde his partner's on the wrong side of
the revolution, held in the fort, and the federales might pay whoever comes out of it
alive. They never do, so at Paso Esperanza he takes the revolution's gold to cover a
train of the army's rifles against them. In Silencio the gold that should have bought
the revolution its guns is in the wrong hands, snowed in with the thieves. At Puente
de Plata the miners whose strike the silver company broke scrape their pay together
for one man to blow its bridge: it isn't much, but it's all they have. At the
funeral everyone he rode for or against has come to see him buried: his luck ran
out. Nothing on the card judges him; the padre does that at the grave. The
lines are spoken, not rules: what's at stake, not how it works (the "first shot"
and the timers are for the player to find).

**Getting about.** The picker's rows show each town's points (below) and mark the
ones won "quiet now"; under them, "Leave the territory" quits. Esc goes back a step:
the title to the picker, the guns to the picker, the picker to "Leave the territory"
(Enter on it leaves, so Esc alone never quits). In a browser there's no leaving to
offer (quitting would only stop the page; closing the tab does it), so neither the
picker nor the menu has the row, and Esc on the picker stays where it is
(`Game.in_browser()`, the `web` meta in tests). **What's kept between sittings**
(`Front._recall`, once a sitting, and `_remember`): his guns and kit as he rode in last,
the towns won "quiet now", and the town he rode to last, which the game opens on, all
in `user://settings.json` beside the full-screen setting (a browser's IndexedDB), so
a reload of the page or a new start of the game picks up where he left off. A gun
that can't be his (a trophy, two in a slot) or kit nobody sells is passed over.
"Forget what he did" takes the "quiet now" marks with it, since they mark the same
wins. A `--level` on the command line still wins over the kept town.
`tests/test_remember.gd`. In town Esc brings up a menu with the town paused under it
(`get_tree().paused`; the HUD layer runs on to draw it and hand it the keys, and the
wind blows on): back to it, start this town over (at the guns), another town (the
picker), leave (not in a browser). A win offers the next town in the picker's order: Enter rides on to
it, at the guns ("ride on to ..." in the menu too); after the last, Enter goes to
the picker. A loss: Enter goes straight back to the same town's guns, to try it
another way. The levels can still be played in any order. `tests/test_menu.gd`. A
map can do without streets (the posse rides between guard posts), townsfolk, a
reserve, a boot hill (no burials) or holdouts (no falling back), and can name its own
baked ground; the hidden "Test yard" proves it. `tests/test_levels.gd` checks the
posts, the deal and its determinism, the scaling and the picker; `tests/test_yard.gd`
plays the bare map to a win.

**Waves.** A level can bring more of the gang in at set times
(`"waves": [{"at": seconds, "groups": [{"from": road, "count": n}]}]`, or a group's
`"kinds"` by name), whether or not the stranger has dealt with the last lot: that's
his problem. Each map names its **entries**, where the roads and trails cross its
edge (San Miguel: the east and west roads, the north, north-east and south trails),
and its **centre**. The men come in on foot, one road after another a man at a time.
They walk in close behind one another, a man every half second off each road. Under
the bandit count a countdown runs to the next wave; 15 s before it, a banner
names the roads ("Men coming in by the east road and the north trail!") and an arrow
marks each (at the road, or at the edge of the screen pointing to it) until the last
of them is in. Arrivals make for the middle of town and spread out about it, wary,
unless there's shooting going on they can hear (within the last 8 s, not too far
from where they come in): then they go straight to it. Those passing as townsfolk
and El Jefe never come marching in; otherwise each is one of the sort already in
town. The town isn't won till the last wave is in and down. The director
(`scripts/director.gd`) runs it apart from the game. Every sort of man who may walk in
later (and the den's squad) has his body's pictures loaded with the town
(`game.warm_type`): left to the first of them arriving, a body's atlas cost a frame of
0.1-0.3 s in the middle of the fight. "San Miguel (waves)" in the
picker is for trying it: 20 bandits, then 7 or 8 more every 90 s, from two
roads at a time. `tests/test_waves.gd` runs a quick version in the test yard.

**The hanging** (San Miguel: a level's `"hanging"`, run by `scripts/hanging.gd`).
The gang has an innocent man up on the plaza's gallows (`captive`: bareheaded,
they've had his hat; crossed bandoliers, so he could be one of the revolution's or a
friend of the stranger's; his hands tied behind his back; noosed, on the trap) and
they drop him at noon: 300 s in, counted down under the bandit count
("HANGING AT NOON 4:12"; a banner says so as he rides in). The hangman (his own
type and body, `hangman`: a black hood over his head with holes for the eyes, a dark
shirt, a Colt; one more of the gang, 26) keeps to the foot of the gallows steps till it's
done: no running to the fight, no ducking from it (a fright that would send him to
cover leaves him where he is), nobody sends him to rescue a man or scout. Nine
seconds without a sight of the stranger and he's out of the fight again, back to
watching, warier (else the town would never go quiet: the mayor would keep his head
down for good). And when the hanging's over, one way or another, he's still the
gallows' man: he fights the stranger while he can see him but never from more than
140 px off his post (`Enemy.LEASH`), backing up to it if he has to; lose the
stranger three seconds, or be sent anywhere (a search, a scout), and he
walks back to his place by the steps. The gang falls back to a holdout without him,
the posse goes without him, and he's never
the one sent running to the saloon for the reserve. The alarm doesn't hurry it; only the stranger in the hangman's own sights
does, and then he goes for the lever ("¡Ahora!"): two seconds, and a shot in them
stops it. With the hangman dead nobody drops him, not even at noon, and a banner
says so ("The hangman's dead! Nobody left to drop him."), in case the stranger
didn't see which man fell (the bandido guarding the steps stands beside him). Once the trap
goes (the bell, a hole in the platform, his legs kicking down through it, straining
at the rope round his wrists) he has
seven seconds: a round through the rope (5 px across, from anyone's gun: heights
don't count, so a round lined up on the rope, or on the man before the drop, flies
on over the platform's edge where any other stops) parts it and he's down. The stranger's rounds that find the man himself (on the
trap, before the drop) count as the rope too, and he's loose: the stranger would
never aim at him. A bandit's stray round is another matter. Both are
drawn well up off the trap they stand over, so the cursor on either (or anywhere on
the rope up to the beam) aims at the trap itself, the way it aims at a bandit's
middle when it's on him (`Player.aim_ground`); without that, aiming at the drawn
rope sent every round 13 to 27 px wide of it, into the platform. The
round that parts it is spent. Or the knife: hold E at the platform's edge (within
50 px of the trap) for a second and he's loose, before the drop or after. Loose, he
runs down the steps for the nearest building and stays in it. He can be hit as he
goes (or on the trap: a stray lined up on him), though nobody aims at him. Too late,
and he hangs there, his head fallen forward, turning a little on the rope. The end card: "the condemned man:
saved", "hanged, you failed him" or "shot dead, you failed him" (alive on the trap
with the gang all dead, or the hangman, counts as saved; "still on the gallows" if
the stranger's the one dead first, the hangman still waiting by the steps). The captive's "bound" pose set
(in `tools/chars.py`: hands behind his back, rope at the wrists; "struggle" for
the kicking, "hang" for after) is his upper body; his legs are the walk cycle for
the kicking. He's lowered through the trap and clipped at the platform (the palette
shader's `clip_y`; `Actor.lift` raises a body off its ground point). Cut loose, he
has his hands back (the "unarmed" set). The bound set is meant to serve a prisoner
tied to a post elsewhere too. `tests/test_hanging.gd` plays the rope shot aimed where it's drawn (from the
west, north and south), the kicking out, the hangman spotting him early, the hangman
stopped and the knife, a bandit's stray round, the stranger's round at the man (the
rope, as far as he's concerned), the hangman pinned under fire and calming
down after, the hangman kept to the gallows once it's over (`tether`), and kept there
when the gang falls back, before the hanging and after (`fallback`); every other test on the default town sets `no_hanging`.

**The prisoner** (Cruz Verde: a level's `"captive"`, run by `scripts/captive.gd`).
One of the stranger's own (the same `captive` body as San Miguel's condemned man,
hands tied behind him) is tied to a rough post by the well (`pole`, a prop that
stops nothing), a man of the garrison standing over him: the one placed nearest the
level's `"guard"` spot, the plaza's north-south patrol, taken off his rounds for it
(so the five outside are still five). Nothing happens while all is quiet; seeing
the stranger isn't enough to tell them what they're up against. The first shot,
whoever fires it, and the guard puts his gun to the man's head and counts ten
("¡Alto o lo mato!" and the like, every couple of seconds; "THE GUARD: ¡ALTO O LO
MATO! 7" under the wave countdown): he doesn't stir from the pole and doesn't turn
his gun on anyone else while he counts. Dead or down in time, and the man lives
("His guard's down! Cut him loose!"); at ten he shoots him. With two seconds
left the man starts his last words, a line from the song ("Hay que ganar muriendo,
pistoleros"), coming out a few letters at a time, and the shot cuts them off where it
finds him: "Hay que ganar murien—" stays over him a moment as he falls
(`Civilian.last_words`, the one bubble the HUD keeps over a dead man). Drop the man
counting mid-line and he gets to the end of it. Then El General: the
moment he's out of his house, if the man's still tied, he goes straight to the
pole, whatever's flying, and counts it out himself (he's desperate, half his men
outside the walls). Kill the guard with the knife before any shot and there's no
count at all, till the general comes out. The stranger's rounds go past the man
(he'd never aim at him); anyone else's don't. Dynamite going off round him
doesn't trouble him (an old guerrilla, as used to the revolution's battles as the
stranger is): only a blast right on him (12 px, `Captive.BLAST_ON`) kills him, kegs
and crates as well as sticks. And the waves make for
the middle of the fort, so a man still tied when the first one walks in (a minute
after the first shot) is in the crossfire. The level opens with word of him ("Cut
your compañero loose by the well: hold E!"). Hold E beside him (within 40 px,
feet to feet) a second and he's loose (an "E" over his head, faint from a few
strides off, bright once he's in reach, as over the man on the gallows): he runs for the chapel door and stays in. Killed: "They've killed him! Make
the whole fort pay for it." The guard is posted like the hangman (`Enemy.posted`):
tethered to the pole all level, never the posse's, a runner or a rescuer. The end
card: "the prisoner: saved" or "shot dead, you failed him". `tests/test_captive.gd`
plays the quiet, the count to the end, the guard stopped and El General's count, the
knife, the rounds, the blasts, and the guard kept to the pole when the garrison falls back; every other Cruz Verde test sets `no_captive`.
A level can keep its man otherwise (Puente de Plata's strike leader): `"starts":
"turnout"` (the count from the party turning out or the bridge down, not the first
shot), `"refuge"` and `"via"` (where he goes once he's loose, and by which way), and
its own words (`"told"`, `"told_at"`, `"mark"`, `"where"`, `"threat"`, `"lines"`,
`"dead"`, `"guard_down"`, `"hint"`), and a deadline (`"dawn"`: `"at"`, how far
through the night's dawn they shoot him whatever's happened, and its own `"told"`,
`"where"`, `"threat"`, `"lines"`).

**Cruz Verde** (the second level: the ending of *The Wild Bunch*, and Sollima's and
Corbucci's revolutionary westerns). A garrison's walled town: thick crenellated adobe
walls (x 16..49, y 14..47) with a squat bastion at each corner, a gate wide open
midway along every side and the south and east walls breached, heaps of rubble in
the gaps; too tall to see over, so the gates and breaches are the ways in. Inside, a
whitewashed chapel with its bell wall, the general's two-storey house with its
balcony, the barracks (CUARTEL) with a portal along the front, a cantina, two adobes;
a plaza with a well, the tricolour on its pole, an old bronze cannon, sandbags
inside each gate, wagons, ammunition crates and powder barrels. The plaza's been made
ready for a push through the gates: cantina tables thrown over on their sides round
the well, each top turned to the gate it watches (`upturned_n/s/e/w`: only the top
stops a round, the legs behind it don't). Sandbags and barrels are piled against the
chapel in the north corner, and the fort's stores (`crate_stack`: two crates, a third
on top, a sack) are stacked wherever there was room, so there's little open ground
between the buildings. Both are breakable wood like the crates. And the fort's
powder (`KEG_SPOTS` in `tools/make_cruz_verde.py`): a **powder keg** by each gate and
the east breach, each beside a plain barrel, for the band coming through; three
**crates of dynamite** in among the stores. See "Powder kegs and dynamite crates"
below. Outside, a village of
jacales with chickens and, to the west, a great cemetery after Sad Hill: rings of
crosses, mounds and headstones (low cover) round a circle of stones, and rows of
graves below the west road. It's an **ambush**: the stranger starts outside the
west gate, flat against the wall beside it. The garrison is fifteen, but there was
a party last night after their last victory: only five revolucionarios on the
grounds (a tirador at the north gate, the rest on their rounds or at the breach),
the other ten indoors sleeping it off with the saloon girls (the map's `sleepers`,
each at the door he'll come out of, with "after": seconds). Nobody comes out till the
first shot, whoever fires it; then two who were ready dash out (with whatever
pistol they had on them: their long guns are in the rack, so only El General, whose
coach gun goes where he goes, comes out with more) in about two
seconds, three more at twelve, three at twenty and the last two (El General among
them) at thirty, spread out so that a small place doesn't overrun him all at once: four saloon girls, a soldadera, a drunk and revolucionarios, all making for
the fight. Kill the five outside without a shot and the quiet is noticed in the end:
out they come, wary, to look. The title counts all fifteen; the bandit count only
those he can see. The waves count from that first shot (`"waves_from": "first_shot"`),
so none walks past him while he's still creeping about. Seven waves, 62 men (77 of
the gang in all with the garrison), the seventh only for a man still whole: the
first a minute after that shot (time enough to clear the fort), then every half
minute a band of six to eight comes down one or two of the five roads (west, east,
north, south, and through the cemetery), close together (a man every half second),
so a gun at the gate can't pick off a whole band before the rest are in among the
walls. From the fourth the breaks grow (40 s, then 45 s): the end is where he has to
get down and bind a wound (ten seconds on his knees), and where the men stacked up
on him while he did. After the fifth (205 s in) there's a lull of 85 s, and word of
it ("The enemy is rallying their troops outside the fort!", 20 s after the fifth:
`"rally"` on the wave): time to bandage and scavenge. Then the scrapings, badly armed
(a wave's `"arms"`, the "rabble" set in levels.json: mostly single-shot horse pistols,
some a brace of them, a few Navies) and straggling in, not marching (`"every"`: 2.5 s
between men off a road, not the band's half second), so a man can hold a door
against them: twelve, and a coronel at their head with his own Colt. The seventh,
twelve more 45 s later, is only for a stranger who's having it too easy
(`"if_unhurt"`: when the sixth walks in, it's coming only if he's whole, no wound, no
bleeding, no limp; else the sixth was the last, and the count of bands under the
countdown only ever counted it while he was whole). The user's call (2026-12-05),
after a playtester found it very hard: the fight should ease off where a man needs a
breather, not pile on. The time between does it: the last two still come at full
strength. A win is still meant to be a survival with the dead stacked
everywhere. He rides in with a stick of dynamite here (the level's
`"dynamite"`), for the choke points at the gates; he can carry no more than one. No more than 40 of the gang are about at once
(the frame time: past that the rest wait out on the road for room). There's no posse
here at all (`"posse": false` in the map): it's a fort, not a town to get lost in,
and the last of them just hold it. The waves have their own mix (`"wave_kinds"` in the map, by weight): mostly
revolucionarios, many of them soldaderas, a few tiradores and sargentos. Cruz Verde's padre is brave (`"brave"` in his placement): he goes to the dead
with the shooting still going on. Saloon girls (and one with a
derringer), peons, women and the padre about the place; no undertaker, gunsmith or
mayor. It falls back to the chapel, the general's house, the barracks or the cantina.
For now the garrison are the usual bandit types; the revolutionaries' own look and
their general come next. `tests/test_cruz_verde.gd` checks the map (nobody sees the
start, the ways through every gate and breach, a way in from every road), the ambush
(nothing stirs while he waits; the first shot brings them out, ready and sleepy, and
starts the waves) and has the autopilot hold out a few minutes against the waves;
`tests/test_ambush.gd` does it with the knife, and the quiet brings them out.

**Paso Esperanza** (the third level: a freight the revolution has
stopped out in the scrub, after *A Bullet for the General* and *Compañeros*; its
name after Esperanza, the town the train's bound for in Corbucci's *Navajo Joe*).
When he rides in there's no army yet, only the revolution carrying off the train's arms
(`tools/make_train.py`, `data/train.json`). The line runs down the middle (x 30,
top right to bottom left on screen: the ground bake draws its dark cinder ballast,
ties and rails from the map's `"rails"`), torn up south of the engine, where she
went over: a 4-4-0 on her side west of the line, wheels in the air towards the
fight, the tender dragged off the rails and leaning behind her. North of them the
cars: a boxcar, the guards' car (burnt out round them to the floor and ribs, still
smoking: low cover, seen over), another boxcar, a flatcar of cases under a canvas.
The boxcars' doors are run open both sides, rifles stacked inside, a doorstep on
each side for whoever carries them out; the gaps at the couplings are ways through.

There's been a fight all round it. Along the cars' east side, where the guards held
out: their wagon over on its side (`wagon_over`, breakable), mess tables thrown
down, sacks (`sacks`), barrels and crates shot through. Off the front of the train,
south of the engine: cases and barrels thrown when she went over, twisted rails and
loose ties, the section gang's handcar knocked off the line (`handcar`).

The revolution's side is the west: cases piled by the doors, and a heap of them
already out by the engine's cab (where the stranger will see them carried off),
the wagon trail they came in on, three carretas waiting along the west and north
edges, mules in harness facing out. The army's side is the east and south. A road
comes in from the east edge straight at the breastwork's flank, with the
revolution's ambush positions along it (sandbags where they lay waiting for the
train), rocks big and small (`rock_c` is the big one), a wagon over, cases: cover
every few tiles, for an army to come down it from one to the next. The south is the
same, thinner. Beyond, open scrub, rocks, cactus and agave.

The stranger holds a breastwork in the angle between the engine and the line
south: railroad ties stacked crib-fashion, sandbags and cases of rifles, a front
facing south and a flank facing east, the corner where they meet kept for the
Colt-Browning (the map's `"mg"`, empty for now), open at the back to the north. The
front runs on west, under the engine's nose and across the torn-up line, to a pocket
on the revolution's side looking up the west of the train at the cargo, for those
who get past the train after it; and a post of crates and sandbags by the tender
looks north up the cars' east side. Three sticks of dynamite lie about it (the
map's `"pickups"`: one on him at a time, as ever), one in the west pocket, and two
more on the far side for the fall-back: by the bags along the engine and in the lee
of the second boxcar, with a bandage at the tender corner. The
telegraph runs down the west side, cut either side of the pole they felled. Once the
gun's done, there's somewhere to fall back to: the corner where the tender meets the
engine's cab on the train's far side, bags to its north and west (the way the
flankers come), the cars at his back and the engine on his flank; from the gun it's
along the back of the front, under the engine's nose and up her far flank, the
engine between him and the army all the way. Halfway there, along the engine's far
flank by the cut telegraph pole, there's a smaller place to stop and shoot from: a
run of bags facing west and sacks off its north end, for the men coming round the
train either way, down the cars or round her nose. Past that, the ground out to
the wagons is open but not bare: two loose lines of rocks and dropped loads across
it (a big boulder about halfway, with a bandage behind it, then smaller things
near the wagons), so a man falling back to the last wagon can stop and turn on the
ones coming round after him. The
train's dead lie where they fell (the map's `"dead"`, `scripts/corpse.gd`: a body
template and palette, drawn from the last frame of a death, a pool under it;
scenery, nothing to hit, haul or bury), twenty of them, so it reads as a battlefield:
the engineer and his fireman by the cab; the federal escort (soldados, levas, a cabo,
their teniente) along the cars where they made their stand and a few run out east
into the scrub; and the revolution's own at their ambush positions on the east road.
The soldiers wear their type's colours from `data/enemies.json` (`_body` in
`tools/make_train.py`), so the dead and the army coming over them are one army. Smoke from the burnt car and steam from the boiler go
up all level (`"smoke"`, `scripts/smoulder.gd`, its own dice). With no gang on the
map, nothing ends it but the cargo (below). `tests/test_train.gd` checks the pieces,
the dead, the sticks, the smoke, the ways round (to the west pocket, the tender post
and down the east road too) and that the empty count doesn't end it.

**The cargo** (a level's `"cargo"`: `loads` and `spare`; the map's `"cargo"`: the
piles and the wagons; run by `scripts/cargo.gd`). Five of the revolution's carriers (and a sixth for the machine guns, below)
(Civilian, `"role": "carrier"`, unarmed, in the revolucionarios' and soldaderas'
clothes) take the train's arms to the wagons a load at a trip: three on cases
(`"load": "case"`: a case held across the chest, a little slower), two on loose
rifles (`"rifles"`: an armful, as the gunsmith gathers guns in San Miguel). Each
goes to the nearest pile of his kind that isn't everybody's (stacked cases by the
doors and the cab, the boxcars' own west doors, rifles heaped where cases broke
and the guards' own by their car), bends to it, and takes a load to whichever wagon
is loading: far one first, the last by the wagon trail. A case and an armful count
the same, one load; 40 in all, the wagons holding 13, 13 and 14. An emptied pile is
gone from the map. A full wagon drives off west under its own dust (slid, the mules
unmoving: it's at the edge), out of everyone's way at once. The count is under the
bandit count ("LOADED 12 / 40  CARRIERS 5").

There's a fight on the other side of the train the whole time, so only a round
within 90 px of a carrier (or a man dropping that close) sends him to cover: the
nearest boxcar door, load and all; four seconds without another and he's back at
it. Shot down with a load, he drops it where he falls, a pile of one for the next
man. Two replacements (`spare`) come up from the wagons, eight seconds after a man
falls; with them gone too and every carrier dead, it's lost: "NOBODY LEFT TO CARRY
THEM". Their comandante (`"role": "leader"`, a coronel's body in a field coat)
stands by the heap at the cab waving them on and takes cover for nobody; shoot
him and they carry on just the same. His first call, five seconds in, is his own
("¡Estudiantes, rebeldes, bandoleros!", his `"call"` shout, out of Morricone's
"Vamos a matar, compañeros" for Corbucci's *Compañeros*), and it's among his urging
after ("¡Ándale, muchachos!" and the rest). The stranger has his say first, two and
a half seconds in: "Pintamos de rojo sol y cielo", from the same song (a level's
`"line"`, said in a speech bubble over his head: `Player.say`, the same bubble the
bandits and townsfolk have; he's not a talker, and says nothing else yet). At Cruz
Verde his line, outside the west gate before the ambush, is the song's title: "Vamos a
matar, compañeros".

With every load in, the carriers climb onto the last wagon, the comandante calls
"¡Vámonos, muchachos!", and an arrow marks the wagon for the stranger. He gets to
it and he's on (out of sight) and away, and the level's won; the end card counts
the loads away and the carriers lost. Killing every one of the gang doesn't win it
here. With nobody shooting, the 40 loads take about two and a half minutes.
`tests/test_cargo.gd` plays the trips, the comandante shot, a fright close by and
none further off, a load dropped and a replacement, a wagon leaving, the run to
the wagon, and the loss.

**The army** (see "The federal army" under Bandit types). The count names them
("FEDERALES 9": the map's `"foe_count"`, and `"foes"` for the banners). A first
company comes 25 s in, by the clock; after that each comes with the loading (a
wave's `"loads"`: at 6, 12, 18, 24, 30 and 35 loads in, and a last push at 37, so
that he meets it from the train and not on the open ground running for the wagon), word of it two loads before: the quicker the arms
go, the sooner the army's on them. They come by the east road, the north-east, the
east scrub (the east edge, south of the road), the south-east (the map's corner,
straight at the gun on the diagonal, past a few low things far out), the south and up
the line, most companies split three ways at once, so the same men come spread
wider, mostly levas and soldados (the map's
`"wave_kinds"`), a teniente and the colours with some companies by name, and the
capitán with the second-to-last. About 130 in all (the first try, 90, was too few to
push), no more than 40 about at once: the rest come on down the road as there's room. They come for the train, not
for the stranger (see "The federal army": the assault).

**The Colt-Browning** (the map's `"mg"`, `scripts/mgun.gd`). An M1895, the "potato
digger", on a low tripod in the corner of the breastwork, facing the army's way: a
nest of its own sandbags tight round it, two layers deep to the south and east and
one to the west, open only to the north, the way in (`nest_x`, `nest_y`: breakable
but heavy, 120 a piece, so forty rifle rounds; at first they were 30, and a company
had them gone in seconds). The front's timbers are cleared out of its way, and
nothing of the ambush's is left in close to the south of it (a breastwork of
sandbags six tiles out took the gun's rounds meant for the men coming up from
there; the big boulder on the east road, seven tiles out, hid a wedge of the road
from it, and is further down the road now; the crates out there it just shoots
through). The army's spots are all in front of it now (they used to include the
tender's, behind it, and from there they shot him in the back). The stranger gets on it with E
from his place behind it ("[E] the Colt-Browning", and how many in the belt), and
off again with E or a step any way; on it he can't move, and the gun goes where
the cursor is as far as it can: half a circle each way of straight out (the map's
south-east), swinging no faster than 1.8 rad/s. Fire held: seven or eight rounds a
second from the one belt of 250 (a strip of brass in the gun panel, running out),
damage 3, each through a man and on into the next two, 760 px. Its spread is its own (1.4°, off the tripod): a belt through it puts none of the bloom that rapid fire from his own guns does on his hands, so off it his Winchester and Colt shoot as true as ever. Its rounds go over
low cover within 64 px of him (a man's go over 26), which takes in the whole nest
and nothing else of ours: the breastwork was laid out round that, and checked by
tracing its arc. Then it's silent ("The belt's spent"), and the federales can't
use it either. He's off it if he goes down. A stick of dynamite landing in reach of
him on the gun (a rural's, for the nest's the place he keeps killing from) brings a
shout ("¡Dinamita! Off the gun, compañero!"): bolted to it, he'd never see it for
the smoke, and it's that or the blast. Firing it makes the breastwork a place
the army has seen him firing from, and a rural with a stick knows what to do with
that. Its own dice (`MGun.rng`).

The carriers also take three loose machine guns off the train (`mgun_pile` by the
second boxcar, the tripods left behind): a sixth carrier (`cargador_mg`, `"load":
"mg"`, `"then": "case"`), the gun up on his right shoulder and its belt over his
left, takes them first, each worth three loads (`Cargo.WORTH`), and then goes on to
the cases. Shot with one, he drops it for the next man. `tests/test_mgun.gd` plays
the gun (getting on and off, the arc and the traverse, the rate, over the nest and
through a file of men, the belt spent) and the machine guns carried off.

**The mined ground** (the map's `"mines"` and `"plunger"`, `scripts/minefield.gd`).
The revolution had time, and TNT: fifteen charges dug in a few paces out round the
breastwork, along the front and round the west pocket and up the east flank, just
outside the army's assault spots (where they're thickest once they're close), each a
stick's worth (80 px, nobody lives within 32), on two runs of wire out from the gun's
corner back to a blasting machine behind the bags. It's the last resort, for when
the belt's out and he can't move under their fire: the plunger is a few steps back
and west of the gun (about 56 px), a dash from it. E by it ("[E] the plunger") and
the handle goes down, and three tenths of a second later the first charge on each
run goes up, then the next along every 0.16 s, the whole lot in under two seconds.
Each is `game.blast` (his kills, scorch, noise), but a mine's spares the breastwork
it was laid round (the map marks those pieces `"ours"`); the army's cover out there
it blows apart like any stick. None is within 92 px of the gun or the plunger
(`make_train.py` asserts it), so the stranger working it and the gun come through
untouched. They're dug in properly: they aren't props, so no stray round sets one
off, and neither does a stick of the army's. Each shows as a faint patch of turned
sand, the wire to it half buried in dashes, both gone when it goes up. Once: the
handle stays down. With the last one gone, every man of the army on the map (not
only those he can see: a blast like that, they think the whole train's going up)
falls back the way he came, running, for 9 to 11 s (a `"flee"` with no news to
bear), the nearest few shouting it ("¡El tren! ¡Va a volar!", "¡Minas!"); three
levas in ten keep running and desert. At the end of the run each man gets down
behind the nearest cover for 3 to 5 s more (`Enemy.regrouping`: a `"hide"` on the
mines' dice), a good fifteen seconds' grace in all, time to get off the front and
round to the far side. Then they come on again; the gun's fright can't take them for
a while after. Companies still on the road haven't seen it. Its
own dice (`Minefield.rng`). `tests/test_mines.gd` checks the layout and the reach,
the prompt, a stick on a charge, the ripple's order, the men on it killed, the
stranger, gun and breastwork untouched, the army's cover not, the rout reaching men
off his screen, their getting down after it and coming on again (not before the
run and the wait are out), and that it's spent.

**Silencio** (the fourth level: an homage to Corbucci's *The Great
Silence*, an original place in its spirit). A mountain town snowed in for the
winter, the pass shut on everyone in it. Bounty hunters came up for the outlaws'
heads, and the snow caught both: they keep an uneasy truce till the thaw, the
hunters at the east end of the one main street (the jail, the hotel, the bank, their
horses in the stable), the outlaws at the west end (the cabins, the feed barn, and
the old livery that's their hideout, with their stolen gold in a strongbox), and
between them the saloon, the store and the church are nobody's. A frozen pond lies at
the north-west edge, behind the outlaws' end, fishing holes cut in it and boats
turned over on its shore. The stranger leaves his horse among the pines at the foot
of the south trail and comes up on foot. He can win either way: kill the lot, or
take the strongbox (two hands: slow, no gun; drop it to fight) back down to his
horse. Planned, with the user: 1 the place → 2 the two gangs
(their own bodies and types, the hunters' Buntline; each on its own turf, their
alarms their own) → 3 the strongbox and the way out → 4 footprints in the snow that
the gang follows like blood, and falling snow that shortens everyone's sight, in
squalls → 5 the
truce, and the stranger breaking it (framing one side, a street war) → 6 townsfolk,
dressing, a line, tuning (built so far: phases 1-5, and of 6 the townsfolk, the
line and the horse).
Why the truce: the pass is snowed shut, and nobody gets out till the thaw. The
stranger's line, a moment in, is no line at all: "..." over his head (the level's
`"line"`), as silent as the man in the film.
Twelve hunters hold the east end: the boss at the jail door, the Buntline man out
in the street at the line, sharpshooters on the porches looking down main street,
manhunters walking their streets, the old timer watching the valley road. Sixteen
outlaws hold the west: the chief at the hideout's door with his two mountain men,
trappers about the cabins and the streets (one out on the ice), a woodsman over the
pond, the old timer by the cabins. Seven townsfolk are left in town, shut in for the
winter between the two gangs (see Townsfolk: "shy"): a storekeeper on his porch,
men at the back doors of the assay office and the gunsmith's and at a cabin in the
hunters' end, women at the church door and at two cabins down the south street.
A hunter and a French trapper sit on the
saloon's porch across from one another: nobody's ground. The HUD counts each gang
(the map's `"gangs"`), and the old timer, who'd fit either side, comes in winter
colours with no Spanish (the map entry's own `"gang"`, `"tongue"`, `"palettes"`).

Each gang has its own alarm (`game.gang_alarm.gangs`, by a type's `"gang"`): gunfire, a man
down, a lost scout or news build it for the gang it happens to (the nearest, or the
dead man's), while the other only gets uneasy over it (`OTHER_END`, under what sends
men out): on edge, watching its own ground, never coming to help. Each counts its
own fallen and falls back to its own holdout (the hideout, the jail; the church is
either's), news and calls for help and rescues stay within a gang, and a leader's
death breaks only his own: the other gang's only glad of it. Everywhere else
there's the one gang, unnamed, and nothing changes. No tumbleweed blows through
the snow.

**The strongbox** (the map's `"strongbox"` and `"horse"`, `scripts/strongbox.gd`). The
outlaws' stolen gold sits in an iron-bound strongbox in the open doorway of the
livery that's their hideout, the chief beside it; the stranger's horse is tied to a
post at the foot of the south trail, where he starts. E by the box: a second bent
to it, then it's in both arms, his gun put away. He carries it slower than he walks
(0.65) and quicker than he drags a man (0.4); crouched, slower again (0.4) and
quiet. E sets it down at his feet; reaching for a gun (or the knife, a bandage, a
stick) lets it drop where he stands. Shot down into the dirt, it falls from his
arms. Get it to the horse and he's away: "AWAY WITH THE GOLD", the level won, and
the end card says the gold's his (or, if they missed it and it's lying out, lost
in the snow). Killing them all still wins it the other way.

The outlaws miss it the first time one of them looks at the empty doorway (within
200 px, facing it, a clear line): "The gold! It's gone!" Their alarm goes up past
sending men out (the hunters only get uneasy, as ever), and the six nearest who
aren't in a fight (nor the chief) are sent to look, half round the hideout and half
towards where the stranger was last seen, on the box's own dice. A trapper (a type
that `"fetches"`) who sees it lying out, within 170 px, goes to it, takes it up
(the `strongbox` carrying set) and carries it home to the doorway, slowly, unless
he sees the stranger or a fight starts: then he drops it where he is. It can only be the hunters: missing it starts the street
war (see the truce, below). `tests/test_strongbox.gd`
plays the take, the pace, setting it down and dropping it, the outlaws missing it,
a trapper carrying it home, and the ride off.

The look: `tools/make_silencio.py` lays it out. The ground is baked white (the map's
`"snow"`): main street and the cross streets trodden grey, slush where it's churned
up, dead stalks through the drifts, and the pond's `"ice"` grey-blue, dusted, cracked,
banked at the rim, its `"ice_holes"` black. The town is San Miguel's timber
buildings and props, baked a second time under snow (`world.snowed`: white on every
face that looks up, drifts against the foot of every wall), and the map's `"skin":
"snow"` swaps each object's look for that one as the level loads, its wrecked
states too, so nothing in the game that goes by an object's name changes. Its own
things: log cabins with stone chimneys, pines (the trunk stops a man, the boughs
fade like a building's), stacked firewood, stumps, reeds through the ice.

The weather (the map's `"weather": "snow"`). It's snowing, out of a grey sky: no
sun. The grade over the screen (`shaders/post.gdshader`, warm desert light
everywhere else) goes cold, paler and flatter, and the snowy skins are baked under
cloud (the faces turned from the sky not so dark, those towards it not so bright,
their shadows faint). The flakes (`scripts/snowfall.gd`) are in the world, so they
pan with the town, wrapped round the view: three depths, the far ones fine, slow
and faint, the near ones bigger and quicker with a grey underside so they show
against the snow on the ground; all drifting east on the wind and swaying. Up to
2600 of them are too many to move one by one in a script every frame (it was most of
what Silencio cost over the other towns): each keeps only where it started, and a
shader (`shaders/snowfall.gdshader`, one MultiMesh drawn twice, the undersides then
the flakes) works out where it is now from how far the wind and the fall have carried
everything since, which `Snowfall` sums up as the squalls come and go.

Most of the time it falls steady; every minute or so a squall comes down off the
mountain (the snowstorm of *The Hateful Eight*): the first 40-70 s in, each building
over 8 s, blowing at its worst for 20-35 s, dying away over 8 s, then 45-80 s of
steady snow before the next, on game time and its own dice (`Snowfall.rng`). In a
squall the snow thickens and drives near flat, the white closes in from the edges
of the screen (the post shader's `fog`), the wind howls louder, and a toast says
one's coming. It's what everyone sees by: `game.sight`, 0.85 of a man's sight in
the steady snow and 0.55 in a squall's worst (every bandit's view range, so the
cones shrink too).

**The truce** (the map's `"turf"` and `"lines"`; `Truce.weigh_death`, `Truce.start_war`,
`Enemy._feuding`). The two gangs keep a truce till the thaw; break it and it's war.
What breaks it: the outlaws missing their gold (it can only be the hunters), or a
gang finding one of its own dead, or seeing him go down, with a reason to think the
others did it. He's lying on their ground (west of the west cross street is the
outlaws', east of the east one the hunters': drag a body over to frame them); or he
was shot with a gun only they carry, and not one the gang's seen the stranger with
(each gang remembers what it's seen him holding: fight with a dead man's gun to
frame his side); or nobody else is in town that they know of (they haven't seen the
stranger at all). Seen, and nothing pointing elsewhere, it's the stranger they
blame. Trigger happy: once is enough. And the misunderstanding: the other gang's men
seen on a gang's ground with their guns out (fighting, searching, going to look:
the hunters chasing the stranger into the outlaws' end, say), by a gang that hasn't
seen him itself. Who else could they be after? It's an attack (`game._trespass_tick`,
every half second; a man of theirs merely standing about there is no attack, and
once the gang has seen the stranger they know who it is). A banner says who blames whom and why ("Hunters on the outlaws' ground, guns out!
The outlaws take it for an attack!", "Shot
with an outlaw's gun!  The hunters blame the outlaws for murder!", "The gold's
gone!  The outlaws blame the hunters!"), and a toast that the truce is broken.

At war, a man not busy with the stranger shoots the nearest of the other gang he can
see (to his gun's range; further off, he closes in), slow and wild: three times his
spread at the stranger (`Enemy.FEUD_SPREAD`) and 2.4 times the wait between shots
(`FEUD_PACE`, on the war's own dice), heads down, blazing away from cover, so the
war drags on and the street stays full of guns; and never under 20 degrees of spread
whatever the gun (`FEUD_MIN`), so a rifle misses too. Their rounds hurt each other now; hit by one of them, he answers
that man, not the stranger, and one who sees a comrade shot down by them goes for
the killer, not out looking for the stranger over it, and nobody goes out to a
body or to rescue a man down in the street war: it's too hot out there. Every 12 s
each gang sends three men up, by turns, to its edge of nobody's ground on main
street and round the backs to a flank deep up the north and the south streets (the
map's `"lines"`; each gang starts on a flank of its own), so the fighting spreads
off main street and a flank that gets round can turn it. The war's gunfire draws
only those close by (120 px, `Enemy.WAR_EAR`); the rest stay where they are, wary,
and nobody goes out across the street after a man further off than his gun
carries. A gang that's lost a third falls back to its holdout (the hideout, the jail) and
digs in, shooting only at those who come near. The stranger is still everyone's
enemy, and only his own kills count for him.

**The camps** (the map's `"camps"`, `Director`). Each gang has a camp just off the
map: the outlaws' up behind the frozen pond, the hunters' down the valley at the far
south-east corner. A gang down to its last three (`Director.RUNNER_AT`, whoever or
whatever did it) sends the man nearest the camp running for it, the boss last of
all, everything else forgotten (a lit stick falls from his hand, the gold from his
arms, and a downed man he was going for waits for someone else). A banner says so ("One of the outlaws breaks for
the camp behind the lake!  Stop him, or 10 more are coming!"): the stranger, or the
other gang at war, can shoot him on the way, and then no help comes. Off the map,
he's there; 25 s later the men walk in by the same way: ten outlaws, five hunters
(fewer of them, better armed), of the gang's own sorts (no second boss). At war
they go up to the gang's lines, else after the stranger (or to look round the
middle of town), and the gang's no longer dug in. Each gang tries it once. The
level isn't won while a runner's running or men are coming. `tests/test_camps.gd` checks a
runner home and his gang's men in, a runner shot, and the pushes by turns.
`tests/test_war.gd` checks the truce holding, a
knifed man blamed on the other gang, the porch pair shooting it out, a gang digging
in, and each reason for blame on its own.

**The pond** (the map's `"ice"`, `scripts/pond.gd`, `game.pond`). The ice bears any
number of men, and a round only chips it, but dynamite breaks it: a blast on it opens
a hole (0.63 of the blast's reach across the ground, ragged, never quite to the
shore), and whoever's standing there goes under, the stranger like the rest of them: no
last stand, and the end screen says why. Out as far as the blast's ring the ice is
cracked. It groans under a man who steps on it, and 0.3 to 0.9 s later it goes, from
under him wherever on it he's got to (`Pond.GIVES`; the user: at a flat second the first man always
walked clear); one who's off the cracks by then is safe. It's never weight alone that breaks
it (the user's choice: the outlaws from the camp all come in over the pond, up to
seven or eight of them on it together, and would drown themselves). So that's the
ambush: 25 s after the runner's home they come out over the ice from its north-west
corner in a string, and a stick thrown just before finds them there.
He's seen to go (the user: at first the men just vanished): a column of water thrown
up, in to the waist with his arms up, thrashing, down to the neck, under, about two
seconds in all (`Pond.Sinking`: a likeness of him from the first frames of
`death_back`, let down past the waterline and clipped there, so nothing new is baked).
A drowned man leaves only his hat on the water, come up where he was: no body, no gun, no cartridges, and
what was lying there (guns, bodies, a lit stick, which goes out) goes down too. The
gold doesn't: it fetches up on the edge. The stranger's credited for the men his
blast put in the water, straight off or by its cracks, but a man lost to cracked ice
is nobody's murder: it doesn't break the truce. A hole stays for good, shut to feet but not to rounds. Any man
who sees the ice go (340 px, a clear line; 200 px for a patch going) keeps off the
pond after that (`Enemy.ice_shy`): his ways go round it, he takes his post on the bank, and
he stops at the shore for a man out on it. One who didn't see it comes across as
before, round the hole. How it breaks is on its own dice (`Pond.rng`). Tipping a
body into the hole is not in, for now (the user). `tests/test_pond.gd` checks the hole,
who keeps off, the cracks, the gold and a stick in the water, and the stranger going under.

**Footprints** (`scripts/footprints.gd`). Everyone walking the snow leaves boot
prints, a stride (8 px) apart, left and right: the stranger, both gangs. Not on the
trodden streets (one more set is nothing among the rest) and not on the ice. They
fill in as it snows, in half a minute of the steady snow, fading as they go (and
are a lead for half of that: a man tracking him has to keep up, or lose him). A
squall blows them over fast, the oldest first (the steady snow's had longer at
those): at its worst a fresh print's gone in about 10 s, and the older ones sooner (drawn five times a second, only those on screen). The
stranger's are a trail, as his blood is: each goes on `game.trails` (marked
"print", the same dictionary, filling there as it fills here), and a guard who sees
fresh ones follows them ("Tracks. Fresh ones."); half filled in, they're no lead.
The gangs' prints are only to look at. So the way through town is the streets (no
tracks, but in the open) or the snow (cover, and a trail behind him), and a squall
covers him twice over. `tests/test_snow.gd` checks his prints and where they don't
go, theirs, the filling, a guard on his tracks and one not on filled ones, and a
squall's sight, white-out and filling. `tests/test_silencio.gd` checks the snow
on everything, the pond at the edge, the gangs and their alarms, the ways from the
horse, and a quiet spell.

**In from the squall** (`Enemy._think_shelter`, `scripts/hearth.gd`; `tests/test_shelter.gd`).
As a squall comes down, each man at his post or on his rounds who's calm (not in a
war, not on the alarm, not passing as townsfolk) makes up his own mind, as soon as
he's free to (one busy at a fire or a smoke as it comes down thinks about it when he's
done, if it's still blowing): four times in ten he's had enough ("Too damn cold.") and goes in at the nearest door within ~360
px, any building with one (`game.houses`). Inside he's gone from the street: unseen,
seeing nothing, leaving no prints, out of reach of any round. He stays through the
squall and 20-60 s more by the stove, then goes back to his post or his rounds.
Shooting he can hear brings him out, but not at once: 5-10 s, by how cozy he'd got,
and then he goes to it, wary. Anything else that calls on him (a comrade's shout,
the posse, the war) has him out at once. So a squall can thin a post out, or empty
it, for a minute or more. A house with men in it has a fire lit: smoke goes up out of
a cabin's stone chimney (its top recorded when the cabin is baked: `chimney` in its
meta) and lamplight shows in the windows, not behind shut shutters, coming up as the
first man goes in and dying away a while after the last comes out. That's the tell:
smoke and light, and that post's empty. Their own dice (`Enemy.shelter_rng`).

**Campfires and woodcutters** (`scripts/campfire.gd`, Civilian `woodcutter`, Enemy
"warm"; `tests/test_fires.gd`). Four fires are laid in the snow by the busiest posts,
two at each gang's end (the map's `campfire` objects: a ring of stones round the ash
and charred logs, the snow melted back; the flames, the warm glow on the snow, sparks,
smoke and a crackle are the game's). Each burns down on its own, about three and a
half minutes from a full stack to cold, flames shrinking as it goes; they start at
different stages. Now and then (every 1-3 min) a man whose post is within ~150 px of a
fire that's going walks over and holds his hands out to it for 15-25 s, the gun slung
("warm" pose), his sight a short narrow wedge on the flames; two at a fire at most,
each at a side of it he can walk to, holding his place there; then back to his post. A woodcutter works each end (the winter townsman with an axe:
the "woodcut" set, chopping, an armful of split logs, bent to lay it on): 12-18 s
splitting logs at his chopping stump (the axe heard), then an armful out to whichever
of his end's fires is lowest (under 0.85) and that he can get to, laid on (half a
stack), and back. Each fire's starting stack is the map's (`fuel`). Between
them the fires mostly stay lit. The stranger's no business of his, walk right by and
he keeps at it; only shooting close by sends him in, and he's soon back. Stop him (he's
an innocent) and his end's fires die one by one: nobody warms at a dead fire, and its
post is a cold one, its men the quicker to go in out of a squall (0.65, against 0.4).
Their own dice (`Enemy.warm_rng`, `Civilian.wood_rng`).

**Breath** (`scripts/breath.gd`). Everyone in Silencio, the stranger and the gangs and
the townsfolk, puffs a little cloud at the mouth every few seconds, drifting off on
the wind, quicker and bigger after running. It's drawn as part of him, so a wall that
hides him hides it too. Only a look: it gives nobody away, and it's only drawn
while a puff's in the air and he's on screen (the chimney smoke and the campfires
likewise only redraw on screen: `game.view_rect`).

**Drifts** (`scripts/drifts.gd`; `tests/test_snowcover.gd`). A body left lying out in
the snow slowly goes under: patches of white settling on him (the lit parts first),
then all of him, a drift his own shape (the palette shader's `snow`). About four
minutes in the steady snow, six times as fast in the worst of a squall (40 s). Once
he's under he's as good as buried: nobody finds him (the undertaker's `buried`), and
the stranger can't haul him out. The blood under him fills in at the same pace (a
pool left where he was dragged from as well, and with it the empty-pool lead the
gang would follow), and the gun he dropped goes under with him, cartridges and all.
Hauling a body shakes the snow off it; let it lie again and it starts over. So in
Silencio a body dragged off the street and left through a squall is gone. On game
time; no dice.

**Puente de Plata** (the fifth town, between Silencio and the funeral, the last built;
level id `puente`; `tools/make_puente.py`, `data/puente.json`). A silver-mining company
celebrates breaking a strike, and the miners pay the stranger to blow the company's
bridge in the night, and maybe free the strike leader they've tied up at the party,
before the sun comes up and takes the dark away. The name is the old saying's, *a
enemigo que huye, puente de plata* (build a silver bridge for a fleeing enemy: let him
go easily); the stranger blows it instead. Its films, as situations rather than
characters: the bridge two sides want whole, blown to end it (*The Good, the Bad and
the Ugly*), a bridge blown with the pursuers on it (*Duck, You Sucker*), a trestle
dynamited at night (*Two Mules for Sister Sara*), the fight over a silver mine (*The
Mercenary*), the man with the money as the villain (*Once Upon a Time in the West*),
sneaking at night into a gang drunk on a victory to free a prisoner (*A Fistful of
Dollars*), walking into a drunken celebration (*The Wild Bunch*). Night is its own system (see "After dark", under Stealth); the company is
under Bandit types; its guests, waiters and band under Townsfolk. Its tests:
`test_river`, `test_company`, `test_party`, `test_waiters`, `test_band`,
`test_band_cover`, `test_torches`, `test_turnout`, `test_detective`, `test_graves`, `test_south_ford`, `test_crowd`,
`test_night_sight`, `test_fireworks`, `test_bridge`, `test_prisoner`, `test_dawn`.

- **What he's told.** The miners scraped their pay together for one man ("It isn't
  much, but it's all they have"); the job: blow the bridge with the company's powder,
  get back to the miners' camp, free the strike leader before first light. Who's who:
  the company men (out of their light they won't see him), Silverhand (he goes for the
  strike leader himself once the shooting starts), the strike leader, and the
  detective, who walks the dark without a lamp. The count at the top says COMPANY MEN.
  He's dressed as Van Cleef by night (see Look and feel). His line, a moment in (the
  level's `"line"`), is from the same Morricone song as Cruz Verde's and Paso
  Esperanza's, the part that fits a strike in the mines: "Hermanos somos, reyes y
  obreros".
- **His record** (for the funeral, see Record): the strike leader saved or shot (kept as
  `striker`, the captive's `"record"`, so Cruz Verde's captive keeps its own), and
  whether he left any company man alive (`company_wiped`, the level's `"wiped"`), a
  nail each. The padre: "At Puente de Plata he brought the strike leader out of their
  yard" or "he let them shoot the strike leader"; "not one company man lived. For a
  miner's wages" or "he blew their bridge and left the rest be".

- **The valley.** 84 tiles (80, grown four east and south so there's a dark way round
  behind the stable and the big house). A river runs down the map, north to south, and splits it:
  west the miners' bank, east the company's. The stranger comes in on the trail past
  the miners' camp in the south-west corner (tents in rows, their fire low), up through
  the scrub and the rocks on the west bank, where the miners dug in their plunger, to the toll at
  the west end of the bridge. The road crosses the river on the bridge; just upstream,
  beside it, is the ford. On the company's bank: the bridge-keeper's powder hut at the
  bridgehead, the ore wagons waiting on the road for sunrise, the mine head up the hill
  over the ford (the headframe, the stamp mill, the ore bin where a marksman covers the
  ford), and down the road Silverhand's big house with the forecourt before it, and
  across the road the yard, where the guards drink round the bonfire, card tables, and
  out past its lanterns on the bunkhouse side, in the dark, a pole; the bunkhouse behind it, the dark way back to the river, and past that, down to
  the south edge, the company's own little town: a street of the company store, the
  assayer's (ASSAY, SILVER hung out), the barber's baths and the company cantina, a fire
  in it and two of the company's men off duty at it with a bottle, talking, away from
  the party and its light; below the street the men's houses, cabins and jacales, wash
  on a line, woodpiles, and pines left standing among them all, the dark to go round in. In the hill behind the big house the mine's two mouths
  (`adit`, `adit_b`: timbered portals in broken rock), a track out of the first down
  toward the mill with an ore cart on it, and at the second a sober guard with a
  lantern, the hill's only light. The corners have
  their own: on the miners' bank the burying ground of the strike's dead, an old ore
  shed and its given-up diggings, pines on the hill, a well by the road; on the
  company's, the mill's spoil heaps and pines, the corral by the stable, the
  bunkhouse's water tower, rail ties stacked for the railroad to come, and the
  telegraph along the road.
- **The party's lights.** The yard is dressed for a fiesta: lines of lanterns strung
  round it on poles (`lanterns_x`/`lanterns_y`, three lanterns to a line, paper
  pennants between), the wake's long tables and benches, a goat on the spit, and the
  bonfire, a campfire made big (the map's `"size"`, 1.6: drawn bigger and lighting
  `CAMPFIRE * size`) and stacked to burn past dawn (`"fuel"` 5). Lamp posts
  (`lamp_post`) light the big house's forecourt. Every one of those lanterns is a
  building's lantern as far as the game's concerned (`world.LANTERNS`, baked as
  overlays): it lights the ground under it by night, and a round puts it out for good.
  So the party is a bright island and the rest of the valley dark, and the stranger can
  shoot the island smaller.
- **The river** (the map's `"river"`; `scripts/river.gd`, `game.river`). Its banks are
  `[y, west x, east x]` rows down the map; `"ford"` and `"bridge"` are rows of y, and
  `"shallows"` more rows of y that wade like the ford: Puente de Plata's south ford,
  below the company's row, from the miners' side to the company's town (no bridge,
  the bed up near the top). The
  deep water no man walks or wades: its cells are shut to paths and its banks stop a
  body (the post layer), but a look and a round go over it as over open ground. The
  bridge's deck is road. The ford is open, but knee-deep: anyone in it goes at 0.6 of
  his pace, and every step sloshes (`"wade"`), heard 90 px off where a dry step carries
  55, and 60 px crouched, so a crouch doesn't make the darkest way across a quiet one.
  The company's men and the townsfolk splash too, heard on their own dice
  (`River.rng`). A tumbleweed that rolls into the deep water is taken, and blows in
  again from the west edge. The ground bake paints it (`gen_assets.gen_ground`): dark
  water streaked with the current, a mud rim, the fords paler with stones showing, and
  the deck's planks across it, its piers' feet, a rail on the downstream side.
- **The company's men** (see Bandit types, "The company"; about thirty at night).
  The bridge is held sober, its men spread out so that each can be taken alone, with a
  dark corner to leave him in and nobody else looking (placed with intent): one walking
  the deck with a lantern, who stands a while at each end looking out (4-7 s, a
  placement's `"linger"`, where a man on a round stops 1-2.5 s; user, 2026-12-17;
  `tests/test_bridge_watch.gd`); on the miners' bank a man walking from the ford's west bank
  up into the rocks in the dark, the toll itself left empty; on the company's, one up and
  down before the powder hut's door with a lantern and one down the bank below the bridge in the
  dark, watching the rocks across the water. Up the miners' bank, a man with a torch
  stands at the corner of the old ore shed where the strikers met, on his own: the
  first light the stranger sees. Above him, at the miners' burying ground, a sober guard
  with a lantern keeps watch over the strike's dead (taken from the yard's drinkers, so
  the count's the same), and every minute or two (50-110 s, on his own dice,
  `Habits.visit_rng`) walks over to the man at the shed or the man by the ford, finds
  him at his post or on his round, and the two stand and talk 10-18 s ("talk" pose, a
  "..." over them, each half watching), then he walks back (a placement's `"visits"`:
  the posts, how often, how long). The man he goes to see dead: he walks right up to
  where he stood (and a man on his rounds, the round, from its near end), and a body
  lying there he finds, a local stir; none, and he looks about him with his lantern 3 s,
  asks after him ("Bill? Quit fooling.") and looks about the place, wary. So the shed
  and the ford can each be taken quietly, but a body left lying there is found within a
  visit or two: kill him first (he's alone with the dead, the pines and the dark behind
  him to the west), or haul the others off, or time it to his walking back. The
  detective, crossing, sees the shed from the toll too. `tests/test_graves.gd`. Far down
  the company's bank, a sober guard with a lantern stands square in the south ford's
  mouth, watching the water (taken from the yard's strikebreakers, the count the same):
  a man wading its far half he hears, and there's no getting out of it past him, so
  the way over there that's quiet is to come down the company's bank in the dark
  from the north ford and take him first. Once the bridge goes he walks up the bank to
  look at the wreck and keeps his watch there (a placement's `"wreck"`: where, and
  which way he looks; `Bridge._to_the_wreck`), and the south ford's open: the way home
  from the pole with the whole company out. `tests/test_south_ford.gd`. The marksman lies on the ore bin over the ford, a guard
  at the mine head's fire. Silverhand is out on the forecourt among his guests, a guard
  either side of his door and the rurales and their teniente with him. The yard is the
  party: the gunslinger by the bonfire, the guest of honour; gamblers at the card
  tables, drunkards, a saloon girl of the company's own among the hired ones, and the
  strikebreakers and the off-duty guards all drunk, bar the one by the pole, watching
  the prisoner to come. The foreman walks round the yard with his lantern and, every time, out round the
  back of the bunkhouse in the dark, the one place he's alone; the detective walks the
  dark with none, from the yard to the bridgehead and on down the bank below it. Silverhand's
  guests, glass in hand, mingle in knots on the forecourt and a few in the yard, and
  two waiters carry trays out from the big house to them and to the drinking men (see
  Townsfolk). A band of three plays a vals on stools by the bonfire, and the saloon
  girls take the drunk men out to dance before it (see Townsfolk, "A party's band and
  the dance"). The band's heard only near it; everywhere else it's the level's own
  score, which keeps out of the band's way (see Look and feel, the music). Trouble in
  the yard turns the party out, torches, a signal rocket from its stand at the yard's
  corner and all (see Stealth, "A party's alarm in two steps").
- **The job: the bridge** (the map's `"bridge"` and the river's `"fall"`;
  `scripts/bridge.gd`, `scripts/powder.gd`, `game.bridge`). The company's powder, a crate
  of its own dynamite, stands round the river side of the powder hut at its bridgehead, out of the
  porch lamp's light and the door guard's way (he walks up and down in front of the
  door). A lit lamp within reach goes out first with E, then E takes the crate
  (`Powder`, a `Strongbox` of its own: it's `game.strongbox` too). He takes it up as he
  would Silencio's gold (E, a second stooped to it), in both arms, slow, no gun, and
  lets it fall to draw (the hero's `powder` pose set: the strongbox's arms round a
  pine crate with a red band). In the ford by the middle pier, under the deck's north
  edge, E held three seconds (`Powder.SET_T`) wedges it against the stones and makes
  the miners' wire fast to it; let go early and it's still in his arms. The wire's on
  the ground to follow (dashes, a coil at the pier till it's set): out of the water,
  up the miners' bank and into the rocks south of the road, to the blasting machine
  they dug in there (the train's plunger sprite). E on it, and 0.4 s on the middle of
  the bridge goes up: a blast reaching 210 px (core 80: 3 damage to most of it, 1 at
  its edge, walls stopping it), fireballs along the span, a shake and a noise heard
  across the valley. And splinters: 72 of them (planks, spikes, bolts and the pier's
  stones) flung out all round from the span like a shotgun fired every way at once,
  240-440 px, each a pellet of 1 (a quarter of them 2) that hits whoever's in its path
  and stops at a wall or a wagon; about half of a ring of men 250 px out catch one. They
  pass the stranger by, but not the company: whoever set it off, they find its men as
  soon as anyone (`Bullet.any_side`; `Bridge._splinters`, `Bridge.rng`). Whoever's on the span between the outer
  piers (36.3 to 40.9) goes into the river with it, dead and gone downstream; its
  water is deep from then on (`River.fall`: shut to paths, a wall to a body off the
  stubs), the rail over it lifted, and the ground there swapped for a second bake of
  it without the span (`ground_puente_fallen`, a patch laid over the ground: the river
  where the planks were, splintered and charred ends on the outer piers, a heap of
  blackened stones for the middle one, planks gone downstream). The stubs burn 70 s,
  each lighting the night 95 px. The fords are the only ways over now: rounds that took a
  man over the deck stop at his side of it (one left a single post stands it), the detective's crossings end, and the
  party turns out at the bang (`Turnout.trouble`, "bridge"). He's done once he's back
  among the miners' tents (the map's `"camp"`, a rect of tiles): "THE BRIDGE IS DOWN".
  Wiping out the company doesn't end the level here; only the camp does. The powder
  lying anywhere is dynamite like the yard's crates: a round of his into it (a small body on
  the fragile layer, `bullet.gd`'s `"powder"`; the company's men know what's in it and
  their rounds go wide) or a blast close by and it burns three
  seconds and goes up. Set at the pier, that brings the bridge down as the plunger
  would; anywhere else the job goes up with it and the level's lost ("THE POWDER'S
  GONE UP"). In his arms, a round finds him first. The HUD points the way a step at a
  time (THE POWDER, THE MIDDLE PIER, THE PLUNGER, THE MINERS' CAMP) and says it in a
  line under the count; the level opens with word of where the powder is. `tests/test_bridge.gd`.
- **The strike leader** (the level's `"captive"`, Cruz Verde's prisoner kept another
  way: see The prisoner). Tied to the pole out past the yard's south lanterns, in the
  dark between them and the bunkhouse (it stood in the yard, among the party's men, and
  couldn't be got at quietly), the sober guard by it standing
  over him (he isn't one of the party's men to turn out). A shot alone starts no count
  (`"starts": "turnout"`): the party turning out does (the stranger's cover blown), or
  the bridge going down. Then 25 s ("ONE MORE STEP AND HE'S DEAD" under the count, the
  guard's own lines in English), as at Cruz Verde. And as El General does there,
  Silverhand comes for him once the guard's down (the captive's `"boss"`): down from his
  forecourt to the pole, the length of the yard, "The striker! Nobody takes him!", and
  he counts it out himself, 25 s, SILVERHAND under the count. Cut loose, he doesn't need taking anywhere:
  he's off on his own down the yard, past the barracks, and away off the bottom of the
  map (`"refuge"`, by the pines), gone for good, in danger till he's out of sight. He
  never goes near the river; the stranger's way home and his part there. (A town can
  give a man a set way, `"via"`, points to pass before his refuge.) Word of him comes nine seconds in. `tests/test_prisoner.gd` (and the shot
  crate losing the job).
  And they mean to shoot him at first light whatever happens (the captive's `"dawn"`;
  `Captive.first_light`, `tests/test_dawn.gd`): as the sky starts greying (the dawn
  at eight minutes) the stranger's told, "The sky's getting light. They'll shoot the
  strike leader at first light.", and the line under the count counts down to it
  (THEY SHOOT THE STRIKE LEADER AT FIRST LIGHT, 1:30). Halfway up the dawn (9:30), if
  nothing's set anyone counting yet, the guard starts his 25 s, FIRST LIGHT. HE'S A
  DEAD MAN under the count and his own lines for it ("First light, striker. Say your
  prayers."); with the guard down, Silverhand comes down to do it, as on the turn-out.
  That shot's the one they were all waiting for: nobody goes to see.
- **The dawn** (the night's `"dawn"`: [480, 180]): from eight minutes in the sky
  greys and goes pink over three, and the gang's eyes come back to them all the way
  through it (see "After dark", *The dawn*): nothing new arrives, no day shift, the
  light itself is what's hard. Once it's as good as day (about 10:25), each man with
  a lantern or a torch puts it out in his own time.

**A Good Man Never Dies** (the last level, after the five towns; level id
`funeral`, `tools/make_funeral.py`, `data/funeral.json`; `tests/test_funeral.gd`).
The stranger's own funeral. Everyone he crossed in the five towns has come to
see him buried, and the padre reads his life over the coffin. The sermon is his
record from those towns: a nail in the lid for every sin named, and a good enough man
breaks out on them. A bad one is buried (he lived by the gun, he died by the gun).

- **The burial ground.** A wide valley under a grey sky, in the rain (Sad Hill's
  great round cemetery, Django's mud). Eight rings of graves, crosses mostly,
  surround a circle of paving stones with his open grave at its heart, the coffin
  waiting beside it. Paths run in from the four sides. The crosses hide nobody, so
  the cover is in what stands round them. Among the graves are five stone crypts
  (`crypt`, `crypt_b`: walls, the only ones out there, their iron doors sealed:
  nobody, townsfolk or gang, goes in or out of one), five obelisks and dead
  trees (posts: a trunk or a needle to stand behind), and the headstones. Out past
  the last ring: the mission to the north (its chapel standing, the walls fallen to
  rubble), the undertaker's yard to the west (coffins stood ready, a hearse, a row
  of fresh graves dug), the way-station cantina to the east (its porch, horses at the
  hitches, troughs, a wagon), and rocks all up the valley sides. North of the rings
  the older graves go on in rows, round the mission and up to the dinner tables,
  with three more crypts and obelisks among them and the rocks left where they lay
  (`old_graves`). Along the valley road to the south, both sides, stand the
  carriages and horses the guests came in on from every town he crossed: wagons,
  covered wagons (`covered_wagon`), the revolution's cart, and horses tied to their
  posts in four coats (`horse`, `horse_grey`, `horse_sorrel`, `horse_black`), all
  cover. Round it all, the map grew a second time, to 100 tiles across: the whole of
  the mission to the north (the mission house and the brothers' dormitory inside a
  cloister wall, a well, the workers' huts outside it), the town proper to the east
  on its main street (saloon, hotel, sheriff, gunsmith, barber, bank, store), the
  older graves going on south past the road round a mortuary chapel and more crypts,
  and to the west the carpenter who makes the coffins and the mason who cuts the
  stones, with their yards. The map grew in pieces, and its seams are joined up
  (`MISSION_WALLS`, `paupers_field`): the mission is one long ruined compound, its
  outer wall running from the cloister's corners round both dinners (they're laid in
  its forecourt) and down to the chapel, which stands at the compound's south gate
  where the mission track goes through to the graves, breached here and there with
  the rubble in the gaps; the older graves north of the rings are the mission's
  churchyard. In the north-west corner, outside the wall, the paupers' field: a rail
  fence round it (`fence_x`, `fence_y`: low, stepped over, no cover) with a gap east
  and south, the nameless buried in rows gone ragged under bare mounds and crude
  crosses, no headstones. About 1,240 things on it (910 of them graves).
- **The gate and the cartridges.** The path up to the graves from the road goes
  through a wooden gateway (`cem_gate`), and beside it is the rack where the guests
  stood their long guns before they went up (`gun_rack`): four in it for the
  stranger, one after another (and the guests run there for theirs too; the
  cantina's rack holds two). Boxes of cartridges lie about the dinners, the
  cantina, the wagons and the rack (the map's `"pickups"`: Colt's mostly, some rifle
  and shotgun).
- **The wake's dinner.** Laid out ready in the two northern corners for the guests
  to come back to once he's in the ground: two rows of three long tables under white
  cloths, set with plates, cups, bottles, bread and a roast (`feast_x`: cover, heavy
  enough to crouch behind), a bench down each side (`bench_x`: no cover), and at one
  end the cook fire, a pot on a tripod and a kid on the spit (`cookfire`), with the
  drink. A woman who cooked it minds each fire; one guest is at each dinner already.
- **The town's edge.** East past the cantina the town begins: a street north off the
  valley road with a few houses, the store and the livery along it, a water tower,
  a well, and a man of the town in the street. The town itself is off the map (an
  entry, "town", where its street leaves the top edge).
- **The sky.** `"weather": "grey"`: the ground baked as wet grey-brown earth, the
  mud dark, puddles in it (`GROUND_PALETTES` in `gen_assets.py`); the grade washed out
  and cool (`GRADES` in `game.gd`, by weather, as Silencio's snow is); no tumbleweed
  blows through the wet. The covered wagons wear and break like the plain ones.
- **The sky clearing as he wins** (the map's `"clears"`; `Snowfall.clear`, `game.gang_left`,
  `Director.still_to_come`; `tests/test_clearing.gd`). So the end isn't a slog through
  the mud in the rain: the fewer of them left, every guest on his feet and every man
  still down the roads counted (35 at the start), the clearer the sky. Full storm down
  to 25; from 25 to 15 the downpours die away ("The rain eases") and the rain thins;
  from 15 to 5 an overcast drizzle; with fewer than 5 the clouds break ("The sun
  breaks through"): not at 7, when they band into a posse, since a posse is often
  all in one place and the sun would come out with nobody left to see it on. `clear` drifts there at most 1/25 a second
  (game time: it steers the AI), and the rain goes with it: the downpours scaled away
  by 0.45, no thunder past 0.3, the drops and the rain's noise by `wet` (1 - clear),
  everyone's sight back to the full, the blood no longer washed (in the dry his trail
  stays for the gang to follow), the rings gone from the puddles, which stay. The
  grade goes from the grey to the desert sun's (`SUN`, the post shader's own
  defaults), smoothstepped. The rain's loop fades out and the wind's comes back in under it
  (`game.sun_wind`). As the sun breaks through the mission bell tolls twice (the
  funeral's bell, rung for a clear day). The puddles catch it: the sky in them warms
  from grey to gold (`Puddles.SUNLIT`) and a glint of sun sits in each; and from 0.8
  clear the wet ground steams, faint wisps rising off the puddles in view, 1.5 a
  second at first and dying away over a minute (only looks, on dice of their own). The count is taken four times a second (`SKY_EVERY`), and once
  it's dry the wash doesn't run at all. The mud stays baked into the ground: just
  after the rain. Measured windowed in the storm: the rain and puddles cost about 2
  fps of 89, within the noise; the count 8 µs a look, a wash about 0.35 ms every half
  second while it rains.
- **The townsfolk round the grave** (Civilian role `"guest"`; `tests/test_funeral_guests.gd`).
  Twenty of the five towns' folk, for whom he was something of a hero: San Miguel's
  and Cruz Verde's townsmen, townswomen and peons, Silencio's snowbound and winter
  girls, peons for Paso Esperanza (its cargadores dress as the revolution's
  fighters: too easily taken for one), and four of Puente de Plata's miners (`miner`,
  the peon's body in dusty mine clothes, so the funeral loads nothing more for them;
  the company men came as gunmen, among the factions). They stand in a looser ring 7.6-8.4 tiles out,
  well behind the gunmen at 3.6 (so those stay clear targets), in their own clothes (the black marks the armed guests),
  facing the grave, never wandering, snitching or flirting. They're solemn about it
  (`Civilian._solemn`): while he lies in the coffin their eyes stay on the grave,
  none of the street's glance at the stranger and look away, nor stepping about
  their spot; once he's broken out, a guest who sees him stares at him where he
  stands. At the first gunfire
  anywhere about the burial ground they run at once, none stopping to gape, down
  whichever road off the map takes them furthest from the shooting for the least
  running (`Civilian._road_away`), and they're gone for good. Their dice are their
  own (`Civilian.guest_rng`). The gang's fire can catch one as he runs (the gang's
  doing, no sin of his); the stranger shooting one is "AN INNOCENT", as anywhere.
- **The posse** (the map's `"posse_route"` and `"posse_stands"`; `Posse`,
  `Director.all_in`; `tests/test_funeral_posse.gd`). San Miguel's posse, with three
  changes. It waits until every faction's help is on the field or isn't coming
  (its men walked in; here they always come, see the runners above); from then,
  seven or fewer left and the guests band together, whatever their faction
  (checked every tick on a map with camps, since the last help can walk in with
  the count already low). It sweeps the burial ground's own places instead of
  streets: the grave, the chapel, the mission, both dinners, the undertaker's, the
  cantina, the town's three streets and the lower town, the cemetery gate, the road
  west and east, the old graves (15 points, the stalest nearest first, as in town).
  And nobody in it runs (`Enemy.stands`): no flee at a fright, no losing heart; it's
  them or him. As anywhere, a sighting is a fight, his blood is followed, and with
  neither they fall back in on the leader and the round.
- **The rain** (the map's `"rain": true`; `Snowfall` in its rain, `tests/test_rain.gd`).
  It rains on his funeral: Silencio's snowfall with streaks for flakes (long, thin,
  slanting with the wind, no sway, no undersides; `rain` in `snowfall.gdshader`) and
  its own numbers (`RAIN_*`): 700 drops in the steady rain, falling 420-760 px/s, and
  its squalls on the same schedule as downpours ("The heavens open"), up to 2200 drops
  driving at a hard slant, the edges greying in (the post shader's `fog` at 0.6 with
  a dark `fog_col`). It's what everyone sees by, as the snow is: `game.sight` 0.88 in
  the steady rain, 0.6 in a downpour's worst. The wind's loop is the rain's (`rain`
  in the sfx bake: a hiss, a low wash and the patter of near drops), louder in a
  downpour. Each downpour is marked coming in: lightning as it starts to build (the
  post shader's `flash`: bright, a dip, bright again, fading over 0.7 s, on game
  time) and the thunder 0.7 s after it, up the valley (`thunder`, three takes in the
  sfx bake, played on `Snowfall.rng`); once a downpour, a few seconds before the
  toast. The rain washes his blood away (`Snowfall._wash`, every 0.5 s of
  game time; `Decals.wash`): every red mark on the ground and every drop of his trail
  fades, gone in 90 s of the steady rain or 15 s of a downpour, and a drop half washed
  out is no lead (blood marks say so when they're made, `Decals.add`'s `blood`; `WASH_LEAD`: `trail_lead` skips it, as it does a print the snow's
  half filled). The pools where men fell thin to 40% but stay, so a pool with nobody
  in it still tells. None of the snow's other workings: no prints or drifts, and nobody goes
  in out of it (they came to bury him). Puddles (`scripts/puddles.gd`, only looks): water standing all over
  the open ground, about 230 dealt on dice of their own (seed 211; every lobe clear
  of anything solid, and off the paving and the grave at his own graveside, `DRY`), each a few lobes strung out one way like water in a rut: a wet rim, dark
  water, the grey sky pale in it, and rain rings spreading on it, a few in the
  steady rain and most of its surface in a downpour, which spreads them 14% too.
  Not yet: the noise of it covering shots.
- **The guests.** Fifteen, in five factions of three, one from each town: San Miguel's
  bandidos, the revolutionaries, the federales, the northerners from Silencio (its
  hunters and outlaws together), and Puente de Plata's silver company (each faction
  a `"gang"` of its own). Silverhand himself stands at the grave (a placement's
  `"hp"` of 2: one round from the Colts, like the rest, not the boss he is at home); a company guard is
  at a dinner already, drunk, and the company's marksman is up the rocks. Seven stand
  round the grave looking in at it, a couple of steps back, outside the ring of
  paving stones, so the player can see what's going on; the other eight are well
  apart about the valley (the cantina's porch, both dinners, the mission wall, the
  chapel steps, the wagons on the road, the rocks, the town's street). All of them
  are in mourning: their type's own colours taken down to black (`mourning_palette`
  in `make_funeral.py`: coat, shirt, trousers, hat and the rest, a trace of each
  colour left so the sorts still read apart), skin, hair, boots and the small accents
  as they were; the federales keep their blue coats and caps, and Silverhand his
  ivory, the one man at the grave not in black, and the trapper his furs (a pelt
  dyed black read as nothing at all). Easier to tell a guest
  from a digger in his white shirt; the men who ride in from the roads come in their
  own colours. With them are
  the padre, the carpenter and a digger at the grave (see the burial), the
  undertaker and his digger at the fresh row (the stranger's grave, an
  `open_grave_empty`, isn't the digger's to fill; the day's dead go in the
  undertaker's own plot below the row, the map's first boot hill, the old rings
  being the second, for the mourners), three mourners going from grave to grave,
  the two cooks and the townsman.
- **Runners and reinforcements** (the map's `"camps"`, `Director`; `tests/test_runners.gd`).
  Each faction has its own road home and five more of its own sorts waiting just past
  the edge of the map down it: the bandidos the west road, the revolutionaries the
  mission track, the federales the east road, the northerners the town (the revolutionaries' are all men: no soldaderas ride in),
  and the company the south road, through the old graves (guards, strikebreakers, a
  detective and a foreman). Once one of
  a faction falls, its nearest man drops everything and runs for its road, a banner
  saying so; within shouting distance of the map's edge (the level's `"shout"`, 3.5
  tiles) he's heard, and 30 s on (saddling up, riding over) its five come down that
  road all at once. They rode
  in for a fight: armed with their long guns, quick to it, and not struck dumb (they
  were told). The help always comes here (the map's `"help_comes"`, `Director.LATE`):
  shoot the runner on the way, or cut his whole faction down before one can go, and
  they've heard the shooting anyway: a banner says so, and they come 10 s later than
  a runner's would (40 s). A faction never touched sends its runner once everyone
  else is down to the posse's seven with all their help in, so the posse never waits
  for help nobody sent for. Shot at and
  missed, or grazed, he keeps running (no diving for cover on the way), and he's only
  heard at his own road: wherever a scare leaves his path, he finds his way on
  (`Enemy._no_way_on`; deserters at Paso Esperanza the same).
- **In the coffin** (`scripts/coffin.gd`; `tests/test_coffin.gd`). He starts laid
  out in his own coffin before his empty grave (the map's `"coffin"`), the lid
  nailed down: nobody can see him and he can't move. The player sees the graveside
  as ever (a dark box with only a crack to see through was tried, and only lost the
  player his bearings); the nails still holding and "E" are shown at the foot of the
  screen (`Hud._draw_coffin`). Each press of E is a blow on the lid: an unnailed lid
  gives on the first, a nailed one takes two blows a nail (the sermon drives them in
  from his record, see the burial; `"nails"` on the map or `--nails=N` start some there). A guest by the grave
  may hear a blow (about one in three, each: they've the padre to listen to); the
  first he hears, he turns to the coffin with a "?" and maybe a mutter ("¿Qué fue
  eso?", "Santa María..."), and after that he lets it be. Nobody draws on a dead man
  knocking. The last blow and the lid flies off past the head of the box, and he
  gets up out of it (`Player.rise_from_coffin`): a moment flat on his back, sitting
  up (the rise from the dirt, quickened), a crouch as he steps over the side, and
  up beside it with the pair of Colts, under a second in all. Any key, a step or a
  shot, and he's simply up: it never costs the player a moment (not E, the lid's
  key: the blow that broke it isn't a knife at whoever's by the box, and the knife's
  his again a moment later; a man struck dumb couldn't turn a gun on a knife anyway). Everyone who sees it, near or far (and anyone
  within 230 px with a clear line, whichever way he's facing), is struck dumb
  ("agape", each his own way: pointing at him, cowering, a flinch, stumbling back a
  step or two, or simply frozen; a round in him snaps him out of it, and whatever he was at, a rescue
  or a run for his rifle, is let go or taken up again after), each for 2 to 4 s on his own dice ("¡No puede ser!", "That ain't possible."); then he
  fumbles for his gun, 0.8 to 1.6 s more before he can shoot. There's no stand-off
  close-up, then or when they come to (the surprise is his, and those seconds are the
  player's to use). The crash of the lid carries about the valley.
- **The burial** (`scripts/funeral.gd`; the map's `"grave"`; `tests/test_sermon.gd`,
  `tests/test_buried.gd`). The padre stands at the head of the grave, the carpenter
  who made the box kneels at it with his hammer, and a second digger waits with his
  spade (townsfolk placed with a `"funeral"` part, held to it, `bound`, until it's
  over or he's out). A few seconds in, the padre reads his life over the coffin, a
  line at a time in a bubble over his head: who he was, then what he did in each
  town (his record), then the end of it ("A good man never dies", "May God weigh
  him kindly", or "He lived by the gun... and by the gun he died"), and "Amen." For
  each sin named the carpenter drives nails into the lid (`Funeral.WEIGHTS`: the
  condemned man hanged 1, the captive dead 1, a nail for every four carriers dead
  up to 3, Silencio's two gangs wiped out 2, Puente de Plata's strike leader shot 1
  and its company wiped out 1, each innocent 1 up to 3, a priest dead 2; kept light, so
  five towns don't nail him in for good; the lock stayed at 8 when Puente de Plata
  came in, a run's worst now 16 nails); a good deed he lets lie. Lying in the box the stranger can only listen
  (E hurries the padre on). At the Amen the coffin is let down into the grave, him
  in it, and the digger shovels the earth back in (14 s, a bar under the nails):
  that's his time to hammer his way out, and if he does he climbs up out of the
  hole. With 8 nails or more the lid won't give at all ("THE LID WON'T GIVE"). The
  earth in, he's buried: a fresh grave with its cross, and the level's lost, "HE
  LIVED BY THE GUN, and by the gun he died."
- **The end credits** (`scripts/credits.gd`, the cards in `data/credits.json`;
  `tests/test_credits.gd`). The funeral is the last picture, so once it's over, either
  way, the end screen offers the credits instead of riding on: he's broken out and
  every one of them is down, or he's buried. A death in the fight is only a death,
  and Enter rides it again. Cards come up one at a time in the middle of the screen,
  over the burial ground gone nearly black, the way the films closed: the title; the
  cast, "The Stranger ... YOU"; where it was filmed (the five towns and the burial
  ground); the crew, two credits to a card so it doesn't drag (story, screenplay,
  production and direction the user's, photography, production design, effects,
  music and editing Claude's; the armourer Dependabot, who keeps the outfit's tools
  oiled and up to date, and continuity GitHub Actions, checking every take against the
  last), direction alone last; everything being drawn and
  composed by the tools, with Godot; the directors who rode this way first, each
  with his films (Leone under the thanks, Corbucci, Sollima with Castellari); and "for the musical inspiration" (not their music: the score is the
  tools' own) Morricone, Bacalov and the De Angelis brothers. The
  last card is the ending's: FINE over the filled grave, *A Good Man Never Dies* if
  he climbed out. Fifteen cards, about 85 s left alone. Each fades in, stands 3-5.5 s and fades out (real time: it's
  only to look at); a click or a key moves on a card, the last stays, and once it's
  read Enter (or Esc at any time) goes to the level picker. The funeral's score fades
  away under the first card and the credits have their own piece (`credits` in
  `tools/music.py`, played once, `Music.credits`): the ride again, fast, every town's
  tune in the order he came through them and each in its own voice, so the ear knows
  the place before the card does. San Miguel's theme whistled over the clock and the
  jaw harp; Cruz Verde's battle tune on the trumpets in thirds, the band at a canter;
  Paso Esperanza's bugle and its answer, far off and then near; Silencio's tune sung
  high over the piano; Puente de Plata's on the company band's fiddle, at twice its
  pace, the cornet under it and the band's guitar on the beats; San Miguel's theme
  again, twanged low on the guitar over the funeral's organ, and its bell tolling the
  last chord out. G minor, 12/8 at 76, 32 bars: about 101 s of music, rung out, a
  little longer than the cards (the last one stays till he moves on).
- **His record** (`scripts/record.gd`; `tests/test_record.gd`). What he did in each
  town, kept in `user://record.json` across sittings. Only a win counts: each town
  won writes over what it said before (a loss, or a town left halfway, leaves the
  last win standing). A town keeps what it asked of him (San Miguel the condemned
  man saved or hanged, Cruz Verde the captive, Paso Esperanza the carriers dead,
  Silencio whether both its gangs died to the last man, Puente de Plata the strike
  leader and whether the company died to the last man) and what any town does: the
  innocents he shot and the priests who died, however they died. The towns add up
  for the padre; one never won he says nothing of. Shooting a townsman flashes on
  screen as it happens ("AN INNOCENT"). Finishing a wounded man, or shooting one as
  he drags or binds up his own, is no sin: in a fight there's no telling which of
  them is still a threat, and they're the gang all the same. The level
  picker's last row has "FORGET WHAT HE DID" beside the way out: asked twice, it
  wipes the lot. `--record=NAME` (good, middling, bad, worst) still tries the
  funeral on a made-up one; the tests never touch the player's record (nothing is
  kept under `fixed_seed`, unless a test names its own file, `record_file`).
- **The wake** (the map's `"wake"`). Everyone came to see him buried and to eat and
  drink after, so nobody's on his guard. Every guest's reflex is twice as slow. The
  seven at the grave (Silverhand among them, as easily put down as the rest: a
  placement's `"hp"`) listen to the padre while the stranger's in the box: eyes on
  the grave, no looking about and no wandering off (`Enemy.listening`), their view
  cones put away and their hands empty (the "unarmed" look, baked for their bodies
  by `template_guns`) till he's out; each goes for his gun when he comes to. The
  rest are at their ease: a smoke and a call of nature come round about three times
  as often as in any town (`Habits.WAKE_EASE`), and three girls from the cantina are
  out among them, one on its porch and one at each dinner, talking to whoever's
  standing about (real townsfolk: shoot one and she's an innocent).
  Gunfire, a comrade's shout or the crash of the lid doesn't send a man into the
  fight (unless it's right beside him, within 90 px: then it's his fight too): it
  puzzles him ("?", "Somebody celebrating?"), and 4 to 6.5 s later he walks
  over, unhurried, to see what it was. Seeing the stranger, or being shot at, still
  starts the fight, but the first sight of a dead man walking stops a man for 2 to
  3.5 s, struck dumb in his own way as the mourners are, before he goes for his gun. Its own dice (`Enemy.wake_rng`, `Coffin.rng`).
- **Their long guns** (`scripts/arms.gd`; the map's `"arms"`; `tests/test_arms.gd`).
  Nobody wears a rifle to a burial: every guest has only his pistol on him
  (`"pistols_only"`; a type with none has a Navy, baked for it by `template_guns`),
  and his own long gun is where he left it: in the scabbard on every saddle, in
  every wagon along the road, and in the rack inside the cantina's door (41
  places, written by `make_funeral.py`). A guest runs for his ("arm": "¡Mi rifle!",
  "Get the rifles!") when two of his own go down within 5 s in front of him (a
  chance, the more frightened the likelier), or once three of them are dead and
  it's plainly a battle (half of those in the fight, once each, and anyone who
  joins it after). He makes for the nearest place not right by the stranger,
  shooting back as he runs, spends a moment getting it out, and comes back to the
  fight with his type's own long gun, his pistol behind it (at the range its own
  loadout gives him). Struck dumb on the way, he goes on for it when he comes to;
  with no way through to it, or 20 s gone, he gives it up. The stranger can take
  one too: by a saddle, wagon or the rack he's offered its gun (F), loaded and
  nothing spare, one to a place (each drawn when the town's built: rifles and
  carbines in the saddles, shotguns and rifles in the wagons).
- **His guns.** In a town that names them (the level's `"guns"`) there's no
  loadout screen: he starts with the pair of Colts, 12 rounds loaded, and nothing
  spare (`"spares": false`, `Player.arm`), with no bandage or dynamite (a test that
  sets `start_guns` itself, or `--guns`, keeps its own). Anything
  else he takes off the dead.

## Controls

| Input | Action |
|---|---|
| WASD | Move |
| Mouse | Aim (hovering over a bandit aims at him) |
| LMB | Fire |
| RMB | Revolver: fan the hammer (hold) · Coach gun: fire both barrels |
| C / Ctrl | Toggle crouch |
| R | Reload (press fire to stop a partial reload) |
| 1 / 2 / 3, wheel | Revolver / shotgun / rifle slot (the ones he has); the wheel does nothing in his last stand, on the machine gun or with his arms full |
| F | Swap the gun in that slot for the one at his feet |
| E | Knife: a silent takedown from behind, or a rush (hold: drag a body; by the gallows or the pole, cut a man loose; the machine gun, the plunger, the strongbox, the coffin lid) |
| B | Bind a wound (bandage) |
| G | Throw dynamite |
| Q | Toss a peso |
| Enter | After a win: on to the next town · after a loss: the same town again · after the funeral: the credits (and through them) |
| Tab (hold) | Arrows to what the town asks of him (the gallows, his partner, the carriers, the gold, his horse) |
| Esc | Back a step; in town, the menu (paused): resume, the keys, start over, another town, quit |

The menu's THE KEYS is the in-game copy of this table (hints.json's `keys`, grouped:
moving, shooting, quiet work, kit, finding your way, menus; `hud._draw_keys`), with
what E does besides in the town he's in (`game.e_also`: the gallows, his partner's
pole, the machine gun, the plunger, the gold, the coffin). Any key or a click goes back
to the menu. `tests/test_menu.gd` checks every input the game sets up is on it.

## Hero

Long dusty duster, flat-brimmed wide hat, cigarillo, gunbelt and a shell
bandolier. 6 HP: revolver and rifle hits deal 2, buckshot pellets deal 1, so
he survives two clean hits. No health pickups.

Crouching: half speed, silent footsteps, tighter spread and a smaller visual
profile (see Stealth).

**Bandages** (B). He rides in with one, and can pick more up: a dead bandit now and
then leaves the one he never used (one in five), lying by him; walk over it to take it.
One at a time: with a bandage on him, the next stays lying there till he's used his (standing on it when he does, he takes it up then). Down on one knee, gun set aside, winding it round: ten seconds, and only
crouched and still. Moving, firing, reloading, the knife or a hit breaks it off
(he keeps the bandage, not the time). Done, it gives back two bars (never more than
he started with), ends a limp and stops the bleeding. The long wait is the point:
the gang's memory of where he fought fades, they drift into searching, and the town
starts going about its business again. A HUD bar shows the progress, and the
tearing cloth can be heard close by.

**The last stand** (`tests/test_laststand.gd`). Once a level, the shot that would
kill him puts him down instead (not the heart of a blast, nor a scattergun at arm's
length): the moment slows, a sting, and the colour starts going out of it. He lies
propped on an elbow, boots towards whoever dropped him, in the same poses as the
gang's last gasp, with one bar left. He can't move, but he can drag himself round
on his elbow to face any way, boots and all (2.5 rad/s: a man behind him takes over
a second to face; flanked still costs him). It's his Colt if he rode in with one (with the pair, the right gun alone, as loaded as it
was, the left left in its holster; up again, it's half of the pair as he left it); if not, a revolver
comes out of his boot (a Colt, a Schofield or a Navy, loaded). Everything takes half as long again
one-handed in the dirt (no fanning), and lying flat he's a small target: his hurtbox
lies along him, and he counts as crouched, so low cover stops everything. A heartbeat
slows and the screen greys as he bleeds; "BLEEDING OUT" drains in 25 s. The only way
up is a bandage (B, 5 s lying flat with the gun down; fire breaks it off): up he gets
with one bar, a limp and the gun he had. Or nerve: drop three of them from the dirt
(killed or downed, his rounds or a keg he set off; counted by three notches by the
bleed bar) and he gets up the same, but still bleeding, his bandage kept for later.
Anyone who sees him rise is shaken (+0.5), those walking up to finish him stop, and
the nearest says so ("¡No se muere!"); it has its own dice (`rise_rng`). If the third
was the last of the gang, it's simply the win. With none, he shoots till he bleeds out or
they finish him; and if the last of them falls first, it's a win ("FROM THE DIRT").
The gang calls it ("¡Ya cayó!"), and the bold ones in sight walk up to finish him
(`"finish"` per type: El Jefe, El General and the gunslinger always, the hillbilly,
coronel and pistolero often; no more than two at once, rechecked every 3 s): no
running, no cover, then a round into him from close. That's when a man lying there
with a pistol is most use: dropping one of them, or an officer, from the dirt shakes
the men round him, and they're the likeliest three to get him up. The end card
says "(3 from the dirt, and up again)".

**Blood trails**. Any wounded man bleeds till he's bandaged: a drop in the dirt
every few steps, and now and then where he stands. A bandit who comes across
fresh drops of the stranger's blood (under 45 s old, in view within ~170 px)
follows them ("Blood... he's hit."), drop by drop, reading the ground (once on the
trail he picks up the next drop anywhere within ~70 px); in a fight it tells them
where he went to ground. The stranger can follow a wounded bandit's trail the same
way, by eye.

**The knife** (E). A small blade over a bandit's head shows who it would go for (the
one under the cursor if he's in reach, else the nearest; never through a wall):
- *Pale: a silent takedown.* Anywhere in reach (~58 px) of a man who isn't on to
  him (no fight, not looking at him): the stranger closes the last few steps,
  quick and quiet, a hand over his mouth, and lets him down quietly (if the man
  turns and sees him coming, it's the rush). The sound carries ~40 px; anyone who sees it (in view at the time)
  reacts as to any killing in front of him. Nobody else knows: a death by the knife
  (and finishing a man already down) raises no alarm and sends nobody running at
  the stranger the way a shot does (`Enemy.silent_death`); they find out from the
  body. One who sees him drop but not the stranger takes it as finding him dead:
  startled, searching, calling the others over to look, but with no idea where
  the stranger is.
- *Red: a rush.* Within ~58 px of a man who is aware: he lunges (fast, ~0.4 s). As
  he gets there it's decided by what the man is doing. A loaded gun, ready, in hand
  and facing him, not reeling, cowering or fleeing: he fires point-blank (a ready
  coach gun is the end of him) and the stranger is left reeling right in front of
  him. Otherwise (mid-reload, as with a bandido's Navy, empty, turned away, staggered)
  the knife goes in: a yell heard ~160 px off, and a cut of 3 (El Jefe, with 4 HP,
  takes it and reels). Then 0.7 s before the next (1.2 s after being shot).
`tests/test_knife.gd` covers both, a man nearby with his back turned who hears
nothing, the witness, and the ready, reloading, tough and out-of-reach cases.

**Moving the dead** (hold E by a body). Only the dead: a downed man is still alive
and would call out, so the knife comes first. A tap of E is the knife; held a third
of a second by a body, the stranger takes him by the collar (the guns put away, the
rescuers' "haul" pose) and hauls him along behind at 40% of a walk. Letting go of E,
reaching for a gun, crouching, bandaging or being hit drops him; no shot goes off
with his hands full. There are no special hiding places: round a corner, out of the
bandits' sight, is hidden. But it leaves evidence. The pool stays where the man
fell, and a bandit who sees a pool with nobody in it gets suspicious and goes to
look (not the full alarm a body brings); the body leaves a smear the bandits read
as the stranger's own trail and follow, but a thin one that soon soaks into the dirt:
a lead for ten seconds (`game.DRAG_FRESH`, where his own blood's 45) and only to a man
within 80 px looking that way (`DRAG_SEE`, where his blood's seen from 170), and gone
from the ground in a minute and a quarter (`Player.DRAG_SOAK`, `Decals.add`'s `soak`;
the sweepers take what's left). After dark no blood's seen at all, his drops, a drag's
smear or a pool, unless it's in light: a lamp's, a fire's, or the lantern or torch
the man looking carries (`game.blood_seen`). `tests/test_smears.gd`. Townsfolk
who see him at it mostly (70%) cry murder ("¡Asesino!"), which bandits within ~340
px of him hear and come to see; the rest, no friends of the gang, slip off indoors
without a word. The undertaker won't claim a body the stranger has hold of.
`tests/test_drag.gd`.

**Loadout and loot.** After the title card the stranger chooses his irons: one gun
a slot, or none, at least one in all. Three cards, sidearm, shotgun and rifle, each
listing what goes in it, dearest first (`Player.choices`: pair of Colts, Colt, Schofield, Walker, Navy, howdah, derringer, horse pistol; Spencer pump, revolving shotgun, coach gun,
Champion, sawn-off, escopeta; Winchester, Henry, Spencer, Sharps, Remington, Springfield, cut-down Rolling Block) with a line on
what the chosen one is like, and its picture. The pictures aren't the guns of play blown up: each gun has a finer model
of its own for the card (`tools/card_guns.py`), at its true proportions where the game's are oversized to read in a
man's hands, with the fluted cylinder, the lever, the bands and the grain of the stock, baked at the very pixels the
card shows it at. The cards all stand as tall as the longest list needs, so a new gun grows them and pushes
the kit and "ride in" down rather than slipping under them; `tests/test_cards.gd` checks every gun's name, price and
blurb fit its card and the whole screen fits the page. 1 2 3
or a click on a card goes on through its guns and then none; a click on a gun's
name takes it, or puts it back. Enter or "ride in" (the mouse button that clicks it is
the trigger's too, so his guns stay quiet until it comes up: `Player.menu_click`,
`tests/test_ride_click.gd`). The choice is kept across
restarts, and between sittings (see Getting about). He rides in with those and their cartridges (`Player.RESERVE`; guns
sharing powder and ball add theirs to the one belt). Cartridges for a gun he hasn't
got still go in his belt, ready for when he finds one. Three small slots over the
gun panel show which he has (the one in hand outlined), and a line there says what
he picked up. What his hands are at ("LOADING", "GATE CLOSED, COCKING") is told to the
left of the slots, ending short of them (`Hud.step_at`). `tests/test_loadout.gd` covers the screen, the switching, and picking
guns up.

**Points.** Each choice costs points, out of the level's `budget` in
`data/levels.json` (12 where none is named: a good gun in each slot, the Colt, the coach
gun and the Spencer carbine; or the Walker for the Colt, and a bandage. The Winchester
there means a cheap gun in another slot). Each
town gives what it asks of him: Puente de Plata 4 (a night's sneaking, the company's
own powder for the job: one good six-gun, or a Walker and a bandage, a Navy and a
stick, a sawn-off and a Champion; the knife and the dark do the rest), Silencio 8 (two gangs to be played off against each
other, not outgunned: tricks before firepower), San Miguel 12, Cruz Verde 14 (the
waves), Paso Esperanza 18 (an open fight to hold the train: nearly everything but a
stick). A gun's
price is its `points` in `Weapon.DATA`, by how good it is, not by its slot: junk is
free (horse pistol, the derringer's two little shots, escopeta), the poor or one-job guns 1
(the howdah, two big shots and then a reload; the sawn-off, two barrels with no reach), the
middling ones 2 (the Navy, six weak shots and an age to load; the Champion, one shell but
it carries), the old Walker 3 (the hardest hitter of them, but
loud and slow: the cap-and-ball guns come cheaper than the cartridge ones), the six-guns 4
(Colt and Schofield alike: as strong, each with its own faults; the revolver is the gun he
uses most, as dear as the Sharps). A long gun that puts lead out fast costs a point more
than its like in the holster: the coach gun 4 (two barrels that clear a room), the
revolving shotgun 5, the Spencer carbine 4, the Henry 5, and the Winchester, the best
gun in the game, 6, as dear as the Spencer pump gun, rare and new. The single-shot
rifles stay cheap, paid for in time at the breech: the cut-down Rolling Block 1 (the
cheapest, none free), the Springfield 2, the Remington 3, the Sharps 4 (a point over the
other single shots, for going through a wall). The budgets were left as they were when
the long guns went up (2026-11-20), to see whether the tighter loadouts make for odder
ones. Dearest of all, 7, is the
pair of Colts: twelve shots right and left, at a price in the reload (below). Kit is bought on the same screen (`Player.KIT`): a bandage for 1 (B,
or the box left of "ride in") and a stick of dynamite for 2 (G, the right box), in
every level. What he doesn't buy he hasn't: no free bandage. Each
gun line shows its price, greyed when he can't afford it with what else he's taken;
1 2 3 pass those by, and a click on one gets a dry click. A choice kept from a
richer level gives back its dearest thing first (kit before a gun of the same price)
until it fits. Guns taken off the dead are free. The tests that skip the screen
keep the level's own kit (a bandage, the level's sticks). `tests/test_budget.gd`.

**Taking up the dead's guns.** Three slots, one gun in each, by role, so the keys
never change meaning: **1** a revolver or pistol (pair of Colts, Colt, Schofield, Walker, Navy, howdah, derringer, horse pistol), **2** a
shotgun (coach gun, Spencer pump, sawn-off, Champion, escopeta), **3** a rifle (Winchester, Henry, Spencer, Remington, Sharps, Springfield, cut-down Rolling Block).
`Player.SLOT` lists what he can carry. The gamblers' and saloon girls'
derringers and the old timers' howdahs he can take up, but no dead man drops their
rounds: he lives on what he rode in with (`Player.RESERVE`).
- A gun for an **empty slot** is his for walking over it.
- One for a **slot he's filled** is a swap he has to mean: standing over it, it
  glints, and a line over the gun panel names it, what's in it and what he'd give
  for it ("[F] SPENCER CARBINE (5 loaded) for your WINCHESTER 1866"), there being no
  telling one gun from another in a heap of the dead. **F** swaps: the new one in
  his hand, his own left lying where the other lay, loaded as it was. He can take it
  back the same way.
- A dead man's gun is **loaded as he left it** (what he'd fired is fired), so a dry
  Colt can be dropped for a loaded Navy off the nearest body and the fight goes on
  without a reload.
- The dead man's cartridges, lying by his gun, come with it (his bandolier): a few
  rounds, never a full belt.
- **Ammo is by kind, on one belt**: .45 Colt, shotgun shells (coach gun, Spencer pump, sawn-off and Champion), .44 rimfire (Winchester and Henry), Spencer
  rimfire, the Sharps' big .50 (the cut-down Rolling Block's too: few men drop them, so
  he lives on what he rode in with and what poachers leave) (the Schofield takes the Colt's .45), and powder and ball for the cap-and-ball Navy and the muzzle-loaders
  (horse pistol, escopeta, Springfield), so those share. Every dead man drops the
  rounds for his gun, whether the stranger has one or not.
The revolution's guns are worse than his own; they earn a slot when his are dry.
`tests/test_pickups.gd`.

## Weapons (period-authentic)

### Colt Single Action Army (1873), .45 Colt — 6 rounds
- Single action: the hammer is thumbed back between shots (~0.35 s).
- Fanning (hold RMB): fast, very inaccurate fire.
- Reloading, per chamber: hammer at half-cock and loading gate open, then for
  each chamber the ejector rod pushes out the spent case (0.36 s) and a fresh round
  goes in (0.5 s): about 6 s for all six. Slow, and it can be stopped at any point.
  Closing the gate cocks it again.
- Damage 2 · fast bullet · medium range.

### Colt "Buntline", .45 Colt — 6 rounds (Silencio)
- The Single Action with a twelve-inch barrel: a gun for a man who takes his time.
  Tighter (spread 1.1 to the Colt's 2.2), further (480 to 380) and faster, but slow
  to come back to the aim (0.5 s a cock) and never fanned.
- The Colt's rounds, loaded the Colt's way, by the gate.
- The bounty hunters' Buntline man carries it. The stranger can't ride in with it
  (it's not on the loadout screen: `Player.TROPHIES`), only take it off the dead.

### Colt Walker 1847, .44 cap-and-ball — 6 rounds
The Navy's big grandfather, from the war with Mexico: the hardest-hitting revolver
there is, and a cannon to carry. The stranger's alone for now (no bandit carries it);
3 points on the sidearm card, cheaper than a cartridge Colt, 18 charges to ride in with.
- **Damage 3**: a three-hit man (old-timer, hillbilly, mountain man, coronel, teniente,
  the Buntline man) goes down to one ball, a boss (4) to two. The Colt needs two for
  either.
- **Loud** (noise 470, near a rifle's 480 against the Colt's 380): in a quiet town every
  shot calls in far more of the street. That's what holds it to 3 points on the
  stealth levels, where he'd seldom reload.
- **Slow**: held up in two hands, the left under the right; cocked slowly (0.55 s), it
  kicks high, and it's never fanned. Each chamber charged and rammed at 1.8 s (the
  Navy's 1.5), off the Navy's belt of powder and ball: a full six in well over ten
  seconds. In the waves and at the train, that reload is what it costs.
- **Smoke**: 26 puffs, more than a coach gun's 20 and pushed out harder.
- **The rammer** (`"rammer"`: 0.15): the loading lever under the barrel was never latched
  well, and now and then the kick drops it and it jams the cylinder. The cocking then
  waits on him knocking it back up under the barrel (0.8 s more, `Weapon.RAMMER_T`;
  "RAMMER DOWN" on the gun's line, its own animation, and a loose iron clank). Its own
  dice, `Weapon.rammer_rng`.
- It looks the part: longer and thicker in the hand than any Colt, a fat cylinder, the
  brass guard, the lever hanging when it drops. Its own heavy roar (`walker`).
  `tests/test_walker.gd`.

### Smith & Wesson Schofield, .45 — 6 rounds
The Colt's rival, a top-break: an alternative for the sidearm slot, and in about a
third of the gang's hands where they'd have a Colt (`Enemy.SCHOFIELD`, a type's
`"schofield"` chance; its own dice, `schofield_rng`).
- Reloading: unlatched, the barrel swings down and the extractor throws out **all
  six at once, spent and live alike**; the live ones are lost in the dirt. Then six
  go in quickly, with no turning the cylinder to each. A full six in about 3.5 s
  (the Colt: about 6 s), but no topping up a round or two in a hurry: two spent
  and four live costs the four, and takes as long as six (the Colt: about 2.4 s).
- The hump-backed grip sits oddly in most hands: a little wilder than the Colt
  (spread 3.0 against 2.2). No fanning; that's the Colt's alone.
- Takes the Colt's .45 rounds, off the same belt.
- Damage 2 · fast bullet · medium range.

### Coach gun — side-by-side 10-gauge double, external hammers, two triggers
- LMB fires one barrel (right, then left). RMB fires both barrels together.
- 9 buckshot pellets per barrel with a wide spread. Deadly up close, weak at range.
- Reloading: break open, pull spent shells, load two shells, close (cocks the hammers).
- Pellet damage 1 · short range · loudest weapon.

### Johnson & Bye Champion (1879) — single-barrel break-open shotgun, 12-gauge
The cheap single gun every hardware store sold: the low end of the gang carries one
slung beside the sidearm, and the stranger can take one up for his shotgun slot.
- One long, choked barrel: the shot goes further and holds tighter than the coach
  gun's (range 240 against 175, spread 5.5 against 9), the same nine pellets.
- One shot, then the side lever snaps it open, the shell's pulled, a fresh one in,
  shut and the hammer back: about 1.3 s (the coach gun: about 2.3 s for two; the
  escopeta: about 7.4 s with the ramrod).
- Weaker in a fast fight than the coach gun: one shot, never both barrels at once.
- Takes the coach gun's shells, off the same belt.
- In the gang's hands it's one shot from a little further off, then more often than
  not it's thrown down for the revolver (`draw_sidearm` 0.8): fire once, ditch it,
  go to the pistol. A type's `"champion"` is the chance a man who would carry only a
  sidearm has one slung as well (cowboy 0.25, bandido 0.3, drunkard 0.2,
  revolucionario 0.25, soldadera 0.2), on its own dice (`Enemy.champion_rng`), so the
  rest of a seeded fight stays as it was. Never a man caught indoors
  (`pistols_only`), nor one passing as townsfolk. A wave's arms option can carry its
  own chance: the rabble's is 0.06, rarer than their horse pistols and Navies.
  `tests/test_champion.gd`.

### Remington Rolling Block carbine, cut down — single shot, on the Sharps' .50 rounds
The rifle slot's junk gun, its cheapest at a point on the loadout screen: a carbine somebody took a saw
to, the stock cut back to a pistol grip and the barrel short of the fore-end, so it
rides under a poncho. The spaghetti westerns' own: in Corbucci's *The Great Silence*,
*Compañeros* and *Minnesota Clay*, and in a kid's hands in Leone's *Duck, You Sucker!*.
- A rifle's round still: damage 2 (no pierce: what's left of the barrel doesn't
  drive it through).
- But short and wild: range 320 (the Winchester 620), spread 2.6 (0.6): nothing
  left to aim it with, and little past pistol range.
- The quickest single-shot to load: thumb the hammer back, roll the block, a round
  in, close: about 1.2 s (the Sharps about 1.7 s, the Springfield about 7 s).
- Takes the Sharps' cartridges, off the same belt: 10 to ride in with; dead
  poachers drop four (on no dice: they fall where he lies, so seeded fights stay as
  they were).
- In the gang's hands it's a crafty man's hidden gun, rarer than the Champion: a
  type's `"rollingblock"` is the chance a man who'd carry only a sidearm has one as
  well (pistolero 0.12, under the poncho; revolucionario 0.06, after the Champion's
  roll), on its own dice (`Enemy.rollingblock_rng`, seed 41). One shot from the edge
  of pistol range, then likely the revolver (`draw_sidearm` 0.7). Never a man out
  of a door, nor (yet) one passing as townsfolk. `tests/test_rollingblock.gd`.

### Remington Rolling Block, the full rifle — single shot, on the Sharps' rounds (for now)

The federal army's rifle, as Mexico bought it: a long barrel in a fore-end banded
nearly to the muzzle, the full stock, the block that rolls back under the thumb.
One round at a time but quickly (open, out, in, shut in about 1.4 s), as far as the
Springfield (680) and truer (spread 0.6), damage 3, through one man into the next.
Soldados and cabos carry it; the stranger takes one up off the dead (slot 3,
"REMINGTON ROLLING BLOCK"; 3 points on the loadout card, 12 rounds to ride in with).

### Winchester Model 1866 "Yellow Boy" carbine, .44 Henry rimfire — 13 rounds
- Lever worked between shots (~0.45 s).
- Loaded one round at a time through the side gate on the brass receiver,
  and it can be stopped partway.
- Damage 2 · very fast bullet · long range · accurate.

### Spencer 1882 slide-action shotgun, 12 ga — 6 shells
The first pump gun, new and rare, and for its six shells (five in the tube, one up)
the strongest shotgun there is: 6 points, as dear as the Winchester, and only the pair of Colts dearer. A 12
bore on the coach gun's shells, its pattern a little tighter and longer (8 pellets,
spread 7.5, range 195; the coach gun 9, 9, 175), but no barrels to loose together.
- **A stiff slide**: 0.85 s between shots, slower than any lever.
- **Run dry, two strokes.** Fired empty, the carrier has dropped (`Weapon.dry`): once
  he's loaded, the first stroke only lifts it and the second chambers, one long
  cycle (`racking`, 1.7 s, its own two-stroke animation `lever2`). Loading with a
  shell still up needs no stroke at all.
- **Loaded a shell at a time** through the port underneath (0.45 s each), stoppable
  like the Winchester.
- **The empties fly straight up** out of the top of the frame and fall where he
  stands (red, like a shotgun's).
One El Jefe in three carries it for his coach gun (the type's `"pump"` chance,
`Enemy.pump_rng`); nobody else. The stranger rides in with it (slot 2, 10 shells)
or takes it off a dead Jefe. `tests/test_pump.gd`.

### Colt Model 1855 revolving shotgun — five chambers, cap-and-ball
The Navy's idea made a long gun, off the war's surplus into the revolution's
hands: five shots of shot, more than any scattergun but the Spencer pump, for 5
points on the stranger's shotgun card.
- **Quick to fire**: the side hammer thumbed back between shots, 0.42 s (the Navy
  0.38). A 12 bore's pattern a little looser than the Champion's (8 pellets, spread
  7, range 200). No fanning.
- **An age to load**: each chamber is the Navy's work at shotgun size, a cap picked
  off (0.3 s) and powder, wad and shot rammed with the lever (1.8 s): about 12 s
  empty to full, stoppable. On the Navy's powder, off the same belt (15 to ride in
  with).
- **Chainfire**: one shot in forty (`"chainfire"` 0.025, on its own dice,
  `Weapon.chain_rng`, seed 173), the flash jumps to the rest and every loaded chamber
  goes off at once, wide and wild (`Weapon.CHAIN_SPREAD`), and the hand out on the
  fore-end in front of the cylinder is burnt: a point off whoever holds it
  (`chain_burn`), a wound to bandage like any other, and on the stranger's last bar
  his last stand like any other; a burn, not a round, so no blood or limp, and on
  the chainfire's own dice. A bandit burnt yelps and
  doesn't turn on himself; burnt to death, he's killed by his own gun. The stranger
  burnt to death is told so on the end screen ("chainfire" in `hints.json`).
- In the gang's hands, a type's `"revolving"` is the chance (`Enemy.revolving_rng`,
  seed 179): a revolucionario with only a sidearm has one slung beside it (0.1,
  after the Champion's and the Rolling Block's rolls), a sargento has one for his
  coach gun (0.33); never a man handed his guns (a wave's arms, the rabble's among them, or a placement's `loadouts`) unless those say `"revolving"` too. Five shots closing in (`fires_on_move`), then likely the
  revolver rather than the long reload (`draw_sidearm` 0.6). Never a man out of a
  door. `tests/test_revolving.gd`.

### Henry 1860, .44 Henry rimfire — 15 rounds
The Winchester's forerunner, much the same gun and the same rounds, but worse to
live with in three ways, so it stays the lesser choice (5 points to the Winchester's
6) for all its fifteen (14 in the tube, one up; `"tube"` lets it hold more than
`Weapon.TUBE_CAP`):
- **Loaded from the front.** No gate in the side: he turns the sleeve at the
  muzzle, pushes the follower up and drops them in (open 1.1 s, 0.35 s a round,
  closed 0.9 s; the gun brought up muzzle high, the butt by his foot). A round or
  two in a hurry costs about 2.4 s against the Winchester's 0.8, so topping up
  doesn't pay; the whole tube from empty takes about 7.5 s (5.7). It can still be stopped partway.
- **A cruder lever**: 0.55 s between shots (0.45).
- **No fore-end**, so his left hand is on the bare barrel: each shot heats it
  (`"hot"`, 0.3 a shot, cooling 0.15 a second, `Weapon.heat`), and the spread grows
  with the heat to twice its own (0.7, against 0.6) at its hottest. Half a dozen
  quick shots and it's wild until it cools; aimed fire hardly warms it.
About a third of the gang's Winchesters are Henrys (`Enemy.HENRY`, a type's `"henry"`
chance; its own dice, `henry_rng`): the Rifleman's, a Tirador's captured one. The
stranger rides in with one (slot 3, 26 rounds) or takes one up off the dead.
`tests/test_henry.gd`.

Reserve ammo is limited. Dead bandits drop cartridges for the weapon they
carried, which you collect by walking over them.

## Stealth and enemy AI

- Each bandit has a visible **vision cone** in two bands: the **near band**
  spots you even when crouched, the **far band** only spots you standing.
- Walls block sight completely. Low cover (crates, barrels, wagons, troughs,
  coffins) blocks sight only while you crouch behind it, and always stops bullets.
- **After dark** (a level's `"night"`, `scripts/night.gd`, `shaders/night.gdshader`;
  `tests/test_night.gd`; Puente de Plata's, and the hidden
  `san_miguel_night` to try it on a known town, `--level=san_miguel_night`). What a man sees by is
  the light the stranger stands in: in a lantern's pool he's seen as far as by day,
  out in the dark only as near as the man's near band, crouched or standing (townsfolk
  the same). A man standing in someone else's light (the yard's lanterns, by a fire,
  beside a carrier) has his eyes on it, and sees into the dark only 0.6 of his near
  band. His own light in his hand doesn't dazzle him: he holds it up and looks past it,
  and out in the dark it carries his eyes further than a man's without one
  (`Night.see_by`: 120 px with a lantern, `CARRY_SEE`, and 135 with a torch,
  `TORCH_SEE`, against the near band's 95; user, 2026-12-17: carrying a light should be
  an edge). Into someone else's light he's dazzled like anyone, his own or not. So a
  carrier is a light the stranger sees coming from far off, and gives a wider berth;
  his cone's strong band is drawn the longer for it.
  - *The lights*: the lanterns out front of the porches (`game.breakables.fragile`'s: shot, out
    for good), the campfires (by their fuel), and the lanterns the men on their rounds
    carry (every patrol's by default; a placement's `"lantern"` says otherwise). It's
    baked into his left arm (`tools/chars.py`'s "lantern" upper set, his gun put up
    meanwhile): hanging from the fist by its bail, swinging with his stride on the
    distance walked, as his legs do; a pose the set hasn't got (a smoke, a bandage)
    falls back to his gun's. A body never baked with one gets a small drawn lantern at
    his side instead. A carrier who falls, or goes for his gun in earnest, drops his
    lantern, and it lies there burning, lighting up his body for anyone passing. And
    the short ones: every shot's muzzle flash (0.09 s, lighting the shooter and all
    round him), a blast (0.45 s, wide), a match struck for a cigar or a lantern.
  - *Torches* (the roused men's: the night's own watch, ready for night work,
    carries lanterns. A placement's `"torch"`: Puente de Plata's guard at the old ore
    shed, the first light on the stranger's way in; a type's `"torches"`, the company's guards,
    strikebreakers and foreman, baked able to carry one; `tests/test_torches.gd`).
    Held up in his left hand over his hat (`tools/chars.py`'s "torch" set, built on
    the Colt's poses; the torch's head baked glowing, and its flame drawn live over
    it, at a point baked with every frame: tongues of red, orange and yellow that
    leap and sway, a spark going up now and then, `Night.Flame`), his pistol out in
    the other and his long gun slung
    (`Enemy.take_torch`: he fights close, 40-140 px, firing on the move). Its light
    isn't a lantern's even pool: white-hot round the flame, out to half its reach,
    then a long thin tail to 95 px (`Night.falloff`, the same curve in the shader),
    where a man's only half seen; hung higher (34 px), it leaps and sinks as it
    burns (a look only). A torch-bearer's on watch: no smoke, no drink,
    no dance; a throw, a bandage or hauling a body, he sticks it in the dirt a moment
    (his pistol's poses). He keeps it up through a fight, so the fight stays lit
    round him; a man with no pistol (or a body never baked with one: a drawn torch)
    drops it when he goes for his gun, as he would a lantern. There's no glass: it
    can't be shot out. Killed, he drops it burning in the dirt (70 px), and it
    gutters out 45 s later; the stranger can stamp one out as he puts out a lantern,
    and nobody goes to light a torch again.
  - *Putting one out*: E held 0.7 s beside a lantern lit, hung or lying (not while the
    knife has a man; an E box over it, "[hold E] put the light out" by the gun panel):
    silent, but he's standing in its light while he does it. A man at his post or on
    his rounds who sees a light gone out ("Who put the light out?", wary now) walks
    over and strikes a match at it, 3 s, and it's lit again. A shot-out one stays out.
  - *Its look*: one rectangle over the view, multiplied into the town beneath it: a
    cold moon blue, each light a warm ellipse on the ground (2:1, as the ground is
    drawn) in four hard steps, dithered (4x4, ordered) on the art's own pixels where
    they break up, the way the old games drew a light, not a smooth glow; the lamps
    and fires flickering (a look only), the colour of the world turned down. A map
    of where the buildings stand, made once from their sprites (each pixel the y of
    its building's middle, the frontmost on top), keeps a lamp behind a building off
    it: a man walking behind a house with his lantern lights the ground round it,
    never its roof. A light hung up off the ground (`Night.HANGS`: a lantern on its
    post or porch 42 px, one in a man's hand 22, the flames 20) lights the air up to
    its height as it does the ground under it, so the post, the arm, the lantern and
    whoever stands by it catch the light rather than standing black in their own pool.
    Ghosts, the HUD and the snow are over it. The cones lie under it
    with the town, so a far band only shows where a light falls across it (where
    he'd be seen that far); the band a man sees into the dark by (his near band, or
    the shorter dazzled one) is drawn the stronger, to read through the night.
    While a rocket's light is up (the signal rocket, the fireworks: `Night.skies`),
    that strong band is drawn on out across the far band wherever the light lets him
    see the stranger standing as far as by day (`VisionCone._sky_band`: `Night.reach`'s
    sum, asked of `Night.skylight` at nine points along each of the cone's rays and
    filled between, softening over 10 px at its edge), so a player sees at a glance how
    far the gang's eyes reach under it, and the band falls back as the stars burn
    down (`tests/test_rocket_cone.gd`). Only for the rockets: a lantern's pool in a
    cone shows only through the night as it always has, and a firework's wall shadow
    isn't drawn (a ray a point would be too many; the cone stops at walls anyway).
    Townsfolk the same for a killing (`Civilian._saw_it`): by day anyone within 200 px
    with nothing between sees one, whichever way he faces; after dark only if it's lit
    (a lantern, a torch, a muzzle flash, the fireworks) or within his near band. So
    the man at Puente de Plata's fireworks stand can be knifed in the dark with the
    yard's guests a few steps off.
    The lights go to the shader as a list of points (48 at most, those near the
    view), so it costs the same in a browser. With more than that on the screen (a
    party turned out, its torches all about the yard's lanterns), the short lights
    and the torches go first and then the nearest the stranger: it's the far lanterns
    at the edge of the view that go unlit on the screen, never in the game. The pools
    are worked out once for each of the art's pixels, into a light map the size of
    the view (`Night._map`, a SubViewport a world pixel to its pixel, through
    `shaders/night.gdshader`), and the rectangle over the town only looks its colour
    up there and multiplies it in (`shaders/night_show.gdshader`): a world pixel is
    three or more screen pixels across, so going through every light for every
    screen pixel did the same sum nine times or more (a full screen's thirty-odd
    times), 3-5 ms a frame at the party and more with its torches out. In the game
    a lamp's light doesn't carry through a wall (a line of sight from it); on the
    screen its pool still reaches round a corner onto the ground (only buildings are
    kept dark).
    How well lit a spot is (`Night.lamplight`) is asked at every look a man or a
    guest takes, twice (the spot looked at, and his own, for the dazzle), and a party
    has thirty-odd lanterns: so a look past what he'd see by day never asks, a pool
    that doesn't reach the spot is passed over on a box test, and a wall is looked
    for only between the spot and a light brighter than one already found.
  - *What the stranger sees* (`Night.sight_of`, `Actor.dark_seen`;
    `tests/test_night_sight.gd`). The dark hides the gang from the player too, only
    less: he looks harder than they do. Near him (`Night.SEE`, 150 px; their near band
    is 95) or stood in any light at all (a lantern, a torch, a fire, a muzzle flash, a
    match: the pools as the screen draws them, round corners and up the post), a man's
    seen as he is, from anywhere on the screen, so a carrier gives himself away. Further
    out (`SEE_SHAPE`, 280) he's a flat dark shape with the moon catching its top and
    its left side (`shaders/palette.gdshader`'s `shaded`), fading the further out he
    is, whole at the near edge, nothing at the far (`Night.shape_fade`), so a man
    walking off into the dark fades away rather than blinking out at the screen's edge
    (user, 2026-12-12): someone's there and which way
    he walks, not who, a guard, a drunk and a guest alike, and nothing on him: no cone,
    no "?" or "!", no suspicion bar, no outline through a wall. Past that, nothing at
    all, unless a light falls on him. A man a light's just fallen on stays seen a
    moment (`SEE_HOLD`, half a second, so a muzzle flash shows the shooter), and each eases from one
    band to the next over a quarter second (`SEE_EASE`). A voice still carries: a
    shouted line's bubble shows over a man the stranger can't see. A cigar's ember is
    all of him unseen, a point of orange over the dark at any range. Townsfolk,
    guests, the dead and the downed the same. A level's `"night": {"see": [seen,
    shape]}` stands over the two, and `--night-see=150,280` over that, to try numbers
    in a playtest; clouds over the moon would shrink both (`Night.moon`, none yet),
    and the dawn widens them to the day. Drawing only: nothing in the game asks it.
    Each man on the screen has his band worked out every third frame, in turns, from
    the lights gathered once a frame (`Night.drawn_light`): 0.2 ms a frame at the
    party with its 53 men and folk; a man off the screen is left as he was.
  - *The dawn* (`"dawn"`: [when, how long], game seconds; without one the night
    lasts; a test's `dawn` meta brings it on early; `tests/test_dawn.gd`): the blue
    goes grey and pink, then the sun's up, the lights count for nothing and a man
    sees as far as by day, everywhere. It comes on smoothly, never in a step: how far
    a man sees into the dark (`Night.reach`) grows from his near band toward his
    day's reach as the sky lightens, the whole way through (by `1 - dark_now()`, the
    dark easing out on a smoothstep), and his cone's dark band is drawn the same
    (`Night.dark_band`), widening out over the cone as it fades; a man dazzled by
    the light he stands in gets his eyes back as it comes, not all at once
    (`Night.dazzle`). The stranger's bands widen with it (`see_now`).
    *Lights out at sunup*: once it's as good as day (`Night.SUN_UP`, the dark under
    0.1: four-fifths of the way through), each man carrying a lantern or a torch gets
    round to putting it out 5-60 s on (`DOUSE_AFTER`, his own dice, `Night.dawn_rng`;
    not while he's in a fight), one by one about the place: a torch thrown down in
    the dirt, out, a wisp of smoke going up off it a while and its pitch glowing, and
    his long gun off his back again (`Enemy.put_torch_down`); a
    lantern blown out and put by, his hand back on his gun. Now and then he says so
    ("Sun's up.", "Hell of a party."). By day nobody goes to light a lamp again (a
    doused one, or a torch; a man already on his way leaves it be) and a party turning out takes up no torches. The porch
    lamps and the fires burn on into the morning: by day they light nothing anyone
    needs.
  - *A signal rocket* (`Night.rocket`, Puente de Plata's turn-out: see "A party's
    alarm in two steps"): a spitting streak up from its stand, and high over the yard,
    higher than the screen shows, a burst of white stars that hang and fall burning
    down. Its light (kind `"sky"`) comes when it bursts: a cold white pool 460 px
    across the yard, even, for 6.5 s, fading as the stars fall; from the sky, so no
    wall stops it in the game and no building keeps it off on the screen. Anyone
    standing in it is as good as in daylight. The party's fireworks are rockets too
    (see "A party's band and the dance", *Fireworks*): up in 1.4 s on a real arc
    (`Rocket._path`: off the stand like a shot, slowing as it climbs, its ground under it
    going over to its place, a small light running along that ground, `FW_TRACK_R`),
    bursting on the screen right over the ground they light (`Rocket.FW_HIGH`, 140 px; a wall
    close by between a man and the burst keeps him in its shadow, `Night.FW_SHADE`); a flash at the bang that lights all
    round as hard as day (420 px, 0.35 s), then their coloured stars' light, tinted
    their colour, 260 px for 4 s.
  - Not yet: moon shadows and clouds over the moon (short spells of deeper dark, on a
    timer like Silencio's squalls; `Night.moon` is there for them), and sound
    marks (a splash in the ford, steps on the boards showing an unseen man a moment). A dropped
    lantern is still drawn (a tin box on its side), not baked.
- Being seen fills a suspicion meter (faster when closer). A **?** means
  suspicious, **!** means alerted.
- **Noise**: gunshots (loud, per weapon) and standing footsteps (very short range).
- States: **Patrol / Guard** → **Investigate** (noise or a glimpse, look around,
  give up) → **Combat** → **Search** (last known position) → back to a wary patrol.
  When half the gang goes to look at the same spot, a man the others keep off it
  (standing within ~40 px, hardly moving, for a second) looks from where he is,
  rather than shouldering in for ever.
- **A body found, a scream** (`Enemy._found_corpse`, the `"scream"` noise;
  `tests/test_crowd.gd`): not the whole gang onto the one spot. Whoever finds a body
  first raises it with his mates within 220 px, but only three go to it (him and the
  two nearest it, `BODY_LOOKERS`); the next three go and look about the dark the
  other way, 50-130 px off from where they stood (`BODY_ABOUT`: whoever did it is out
  there somewhere); the rest stay where they are, wary, eyes on it. A man who sees
  the body himself, or hears a scream over it, once three are already off to it,
  goes and looks about, or stays put. A man who stays (a type's `"stays"`:
  Silverhand) never goes to look himself; he sends the nearest of his own ("See to
  that.") and keeps to where he is, kept there in a fight as the hangman is to his
  gallows.
- In combat bandits shoot with a reaction delay and aim error, keep their
  distance per weapon, and **run to cover to reload** — that is your window.
  An alerted bandit shouts and draws in nearby gang members.
- Each bandit has a personality: his own reflexes (reaction times vary about
  threefold between bandits) and nerve. On spotting the stranger he sometimes stops
  to point him out ("¡Allí está!").
- **Reactions** (the cinematic beats). Rounds passing within ~55 px, dirt kicked up
  within ~70 px, a wound, or a comrade dropping within ~180 px make a bandit react,
  each after his own short delay so a group never reacts in unison:
  - *point* and shout ("¡Allí está!"), held 1.5–5 s;
  - *flinch* with arms up, 1.2–2 s, often followed by backing off or dashing;
  - *cower* with hands on the hat for 2.5–4.5 s, then hide or flee;
  - *back off* out of the line of fire, gun up but not shooting, 2–3.5 s;
  - *dash* for cover and crouch there 2–4 s;
  - *flee* for 8–12 s, then catch his breath crouched out of sight.
  Death of a comrade always triggers a reaction from those nearby who see him fall.
  Wounded bandits stagger for almost a second.
- **Fear is local**: a round or a strike only frightens a bandit with no wall
  between him and it; a comrade's death behind a building only tells the others
  where the fight is. Gunfire he hears but can't see rattles him only if it's
  right on top of him (~75 px) or in view within ~300 px, checked again when his
  reaction is due, since he may have moved on by then. Bandits further off come
  to the fight without stopping for every shot. `tests/test_locality.gd` has the
  hero shoot it out on main street and checks nobody takes fright at a fight he
  can't see, no bandit fires into a wall, and at least half the bandits from far
  off reach the fight.
- **Morale**: every scare, wound and fallen comrade shakes a bandit. Fear is his
  nerve minus how shaken he is, so as the fight goes badly the gang breaks: more
  cowering, more fleeing. `tests/test_reactions.gd` checks reaction hold times and
  that a death always draws reactions.
- **Firefight**: each bandit takes a fighting position, preferring cover that hides
  him crouched but lets him shoot standing (barrels, crates, wagons, corners), not
  taken by a comrade. Behind cover he ducks, pops up, aims, fires and ducks again.
  He takes a moment to aim before each shot and often sidesteps instead of
  advancing. **He shoots back unless pinned**: a bandit who can see the stranger
  and hasn't fired for ~1.6 s stops what he's doing and fires; only rounds landing
  near him (pinned for 2.5 s) keep him ducking long. It's on the player to pin
  them down.
- **Hunting and flanking**: when the stranger slips out of sight, bandits head for
  where he was last seen. The first goes straight there. Any bandit whose comrades
  from nearby are already heading in the same way may (by his type's `flank`
  chance: Red Scarves 0.8, most 0.6, El Jefe 0.4, the poacher 0.3, the drunkard
  0.1) go round instead: the pathfinder steers clear of the routes already taken
  and he comes in from another side, ending just past the spot to cut off the
  escape ("¡Por atrás!", "Cut him off!"). Only real flanks count: from a clearly
  different side and no more than ~1.8x the straight distance.
  `tests/test_flank.gd` checks it (`NO_FLANK=1` runs the control: about half the
  groups go single file without flanking, about a quarter with it).
- **The gang's alarm**: a fight on one side of town doesn't go unnoticed on the
  other, but nobody there knows where the stranger is. Sustained gunfire (each of
  his shots 1, theirs 0.3, dynamite 6), every man downed or killed (5) and news
  brought by a survivor (8) build up a gang-wide alarm (it drains a little only
  after 30 s of quiet). The men out of the fight (over ~350 px from where he was
  last seen or heard) answer by stages:
  - *Uneasy* (12): they stop their rounds where they are and stand facing the
    trouble, wary (wider, longer eyes), muttering "¿Qué pasa allá?". Still at their
    posts: sneaking up gets harder, not impossible.
  - *Sending men* (35): each post of two or more sends a pair to see (the two
    nearest the fight), and again every 30 s while it lasts; a man alone holds his
    post. A scout cut down is a scout who never comes back: +10 more.
  - *Falling back* (a third of the gang down): the far men abandon their posts for
    the holdout furthest from the fight (cantina, bank, church or stable, from
    `town.json`), "¡Al cantina, muchachos!" (Puente de Plata's company men, with no
    Spanish: "To the bunkhouse, boys!"), run there and dig in behind its cover,
    facing the way he'll come. The stranger then has a held position to crack. The
    hangman and the captor at the pole (`Enemy.posted`) don't go: they keep their places.
  News travels with people: a man who runs from the fight runs to his comrades if
  there are any not back towards the stranger, and when he reaches them ("He's
  killing everyone!") they're on edge and the alarm goes up. Cutting him down keeps
  the far side in the dark. `tests/test_alarm.gd` covers the news, a few shots
  stirring nobody, the far side going uneasy, a pair sent and heading for the fight,
  a lost scout, and the fall back to the right holdout.
- **A party's alarm in two steps** (the map's `"turnout"`, Puente de Plata;
  `scripts/turnout.gd`, `tests/test_turnout.gd`). The party's men are those posted
  within its reach (the map's `"party"`), bar the forecourt's (`"keep"`: Silverhand,
  his door guards, the rurales, who stay by the house) and the detective (`"turns_out":
  false`: he goes his own way, following things up: see below); everyone else is the
  night's watch.
  - *A local stir*: trouble away from the party (a lantern out, a body found at the
    bridge or the mine head) is the business of the men near it; the band plays on.
    And a man of the watch keeps an eye out for his mates at his post (within 220 px):
    one dead where he can't see him (knifed and hauled off) is missed 20-30 s on ("Where's
    Jim got to?"), and he walks over to where his mate stood, to look. Once.
  - *The party turns out* at trouble in the yard: a shot the band doesn't cover heard
    by one of the party's men (a shot right beside a man, or once the music's
    stopped), a body found within the party's reach or a guest crying murder there, one
    of the party's men seeing him and opening up; or the gang's alarm at 35 from trouble
    anywhere. The music stops; the guests, the waiters, the band and the girls run into
    the big house and stay in for the night: whoever saw it cries murder and runs at
    once, and the rest, who've heard drunks' gunfire all night, first stop and look
    toward it 2-5 s ("What was that?"), sooner on their way if there's more (a scream,
    a body in sight). The foreman whistles (a type's
    `"whistle"`; "Turn out! Torches, all of you!"), and each man stops what he's at
    and looks toward it, making sure he heard it right and where from, 2-5 s (drunk,
    4-9 s); then he's struck a match and lit a torch, if he's one who carries one (a
    lantern put by), and is off; one at a call of nature or warming his hands at the
    fire leaves it (a torch-bearer has no hand for either). They go in parties of two or three, a torch-bearer at the
    head of each and the drinkers without one (drunkards, gamblers, the gunslinger)
    along with them, still drunk. Each party has a round of three spots (the map's
    `"spots"`, in a loop round the bridge: the east bridgehead, the deck, the toll, the
    ford's two banks, the powder hut, each party starting a step further on; the first
    two go first to where he was last seen or heard, if it wasn't the yard itself). At
    each they look about 8-12 s, swinging their torches round the dark, wait up to
    15 s for stragglers, and go on (at a run the first time, then walking); at the last
    they stay, a new post lit by their torches. Called away on the way (a noise, a
    fight), a man comes back to his party's spot after, and catches up. The whistle's
    an order: it takes a man off looking into the body that turned them out, not out
    of a fight.
  - *The rocket*: once he's sure of the whistle (2-5 s) the nearest man (not the foreman)
    runs for the signal rockets' stand at the yard's corner toward the bridge
    ("I'll get the rocket!"); nothing stops him but the stranger. A match, 1.6 s, and
    it's up (see "After dark"): the yard lit white for a few seconds. Cut down on the
    way, or caught up in a fight, and there's no rocket that night: one try. If every
    man's fighting, it waits for one who isn't.
  - *No foreman* (dead or down before it): no whistle, and it comes late and in
    pieces. A man who saw or heard it himself (looking into it, puzzled by the shot,
    or within 120 px of it) turns out in 3-10 s, the rest in 20-40 s as word gets
    round, the yard's men included; the rocket's sent for 20-30 s in.
    Silverhand, if he's on his feet, shouts the stragglers out 30 s on ("What am I
    paying you for?"). So the foreman is the man to kill quietly first: his round takes him out
    round the back of the bunkhouse, in the dark, every time.
  - *The detective follows things up* (a type's `"follows_up"`; `tests/test_detective.gd`).
    His round runs from the yard's west edge to the near end of the bridge and on down
    the bank, past the man below the bridge, to the rocks, and back up the dark west of
    the yard; every third time he's by the bridge he takes the long way: over the deck
    to the toll and back (a placement's `"crossing"`: points, the round's point it
    leaves from, how often), so he knows the far bank's posts too (from the toll he
    takes in the man at the ore shed), and the far bank can't count on him
    staying in the yard. He goes his own way, and what's out of place he goes to look at himself: quietly,
    at a walk, in the dark (no light; he's never dazzled), before anyone's the wiser.
    His eyes are keener (a type's `"keen"`, 1.5): he sees a light gone out, or a body,
    half as far again as another man. A light out he walks over and lights ("Lamps
    don't put themselves out."), and his round takes that spot in after. He knows the
    men at their posts as he walks past them, and coming by again with one gone (dead,
    and not lying where he can see him), he walks over to where the man stood ("He was
    here when I came by.") and looks about there 14-20 s, a few steps this way and
    that; finding nothing, he goes back to his round, wary. Once a man. A body he
    finds away from the party ("Murder. They'll want to know.") he takes back to it
    himself, for he's no whistle: he hurries to the foreman (or, with him dead, to
    Silverhand; else the nearest of the party's men), and only once he's within 60 px
    of him ("Turn them out. There's a dead man out there.") does the party turn out
    on his word; with the foreman dead, late and in pieces as ever. From the east
    bridgehead that's some 8 s. Called off on the way (a noise, a fight), he goes on
    with it after. The bridge's quiet killings are safe from the watch's local stir,
    but not from him: kill him before he finds it, or on his way back with it, and
    what he knew dies with him. (A body among the guests turns them out at once, his
    finding or anyone's.) His own dice (`Turnout.follow_rng`).
  - Its own dice (`Turnout.rng`), on game time. A meta `no_turnout` leaves it out.
- **The posse**: once seven or fewer bandits are left (a band of seven: more than
  one man's six shots), the survivors band together
  instead of waiting at their posts at the far end of town. The steadiest man (by
  rank, then whoever is nearest the others) calls "To me, boys!" and they gather
  on him; anyone mid-fight or mid-search finishes first and then falls in. They set
  off when all are within ~70 px of him, or after 30 s with whoever has come. The
  leader walks from street to street, always to the nearest of the spots they've
  seen least lately, so the whole town gets swept rather than the same streets
  twice; he pauses 1.5–3 s at each and waits up to 6 s for stragglers, who run
  for him first when far behind. In an alley too tight for the formation the
  others fall in behind him single file. The others keep their
  slots behind and beside him, each watching his own side (left, right, the rear)
  whenever they stop. A fight breaks the formation as usual, and once the search
  that follows is over each man falls back in on the leader. If the leader dies, the
  next man takes over. `tests/test_posse.gd` checks they gather, stay together,
  cover most of the town and re-form after a fight.
- **Cover that wears**: crates, coffins, barrels, water troughs and wagons stop
  rounds, but not for long: every round that hits one is damage to it (crate 9,
  coffin 8, barrel 12, trough 21, wagon 33; a Colt round 2, each pellet 1, so a crate
  takes five Colt rounds, or a coach gun blast that lands square plus a little more). Below about half it looks shot up (holes,
  raw splinters), and at nothing it's a heap of boards: no longer cover, nobody's
  way blocked, the cover points gone. A holed trough leaks: a dark puddle spreads
  out in front of it. Strong rounds go through thin wood, one point of damage
  weaker for it: a Winchester through a crate or coffin, a Sharps through a barrel
  too; troughs and wagons stop everything. Each hit cracks, and the last one brings
  it down with a clatter.
- **Things that break**: gunfire leaves its mark on more than the cover. Window
  panes (the glazed ones on the wooden buildings; the adobes' openings have none)
  shatter when a round strikes them at the height it's flying, a dark hole with
  jagged shards left in the frame and glass glittering on the porch; shut
  shutters take the round instead, and hide a broken pane when they close over it.
  A lantern hangs out front of every porch, lit; shot, the glass goes and it
  dangles askew. Tables of bottles stand on the saloon, hotel and cantina porches
  (the bottles go first, whisky in the dirt, then the table), with chairs that go
  over and then to pieces; clay water jars (ollas) by the adobe doors burst in a
  wet patch of shards. None of it is cover or in anyone's way: rounds break it and
  fly on (a separate collision layer only bullets see). Each break has its sound
  (glass, crockery, splintering wood). Dynamite clears everything near it, windows
  included, and it all goes on the mayor's list. Panes and lanterns are baked per
  building like the shutters (rendered with the building around them, keeping only
  what they change). `tests/test_fragile.gd` checks there's plenty about town and
  none of it blocks anything, each kind breaks step by step, a pane breaks only
  when hit at its height and not behind shut shutters, a blast clears the lot, and
  the mayor hears about it.
- **Signs, washing and bullet holes** (more of the same: no cover, but a fight
  leaves its mark, whoever's shooting). A painted board hangs on chains from an
  iron arm out front of most porches (WHISKY, ROOMS, BATHS, WANTED, COFFINS...): a
  round sets it swinging away from the shot, a damped pendulum over seven baked
  angles, settling in a couple of seconds; the third parts a chain and it hangs
  down from one corner till the carpenter rehangs it. Washing is pegged out on
  lines in the back yards and across three alleys (sheets, shirts, red long johns,
  towels, a skirt), flapping now and then in a gust: a round holes it and it
  flaps hard, the third tears it off the line into the dirt, and the hen women peg
  it out again once it's quiet. Rounds into a building's walls leave holes there
  for good (on the faces you can see; up to 150 a building, the oldest going),
  drawn with the building so they sort and fade with it: raw wood round them, or
  chipped plaster on adobe (the cantina, the adobe houses and everything in Cruz
  Verde: its walls, gates and buildings; `ADOBE` in `tools/gen_assets.py`). Windows and shut shutters still take their own rounds.
  `tests/test_signs.gd`.
- **Blast wounds** (`scripts/wounds.gd`, `tests/test_wounds.gd`): a blast (a stick, a
  keg or a crate of dynamite) marks the walls in its reach for good. Rays fanned out
  along the ground find the nearest place on each face it can reach, on the faces you
  can see only, as with the bullet holes; the bigger the bang and the closer the wall,
  the worse the wound. Soot blackens the face up from where it struck, widest at the
  foot; close enough (size 0.55 and up: a stick within about 40 px, a crate from
  further off) it knocks a ragged hole in it: mud brick and cracks round a breach at
  the foot of an adobe or the fort's walls, splintered board ends round one at knee
  height in planks (the bottom of a timber wall is mud-stained and reads as porch
  boards). Rubble is heaped in the dirt below, lumps of adobe or splinters. Another
  blast near an old wound makes it worse; twelve a building, the oldest going. It's
  only a look: the wall stops rounds and eyes as before, there's no new way through,
  nobody mends it and the sweepers leave the rubble be. The wounds are painted on a
  copy of the building's picture that clips them to it (so one by a corner never
  hangs in the air), over its shutters (a hole blown in a window) and under its
  signs and lanterns. Their own dice.
- **Patching up**: most bandits carry a bandage (`bandages`; not the bandidos or
  drunks). Hit and still standing, one may break off (`patch` chance, more likely
  the more rattled he is, less for a bold one): "¡Me dieron!", into cover away from
  the stranger, down on one knee for 8 s. One HP back (El Jefe and the old timer
  aren't made whole), no more limp or bleeding. He isn't shooting meanwhile, so it's
  a moment to flank or rush him; a leader counts it as trouble and orders covering
  fire. The stranger walking up on him in plain view (~100 px) breaks it off.
  `tests/test_bandage.gd` covers the stranger's bandage (time, interruption, two
  bars, none left), his blood trail and a guard following it to him, a bandit
  patching up (and bleeding on the way), one giving it up, and who carries none.
- **Downed, not dead**: about a third of killing shots (not dynamite, not the
  knife, not a shotgun at arm's length, and never twice for the same man) put a
  bandit in the dirt instead. He's out of the fight as far as anyone's counting
  (his gun falls, comrades react, the posse and the win count him out) but he's
  still there to hit: groaning, calling for help ("¡Ayúdenme!"), bleeding out in
  45 s. Every type, from bandido to boss, can be downed and will go for a downed
  comrade: the nearest one free (within ~300 px; the more rattled, the less likely)
  shouts "Hang on, amigo!", the others nearby lay down covering fire, and he runs
  to him, drags him by the collar into cover away from the stranger (a smear of
  blood behind them), kneels and bandages him for 10 s (long enough to be spotted at it). While he has hold of him
  the downed man presses the wound and his clock stops. Patched up, he gets up with
  1 HP, shaken and limping, his own gun back in hand. Shoot the rescuer and the
  man's left lying there, clock running again. Another round (or the knife,
  quietly) finishes a downed man. That's no sin on his record (see the funeral): a
  man in the dirt may yet come up shooting, and he's still the gang. His hurtbox lies along his body as drawn (the bake records
  where each fall leaves him, by direction: `meta.json` "lie"), so a round or the
  cursor on any part of him finds him, not just the spot where his boots were. The
  undertaker, padre and gunsmith leave him be till he's
  dead. `tests/test_downed.gd` covers going down, bleeding out, finishing him, a
  rescue (the clock stopped while he's held, up again with his gun), the rescuer
  shot mid-drag, the knife, no second time down, and real rounds aimed at the
  drawn body hitting it however he fell.
- **The last gasp**: a downed man with a pistol to hand (his own, if it's still lying
  by him, or a Colt he never drew; never a rifle or a scattergun) and the stranger
  close (~230 px) and in sight may push himself up on a straight arm, feet towards
  him, and fire. Slowly: over a second to come up, the hammer cocked audibly, then a
  round every 2.4 s, wide (twice his usual spread). One shot mostly, two or three now
  and then (no more than a derringer or howdah holds). Then he sinks back and lets
  the gun go: half the time it's the end of him, otherwise he's still down with 12 s
  gone off his clock and can still be saved. Not all of them try it: a chance per type
  ("gasp": gunslinger 0.75, El Jefe 0.65, the old timer 0.6, pistolero 0.55, bandido
  0.5 (there are so many of them), cowboy 0.45, down to a drunk at 0.25), cut to 0.6x
  while a comrade is near enough to come for him, and not tried at all while one is
  on his way, since a man who can hope to be dragged clear would rather wait. He makes
  up his mind when the stranger first comes in sight, and once more late, when nobody's
  come. But walk right up on him (~120 px) and he doesn't wait for anyone: help coming
  or not, he gets one more think, 1.6x as likely (at most 0.95), and a comrade on his
  way is let off. Play with `-- --gasp` to have every man who can try it. A round
  while he's up finishes him and isn't counted as shooting a wounded man. The
  propped-up poses are baked per pistol into each template's "full" animations
  (`full/<gun>/gasp_rise|aim|fire|sink|die`). `tests/test_lastgasp.gd`.
- **Hens** (for Corbucci, whose gunfights always had animals running through them):
  five hen houses stand in the back yards, two hens pecking about each, and crates
  of hens for market sit by the store, the feed store and the plaza. A round into
  a coop or crate lets them all out (four from a coop, three from a crate),
  bursting out in a flapping, squawking zigzag. Gunfire or a blast nearby sends
  any hen bolting away from it, and a man walking right up to one sends her off a
  few steps; after a few seconds she settles and pecks wherever she's got to. Hens
  are scenery only: nothing can hit them, they block nobody, and they keep their
  own dice so they never change how a seeded fight plays out. Sprites: three
  colours x eight directions x stand, two walk frames, peck and two flap frames.
  `tests/test_hens.gd` checks they keep to their yards when it's quiet, bolt and
  then settle at a shot, shy from a man walking at them, burst out of a shot coop
  or crate (once), and have no body to hit.
- **Seeing behind cover**: crouched behind something and holding still, the
  stranger is hard to make out; firing over it gives him away for a second (he
  rises to shoot, and there's the flash). Bandits in a fight within ~130 px see a
  crouched man over low cover anyway: they're watching for him. Calm guards don't,
  so creeping up behind crates still works. Once he's gone to ground behind a crate
  (or barrel, trough...) by where he was last seen, up to two bandits who can see it
  put rounds into it ("Splinter that crate!"); the rest carry on. `tests/test_cover.gd`
  covers the wear, the damage looks, the leak, which rounds go through what, the
  eyes, and the breakers.
- **Dynamite**: most of the gang's rank and file carry a stick (pistoleros,
  bandidos, riflemen, red scarves, the poacher, the old timer, the hillbilly and the
  drunks; not cowboys, gamblers, saloon girls, El Jefe or the gunslinger). They
  use it only when they believe they're being killed from one place: the stranger
  was just seen at a firing spot (see corner watching) he's killed **two or more**
  from, and has fired from in the last 8 s. A carrier 100-220 px off with no wall in
  the way, and none of his comrades within reach of the blast there, may light it:
  he shouts ("¡Dinamita!", "Fire in the hole!", or after Leone's *A Fistful of
  Dynamite*, "Duck, you sucker!" / "Giù la testa!"), winds up for 0.57 s and lobs it
  at where the stranger was seen, give or take. It arcs over crates (not walls),
  bounces, rolls to a stop, fizzing. One stick lit at a time, and 20 s after a blast
  before the next. Once it's lit, it's lit: shot dead winding up, he drops it at his
  feet and it blows there; winged, he lets go of it and runs. A drunk may throw it
  short or fumble it. On the ground a pulsing ring shows its reach (80 px), and
  bandits and townsfolk inside it run clear. The fuse runs 6 s from lighting,
  so 4-5 s once it's down: time to get clear. The blast hurts everyone in reach who isn't behind a
  wall: 8 within 32 px (death, flung back), 3 to about 56 px, then 1; a crate or
  barrel in between takes 2 of it. It blows nearby cover apart (crates, coffins and
  barrels near it, troughs badly, wagons only right by it), scorches the street,
  shakes the screen and is heard all over town (the saloon too, three shots' worth).
  It marks the walls it reaches, too (see "Blast wounds"). He can't throw it back or
  shoot it: once it's down, the thing to do is get clear.
- **The stranger's dynamite** (G; `tests/test_rally.gd`): Cruz Verde gives him one
  stick, and a dead carrier leaves his unthrown stick half the time. One at a time:
  with a stick on him, the next stays lying there till he's thrown his.
  Lit off his cigar, a wind-up (the gang's "throw"), and lobbed at the cursor, 40 to 230
  px; his own fuse is cut shorter (3.2 s from lighting). Officers see it land and run;
  the rest only now and then (35%). A hit in the wind-up makes him fumble it at his
  feet one time in four (always, if it kills him). The HUD shows his sticks after his
  bandages.
- **The peso** (Q; `tests/test_peso.gd`): the stranger rides into every town with
  three silver pesos, and a dead man's pockets give one up about a time in four (he
  carries five at most). Flicked off his thumb at the cursor (30 to 170 px; it goes
  over a crate, not a wall), it comes down with a clink heard about 140 px off and
  lies there glinting. The nearest of the gang in earshot who's at his post or on his
  rounds and calm (not one passing as townsfolk, not the hangman or the captor, not
  the posse) goes for it, alone: "¿Qué es eso?", a walk over, stooped 1.4 s with his
  eyes on the dirt (his sight cut to under half and narrowed), "¡Un peso!", and he
  walks back. The men of his post (within 100 px) stay put and turn to watch him go,
  which turns their eyes too. He's unaware the whole way, so it's a knife's chance,
  or a moment to slip past the post. The gang remembers money falling from the sky
  (within 120 px of the same spot, for 90 s): the second time he goes but says
  "¿Otra vez?" after and has a look round, wary; the third nobody stoops for it ("It's
  a trick!") and the whole post comes to see who's throwing it, suspicious and wary.
  A peso nobody hears, or one he gets to first, is his to pick up again. Its own dice
  (`Enemy.peso_rng`, `game.peso_rng`).
- **Habits** (`scripts/habits.gd`, a man's own as `Enemy.habits`; `tests/test_habits.gd`): a man standing his post,
  calm, with the town quiet 20 s and nobody of his post already off, has his habits.
  *A smoke*, every 60-150 s: ten seconds fishing in his pockets with his head bent to
  his cupped hand, a match flaring at about six (its scratch heard close by), his sight
  cut to a third and narrowed meanwhile ("smoke" pose: left hand at the mouth, the gun
  hanging low). Then he stands there 30-60 s puffing, an ember and a thread of smoke at
  his mouth, his eyes nearly his own again (0.85 of his reach and width while the cigar
  lasts). In every town. *A call of nature*, every 100-260 s,
  but not in a fight's towns (`game.flirting_ok`): off to the nearest wall 40-130 px
  from his post that he can walk to ("Back in a minute."), facing it with his back to
  the street (none handy: 70-100 px off, his back to his post) and his gun put by,
  somewhere decent: nobody within 90 px of the spot but the mates of his own post, and
  after dark out of the lamps' light (the dawn's doesn't count). At a party he goes further, 90-210 px, out past the
  tables and the lanterns, and even his mates count, so it's behind a house or into
  the dark, never by the dinner table
  ("relieve" pose), his sight cut short for 12-18 s,
  then back. His post stands empty meanwhile and he's a knife's chance at the wall. A
  mate of his post keeps count: gone over 40 s and the walk there and back (the knife
  found him), and the mate
  goes to see ("¿Pepe?"), to the wall the man went off to (not wherever his body's been
  hauled), and finds what there is to find. Anything that calls him off
  ends it. Their own dice (`Habits.habit_rng`).
- **A party's habits** (the map's `"party"`: a spot and a reach, Puente de Plata's
  yard and forecourt; `tests/test_party.gd`). Knobs, not one town's code, so another
  town could take them up. *A swig*, every 25-70 s for a man posted within the party's
  reach (not a `"sober"` type: the detective, the marksman): the bottle from his
  chest up to his mouth, his head back, 3-5 s, his sight cut to 0.4 and narrowed
  ("drink" pose, a green bottle in the free hand, the gun low in the other). Each
  drink may be the one (his type's `"tipple"`, 0.2 unless it says: a guard 0.25, a
  strikebreaker 0.4, the foreman and the gunslinger 0.1, Silverhand 0.05, a drunkard
  nothing more to lose, a `"sot"` already): he's drunk from then on, as a man placed
  drunk ("Hic!").
  *Talking*, anywhere in a party's town, every 30-80 s: a man at ease with a mate of
  his side at ease within 80 px falls to talking with him 8-16 s, the two turned to
  each other, a "..." over them and now and then a wave of the free hand ("talk"
  pose), each seeing 0.65 of his reach, until it's done or one of them's called away.
  A watchman posted on his own can be given mates to walk over to and talk with (a
  placement's `"visits"`; Puente de Plata's man at the graves): a man on his rounds
  stops for it.
  *A waiter's glass* counts as a swig (see Townsfolk, "A party's guests and waiters").
  *A round at the sky*: a drunk with a pistol (placed drunk, got drunk, or a drunkard;
  three rounds in it at least), every
  40-120 s, lets one off and whoops ("Yee-haw!"). It's a flash and a crack and nothing
  more: no alarm, nobody comes to look (`"revelry"`, `Weapon.salute`), so a shot at a
  party is nothing strange. Their own dice (`Habits.party_rng`).
- **The rabble** (`"rabble"` per type; `tests/test_rally.gd`): in a big fight, with
  eight or more of them in combat round the stranger, the rank and file given to it
  (drunks most, revolucionarios, soldaderas and bandidos often, a few cowboys,
  pistoleros and hillbillies) now and then stand in the open wasting it for a couple
  of seconds: a round loosed at the sky with a "¡Viva Villa!" (a salute pose: arm up,
  the gun at the sky; the round is spent and heard, nothing flies), or bawling the
  others on ("We got him now!") with a point. Not in a posse of a few, and never the
  officers or marksmen. Their own dice, so seeded fights stay as they were.
  `tests/test_dynamite.gd` covers who carries it, when it's thrown, the blast, and
  the dropped and fumbled stick.
- **Powder kegs and dynamite crates** (Cruz Verde; `scripts/charge.gd`,
  `tests/test_kegs.gd`): props that go up when hit, by anyone's round (the gang's
  strays too) or a blast close by. A **keg** (squat, near black, copper hoops and a
  white band so it isn't taken for a water barrel) fizzes and spits sparks for a
  second, then goes up: reach 110 px, nobody lives within 45. A **crate of dynamite**
  (the lid prised off, the red sticks showing) catches and burns for three seconds,
  flames and black smoke, then makes the biggest bang there is: 150 px, core 60. A
  ring on the ground shows the reach while it burns. The blast is the stick's, scaled
  up (fireball, debris, scorch, shake and noise), and any keg or crate inside it goes
  up a moment after (0.15-0.35 s): one can bring a whole row of stores up, or a gate
  keg the breach's. The gang mostly blunders on (one may shout "¡Pólvora!" for all
  the good it does him); officers (rank 2 and up: the coronel, El General) know what
  it means and run clear of its reach. Townsfolk flee. A round stops in a keg; it
  isn't worn down like other cover, and hiding behind one is a poor idea, since the
  gang shoots the cover he's behind. Kegs aren't mended. The sparks and smoke are on their
  own dice (`Charge.rng`), so a keg burning doesn't move the fight a test replays.
- **Corner watching**: the gang remembers where the stranger shoots from. Each shot
  is filed under a *spot*, a loose cluster: within ~90 px of its centre or ~50 px of
  any place he's fired from there, so the two corners of a small house, or turning
  from side to side, are one spot. A burst counts as one *peek* (a new one needs
  1.5 s without a shot). Once he's peeked from a spot twice, up to two bandits who
  can see one of its firing places from where they stand, within their gun's reach,
  hold their aim on it (sometimes calling "Watch that corner!"), standing ready
  instead of ducking or giving covering fire. If he shows within ~45 px of it they
  have him: almost no reaction time, already aimed, and a moment in which nothing
  pulls them off the shot. Everyone else carries on as before (flanking, closing
  in), a watch lasts at most 10 s, then that man moves again and won't settle to
  watch for 8 s, and a spot unused for 35 s is forgotten. Kills from each spot are
  counted too, for the dynamite to come. `tests/test_corners.gd` checks the loose
  spots, that nobody watches before the second peek, that no more than two do and
  the rest keep moving, that a watched corner is met almost at once, and that a new
  spot has nobody ready for it.
- **Reinforcements**: five more of the gang (two bandidos, a pistolero, a cowboy and
  a red scarf; `reserve` in the town data) drink in the saloon, out of the story
  until something brings them out. Gunfire within ~450 px of its door heats it up
  (about a shot each, cooling a quarter a second): around seven shots in a short
  while and they come. Or a runner: once a fight has gone on 3 s, a man breaks off
  from it and runs for the door shouting "¡Al saloon! ¡Refuerzos!", not stopping to
  shoot: the weak ones first (bandido, pistolero, drunkard), nearest the door, never
  the one with the stranger in his sights. Shoot him and the next goes 15 s later.
  When they rally there's a warning ("¡Vámonos, muchachos! The saloon empties!"),
  the saloon's shutters slam, and 2.5 s later they spill out of the door one every
  0.7 s, already fighting, making for the last place the stranger was seen (or the
  shooting). Silence all 25 on the street before then and the town is won; once
  they've rallied they have to die too (the count goes up as they come out).
  When it's over each goes back to a spot of his own out front of the door (a
  reachable one: they once all made for one point against the saloon wall and
  jostled there for good, corking the gap beside it). And a bandit stuck behind a
  comrade standing still asks him to step aside for a moment, instead of
  re-planning the same way through him.
  `tests/test_reinforcements.gd` checks a quiet win brings nobody out, distant
  gunfire doesn't stir them but gunfire outside does, that all five come out and
  must be killed, and that a runner is sent, can be stopped, and the next one
  brings them. (`no_reserve` leaves them indoors for tests of the street fight.)
- **Bounding**: before breaking position to move more than ~40 px, a bandit calls
  "¡Cúbreme!" / "Cover me!" (leaders always, others half the time) and the
  comrades holding positions nearby lay down fire while he sprints.
- **Leaders' orders**: El Jefe and the riflemen order "¡Fuego!" / "Covering fire!"
  when the stranger has gone to ground or a comrade is fleeing, cowering or
  reloading. Everyone nearby with a view of his likely position blazes away at it,
  seen or not, faster and looser than aimed fire; the leader either moves up under
  it or leads the shooting. Covering fire, harassing shots and panic shots all need
  a line to the spot: nobody shoots at walls, and a man who loses his view mid-burst
  ceases fire.
- **Panic shots**: a bandit running, dashing or backing off may loose a wild shot
  back over his shoulder.
- **A reason to shoot**: the gang shares when anyone last saw the stranger or heard
  him fire. Covering fire, "Cover me!", leaders' orders and panic shots need that
  to be fresh (under 5 s). Blind suppression tapers as the sighting ages and stops
  after ~2.5 s without one. From 5 to 12 s only one bandit at a time takes a lone
  harassing shot at the last known spot, about every 3 s; after that, silence until
  someone sees or hears him again.
- **Fire with fire** (`tests/test_returnfire.gd`): the stranger fires from somewhere a
  bandit can't see (one of theirs shot at round a corner): unless it's frightened him
  (a reaction coming), or he's busy (watching a corner for him, reloading, empty,
  finishing him off, standing about with the rabble), every bandit who hears it close
  (in the fight already, or near enough to join it) answers it, on his own, no order
  needed. He puts rounds for 2-3.5 s into the corner the stranger's behind
  (`game.corner_near`: his spot if there's a view of it, else his freshest blood in
  view near it, else the nearest open ground by it in view, the one furthest round
  towards him: the edge he'd come out of), so it's still never a wall. It takes him a
  moment to swing round and find it (0.6-1.2 s by his reflexes, never under half a
  second), it stops with the rest of the covering fire once nobody's seen or heard him
  for 2.5 s, and he won't do it again for 6-9 s after. The corner watchers keep their
  guns still on their corners instead. Its own dice.
- `tests/test_tactics.gd` runs a standing firefight and checks that free bandits
  shoot within a few seconds, that cover calls, leaders' orders and panic shots
  all happen, and that the shooting dies down once the stranger vanishes.
- **Spreading out**: each bandit joining a fight takes his own flanking angle and
  holds a spot around the stranger at his weapon's range, instead of filing in behind
  the others. Comrades push apart when they get too close, and a bandit holds fire
  and sidesteps when a comrade is in his line of fire.
- **Reading the fight**: a bandit reloading is plain to see — gun raised to load,
  the coach gun broken open — and he often shouts "¡Recargando!".
- Enemy aim and rate of fire are tunable at the top of `scripts/enemy.gd`
  (`AIM_SPREAD`, `AIM_SPREAD_SHOTGUN`, `CADENCE_MULT`).
- Bandit types live in `data/enemies.json` (see *Bandit types* below).
- 2:1 isometric diamond tiles. Sprites are rendered at 3× detail (96×48 px per tile)
  and shown through a close camera (about 13 tiles across) in a 1280×720 view, scaled up by whole numbers with no smoothing, in a
  maximised window.
- Buildings are solid (no interiors in v1). They fade when the hero walks behind them.
- **Town** (64x64 tiles, laid out by `tools/make_town.py`): a main street, north and
  south streets, two cross streets, a plaza with the gallows and alleys between the
  buildings. Saloon, hotel, bank, sheriff, general store, barber, undertaker,
  assay office, feed store, an adobe cantina, a church with a bell tower, stables,
  a water tower, adobe houses and boot hill; wagons, crates, barrels, troughs,
  hitching rails, cacti, tumbleweeds and mud. 25 bandits.
- **Seeing through buildings**: a building fades when it hides the hero or when
  he aims at it; anyone else hidden behind a building shows through as a
  silhouette: red for known bandits, pale for the hero, and a neutral bone
  colour for townsfolk and for anyone still passing as one.

## Look and feel

- Palette: bleached sky, ochre dust, burnt sienna wood, bone-white adobe,
  deep brown-black shadows, Corbucci red accents. Hard midday sun with long shadows.
- Black-powder smoke: every shot leaves a cloud that hangs and drifts on the wind;
  the coach gun leaves a wall of it. Missed rounds kick up dirt, and wall hits throw
  splinters and dust and leave bullet holes.
- Each gun has its own carry pose so it reads at a glance: the Colt held out at arm's
  length, the coach gun low at the hip, the Yellow Boy shouldered with its brass receiver.
- Pace: unhurried. Walk speeds and bullet speeds are deliberately slow.
- Post-process: warm grade, vignette, film grain.
- Presentation: a title card in the style of the films' opening credits and a
  church bell. If a bandit lays eyes on the hero before he has fired a shot, the
  game slows briefly while an extreme close-up of his eyes crosses the screen
  (1.7 s, counted in unscaled frame time so headless tests stay deterministic).
  The stranger's portrait in the HUD's corner is painted the same way
  (`paint_portrait` in the `ui` step): head and shoulders against a dusk sky, the
  flat brim's shadow taking his eyes, stubble, the cigar, the duster and bandolier.
- The game's face outside the game, baked by the `ui` step into `assets/brand/`: the icon
  (`paint_icon`: the stranger's hat and shoulders black against a banded setting sun on a
  dusk-red tile, drawn at 4x and scaled down so the hat still reads at a browser tab's
  16 px) is `config/icon`, so it's the window's, the Mac app's and the browser tab's; the
  splash (`paint_splash`: the eyes close-up across the top, the title card's SUNDANCE and
  its last line, the stranger small against the sun going down) is the boot splash, shown
  hard-edged on the title's dark brown while a desktop build starts and while the browser
  loads. The web page itself takes the same brown and a gold-to-rust progress bar (the Web
  preset's `head_include`). The Windows exe keeps Godot's icon: changing it needs rcedit on
  the runner (`application/modify_resources`).
- The stranger dresses for the place. His usual colours are enemies.json's
  `player` palette, a dust-brown duster (San Miguel, and any level that says
  nothing); a level may give its own (`"stranger"` in levels.json, slot by slot over
  those), painted by the palette shader, so it costs no re-bake. Cruz Verde has him
  in the tan suit of the Swedish gun-seller in *Vamos a matar, compañeros*, Paso
  Esperanza in Corbett's slate grey and black hat from *The Big Gundown*, Silencio
  in Silence's black from *The Great Silence*, dark against the snow, and his own
  funeral in the black suit and white shirt he was laid out in, a little grey in
  the face. At Puente de Plata he's Van Cleef again by night: a slate frock coat, a
  white shirt, a black hat with a thread of red in the band, the hair gone grey
  (chosen 2026-12-13 from mock-ups of Django, Van Cleef and a night-blue coat). The `ui`
  step paints a portrait for each dressed level (`portrait_<id>.png`), and the
  HUD shows the one for where he is.
- Sound: gunshots are loud and echoing, like the films: a hard crack, a saturated
  powder blast and a low boom, then a long stereo canyon tail whose echoes bounce
  left and right (three takes per gun, no pitched "pew"). Gunfire carries across
  town. The mechanics are heavy and clear: the Colt's four cocking clicks, the
  hammer falling on an empty chamber, the loading gate, the Winchester's lever, the
  coach gun's hinge and snap, brass tinkling onto the boards, spurs jingling. The
  hero's own sounds play at full volume; a compressor and limiter on the master bus
  keep firefights punchy.
- Music: composed and played by `tools/music.py` (its own melodies, nothing borrowed),
  after *The Great Silence*, *Il Mercenario*, *Vamos a matar, compañeros* and *The Big
  Gundown*. Pop sounds wrong here: no backbeat, no bouncing octave bass, no chord every
  half bar. What works is a held low note, long tones with space around them, slow
  walks down a minor key, and drums that roll and swell into a downbeat. A level's score
  is one piece in layers that loop together (`Music`, an `AudioStreamSynchronized`),
  every layer in the same bars and chords so any of them can come up mid-phrase. It
  always plays, quietly, under the wind; it isn't a cue that only comes with trouble.
  Silencio's (at 66, 32 bars, 116 s round) has three:
  - *snow*, always: piano rocking in eighths, then quarters under a hummed voice, then
    the tune on the piano's top like a music box, then nearly nothing; strings under all.
  - *unease*, while a gang's alarm is past uneasy, a man's investigating or searching, or
    the gold's been missed or is in the stranger's hands: plucked low strings walking in
    quarters, a timpani heartbeat, a thin high string and a low guitar note now and then.
    It comes up over 4 s and stays 15 s after the trouble.
  - *fight*, while a bandit's in combat or shooting at the other gang, or for 3 s after any
    shot (so the first one brings it at once): timpani driving in
    eighths, strings sawing under it, a bell at each phrase, the soprano crying the tune
    high (a male choir the other times round). Up in 1.5 s, it stays 10 s after.
  When he dies the whole score fades and only the wind's left; when the job's done it
  settles back to the snow.
  Each layer has a part (`role` in meta.json's `music`): *always*, *calm* (only while
  no fight's on), *unease* and *fight*, so a town takes whichever it needs.
  Cruz Verde's (12/8 at a dotted crotchet of 80, A minor walking down to E, 32 bars,
  72 s round) is tension till the shooting starts, then all action, in two layers:
  - *tension*, the calm, while the fort sleeps and he creeps in. It's mostly silence:
    a sound, then nothing for two to six seconds but the wind and the hall dying away,
    then another (`CRUZ_QUIET`): a low string plucked once and left to ring, two or
    three jaw-harp twangs, a few ticks of a clock and stopped, the chapel bell, a
    whistled fragment, a lone high note on the guitar, low strings swelling for two
    bars and cut off dead, a timpani roll that swells into no hit at all, a high
    string trembling and cut. It drops out in 2 s when the shooting starts and comes
    back once the fight's been over 10 s (the lull before the last waves).
  - *battle*, the fight: the picked guitar and the low string tolling, the bass
    galloping in threes with low strings, military
    drumming on every eighth with flams on the strong beats (no backbeat), timpani on
    one and three, rasgueados, two trumpets in thirds on the battle tune, the chapel
    bell clanging, a men's choir on the second and fourth phrase, the gang shouting.
  Paso Esperanza's is pieces played in turn, not layers (`"pieces"` in meta.json,
  through an `AudioStreamInteractive`), since there the game knows when the fight
  comes: the first wave walks in 25 s after he's in town, word of it at 10 s. All at
  132 in E minor:
  - *build* (12 bars, 22 s), played once from the moment he rides in (the picker and
    loadout have only the wind): a low string pulsing in eighths like a slow train, a
    heartbeat, a high string; at 10 s, with the word, a **bugle far off**, the federales'
    own call on a bugle's open notes, answered from the other side with another call,
    then both again, nearer each time (louder, brighter, less of the hall), the army
    closing in by ear, over a quiet snare and the choir swelling onto B. (Climbing
    strings, hammered piano octaves and a tremolo guitar were tried under it: none
    beat the bugles.)
  - *hold* (4 bars, looping): B held, timpani and snare rolling, till the first soldier
    sets foot on the map (`Director.arrived`), however late a pause or a slow frame
    makes him. It's quieter than the action, so the arrival lands as a blow.
  - *call* (2 bars): on the next beat, the **bugle up close** over a roll, running into
  - *action* (64 bars, 116 s, looping to the end; A A B C A B C A): strings chugging in
    sixteenths like the engine, bass in eighths, timpani on one and three, military
    snare with no backbeat, whips at each phrase, two trumpets in thirds on the tune
    and the calls, the twang in the gaps, an anvil, the men's choir and the soprano on
    the C phrases, the gang shouting.
  - *won* (on the next bar once it's won): the trumpets close it on E major, a bell.
  His death fades it out, as everywhere.
  San Miguel's (the first town, so the game's own theme: 12/8 at 76, G minor, 32 bars
  A B A B, 101 s round) has Cruz Verde's two parts, but its tension never stops: a
  gang holds the town and a man hangs at noon. The theme climbs a fourth and a fifth
  to a held note, then the same a step down, twice, and home (`SM_THEME_A`, `_B`).
  - *tension*, the calm: the picked guitar and the low string tolling, a clock ticking
    every beat, the jaw harp every other bar, the bell at each phrase, a high string,
    timpani swelling into the next; over it the theme whistled, and the second time
    round twanged low on the guitar.
  - *battle*, the fight: Cruz Verde's band (the galloping bass, flammed snare,
    rasgueados, whips, bell, choir, shouts) with the same theme on two trumpets in
    thirds, the twang doubling them an octave down on the third phrase.
  Puente de Plata's (12/8 at 70, D minor walking down to A, 32 bars, 110 s round) is
  night, unease and fight, its own tune (`PUENTE_TUNE`) running through them:
  - *night*, the calm, in Silencio's way: a nocturne. The piano rocks slowly in dotted
    crotchets under high strings (never low ones); in the first phrase a man whistles a
    call on this bank (`PUENTE_CALL`, soft, little breath on it) and the far bank
    answers on the piano's top a bar later, each pair a step lower (D minor, C, B flat,
    A); then the piano holds root and fifth while a voice hums the tune's B phrase from
    across the river; then the tune's A phrase on the piano's top like a music box;
    then nearly nothing, a chord and a high note late, the call once more far off with
    nobody answering, and crickets.
  - *unease*: the piano's bottom tolling on one and four, a slow heartbeat on the
    timpani off the beat, a high minor second struck now and then, the call low on the
    piano, a high note stuck and running down, a high string trembling every eight bars.
    (Three directions were auditioned for the night and unease, 2026-12-13: this
    nocturne, a lone guitar with a harmonica and the mine's little bells, and the call
    whistled across over a music box. The call's whistle and music box came out
    raspy, so the call joined the nocturne on a softer whistle and the piano.)
  - *fight*: Cruz Verde's band (the galloping bass, flammed snare and no backbeat,
    rasgueados, timpani, shouts), the mine's bell at each phrase, the tune on two
    trumpets in thirds.
  The company's band plays its own piece in the yard (`puente_vals`, round and round,
  77 s): a vals at 150, A minor lifting into A major for the second strain, the
  fiddle on the tune sliding into its notes, the cornet answering in the gaps and
  taking the tune an octave down the second time round, the fiddle over it, then the
  two in thirds; the guitar on the bass on one and the chord on two and three; no
  drum; dry, a band in a yard at night. It's heard where it's played (see Townsfolk,
  "A party's band and the dance"). The score makes way for it: the nearer he is to a
  band that's playing, the quieter the whole score goes (`Band.duck`, `Music.ducked`,
  over 1.5 s), and none at all within half the band's reach; it's back once the band
  has stopped.
  The funeral's is pieces in turn, like Paso Esperanza's; a score in pieces says in
  meta.json where it starts, which piece runs into which, which happening brings
  which piece and from which, and how each switch waits (`PIECE_SPECS`).
  - *march*, from the moment he's in the box, round and round (16 bars at 52, 74 s)
    under the sermon however long his record takes: Chopin's funeral march (1839, out
    of copyright), low and slow on a pump organ (two reeds a hair apart, the bellows
    breathing), a muffled drum, a low piano on the bass, the bell each fourth bar; the
    organ has the tune the first time round, the piano an octave down the second.
  - *suspense*, on the next beat after his first blow on a nailed lid (a lid that
    won't give counts): a heartbeat quickening from one a second to three, a clock
    gone too fast, a high string trembling a semitone higher every couple of seconds,
    the organ's chord sliding out of tune, a snare swelling; 16 s, as long as the
    earth takes. Then the *brink*, its end held round and round, while the lid holds.
    With no nails he's out at the first blow and there's none of it.
  - *rise*, the instant the lid flies off: one blow of the whole band, the choir's
    shout, the bell; into the
  - *fight*, a finale on the music of every town he crossed, since they're all at his
    funeral (12/8 at 84, 56 bars, 160 s): San Miguel's theme made heroic (G major, the
    flat seventh of the westerns: its B flats and E flats raised), its second half,
    Cruz Verde's battle tune in G minor, Paso Esperanza's bugles traded across the
    field over D, Silencio's tune sung high by the soprano with the band light under
    her, Puente de Plata's tune on the company band's fiddle with the cornet a third
    under it (the band full again under them, its last chord the D that leads home),
    and San Miguel's theme again with the twang. Cruz Verde's band throughout.
  - *won*, on the next bar: the trumpets close it on G major, the bell.
  - *buried*, the moment the earth's in: the march's last chord on the organ and the
    bell, three times. His death leaves this one playing; shot dead in the fight, the
    score fades as everywhere.
  `tests/test_music.gd` covers the towns' scores and their rules. The layers are Ogg
  Vorbis (about 185 kbps, under 3 MB each), imported to loop. Silencio's fight layer
  suits its hush; the other towns' firefights want more drive, action rather than lament.

## Bandit types

All bandit types are data in `data/enemies.json`, shared by the game and the art
generator:

- **Templates** are body shapes (duster and bowler, poncho and sombrero, vest,
  shirt and suspenders, frock coat and top hat, saloon dress...), baked once each.
- **Types** pick a template, one or more **palettes**, a **loadout** and behaviour
  knobs: `hp`, preferred `range`, `cadence` (pause between shots), `aim` (spread
  multiplier, higher is worse), `speed`, `reflex` and `nerve` ranges, leader `rank`,
  `cover_call` (chance to shout "Cover me!"), `fires_on_move`, `draw_sidearm`,
  `flank` (chance to go round when hunting), `bold` and `opportunist` (0-1, below)
  and their own `shouts`. Anything not
  given comes from `defaults`.
- **Placements** in `data/town.json` may override any field for one bandit (a fixed
  `palette` index, a braver nerve), except the loadout, which is baked per type.
- **Palettes are free**: recolourable parts are baked in neutral grey with a slot
  map, and a shader paints each bandit, so variants cost no art.
- **Long gun and sidearm**: a bandit carrying a rifle or coach gun plus a Colt uses
  the long gun until it runs dry mid-fight, then (by `draw_sidearm`) throws it down
  and draws the pistol rather than reloading.
- **Random loadouts**: a type may list weighted `loadouts` instead of one fixed
  loadout; each bandit picks one when the town is built (the art is baked with
  every gun on the list). Saloon girls carry a derringer three times in four, a
  Colt otherwise; one pistolero in ten has a sawn-off. An option can bring its own
  knobs too (the sawn-off pistolero's range, flanking and firing on the move), so
  he fights the way his gun wants.
- **Within reach**: a fighting position, in cover or in the open, is never further
  from the stranger than the bandit's own gun reaches, so a derringer has to come
  close.

| Type | Look | Guns | Character |
|---|---|---|---|
| Pistolero | poncho, sombrero (3 serapes) | Colt, now and then a cut-down Rolling Block under the poncho | rank and file, often breaks under fire |
| Bandido | peasant whites, straw sombrero, bandolier, coloured sash (3) | Colt Navy (cap-and-ball), now and then a Champion too | 1 HP, poor aim, thin nerve, slow to react; dangerous for six shots, then an age reloading |
| Cowboy | vest, bandana (3 palettes) | Colt, a Champion slung for one in four | steady mid-range gunman |
| Rifleman | duster, bowler (2) | Winchester (a Henry for one in three) + Colt | good shot, leader (orders covering fire) |
| Red Scarf | vest, red scarf | coach gun + Colt | rushes in, fires on the move |
| El Jefe | red duster, sombrero | coach gun (the Spencer pump for one in three) + Colt | 4 HP, nerves of steel, leader |
| Drunkard | shirt, suspenders, slouch hat (2) | Colt, now and then a Champion | wild aim, slow, scared, slurs |
| Gambler | frock coat, top hat (2) | Remington derringer | quick hands, cool head |
| Saloon girl | dress and shawl (3) | derringer (3 in 4) or Colt | opportunist, passes as townsfolk until something's up |
| Poacher | buckskin, fringe, coonskin cap, beard (2) | Sharps 1874 | sniper: very long range, deadly, slow single-shot reload |
| Old timer | old cavalry coat, slouch hat, white beard (Union / Confederate) | howdah pistol | 3 HP, slow, unshakeable, "Seen worse at Shiloh!" |
| Gunslinger | black (or tan) vest, red scarf, flat hat, two holsters (2) | a pair of Colts | bold: walks in shooting, fast, scorns cover, "Draw, stranger!" |
| Hangman | black hood with eye holes, dark shirt, suspenders | Colt | San Miguel's hanging only: keeps to the gallows steps till the man is dropped, and fights from them after |
| Hillbilly | bib overalls, straw slouch hat, beard (3) | sawn-off | 3 HP, closes in fast, fires on the move, "Git off my land!" |

**Opportunists** (`opportunist`; saloon girls 0.85, with low nerve) shoot while
the stranger's attention is elsewhere, quickly, without lining up long. When he
turns his gun her way (aiming within ~20 degrees, in sight, within ~260 px) or
comes within ~70 px, she wavers after a moment: backs off, ducks for cover or
flinches, then tries again from somewhere else; never twice within 3-5 s. And
she won't stand and shoot it out while he has her in his sights.
`tests/test_opportunist.gd` holds the hero still, aiming at her and then away:
she must waver only when aimed at and shoot more when he looks away; a cowboy
never wavers just for being aimed at.

**Bold** bandits (`bold`, the gunslinger has 0.8) fight differently: near misses
pin them down only briefly and shake them less; they seldom flinch, duck, back off
or run; they often skip cover and pick a fighting spot near the close end of their
range, never give ground, and their sidesteps close in while they keep shooting on
the move. With a pair of guns, the left usually follows the right quickly
(bang-bang), and if he can see the hero while reloading he comes back out as soon
as one gun is full. Blind suppressive fire keeps a steady floor (0.45 s) whatever
the type, so a quick-handed bandit can't fill the air at nothing.

The **Remington double derringer** (1866) has two stacked barrels, cocked per shot,
short range and damage 1; its barrels tip up to reload. The **Sharps 1874** is a single-shot
falling-block buffalo rifle (damage 3, the longest range, reloaded after every shot).
Its big .50 goes **through a wall** (`"walls"` in its data, `Bullet._through`): at a wall
the round measures how much of it lies along its path, and if that's no more than a tile
of mud brick (the town and fort walls, a gate post) or two and a half of planks (a boxcar,
the tender), give or take 0.4 for a slant (`Bullet.SLANT`: a wall crossed at up to about
45 degrees, but never the narrowest house, three tiles), out it comes on the far side, a hole on both faces, one point of damage the
less; and that was its one wall, the next stops it. Every house is a solid block three tiles
deep or more, so none is ever shot through end to end, only across a corner. The round
past the wall cracks by whoever's there like any near miss. It goes **through a man**
too (`"men"`: 1): on into whoever stands behind him, a point the weaker, and no further,
so two in a line both go down to one round. Anyone's Sharps does it, the
poacher's and the woodsman's too: a thin wall is no hiding place from them. The stranger
can buy one (4 points, 12 rounds to ride in with) or take it off them. `tests/test_sharps.gd`.
The **howdah pistol** is a two-barrel .577 break-action hand cannon (damage 2 per
barrel, both can go at once). The gunslinger's **pair of Colts** holds twelve: the
chambers alternate between the guns, so he fires right, left, right, with only a
short pause between; he reloads one gun at a time, the right first while the left
sits holstered, then the right put away and the left drawn (`"swap"`, 1.6 s, only if
both want loading), and each round goes in slower than a Colt's (0.6 s to 0.5) with a
second gun to mind, so the twelve take about 2.4 times one Colt's six (`tests/test_gunslinger.gd` pits one against a pistolero under fire). The stranger
can ride in with a pair too, for 7 points (the hero wears a second holster for it, in every
level): it can't be fanned, it reloads the same slow way, and given up for another gun
it lies in the dirt as a pair, loaded as it was, for him to take back; a dead
gunslinger's still come apart into two single Colts. His gun panel shows both cylinders,
the left gun's on the left and the right's on the right, each turned to its next chamber,
with the hammer bright on the one to fire next. `tests/test_pair.gd`. The
**Colt Navy 1851** is the old cap-and-ball revolver the bandidos carry: six shots,
damage 1, a fog of black-powder smoke, and no cartridges. Each chamber is charged
with powder and ball, rammed and capped, so a full reload takes about 11 s (a
Colt's ~4.5): empty, a bandido is a sitting duck. It leaves nothing for the
stranger to take. Revolver reload steps are data (`eject`, `insert` per gun). The
**sawn-off** is a double 12-gauge cut down to a pistol grip and stubby barrels: the
coach gun's shells and volley, a much wider pattern (15 degrees) that is spent by
~115 px, and a quicker reload. It's carried at the hip like the coach gun, and a
blast from it up close throws a man back just the same (`tests/test_hillbilly.gd`
checks a hillbilly closes to its range and fights nearer than a cowboy). The
stranger can take one up off a dead hillbilly for his shotgun slot, or ride in with
it: murder in a doorway, useless across the street (`tests/test_pickups.gd`).

Guns are data too (`Weapon.DATA` in `scripts/weapon.gd`): an action type (revolver,
lever, or breech for anything that opens to load), stats, smoke, and for breech guns
the barrel count and each reload step's time and sound. A new breech gun is a data
entry plus a model and poses in `tools/chars.py`. `tests/test_types.gd`
checks the type data against the baked art.

### The revolutionaries

Up from the south for Cruz Verde (and three of the five drinking in San Miguel's
saloon reserve): no modern kit, and a worse, older arsenal than the gang's. Most of
them carry revolvers (the Navy above all); the long guns go to fewer of them and are
cast-offs (see "The revolution's arsenal" below).

- **Revolucionario**: white campesino cottons, two bandoliers crossed over the chest,
  a striped serape over the left shoulder, a big straw sombrero; mostly a Navy or a
  Colt (8 in 11, and a Champion slung for one in four of those), else a Spencer, a Springfield or an escopeta with a Navy to fall
  back on; 2 HP; "¡Tierra y libertad!".
- **Tirador**: the same in plainer cloth, with a long eye: a Springfield (less
  accurate than it should be, in his hands), a Spencer, or a captured Winchester (or Henry).
- **Sargento**: bearded, sashed, coach gun (or a Spencer) and Colt; calls the orders
  (rank 1).
- **Soldadera**: a woman of the revolution in a long dress, crossed bandoliers and a
  sombrero; a Navy or a Colt more often than not (now and then a Champion with it), else a Spencer or an escopeta.
  (Not the saloon girls: they're still about.)
- **Coronel**: an olive tunic with two rows of brass, a red collar, gold epaulettes, a
  kepi, a cavalry sabre at the hip (for show) and a Colt; 3 HP, rank 2.
- **El General**: Cruz Verde's boss (as El Jefe is San Miguel's: both `"boss"`): a dark
  tunic with medals and a red sash, epaulettes, a peaked cap with gold braid, a cigar,
  a sabre, coach gun and Colt; 4 HP. He's the garrison's **coordinator**
  (`"coordinator"`): while he lives, or sleeps, the gang's alarm is organised (men sent
  to look, a holdout to fall back on). Down he goes and the banner says it, "¡Mataron
  al general!": every man left is shaken to the core with his nerve cut, the
  faint-hearted run, nobody gives orders any more (no men sent out, no falling back,
  however badly it goes), and anyone still to come out of a door or down a road
  arrives shaken. Hunting the general is worth the risk. `tests/test_general.gd`.

**The revolution's arsenal** (`tests/test_arsenal.gd`):

- **Spencer carbine** (1860): the repeater the revolution has instead of the
  Winchester. Seven rounds in a tube through the butt, and two motions a shot: the
  lever, then the hammer thumbed back (0.85 s between shots against the Winchester's
  0.45); a little less range and a slower bullet. A lever gun with `"tube": 7`.
- **Springfield Model 1861** rifle-musket: a fine gun, long (armory-bright barrel,
  three bands, the ramrod beneath), a .58 Minie ball that hits for 3 and carries far.
  But a muzzle-loader: one shot, then he stands it on its butt, tears the cartridge,
  pours, rams and caps, about 6.7 s. In revolutionary hands its aim is worse than the
  gun deserves (`"aim"` on the loadout).
- **Pistola**: a single-shot percussion horse pistol (a Model 1842 or the like):
  smoothbore, a big soft ball that wanders (damage 1), then powder, ball and rammer
  all over again (about 6 s). The last waves' gun; some carry a brace, fire one, throw
  it down and draw the other.
- **Escopeta**: an old single-barrel percussion fowling piece, the peon's gun: a
  fistful of shot at close range, then powder, wad, shot, wad, all rammed down from
  the front (about 7.4 s). Nobody waits for that: fire it once, throw it down, go to
  the Navy (`"draw_sidearm"` 0.9 on that loadout).

The gun panel looks down the bore of a muzzle-loader (`Hud.bore`): the lead in it while
it's loaded (a fistful of shot, or the one ball), a bare black hole once it's fired.

Muzzle-loaders are breech guns in `Weapon.DATA` with their steps renamed (open: the
cartridge torn; eject: the powder poured; insert: the ramrod; close: the cap), and
their own poses: the gun upright by the left foot, the right fist working the rod
above the muzzle. A loadout option can carry its own way of fighting (`range`,
`aim`, `draw_sidearm`, `fires_on_move`) over the type's. A man created with
`"pistols_only"` (the director does it for everyone coming out of a door but the
boss) is given a revolver option only.

New pieces of costume for them in `tools/chars.py`: the serape, a "uniform" style (a
buttoned tunic with a coloured collar, a short closed skirt), epaulettes, medals, the
sabre, the kepi and the peaked cap; a dress can do without its shawl.

### The federal army

Paso Esperanza's enemy: the government's army come for the train, in blue and white,
kepis and one bandolier over a white crossbelt (`"bandolier": "one"`,
`"crossbelt"`), many of them and most of them poor soldiers.

- **Leva** (`leva` body: a pressed peasant in his white cottons and an army kepi):
  the most of them. One hit and he's down; a Springfield (or an escopeta, or a horse
  pistol), slow to load and badly aimed; little nerve.
- **Soldado** (`federal` body): a regular, steady, a Springfield or the new
  Remington Rolling Block.
- **Cabo** (`federal`, gold on the kepi): a Remington or a coach gun and a Navy;
  rank 1, calls the covering fire.
- **Rural** (`rural` body: the grey charro suit and the big grey sombrero of the
  rurales): few, and dangerous: a Spencer and a Colt, bold, shoots on the move,
  works round the flanks; the only ones with dynamite.
- **Abanderado** (`federal`, a white kepi): the colours, the tricolour with the eagle
  on its cactus, on a staff in the crook of his left arm, and a Navy he fires
  one-handed (the `banner` pose set: the Navy's, the left hand on the staff but to
  load, the flag drawn with the body). One to a company at most, by name in the
  waves. Shot, the colours go down in the dirt (`flag_down`): every man within 300 px
  sees it, the levas lose heart and the rest are shaken. The nearest regular
  (soldado or cabo, `"flag": "raise"`, within 340 px) runs to them whatever's flying,
  drops his long gun, takes the colours and a Navy, and they're up again; shot in
  his turn, they stay down. (Raising them costs no more baking: the regulars and the
  bearer share a body.)
- **Teniente** (the coronel's body in federal blue, gold braid): rank 2, a Colt;
  leads a company.
- **Capitán** (the same body, white trousers): the commander (`"commander"`), with
  the second-to-last company. His death shakes every man on the field and sends
  the faint-hearted off; the companies still on the road haven't heard, and come
  on as before (unlike El General's, it leaves nobody leaderless).

**The assault** (the map's `"assault"`: spots close round the engine, the tender
and the breastwork, where the stranger and his gun can see them come; spread along
the cars, the east road's companies went north out of his sight; and, for the
flankers, spots on the train's far side among the carriers). Each man walking in is given one of the few spots nearest his road
and goes for it, the stranger or no. He goes in bounds of 90 to 150 px: to cover a
little further on (cover from the stranger, nearer the train than where he is), or,
the less he knows about cover, to open ground (`"cover_use"`: a leva 0.25, too green
to be careful; a soldado 0.85; an officer 0.9). Between bounds he's down a while
(1.5 to 3 s; a leva hardly stops), shooting if he can see the stranger, longer if
rounds are coming in. On the move he doesn't shoot, but a rural does. At his spot
he fights it out from there.

They know they'll never beat a machine gun from far off: lying out there under it
is death, and the only way is in. So while a man is short of his spot and more than
160 px from the stranger, he's **pushing**: a round past him doesn't pin him (it
only shakes him a little, and gives him a chance to duck once every few seconds,
0.15, a leva twice that), a comrade falling beside him doesn't stop him, his bounds
are longer (150 to 230 px) and he's down only a moment between them (0.25 to 0.7 s).
Inside 160 px he goes back to fighting from cover, pinned and ducking like anyone.
(Before this they'd lie pinned at the edge of the stranger's sight for as long as
the gun kept firing.)

But they still fear the gun, where it's doing its work and the stranger can see
it. When it cuts a man down, the men within 90 px of him who are on the stranger's
screen (or within 300 px of him and in his sight) take fright, pushing or not: most
throw themselves into the nearest cover, some give ground (a regular, 0.2, 0.4 if
he was right by the man; a leva turns and runs back a way, 0.4, 0.6 close), and in
2.5 to 4 s they're up and coming on again. For 8 s after that the gun doesn't
frighten them (`GUN_NERVE`), so they don't lie there for good under it: they come
on in rushes, and go to ground in clumps where it finds them. A man winding up to
throw a stick isn't frightened off it; one going for a downed comrade is, and the
downed man waits for someone else (the same when the mines rout them). Men off down the line
where he can't see don't hear of it: no rout starts out of his sight. "His sight" is
the 1280x720 window's view round the middle of the screen, whatever the real window
(see Tech), or within 300 px and in his line of sight.

**The smoke** (the map's `"haze"`: [0.7, 1.4]). It's a big battle, black powder and
chaos everywhere: the army's guns carry seven tenths as far as they would (and they
keep their distances in proportion), and throw four tenths wider, volleys and all.
The stranger's don't: he's a hardened professional. So they have to get close
before they're much danger. A cabo or teniente with three or more men about him who
can see the stranger has them hold and aim ("¡Apunten!") and fire together a second
later ("¡Fuego!"), every 15 to 20 s: a volley you can see coming. A leva who loses
heart (his capitán dead; the colours down, four in ten of the levas who see it; or
now and then at a comrade falling beside him, 0.04: `"deserts"`) throws it in and runs for the nearest road, and is gone
off the map, not dead. And a man round among the carriers (within 220 px of one, in
sight, the stranger not close) gets one chance (`"hunt"`: a rural 0.35, a soldado or
cabo 0.1, a leva 0.05) to turn his gun on them: he kills one and he's back to the
stranger; he never tries again. Their own dice (`Enemy.assault_rng`), so no other
level's fight moves. `tests/test_assault.gd` plays the bounds, the push, the levas'
cover against the regulars', a volley, a deserter, the smoke, the gun's fright and a
hunter.

Dead, they drop their guns like anyone: the stranger can take up a Remington.
`tests/test_federales.gd` checks the bodies have their guns, the Remington, the
waves coming with the loading (and their officer and colours), the colours going
down, raised and going down for good, and the capitán's death.

### Silencio's two gangs

The snowbound town's (see Silencio under Levels): two gangs, each type saying which
it's on (`"gang"`), told apart at a glance. The bounty hunters are professionals up
from the lowlands in store-bought winter gear, dark long overcoats, scarves, gloves,
and good repeating rifles; few, and good. The outlaws are mountain people half-starved
after a winter in the hills, in hides, furs and blanket coats, beards, and whatever
old guns they could get; more of them, and worse. Plain English, cold and clipped
from the hunters, rough from the outlaws, a few of whom are French-Canadian trappers
with a word of French. No women in either. San Miguel's old timer fits either side.
The winter bodies bring the hide coat (`"style": "hide"`: to the knee, nearly closed,
`"fur_trim"`, `"bulk"`), the trade-blanket capote with stripes at the hem (`"capote"`),
a fur collar, a scarf wound up over the face (`"scarf": "face"`), gloves, and the
ear-flap, bear-fur and broad hats. Fur is coloured by the `poncho_a` slot, the
capote's stripes by `poncho_b` and `poncho_c` (no winter coat wears a poncho).

The hunters:
- **Manhunter** (`manhunter` body: overcoat, slouch hat, scarf over the face): the
  rank and file. A Winchester and a Colt, or a coach gun (often the pump); patient,
  keeps his distance and his cover.
- **Sharpshooter** (`sharpshooter`: bowler, overcoat): a Sharps or the Remington,
  posted high and far along main street.
- **The Buntline man** (`buntline`: black from hat to boots, a white shirt), after
  Colonel Mortimer: the long Colt, deliberate and deadly, bold, and he walks up to
  finish a man. One or two at most.
- **The boss** (`hunter_boss`: top hat, a greatcoat with a fur collar): a Henry and a
  Schofield. He runs them (`"coordinator"`): killing him leaves them leaderless.

The outlaws:
- **Trapper** (`trapper`: hide coat trimmed with fur, ear-flap cap, beard): the rank
  and file. A Navy, a Spencer, a Springfield or a Champion; poor shots, little nerve,
  and in a crowd a rabble. The French ones (`trappeur`) are the same men.
- **Mountain man** (`mountainman`: bulkier, a buffalo robe, a bear-fur hat): the
  heavy, three hits to put down, a sawn-off or a coach gun, up close and bold.
- **Woodsman** (the poacher's `buckskin`): a Sharps, watching the pond and the cabins.
- **The chief** (`outlaw_chief`: the pale capote, a broad hat, grey beard): a Spencer
  and a Navy; keeps the strongbox, and his death breaks them.

Where they stand and how each gang keeps its own alarm: see Silencio under Levels.
`tests/test_buntline.gd` checks each says its side and is baked with all its guns,
and the leaders; `tests/test_silencio.gd` the gangs in town and their alarms.

### The company

Puente de Plata's silver-mining company (see Puente de Plata under Levels), after the
Cananea strike of 1906, when an American-owned mine in Sonora broke its miners' strike
with company guards, volunteers from across the border and rurales. They speak English
(`"tongue": "english"`), bar the rurales. Each is told apart at a glance in the dark:

- **Company guard** (`guard`, on the `company` body: a grey duster, a black bowler and
  a tin star on the left breast, `"badge"`): the rank and file. A Winchester and a
  Colt, or for one in four the Spencer pump and a Colt, close and on the move. The
  sober ones keep the bridge; the rest drink in the yard.
- **Strikebreaker** (`strikebreaker`: shirtsleeves, suspenders, a bowler, a beard):
  hired muscle. A sawn-off, a Champion or an old Navy; three hits to put down, a poor
  shot, bold up close, and in a crowd a rabble. Drunk early.
- **Foreman** (`foreman`, on the `vest` body): a coach gun and a Colt, a lantern on his
  rounds; he runs the men as the sargento does (`rank` 1, calls for covering fire).
  His whistle turns the party out at once (`"whistle"`; see "A party's alarm in two
  steps"); dead, it comes late and in pieces.
- **Detective** (`detective`: a dark suit, a bowler, a watch chain), after the
  Pinkertons: a Schofield, quick and a good shot. He doesn't drink, and the light he
  stands in doesn't dazzle him (`"undazzled"`: his near band in the dark is whole, a
  lantern at his elbow or not). He walks the dark without one, and his eyes are keener (`"keen"`): what's out of
  place (a light out, a man gone from his post, a body) he goes to look at himself,
  quietly, and a body he finds he carries back to the foreman, and the party turns out (`"follows_up"`; see Stealth, "A
  party's alarm in two steps"). He doesn't turn out with them (`"turns_out": false`).
- **Marksman** (`marksman`, on the `company` body, a brown duster): the Remington, or
  for one in three the Sharps, posted high at the mine head over the ford.
- **Silverhand** (`silverhand`, `"stays"`: he sends a man to look rather than going
  himself, and fights from the lit forecourt, never far off it: see Stealth, "A body
  found, a scream"; an ivory frock coat and trousers, a silver-grey
  waistcoat, a white top hat with a crimson band, a crimson tie and boots, a watch
  chain, and a cast-silver left hand, `"silverhand"`, from an old accident in his own
  mine; *Mano de Plata* to the miners). Dressed to be seen: the one pale man in the
  valley, picked out across the forecourt even in the dark. A Henry and a Colt, four
  hits. He stays among his guests and sends men (`"coordinator"`): his death leaves
  the company leaderless.

Brought along from the other towns: the gunslinger (the party's guest of honour), the
gamblers at the card tables, drunkards, a saloon girl of their own (concealed, as in
San Miguel), and the rurales with a teniente (his own lines for the night, the
placement's `"shouts"`) as the government's honoured guests.

**Drunk or sober** is per man, the placement's `"drunk"` (`Enemy._drink`): his aim 1.7
times as wide, his eyes 1.5 times as slow to take in what they see, his pace 0.9, his
shots a fifth further apart, he calls for cover less than half as often, and his
nerve's a little the better for it. The strikebreakers and the off-duty guards in the
yard are drunk; the bridge, the foreman, the detective and the marksman are sober.
**Lanterns** are per man too (the placement's `"lantern"`; by default every man on
his rounds carries one): the bridge's rounds and the foreman's carry one, and the
watchman at the miners' graves; the detective and the west bank's guard don't.

`tests/test_company.gd` checks the company's types (English, baked with every gun,
Silverhand the one leader), the valley held by them and not the stand-ins, drunk men
worse than sober and none at the bridge, the lanterns, the detective not dazzled
where a guard is, and Silverhand's death leaving them leaderless.

## Townsfolk

A dozen unarmed townsfolk (fewer than the bandits) go about their business in
town: townsmen, peones in white, townswomen, gentlemen in frock coats and saloon
girls. They are data too, under `civilians` in `data/enemies.json` (template,
palettes or `palettes_from` a bandit type, `speed`, `nerve`, `snitch`, `wander`,
`shouts`), placed by `tools/make_town.py`.

- **Life**: each idles near home and strolls about within `wander` px of it.
- **The saloon girls** (`"flirts"`; `tests/test_flirt.gd`): the town's own girls,
  unarmed, never the gang's girl with the derringer. While the town's quiet each
  goes out, a while into the level and then every 25-50 s, to one of the men standing
  guard within ~520 px of her place (at his post, not on his rounds, nobody else's
  girl at his elbow, none in the last 90 s), stands in front of him a little to one
  side and keeps him talking for 20-35 s ("Buy a girl a drink, cowboy?" / "Later,
  darling. I'm on watch."). He has eyes only for her: his sight a short, narrow
  wedge on her (0.3 of its reach, under half its width), so the street behind him is
  open. Then she goes home. Anything that calls him off ends it ("Hmph!"), and a
  fright sends her indoors and frees him at once. Three in San Miguel (by the saloon
  and the cantina) and two in Silencio, in long sleeves and a fur collar and cuffs
  (`winter_girl`), who go out to either gang's men. Not in a fight's towns (a level's
  `"action"`: Cruz Verde, Paso Esperanza). Their own dice (`Civilian.flirt_rng`).
- **A party's guests and waiters** (Puente de Plata; `tests/test_waiters.gd`). Knobs,
  so another town could have a party too. *Guests* (`role: "reveller"`: `party_gent`
  in a suit and top hat, `party_lady` in an evening gown) stand in small knots with a
  glass of wine at the chest ("glass" pose set). Every 4-9 s each turns to someone
  else within 44 px (a guest, a man of the company, a girl), a word aloud now and then
  ("Forty cents an ounce, sir!") and the free hand going ("talk"); every 20-50 s a sip,
  2-3 s, the glass at the lips ("sip"); and every 35-90 s he moves on to another knot
  at his own end of the party (one whose guest started within 200 px of his own
  place), to stand at its edge on the side he came from. A sip leaves him 0.4 of his
  sight, talking 0.7. Ten of them: two knots of three on the big house's forecourt,
  two pairs in the yard among the men. *Waiters* (`role: "waiter"`, the `barkeep` body
  in a black vest and a white apron, never snitches) wait by the big house's door with
  a silver tray up on the left hand, three glasses of red and a bottle on it ("tray").
  Out they go to one of the nearest three at the party (within its reach) with nothing
  in hand and none brought in the last minute: a guest standing in his knot, or a man
  at his post at his ease (`Enemy.would_drink`: not a `"sober"` type, not already at a
  bottle or a cigar or talking). At his elbow 2 s ("offer": the tray forward, a glass
  held out, "¿Señor?"), and the glass changes hands: a guest sips it, and a man drinks
  it as a swig of his own (`Enemy.take_drink`: the bottle up, his eyes cut down, his
  type's `"tipple"` chance of getting drunk, his own next swig put back). An empty
  tray, or nobody wanting one, and he's back to the door, 5-9 s for a full one. Two
  of them, about a glass every eight seconds between them. *Trouble*: guests and
  waiters are screamers (`"screams"`): a killing in front of them, or a dead man they
  come on within 150 px in their sight (one nobody's cried over yet), and they cry
  murder ("Murder!", "¡Un muerto!"), a `"scream"` heard 340 px round the body that
  the men come to look into, and run without stopping to cower, to the big house's
  door (a placement's `"refuge"`: the nearest door to that tile), till it's quiet.
  The drunks' rounds at the sky don't bother them. Their own dice
  (`Civilian.party_rng`), on game time.
- **A party's band and the dance** (Puente de Plata; the map's `"band"`: where it
  plays from, how far it's heard and the dance floor before it; `scripts/band.gd`,
  `tests/test_band.gd`). Knobs, so another town's party could have one. *The band*
  (`role: "band"`, each with his `"instrument"`: `fiddler`, `guitarist`, `cornetist`,
  Mexican players in white shirts and black trousers on the `peon` body) sit on
  stools south of the feast table facing the fire, playing ("play": a bow sawing
  across the fiddle under his chin, a strum across the guitar in his lap, the cornet
  up and down at his lips; seated on the "seat" legs, a stool baked under him, only
  for bodies that play). Their vals comes from where they sit (`Band.tune`, a
  positional player): loud by the fire, fainter over the yard and the forecourt,
  gone 18 tiles off, well short of the river. The band plays while one of them's
  still on his stool. They're screamers like the guests: a killing in front of them,
  a body or a shot they hear, and they're off into the big house with their
  instruments, the music stops (a short fade), and it doesn't start again that
  night. Back out once it's quiet, they sit on their stools with their instruments
  in their laps. Shooting one is shooting an innocent. They never snitch.
  *The dance*: while the band plays, a saloon girl whose place is within its
  hearing dances instead of flirting. Every so often (4-15 s in, then 10-25 s
  between) she takes a drunk man of the company's at his ease near the floor (within
  260 px of it; `Enemy.would_dance`: drunk, at his post at the party, nothing in his
  hands or on his mind, not asked in the last minute) out to a spot on the floor
  clear of the other pairs, "¿Bailamos, guapo?". There they face each other a few
  steps apart and turn round their middle, once every four bars, swaying ("dance":
  her left hand up in his, her right holding her skirt out; his gun hanging low),
  20-40 s. His eyes are on her and his feet, 0.35 of his reach (errand `"dance"`),
  and his post's left to look after itself. Done, with another pair on the floor,
  half the time they change partners ("¡Cambio!"); else she lets him go back to his
  post and half the time asks another straight off. Anything that calls him away
  (a noise to look into, the fight) ends it, and she goes back to her place; the
  music stopping ends every dance. Their own dice (`Civilian.dance_rng`), on game
  time.
  *The music covers his shots* (`Band.muffled`, `Band.covers`;
  `tests/test_band_cover.gd`), while it plays. A man or a guest within the band's
  reach hears a shot from only a third as far as anywhere else, the fiddle and the
  cornet in his ears (a Colt's 380 px down to about 125). And a shot that might be a
  drunk's at the party (fired within the band's reach, or heard within it) puzzles a
  company man rather than sends him to the fight: a "?", and 4 to 6.5 s later he
  walks over to look (the funeral's `Enemy.puzzled`). If he finds the stranger
  there, or a body, it's a fight like anywhere. A shot right beside him (within
  90 px, `Enemy.WAKE_NEAR`) is no drunk's, and neither is a shot well away from the
  band. A covered shot raises no alarm by itself and gives away nothing of where he
  is (`game.make_noise`). Once the band's stopped, the yard hears as anywhere else.
  *Fireworks* (the map's `"fireworks"`: the stand, how often, how many to a volley,
  and the places they go to; `scripts/fireworks.gd`, `tests/test_fireworks.gd`). The
  company lets them off from the signal rockets' stand at the yard's corner, a volley
  every 40 s, the first 25 s in, so a man who's watched one knows when the next is due.
  A guard of theirs works the stand, sober, just west of it in the dark (a placement's
  `"fireworks"`; outside the party's reach, so he's of the night's watch): at his post
  and not looking into anything, he strikes a match (a light, a sound), the fuse hisses
  3 s, and two rockets go up 1.5 s apart, each to a different place drawn by weight
  from the map's list (the yard 3; the forecourt and the bridge 2; behind the big
  house, the powder hut, the corral, the bunkhouse and below the bridge 1), on the
  show's own dice (`Fireworks.rng`). Each tears up off the stand with a crack and a rising
  roar (`rocket`, the signal's too) and flies 1.4 s (`Rocket.FW_RISE`: time to see
  it's coming his way and get out from under it) on a real arc: up off the stand like a
  shot and slowing as it climbs, while the ground under it goes over to its place
  (slow at first, then quicker), so even one going south toward the eye (the yard, the
  bunkhouse, the corral: in this view going south takes it down the screen as much as
  climbing takes it up) climbs before it leans over; a small light (42 px, its colour)
  runs along the ground under it, so its way can be read in the dark. It bursts over
  its place on the screen, right above the ground it lights (`Rocket.FW_HIGH`, 140 px:
  the view's about 390 tall; the signal's is far higher; user, 2026-12-13: as high as
  it can be and still be seen over the stranger), with a bang heard all over town and a crackle of stars (`firework`), and the
  bang's flash lights everything round it as hard as day a moment (420 px, 0.35 s);
  then its coloured stars light the ground under them as the signal rocket lights the
  yard (`Night.rocket` with a colour: `"sky"` lights, 260 px for 4 s): as good as day,
  to the gang's eyes and the stranger's. Not so high that no wall stands in its way:
  within 40 px of a wall on the far side of it from the burst (`Night.FW_SHADE`,
  `"shade"`), a man's in its shadow and lit by it not at all; further out the light
  falls over the wall onto him. (The game's shadow, not drawn: on the screen the pool
  still lies over him, as a lantern's reaches round a corner.) Nobody looks up; the
  light's the thing to hide from (user, 2026-12-13: a burst must be seen over what it
  lights, so a rocket coming his way can be read and ducked).
  The bangs cover his shooting: from half a second before the first goes up till 2 s
  after the last bursts (`Fireworks.going`), a shot of his passes for one of them, men
  and guests alike, music or none: nobody goes to look, it raises no alarm and gives
  nothing away. Only a man within 100 px (`CLOSE`) who has him in sight as he fires
  knows it for a gun (`Fireworks.covers`, asked in `Enemy.hear`, `Civilian.hear`); and
  a man who sees his mate drop sees that, fireworks or not. The first volley tells the
  player once (the `fireworks` hint). Kill the man at the stand and the show's over;
  it's over too once the party's turned out, so the signal rocket (white, single, very
  high, with a whistle before it) is never one of them. Once his match is struck, the
  volley goes up whatever becomes of him.
- **Shy** (`"shy"`: Silencio's townsmen and women, in winter coats and black shawls).
  Shut in between two gangs, they keep to their own doorsteps, and an armed man on
  the move walking within 95 px in their sight (either gang's, or the stranger) has
  them in at the nearest door, barely a word ("...", "No trouble, mister."). A man
  standing his post by the door they've lived with all winter. They wait 12-30 s
  more quiet than anyone else before looking out again, on their own dice
  (`Civilian.rng`). Few snitch (one townsman in ten): fear makes some talk.
- **Panic**: gunfire within ~110 px, or in view within ~320 px, a round cracking
  past (whoever fired it), or a man dropping in front of him sends him running.
  He heads for the nearest doorway that doesn't take him towards the shooting, or
  off the edge of town if that's nearer, and fades through it: out of the story.
  Doorways are recorded from the building models when the art is generated
  (`doors` per object in `assets/meta.json`). Short on nerve or caught close, he
  cowers on the spot for a few seconds first.
- **Snitches**: one in five (`snitch` 0.2; saloon girls 0.3), decided at random
  when the town is built. Nothing marks them, but a sharp eye can tell: honest
  folk glance at the stranger for about a second and look away; a snitch keeps
  staring, turns his head to follow him, and starts edging off towards the nearest
  bandit. After about 2.5 s with the stranger in view he hurries to that bandit
  with a white "!" over his head, points the way and shouts, and the bandit raises
  the alarm. Then he runs indoors. Stopping him means shooting an unarmed man, or
  getting out of his sight before he's done looking.
- **Coming back out**: once the town is quiet (no gunfire and no bandit fighting
  for `quiet_after` seconds, 45 for now, in `game.gd`), those who hid come back
  out of the door they went in by, a few at a time, at least 10 s after hiding, and
  walk home. Snitches are re-rolled, so the one who told last time may not again.
- **The undertaker and his apprentice** (`role: "undertaker"`): the undertaker
  waits at his shop on main street, the apprentice up on boot hill. When the town
  is quiet each claims the nearest dead bandit nobody else is seeing to, walks over,
  bends to measure him with a tape ("Six foot one. Pine."), then hauls him by the
  boots up to boot hill, leaving a smear in the dirt. There he's buried under a
  heap of fresh earth with a cross at its head (so new graves stand out from the
  old ones) and is gone: a buried man is nothing for the bandits to find. A
  bandit who sees a comrade being dragged past still finds the body. Gunfire
  makes them let go and run indoors like anyone else; the body stays where it
  dropped until they come back out. They see only to bandits for now, and take a
  man the padre has blessed, anywhere in town, before one he hasn't (any, if none is blessed yet,
  preferring one the padre isn't on his way to). Their animations are the "tools"
  set: empty hands plus measuring and dragging.
- **The padre** (`role: "priest"`, black cassock, white collar, breviary): waits
  at the church door. When the town is quiet he walks to the nearest of the dead
  he hasn't blessed, anyone at all, bandit or townsman, kneels and makes the sign
  of the cross over him ("Requiescat in pace."), and the church bell tolls once,
  far off. He leaves a man the undertakers already have in hand. A holy man, he
  fears no one: gunfire, near misses and killings in front of him never send him
  running or cowering (at most he calls out "Put down your guns!"). He still waits
  for the quiet before going out to the dead. Animations: the
  "prayer" set.
- **The sister** (`role: "sister"`, placed `indoors`; in San Miguel's church and
  Cruz Verde's chapel): a black habit, a white coif and wimple, a rosary at her belt.
  She stays inside, and fears no one, the stranger included. Gunfire within ~320 px
  of the door brings her out onto the doorstep, beckoning ("¡Adentro, hijos!", "In
  here, quickly!"): townsfolk running from shooting within ~300 px make for her door
  over any other. Ten seconds without a shot near it and she's back in. If the padre
  is shot she runs out to him at once, whatever's flying ("¡Padre!"), and drags him
  back by the shoulders, leaving a smear, in through the door, and nobody sees him
  again. What became of him is left unsaid: the end card says only "the padre: in
  God's hands". With him gone she sees to the dead in his place once the town is
  quiet, kneeling and crossing them ("Descansa en paz."), but no bell tolls for
  hers; the undertakers still take a blessed man first. Shot herself, she drops
  where she is, and so does he. Animations: the "nun" set (folded hands, beckon,
  drag, bless).
- **The barber-surgeon** (`role: "barber"`, San Miguel only): shirtsleeves with red
  sleeve garters, braces, an apron and a black leather bag; he stands on the porch
  of the barber's (BATHS). Only gunfire close by (~220 px of him or his door), a
  round past him or a man dropping in front of him sends him in, and he doesn't wait
  for the town's quiet to come back out: 12 s without a shot near his shop will do,
  however it's going elsewhere. If the stranger is wounded (bars down, bleeding or
  limping, or in his last stand) within ~120 px of the door and in sight of it,
  and no bandit fighting him has him in view within ~300 px, the barber comes out
  ("Hold still, friend.") and binds him up where he stands: 5 s (a bandage takes
  10), the stranger keeping still ("PATCHING UP" on the HUD; moving starts it over,
  and firing sends him back in). Done, the stranger is whole again, the bleeding and
  the limp stopped, up out of the dirt if he was down, his own bandage kept. Once a
  level, so bandages still count. With the stranger seen to, he'll kneel by any
  downed man within ~180 px of his door that none of the gang has come for (the
  bleed-out clock stops while he works), and 8 s later the bandit's back on his
  feet with one HP: he gets paid either way. Animations: the "barber" set (bag in
  hand, binding a man standing, tending one on the ground).
- **Cruz Verde's cemetery** has its own folk, out among the graves west of the fort
  by the stranger's start:
  - *The families of the revolution's dead* (`role: "visitor"`: three women in
    black, `widow`, and a peon, `widower`) go from grave to grave round the stone
    circle (which is drawn under anyone crossing it, `game.FLAT`) (any cross, headstone or mound on the level's `boothills` within ~320 px
    of where each started), standing or kneeling at each for 10-18 s, the grief
    poses, now and then a word ("Mi hijo...", "Viva la revolución... para qué.").
    A fresh grave nobody's wept over yet comes first.
  - *The grave digger* (`role: "digger"`, beard, slouch hat, braces, a long-handled
    spade) works down a row of three open graves (`open_grave`: the spoil heaped at
    the back, a coffin like those about San Miguel's streets waiting, a cross on
    its lid, the hole in front) along the west road:
    24 s digging, the coffin let down (the pit then shows its lid,
    `open_grave_in`), 12 s filling in, and it's a fresh mound and cross like the
    undertaker's in San Miguel, for the families to come to. Then the next. He only
    buries those coffins: the gang's dead in the fort stay where they fell.
  - There's nearly always shooting at the fort, so only gunfire within ~220 px of
    them, of where they started, or of the west gate (`ward` in the placement)
    scatters them, and a near miss or a man dropping by them. They run off the west
    edge of the map rather than into town, and they're back 8 s after it stops there,
    however it's going in the fort; the digger takes up his grave where he left it.
  - *The fort's carpenter*: Cruz Verde opens with the last battle's damage not all
    mended: eleven crates, barrels and thrown-over tables shot up (`worn` on the
    map's objects: 1 holed, 2 wrecked flat, no cover), set silently as the level
    loads. The town's carpenter is placed there `local`: like the cemetery folk he
    minds only gunfire close by, and he doesn't wait for the town's quiet, so he's
    at the damage from the moment the stranger arrives, nearest first, and back at
    it 8 s after shooting near him stops. Whatever he mends is cover again.
  - *The morning after*: the revolution's leaders drank late, and broken bottles lie
    about the fort (the map's `litter`: thickest round the cantina, the general's
    house and the plaza tables), green, brown and clear glass by a dark stain, laid
    down on their own dice (`litter_rng`). Two sweepers, placed `local` like the
    carpenter, are at them from the start, and at whatever blood and glass the
    fight adds.
  Animations: "grief" (both templates) and "spade" (dig, lever, throw). They roll the
  townsfolk's own dice like the sister and the barber.
  The sister and the barber roll their own dice (`Civilian.rng` through each one's
  `dice`, which `game.sfx` and `game.free_point_near` also take), so the seeded
  tests play out as they did before them.
- **Couples**: two placements sharing a `couple` id stroll together while all is
  calm: the first leads (with a long `wander`), the second walks on his arm,
  finding her way round anything in the way, and he waits if she falls behind.
  At the first shot each runs for it alone; back out, they pair up again.
- **Mourners** (`role: "mourner"`, placed `indoors`): women in black, a rebozo
  drawn over the head and long sleeves, who stay inside until there's a fresh
  grave. Once the town is quiet one comes out (two at most to a grave) and walks
  up to boot hill to stand at the mound, hands clasped and head bowed, now and then
  a handkerchief to her eyes ("Descanse en paz."), for 20-30 s; then she goes home
  and in. Gunfire scatters them like anyone, and a grave left unmourned waits for
  the next to come out. Animations: the "grief" set.
- **The gunsmith** (`role: "gunsmith"`): spectacles, bowler and a leather apron; his
  shop sits between the bank and the store, a big carved rifle over the door. Every
  bandit drops the gun in his hand when he falls (a man who draws his sidearm throws
  his empty long gun down), and the cartridges the stranger could take lie with it.
  Once the town is quiet the gunsmith goes out for them: the nearest first, then
  only ones close by (~400 px), four or five a trip, down on one knee for each and
  holding it up to the light ("Needs a new spring."). He leaves a gun lying under a
  body until the undertaker has the man buried or dragged away. Whatever he takes,
  its cartridges go with it, so loot left lying is loot lost. He carries the armful
  home and into the shop. Gunfire sends him running with it (he keeps it); shot,
  he drops it, and the guns and their cartridges spill round him. Animations: the
  "smith" set (a rifle to inspect, an armful to carry).
- **The mayor** (`role: "mayor"`, with a `stump` to speak from): top hat, a grey
  frock coat, a red waistcoat with a gold watch chain, thumbs in its pockets. He
  idles on the bank's porch. Gunfire he can hear sends him hurrying out to the
  plaza by the gallows, where he harangues them all, arms wide, a hand raised to
  heaven, palms down to calm them ("Gentlemen, please!", "Think of the election!",
  "¡Basta ya, señores!"). It's all bluster: a round cracking past or a man dropping
  near him and he's on his knees, hat in hands ("Don't shoot! I'm the mayor!"),
  staying down while the shooting goes on; once there's been 3 s without a shot
  he's back up and at it. After 8 s of quiet he steps down; after 12 he tours the
  damage, hands behind his back, nearest first: every shot-up or wrecked crate,
  barrel, trough or wagon and every scorch mark from the dynamite, up to four a
  tour, tutting at each ("Who's going to pay for this?", "That was a perfectly good
  crate."), then home. No effect on the fight. Animations: the "mayor" set.
- **The town puts itself right** once it's been quiet a while, like the undertaker:
  - *The carpenter* (`role: "carpenter"`, hammer in hand, apron) mends whatever
    wood is broken: crates, barrels, coffins, troughs, wagons, chairs, tables,
    coops, crates of hens. Whatever the mayor has tutted over comes first (as the
    undertaker prefers blessed bodies), then the nearest. Down on one knee
    hammering, 12 s for cover, 6 s for furniture; a wreck comes back whole,
    solid and cover again (he waits if someone's standing in the way). So cover
    shot to pieces doesn't stay gone if the stranger lets the town settle.
  - *The saloon keeper* (`keeper`, slicked hair, towel over his arm) keeps to his
    own porch: his tables (fresh bottles and all) and chairs, nobody's orders.
  - *Two sweepers* (`sweeper`, peones with brooms) sweep the nearest mess into the
    dirt, a broom's reach at a time: blood (drops; a bandit's pool only once he's in the ground, wherever he was dragged),
    glass, crockery, scorch marks, spilt water. The stranger's blood trail goes
    with it, so a swept trail can't be followed. They keep apart from each other.
  - *Two hen women* (`henwife`, rebozo and apron, a broom) go after any hen well
    away from a coop (~80 px), get round behind her and shoo her home along the
    streets ("¡Fuera, fuera!"): into the coop if there's room, else she pecks
    about outside it. Hens don't mind them.
  All of them run from gunfire like anyone else and leave the job for later;
  shooting one is shooting an innocent. Animations: "carpentry", "keeper" and
  "broom" (sweep, shoo) sets. `tests/test_crew.gd` checks the mending (the
  mayor's list first, the crate solid and cover again, the keeper's own things by
  the keeper), the sweeping (blood trail and glass gone), the hens shooed home,
  and the carpenter dropping his job at a shot.
- **Shutters**: every glazed window on the wooden buildings and every small window
  on the adobes has a pair of shutters (weathered planks on the wood, painted
  turquoise, blue, green or oxblood on the adobes, the fort's included; one colour per building, picked
  in game). The townsfolk behind them slam them shut as the stranger comes into
  view (~150 px, line of sight), one after another ahead of him with a bang of
  wood; crouched, he's only noticed within ~70 px. Gunfire slams every shutter
  within earshot of it, the nearest first. Once the town has been quiet a while and
  he's moved on they creak open again, a few at a time. A fifth are shut from the
  start, against the heat. Purely atmosphere: the bandits pay them no mind. The
  shutters are baked per window (four frames, open to shut) in neutral grey,
  rendered with the building around them so a porch post stays in front.
- **Innocents**: townsfolk are hit by stray rounds from either side, and bandits
  hold fire when one is in the line. If the hero kills one, the town notices: "AN
  INNOCENT - the town will remember", witnesses shout "Murderer!" and run, and the
  end card counts them ("innocents shot: 2"). No other penalty yet.
- **His tally**: every end card, won or lost, counts the gang he put down ("12 of
  the gang by your hand", "(3 from the dirt)" for any shot from his last stand).
  A man downed counts when he drops, and stops counting if he's patched up, till he
  falls for good.
- **Bandits passing as townsfolk**: types marked `concealed` (the armed saloon girl
  and the gambler) look like the unarmed ones: hands empty (they're baked with the
  unarmed set too), no vision cone, no suspicion bar, and a neutral silhouette.
  They are never the ones to start anything: they ignore footsteps, glimpses of the
  stranger, distant shots and bodies. They drop the act (gun out, cone on, red
  silhouette) only when the fight comes to them (gunfire close by, a comrade's
  alarm, a snitch, the posse forming), or when the stranger walks right up to them
  (within ~40 px), and then they draw on him.

`tests/test_civilians.gd` checks townsfolk near a shot run indoors while those far
off carry on; that a snitch stares (and hasn't run yet) after 1.8 s, then reaches a
bandit and starts the fight; that an honest townsman looks away; that concealed
bandits pass as townsfolk, let the stranger stand a few paces off, and draw when he
walks right up; and that a dead townsman counts as an innocent.
`tests/test_aftermath.gd` (with a shortened quiet period, and the dead, the padre and
the undertaker staged a short haul from boot hill) checks the undertakers
bury every body, wait for the quiet, drop a body and run at a shot, come back out
and finish, and that buried men are no longer found; that the padre blesses a dead
townsman and bandits and never runs from gunfire; and that an undertaker takes a blessed man over a nearer
unblessed one. `tests/test_couples.gd` checks couples stay together on a stroll and
scatter at a shot. `tests/test_mourners.gd` checks nobody in black comes out
before there's a grave, that mourners stand at the fresh graves once it's quiet,
run at a shot (freeing the grave), and in the end mourn every grave and go home.
`tests/test_gunsmith.gd` checks the gunsmith waits for the quiet, never takes a gun
from under a man still lying there, carries four or five a trip, takes the
cartridges with the guns, and that shooting him spills his armful, cartridges and
all. `tests/test_mayor.gd` checks the mayor goes out to speak at gunfire, cowers
at a near miss and stays down while it goes on, gets back up in the calm, steps
down in the quiet and then tours every bit of damage and goes home.
`tests/test_sister.gd` checks the sister starts indoors (and Cruz Verde has one),
comes to the door at gunfire with a townsman running for her door, goes back in
once it's quiet there, drags the shot padre in under fire (gone for good), then
blesses a dead bandit, and that the end card leaves his fate unsaid.
`tests/test_barber.gd` checks the barber leaves a stranger too far off, or under a
bandit's gun, alone; patches him up close by, in under the bandage's time, his own
bandage kept, and only once; ignores shooting across town but ducks in at shooting
by the shop and is back out while the town is still loud; and gets a downed bandit
by his shop back on his feet.
`tests/test_cemetery.gd` checks the families go grave to grave and stay in the
cemetery, carry on through shooting in the fort, scatter off the map at shooting by
the west gate and are back soon after it moves off (the fort still loud), and that
the digger digs out a grave (one of the three: the other two are left open), lets the
coffin down and fills it in, and the families mourn at the fresh grave.
`tests/test_fort_carpenter.gd` checks Cruz Verde opens with eleven props worn
(three wrecked, out of the way), uncounted; the carpenter starts on them at once,
works through shooting across the fort, runs from shooting by him and is soon back,
and in the end mends every one he was left (the test sets all but a wreck and two
holed things right before he starts), cover again.
`tests/test_litter.gd` checks Cruz Verde opens with last night's bottles lying about
the fort and the two sweepers start on them at once and sweep up every one.
`tests/test_shutters.gd` checks creeping down main street slams far fewer shutters
than walking it, that the far end of town stays open, that a shot slams those
around it, and that they open again once it's quiet. `tests/test_perf.gd` times a
firefight with and without the townsfolk, and one at Puente de Plata by night.

## Animation

Characters are two stacked layers: **legs** (trousers, boots, the duster's skirt)
and **upper body** (belt and up, arms, head, hat, gun). The legs follow movement
(idle, walk, crouch, crouch-walk, stagger, limp) and report their hip height each
frame; the upper body sits on top at that height and plays the gun's animations,
so walking while reloading or limping while firing needs no combined frames.
Deaths are whole-body and the gun falls away as a separate prop, so they exist
once per character rather than once per gun. The blood pool is separate too:
baked once per death and direction (`pools` in `assets/meta.json`, the same for
every body) and laid on the ground as the body comes to rest, spreading over a few
seconds. A body dragged away leaves it behind.

- Upper body, per gun: aim, fire (recoil), cock / fan (Colt), lever (Winchester, Henry; the slide of the Spencer pump, and its double stroke `lever2`),
  reload open / eject / insert / close, point, flinch, cower, and hit reactions
  (left shoulder, right shoulder, gut).
- Hits: where the round lands decides the reaction; a leg hit staggers him and
  leaves him limping (slower) for several seconds.
- Deaths: thrown back (shotgun up close), down on the knees then face down, spun
  round, and the slow Leone slump.
- Animations are data in `tools/chars.py`: a few key poses interpolated into
  frames at 4-12 fps, with event frames (brass ejecting, shells) the game reacts
  to. What a gun throws out (a lever's case, a revolver's empties knocked out, a
  Schofield's whole cylinder, a shotgun's shells) falls as a particle and, where it
  comes to rest, stays for the rest of the fight: a pixel of brass, or red for a
  shell, flat on the ground (`scripts/brass.gd`). Each one falls to its own spot a
  few pixels nearer or further than his boots (`Brass.rng`, seeded for tests), so they
  scatter rather than line up. The ground is cut into 256 px squares that each draw
  their own, so a new case redraws only its square; past 2000 the oldest go
  (`tests/test_brass.gd`). The machine gun throws a case out to the side with every
  round, onto the open sand at the gunner's elbow, so a belt fired leaves a gold heap
  in the nest (`MGun._eject`, on `Brass.rng`, not the gun's own dice). Frames are trimmed and packed, per character, into a sheet in parts
  (`chars.part_of`): one for the legs and the deaths, which every gun shares, and one for
  each gun or pose set (the upper body's anims with it, and a last gasp with a pistol),
  each with its palette slots in its alpha (`chars.slotted`); metadata gives each anim's part, each
  frame's rectangle and offset, each legs frame's hip height and each aiming frame's
  muzzle point. The two sprites of a man each draw from the part their anim is on, in
  the one paint (`Actor._wear`): his legs from the body's, his upper
  body from his gun's, and the whole of him from the body's once he's down.

## Tech

- Godot 4 (GDScript). The world is built in code from `data/town.json`.
- The town is `scripts/game.gd`: it builds the place, keeps what everyone shares (the
  people, the clock, the pathfinding grid, sight lines, noise) and runs the frame. Jobs
  with rules of their own have scripts of their own, each handed the game to work on:
  - `scripts/effects.gd` (`game.effects`): muzzle smoke, blood, splinters and dirt,
    broken glass, feathers, flying brass, a blast's cloud. Looks only.
  - `scripts/front.gd` (`game.front`): the picker, the briefing, the guns and kit he
    chooses, Esc's menu, and what's kept of his choices between sittings.
  - `scripts/gang_alarm.gd` (`game.gang_alarm`): the gang's alarm and its stages, each
    gang's losses and holdout.
  - `scripts/pond.gd` (`game.pond`): Silencio's ice, the holes blown in it and who goes under.
  - `scripts/truce.gd` (`game.truce`): Silencio's truce between its two gangs, whose doing a
    death was, and the street war.
  - `scripts/loose_guns.gd` (`game.guns`): guns lying in the dirt and what falls with a dead
    man, and whose they are to take.
  - `scripts/burials.gd` (`game.burials`): whose body is whose to see to, boot hill, the
    graves and their mourners.
  - `scripts/saloon.gd` (`game.saloon`): the gang's reserve in the den, what rouses it and
    the runner who goes for it.
  - `scripts/sound.gd` (`game.sound`): the sounds and their takes, the wind and the rain.
  - `scripts/town_sprites.gd` (`game.sprites`): what a town loads of the baked sprites,
    and `game.tex`, which hands them out.
  - `scripts/breakables.gd` (`game.breakables`): the cover that wears away, and the glass,
    lanterns, signs, washing and coops that break.
  - `scripts/tidying.gd` (`game.tidying`): the jobs a fight leaves the townsfolk: repairs,
    sweeping, the mayor's list, hens to shoo home.
  - `scripts/endings.gd` (`game.endings`): won, lost or buried: the end screen's words
    and the tally, why he died, the town's record kept for the funeral, the credits.

  What many scripts call is still called on the game (`game.blood`), which hands it on.
- A bandit is `scripts/enemy.gd`: his senses, his nerves, his fighting and what he's about.
  What he does with himself while nothing's up is `scripts/habits.gd` (`Enemy.habits`, one to
  a man, handed him to work on): smokes, drinks, talk, visits, calls of nature, the dance.
- The view: no stretch mode; the camera's zoom and the HUD's scale are worked out from
  the window (`view_fit` in `game.gd`, again on every resize). The art is always a whole
  number of screen pixels to a world pixel, at least 3 (a 1280x720 window shows 427x240
  of the town, as it always has), and the least that keeps the view inside `VIEW_CAP`
  (860x400 world pixels: 640x360 on a 16:9 screen, 853x360 on a 21:9 one). Past that,
  a bigger screen gets bigger pixels and no more sight: a 4K screen sees what a 1080p
  one does. A tiny window (under 720 tall) drops below 3 so it still shows something.
  The HUD is laid out on a 640x360 page at the largest whole scale that fits. The
  portrait and health keep to the bottom-left corner, the gun panel to the
  bottom-right, the counts to the top middle. The menus and title sit in the middle,
  and the eyes close-up is letterboxed. The lettering is the one thing not in the art's
  big pixels: laid out on the page, but drawn smooth at the screen's own
  (`oversampling_override`, set with the HUD's scale), since at 8 px and blown up it
  couldn't be read. The film grain is a HUD pixel big. Headless
  runs (the tests) set the window to 1280x720.
- Full screen: Alt+Enter, F11, or on a Mac Cmd+Ctrl+F (the window's green button works
  too), from any screen, paused or not (`scripts/screen.gd`). Borderless, not
  exclusive: alt-tab stays quick and the screen keeps its resolution. The view fit above
  takes care of the rest, so full screen sees no further than a maximised window. The
  HUD hears the key first (`Hud._input`), so the Enter in Alt+Enter never rides in,
  restarts or picks a town. The game opens maximised; the choice is kept in
  `user://settings.json` and put to the window once a sitting, at the first town built
  (tests keep nothing, unless one names a `settings_file`). On the keys page under
  MENUS. `tests/test_fullscreen.gd`.
- Nothing the bandits do depends on the window. The one rule that did is the machine
  gun's rout: it takes the men "the stranger can see". That is now the 1280x720 view
  round the middle of the screen, whatever the window, so a big monitor doesn't break
  more of the line. The crosshair's spread ring is drawn at two-thirds of the spread
  as it falls on the screen, at any size.
- Gameplay runs on the screen-space ground plane. Bullets and sight lines are
  tested at foot level and drawn at gun height.
- Pathfinding: `AStarGrid2D` on a half-tile grid.
- Long things (a boxcar, the engine, a wagon and team: `CHUNKED` in `tools/world.py`)
  are rendered once and cut into pieces a couple of tiles long, each its own
  sprite and building sorted at its own middle: one sprite sorts at the middle of
  the whole thing, so a man beside one end of a boxcar was drawn behind it. Each
  pixel goes to the piece holding the point it shows, the outline to the piece it
  rings, the shadow to where it falls; the pieces of one thing fade together.
- A long building with its colliders all of a piece (the fort's walls and gates, the
  barracks, the big house, the mine mouths, the feast tables) is cut only as it's drawn
  (`scripts/long_sprite.gd`): upright strips a tile wide, children of its sprite, each
  sorted halfway between the building's back and front on that part of the screen, so
  a man at the end of a wall isn't cut in half by it. Everything else (its collision,
  cover, fading, the map) has it whole. Its bullet holes and soot are kept strip by
  strip, and its shutters and lanterns stand just in front of theirs. Anything
  `LongSprite.LONG` (1.5 tiles) or more longer than it's wide gets this, unless it
  changes its look (breakables, things under snow). `tests/test_long_sprites.gd`.
- A false-front building (the store, the saloon, the bank and every `frontier()` one:
  hotel, barber, assay office, stamp mill...) has its roof stop at the back of the
  front, with no gable on that side (`fronted_roof` in `tools/world.py`). The front
  hides the gable anyway, and the roof's eave used to come out through the board, so
  the signs painted up there read broken or not at all.
- Two surfaces of a model never share a plane where they can be seen: the baker can't
  tell which is in front, and mixes them pixel by pixel. So an adobe's flat roof stops
  under its parapet (`mud_roof`), a wall's top stops a hair short of its face under
  merlons (`wall_top`), and the barracks' CUARTEL board stands 3 cm proud of the parapet.
- Performance (a big fight, measured with `tests/profile.gd`): paths are
  string-pulled in one pass over the grid path's turns (not a ray to every later
  point), and at most two hunts are planned a frame; a bandit checks for cover to
  shoot at a few times a second; who's hidden behind which building is worked out
  20 times a second. Smoke, sparks, splinters and ground marks are drawn as quads
  of one shared disc texture (they batch: a few draw calls a cloud, not a circle
  each), and view cones as two triangle fans. Every sprite is loaded at start, so
  nothing is first read from disk mid-fight, and so is every body a level may send
  in later (`game.warm_type`: a wave, the den, a camp). Things drawn every frame
  (smoke and bits, pickups, breath, chimney smoke, campfires) are only redrawn on
  screen (`game.view_rect`, `Puff.view`); Silencio's snow is moved and drawn in a
  shader. In a window, a 40 s fight on main
  street went from ~40 ms a frame (600-970 draw calls, ~30k primitives) to ~11 ms
  (~200 draw calls, ~3k primitives), only the first frames after loading over 17 ms.
- All art and sound are generated by `tools/gen_assets.py`, which uses a small
  point-splat 3D renderer for 8-direction sprites and synthesises the sound
  effects. Every asset can be swapped for hand-made art later.
- Releases: publishing a GitHub release builds Windows, macOS (one universal app) and
  Linux on a GitHub runner and attaches them (`.github/workflows/release.yml`, presets in
  `export_presets.cfg`; the tests and tools stay out of the build). The tag goes into
  `application/config/version` and shows faintly in the title card's top-right corner, so a
  bug report says which build it came from. The Mac export needs ETC2/ASTC import turned on
  (the sprites are lossless, so it changes none of them).
- Pull requests into main run the tests on a GitHub runner (`.github/workflows/ci.yml`),
  and those touching the tools or data a sample bake (`bake.yml`). The bake is done twice
  on the one runner, with the base's tools and packages and the pull request's, and the
  two compared by pixels and samples, not bytes (`tools/check_bake.py`). Not against the
  committed files: a bake isn't identical across machines (floating-point rounding moves a
  few edge pixels, and the atlas packer then shares different frames), so the runner's
  bake never matched the Mac's. The tools' packages are pinned so bakes repeat; Dependabot
  proposes newer ones monthly, and the bake check is what says whether one changes the
  game's look. A file only the pull request bakes is new art, listed but passing: a bump
  can change what's baked, never add to it; one only the base bakes still fails.
  No test may run on: the runner stops one after five minutes or at its first script
  error, and the CI jobs and steps carry time limits of their own.
- The web build (the `Web` preset): Godot's web export without threads, so a
  static host like GitHub Pages serves it with no special headers. `user://` (hints, the
  funeral's record, the settings: the screen, his last guns and town) lives in the browser's IndexedDB; Godot copies it
  there when a file is written. Measured in Chromium on an Intel Mac (Radeon 5300M):
  every town comes up within the same memory as on the desktop (0.8-1.7 GB), San Miguel's
  first in about 5 s, and plays at 47-60 fps (the funeral lowest). On a Retina Mac,
  Chrome draws WebGL on the Intel chip, not the Radeon, and at the screen's 2x the page
  is four times the pixels: San Miguel ran at 33 fps in a 1440x900 window (2880x1800
  drawn). So the web build draws at the page's own size (`allow_hidpi.web=false`; the
  browser scales it up, `image-rendering: pixelated` keeping the edges hard, which costs
  pixel art nothing at its 3x zoom): 60 fps, not one slow frame. Sound effects play as
  the browser's own samples, but the score is Godot's layered and interactive streams,
  which only Godot's mixer plays, on the game's one thread; a slow frame starved it and
  the music came out rough. It has a 100 ms buffer on the web (`output_latency.web`),
  which delays nothing but the music. Asking for the Radeon instead (WebGL's
  `powerPreference: "high-performance"`) does get it, but the funeral ran at half the
  frame rate there, in headless Chromium and in the player's Chrome alike: the frames are
  still copied to the Intel chip that drives the screen. So the page doesn't ask. Known gaps: the HUD's
  SystemFont isn't there in a browser (it falls back to Godot's own), and Esc in full screen is the browser's before it's the game's. `web.yml`
  exports it on pull requests and `tools/web_smoke.py` rides into each town in headless
  Chromium; `pages.yml` deploys it to GitHub Pages on each release, straight from the
  runner, so the 185 MB `index.pck` (over git's 100 MB file limit) never goes into the
  repository.
