#!/usr/bin/env python3
"""Lays out Puente de Plata and writes data/puente.json: a river valley in the silver
country, the night the company broke the strike. The river runs down the map, north
to south, deep and slow; one bridge carries the road over it, and a ford beside it,
just upstream, is the only place a man can wade. West of the river is the miners'
bank: their camp of tents, dark and quiet, and the rocks over the bridge where the
plunger goes. East is the company's: the bridge-keeper's powder hut at the bridgehead,
the mine head up the hill over the ford, the ore wagons waiting for sunrise, and down
the road Silverhand's big house, his ball inside it, and across the road from it the
yard, where his guards drink round a bonfire and a man is tied to a pole.

The stranger comes in on the trail past the miners' camp, in the south-west corner.

Usage: tools/.venv/bin/python tools/make_puente.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import layout  # noqa: E402

N = 84   # (80, and grown four tiles east and south: a dark way round behind the stable and the big house)

# The river: its banks as [y, west x, east x], top of the map to the bottom (past the
# edges, so it runs off them); the ford, as rows of y, upstream of the bridge and
# running up to its deck; the bridge's deck, as rows of y (it spans bank to bank,
# and a tile and a half onto each); its piers, by x, the middle one the charge's; and
# the span that goes into the river when it's blown, x from and to (see Bridge): the
# deck between the outer piers, its broken ends left on them.
RIVER = {
    "banks": [[-8, 33.5, 43.0], [0, 33.5, 43.0], [18, 33.2, 43.8], [30, 34.0, 43.0], [46, 33.2, 44.0],
              [62, 35.0, 45.0], [80, 34.2, 44.2], [84, 34.4, 44.4], [92, 34.4, 44.4]],
    "ford": [30.5, 37.0],
    # and far down, below the company's row, the other way over: no bridge, the bed up
    # near the top, the miners' side to the company town's (the river's "shallows")
    "shallows": [[73.6, 76.6]],
    "bridge": [37.0, 40.0],
    "piers": [36.0, 38.6, 41.2],
    "fall": [36.3, 40.9],
}

# The job (see Bridge): the company's powder, a crate left round the side of the powder
# hut, on the river side, out of the porch lamp's light and the door guard's way; the
# middle pier's foot in the ford, where it's set; the miners' plunger dug in among the
# rocks on their bank south of the road, and their wire from it down the bank and along
# the ford under the deck's edge to the pier; and their camp, the tents he comes back to
# once it's done (x0, y0, x1, y1).
BRIDGE = {"powder": [44.8, 31.3], "pier": [38.6, 36.3], "plunger": [27.7, 45.5],
          "wire": [[27.7, 45.5], [29.4, 43.8], [31.6, 41.2], [32.6, 38.2], [33.6, 36.6], [38.2, 36.4]],
          "camp": [4.0, 50.0, 25.0, 75.0]}

STREETS = [
    [0, 37.2, 33, 39.8],       # the miners' road down to the bridge
    [44, 37.2, 84, 39.8],      # the company road, from the bridge past the big house and on east
    [50, 16, 53, 37.2],        # the ore road down from the mine head
    [2.5, 39.8, 5.5, 60],      # the trail up from the camp to the road
    [0, 59, 5.5, 62],          # and in from the west, where he comes
]

BUILDINGS_AT = [
    # the miners' bank
    ("jacal", 27, 32.5),            # the toll at the west bridgehead
    ("cabin_b", 12, 22),            # an old ore shed, given up
    # the company's bank
    ("powder_hut", 46.5, 33.0),     # the bridge-keeper's: the company's powder
    ("headframe", 53.5, 9.0),       # the mine head, up the hill over the ford
    ("mill", 58.5, 13.0),
    ("casa_grande", 66, 25),        # Silverhand's big house, its front to the road
    ("barracks", 55, 64),           # the guards' bunkhouse, behind the yard
    # past it the company's own little town, two rows down to the edge: on the street,
    # the store the miners owe, the assayer's where the silver's weighed, the barber's
    # baths and the company cantina; below them the men's houses, cabins and jacales
    ("company_store", 51.5, 72.5),
    ("assay_office", 60.0, 72.5),
    ("barber", 65.5, 72.5),
    ("cantina", 71.0, 71.5),
    ("jacal", 47.0, 80.4), ("cabin", 51.5, 79.4), ("jacal_b", 61.8, 80.4), ("cabin_b", 66.5, 79.4),
    ("jacal", 74.0, 80.4),
    ("adit", 63.5, 0.5),            # the mine's mouths in the hill behind the big house
    ("adit_b", 71.0, 0.5),
    ("stable", 73.5, 43.5),
]

# The miners' camp: tents in rows, south-west, where the people paying him sleep.
TENTS = [(6, 53), (10.5, 53.5), (15, 53), (19.5, 54), (7, 59), (12, 58.8), (17, 59.2), (22, 60.0),
         (8, 66), (13.5, 66.5), (19, 66), (10, 72), (16, 72.5)]
TENTS = [("tent" if i % 3 else "tent_b", x, y) for i, (x, y) in enumerate(TENTS)]

PROPS = [
    # the miners' camp: their fire, their gear, a cart
    ("crate", 9.4, 57.4), ("barrel", 14.4, 57.0), ("sacks", 20.0, 57.8), ("wagon", 22.5, 66.2),
    ("crate", 16.4, 64.0), ("barrel", 6.2, 64.2), ("woodpile", 12.0, 70.0),
    # rocks along the west bank: the plunger's, over the bridge, and a way up it in the dark
    ("rock_c", 24.0, 43.6), ("rock", 26.6, 46.2), ("rock_b", 28.8, 44.4), ("rock", 27.8, 48.8),
    ("rock_b", 30.6, 46.8), ("rock", 29.6, 27.4), ("rock_c", 30.0, 23.0), ("rock_b", 28.6, 20.4),
    ("rock", 31.2, 52.2), ("rock_b", 30.2, 56.0), ("rock", 31.0, 12.0), ("rock_b", 29.0, 6.0),
    # the scrub north of the road, dead trees and agave
    ("dead_tree", 8.0, 10.0), ("dead_tree_b", 20.0, 6.0), ("dead_tree", 4.0, 30.0), ("dead_tree_b", 22.0, 30.0),
    ("agave", 15.0, 14.0), ("agave", 6.0, 18.0), ("agave", 25.0, 15.0), ("agave", 18.6, 33.4),
    ("cactus", 10.0, 33.0), ("cactus", 24.0, 10.0), ("cactus", 2.0, 46.0), ("cactus", 13.0, 46.0),
    # the bank's reeds, either side
    ("reeds", 32.6, 14.0), ("reeds_b", 32.4, 24.0), ("reeds", 32.6, 50.0), ("reeds_b", 33.6, 60.0),
    ("reeds", 44.0, 16.0), ("reeds_b", 44.2, 50.0), ("reeds", 45.0, 64.0), ("reeds_b", 44.4, 26.0),
    # the bridge: its rail on the downstream side, over the deep water
    ("fence_x", 32.4, 39.75), ("fence_x", 36.6, 39.75), ("fence_x", 40.8, 39.75),
    # the bridgehead: the keeper's stores
    ("crate", 50.0, 33.6), ("dyn_crate", 50.0, 35.0), ("barrel", 45.0, 41.2),
    # the mine head: the ore bin over the ford, timbers, carts of ore
    ("crate_stack", 46.6, 25.0), ("ties_x", 47.0, 22.0), ("wagon", 54.0, 18.2), ("sacks", 57.6, 19.4),
    ("rock_c", 47.0, 15.0), ("rock", 50.0, 5.0), ("rock_b", 62.0, 8.0),
    # the ore wagons on the road's north side, waiting for sunrise
    ("wagon", 53.6, 33.8), ("wagon", 56.8, 33.8), ("wagon", 60.0, 33.8),
    # before the big house: hitching rails either side of the forecourt, lamps along it
    ("hitch", 64.0, 35.6),
    ("hitch", 74.5, 35.6),
    # the yard: the guards' party round the bonfire, card tables, barrels, the pole
    ("table", 57.4, 47.6), ("chair", 56.8, 47.2), ("chair", 58.2, 48.4), ("chair", 57.0, 48.6),
    ("table", 58.4, 54.4), ("chair", 57.8, 54.0), ("chair", 59.2, 55.0),
    ("table", 70.0, 47.8), ("chair", 69.4, 47.4), ("chair", 70.8, 48.6),
    ("barrel", 56.0, 45.0), ("barrel", 56.7, 45.2), ("barrel", 72.0, 57.6), ("barrel", 72.7, 57.4),
    ("crate_stack", 61.0, 44.6), ("crate", 66.0, 58.2), ("wagon", 64.0, 60.6),
    # (the pole the strike leader's tied to, at 70.8, 63.0, is the captive's: levels.json;
    # out past the yard's lanterns on the bunkhouse side, in the dark)
    # and dressed for it: lines of lanterns strung round the yard with the fiesta's
    # pennants, the long tables from the wake set out with benches, a goat on the spit
    ("lanterns_x", 55.5, 43.4), ("lanterns_x", 60.5, 43.4), ("lanterns_x", 65.5, 43.4),
    ("lanterns_x", 56.0, 59.4), ("lanterns_x", 61.0, 59.4),
    ("lanterns_y", 53.9, 48.5), ("lanterns_y", 73.4, 50.0),
    ("feast_x", 64.6, 44.9), ("bench_x", 64.6, 44.4), ("bench_x", 64.6, 46.0),
    ("feast_y", 71.2, 51.2), ("bench_y", 70.7, 51.2), ("bench_y", 72.3, 51.2),
    ("cookfire", 59.8, 57.0),
    # the company's signal rockets, on their stand at the yard's corner toward the bridge
    # (see TURNOUT)
    ("rocket_stand", 52.6, 44.8),
    # the big house's forecourt lit for the guests coming and going
    ("lamp_post", 63.0, 36.2), ("lamp_post", 76.4, 36.2),
    # and two more either side of the door, over the guests' knots, so they stand in
    # the light and not in the house's shadow
    ("lamp_post", 68.8, 34.2), ("lamp_post", 73.6, 34.2),
    # behind the bunkhouse, the dark way out to the river
    ("woodpile", 51.0, 66.0), ("barrel", 66.0, 64.6), ("dead_tree", 49.0, 72.0), ("rock_c", 47.4, 58.0),
    ("rock", 47.0, 50.0), ("agave", 76.0, 70.0), ("cactus", 70.0, 74.0), ("dead_tree_b", 77.0, 12.0),
    # the north-west: the miners' own burying ground, the strike's dead under new
    # crosses; the old diggings by the ore shed given up; pines on the hill
    ("fence_x", 14.0, 7.4), ("fence_x", 18.0, 7.4),
    ("cross", 15.0, 8.6), ("cross", 16.6, 8.6), ("cross", 18.2, 8.6), ("cross", 19.8, 8.6),
    ("mound", 14.7, 9.2), ("mound", 16.3, 9.2), ("mound", 17.9, 9.2), ("mound", 19.5, 9.2),
    ("cross", 15.8, 11.0), ("cross", 17.4, 11.0), ("mound", 15.5, 11.6), ("mound", 17.1, 11.6),
    ("pine", 2.4, 3.0), ("pine", 5.0, 13.6), ("pine", 1.6, 22.4), ("pine", 25.6, 1.4), ("pine", 24.0, 25.4),
    ("pine", 15.0, 28.0),
    ("rubble", 8.4, 23.6), ("rubble", 9.0, 26.4), ("stump", 18.6, 18.6), ("wagon_over", 20.0, 16.4),
    ("ties_x", 7.0, 20.4), ("well", 14.4, 34.0),
    # the miners' bank south of the road, on the way up from the camp
    ("dead_tree", 9.0, 47.6), ("rock", 20.0, 50.0), ("stump", 16.4, 43.4),
    ("washline_b", 23.4, 63.8), ("covered_wagon", 25.4, 70.8), ("pine", 2.6, 75.6), ("pine", 26.4, 75.4),
    ("rock_b", 6.0, 78.0), ("rock", 20.0, 78.4),
    # the north-east: the mill's spoil heaps, ore carts, pines up the hill
    ("mine_track", 65.5, 3.5), ("mine_track", 65.5, 7.5), ("ore_cart", 65.5, 5.2),
    ("rock_c", 62.0, 5.6), ("rubble", 68.4, 8.4), ("rubble", 70.6, 5.2), ("rubble", 63.0, 9.8),
    ("ties_x", 67.6, 14.2), ("crate_stack", 70.0, 11.6), ("sacks", 64.4, 19.6), ("wagon", 66.6, 19.2),
    ("pine", 78.4, 2.0), ("pine", 77.4, 7.2), ("pine", 72.4, 16.4), ("pine", 77.6, 20.4), ("pine", 61.4, 1.6),
    ("pine", 45.6, 3.6), ("pine", 48.4, 10.4),
    # the telegraph along the company road, wire to the city
    ("telegraph", 49.0, 36.6), ("telegraph", 57.0, 36.6), ("telegraph", 79.0, 36.6),
    # the south-east: the corral by the stable, the bunkhouse's water tower, rail
    # ties stacked for the company's railroad to come
    ("fence_y", 74.4, 50.0), ("fence_y", 74.4, 54.0), ("fence_x", 74.4, 58.0), ("fence_x", 76.0, 49.8),
    ("horse_grey", 75.4, 52.0), ("horse_sorrel", 76.2, 55.4), ("trough", 77.6, 50.6),
    ("water_tower", 67.6, 69.6), ("covered_wagon", 78.6, 78.0),
    ("pine", 75.0, 65.6), ("pine", 77.6, 73.6), ("pine", 72.0, 77.4), ("pine", 46.6, 76.4),
    ("rock_b", 69.8, 78.0),
    # the company row, out past the bunkhouse: two of the company's men off duty at a fire
    # between the store and the assayer's, away from the party (see ENEMIES); the
    # store's goods on its porch, and dark all round
    ("crate", 50.6, 76.0), ("barrel", 57.0, 76.4), ("sacks", 62.6, 77.2),
    ("hitch", 72.4, 77.0), ("trough", 75.2, 77.0), ("barrel", 77.6, 75.8),
    # and round the houses: wash on the line, wood for the stove, trees left standing
    ("washline_b", 47.2, 79.2), ("woodpile", 56.0, 80.2), ("woodpile", 71.8, 82.6), ("stump", 60.0, 82.6),
    ("pine_b", 49.4, 69.8), ("pine_b", 57.6, 81.6), ("pine_b", 64.4, 69.4), ("pine", 79.6, 62.0),
    ("pine_b", 80.4, 69.4), ("pine_b", 78.0, 81.2), ("dead_tree_b", 45.6, 69.0), ("pine_b", 64.0, 77.4),
    # grown east and south (N): pines and scrub out behind the stable and the big house,
    # the way round in the dark
    ("pine", 81.2, 26.0), ("pine", 81.6, 58.6), ("agave", 81.0, 44.0), ("rock_b", 82.0, 66.0),
    ("pine", 81.4, 80.0), ("dead_tree", 79.0, 30.4), ("cactus", 56.0, 82.0), ("telegraph", 83.0, 36.6),
    # the mine mouths behind the big house: the track out of the first down to the
    # mill, an ore cart on it, the spoil the carts tip
]

# The fires: the miners' own, low; one by the mine head's guard; the yard's bonfire,
# big and built up to last the night; the company row's, between the store and the assayer's.
FIRES = [(13.0, 63.2, 0.5, 1.0), (56.0, 22.0, 0.8, 1.0), (63.6, 50.6, 5.0, 1.6), (58.4, 79.0, 3.0, 0.8)]   # (x, y, fuel, size: the bonfire's stacked to burn till dawn)

# Facing, as the screen goes: west along the road 206, east 26, north 334, south 154.
W, E, NORTH, S = 206, 26, 334, 154
SW, NW = 180, 270

# The rurales' officer, in his own words for the night (his type's are for the train).
TENIENTE = {"spot": ["¡Ahí está! ¡Fuego!", "¡Rurales, a él!"], "reload": ["¡Cúbranme!"], "flee": ["¡Reagrúpense!"]}

# The company's men (see DESIGN.md, Bandit types: the company). The sober ones keep
# the bridge and the mine head; the yard's drunk (a placement's "drunk"), all but the
# man by the pole and the ones who never drink: the foreman on his rounds, the
# detective walking the dark between the yard and the bridge, and the marksman.
ENEMIES = [
    # the bridge: the sober ones, ready for a night's work, spread out so that each can
    # be taken alone (placed with intent, 4.8): the deck walked with a lantern; on the
    # miners' bank a man walking from the ford's west bank up into the rocks, in the
    # dark, and the toll left empty; on the company's, a man up and down before the powder
    # hut's door with a lantern (the crate's round the side, in the dark) and one down the bank below the bridge in the dark, watching the rocks
    # across the water. The old ore shed up the miners' bank, where the strikers met,
    # has a man of its own with a torch (the night's torches are the roused men's: see
    # Night; he's the one that was lit from the start), off on his own.
    {"kind": "guard", "x": 12.6, "y": 27.0, "facing": S, "torch": True},            # at the ore shed's corner, over the miners' road
    {"kind": "guard", "x": 33.0, "y": 38.5, "patrol": [[33.0, 38.5], [44.6, 38.5]], "linger": [4.0, 7.0]},   # walking the deck, a lantern, and a while at each end looking out (user, 2026-12-17)
    {"kind": "guard", "x": 45.6, "y": 46.0, "facing": W},                          # below the bridge, over the water
    {"kind": "guard", "x": 46.4, "y": 36.9, "patrol": [[46.4, 36.9], [51.4, 36.9]]},   # the powder hut's door, up and down in front of it
    {"kind": "guard", "x": 31.4, "y": 35.6, "patrol": [[31.4, 35.6], [31.4, 30.0], [30.8, 24.8]], "lantern": False},   # the ford's west bank and up into the rocks, in the dark
    # the mine head over the ford: the marksman on the ore bin, a guard at the fire
    {"kind": "marksman", "x": 47.6, "y": 27.6, "facing": SW},
    {"kind": "guard", "x": 55.0, "y": 21.0, "facing": S},
    # before the big house: Silverhand out among his guests, two guards at his door,
    # and the government's honoured guests, the rurales and their teniente
    {"kind": "silverhand", "x": 70.6, "y": 34.2, "facing": S},
    {"kind": "guard", "x": 65.2, "y": 33.8, "facing": S},
    {"kind": "guard", "x": 75.4, "y": 33.8, "facing": S},
    {"kind": "rural", "x": 66.4, "y": 35.4, "facing": W},
    {"kind": "rural", "x": 73.4, "y": 35.4, "facing": E},
    {"kind": "teniente", "x": 69.0, "y": 35.6, "facing": S, "shouts": TENIENTE},
    # the yard: the party
    {"kind": "gunslinger", "x": 62.0, "y": 49.4, "facing": E},                     # by the fire, the guest of honour
    {"kind": "gambler", "x": 58.0, "y": 46.8, "facing": S},
    {"kind": "gambler", "x": 59.6, "y": 53.8, "facing": W},
    {"kind": "saloon_girl", "x": 70.4, "y": 46.8, "facing": S},                    # one of the company's own, at the card table
    {"kind": "drunkard", "x": 67.8, "y": 50.4, "facing": W},                      # (off the dance floor, by it)
    {"kind": "drunkard", "x": 64.6, "y": 53.4, "facing": NORTH},
    {"kind": "drunkard", "x": 71.0, "y": 49.2, "facing": SW},
    {"kind": "strikebreaker", "x": 61.6, "y": 52.6, "facing": E, "drunk": True},
    {"kind": "strikebreaker", "x": 57.6, "y": 51.0, "facing": E, "drunk": True},
    # the south ford, down past the company's row: a sober guard with a lantern stood
    # square in its mouth on the company's bank, watching the water (a wader's heard
    # from the middle of it, and there's no getting out past him), taken
    # from the yard's strikebreakers, in his place in the list. The bridge blown, he
    # walks up the bank to look at the wreck and stays there (a placement's "wreck":
    # where, and which way he looks), and the ford's open.
    {"kind": "guard", "x": 44.9, "y": 75.1, "facing": W, "sober": True, "lantern": True, "wreck": [46.4, 42.8, NW]},
    {"kind": "strikebreaker", "x": 67.6, "y": 46.6, "facing": SW, "drunk": True},
    {"kind": "strikebreaker", "x": 62.8, "y": 56.2, "facing": NORTH, "drunk": True},
    {"kind": "guard", "x": 63.4, "y": 47.4, "facing": S, "drunk": True},
    {"kind": "guard", "x": 57.4, "y": 78.6, "facing": E, "drunk": True},            # at the company row's fire, off duty, a bottle between them, talking

    # the miners' burying ground up the bank, the strike's dead: a man sober with a
    # lantern keeps watch on it (the company would sooner the miners didn't gather at
    # their dead), and now and then walks over to pass the time with the man at the ore
    # shed or the one by the ford, and back (a placement's "visits"): so a body left at
    # either is found, and a man gone is missed. Taken from the yard's drinkers; in
    # their place in the list, so the rest are as they were. Behind him, west, the
    # pines and the dark to leave him in.
    {"kind": "guard", "x": 17.0, "y": 13.4, "facing": S, "sober": True, "lantern": True,
     "visits": {"posts": [[12.6, 27.0], [31.4, 35.6]], "every": [50.0, 110.0], "talk": [10.0, 18.0]}},
    {"kind": "guard", "x": 59.4, "y": 78.8, "facing": W, "drunk": True},            # (and his mate across it)
    {"kind": "guard", "x": 69.8, "y": 64.2, "facing": E},                          # by the pole, sober, watching the prisoner
    # round the yard with a lantern, and out round the back of the bunkhouse, in the
    # dark, every time: the one place he's alone
    {"kind": "foreman", "x": 54.2, "y": 42.6, "patrol": [[54.2, 42.6], [72.6, 42.6], [72.6, 60.2], [66.2, 62.6], [63.4, 70.4],
                                                          [53.6, 70.4], [53.6, 61.0]]},
    # no light: he sees without; from the yard's west edge to the bridgehead and on down
    # the bank past the man below the bridge to the rocks, back up the dark west of the
    # yard; and every third time he's by the bridge, he goes over it to the toll and back
    # (a placement's "crossing")
    {"kind": "detective", "x": 58.0, "y": 41.6, "patrol": [[58.0, 41.6], [47.8, 41.6], [46.6, 46.8], [46.8, 52.4], [50.6, 48.4]],
     "lantern": False,
     "crossing": {"after": 1, "every": 3, "points": [[45.6, 38.4], [30.0, 38.0], [45.6, 38.4]]}},
    # at the rockets' stand, sober, letting off the party's fireworks on the clock (see
    # Fireworks); last, so the rest are as they were
    {"kind": "guard", "x": 50.8, "y": 45.2, "facing": E, "fireworks": True, "sober": True, "lantern": False},
    # at the second mine mouth, behind the big house, a lantern: the hill's only light
    {"kind": "guard", "x": 73.5, "y": 4.4, "facing": S, "sober": True, "lantern": True},
]

BIG_HOUSE = [70.0, 32.4]   # (its door: where the party's guests and waiters run, and the waiters' pantry)

CIVILIANS = [
    # the miners, up late at their fire
    {"kind": "peon", "x": 11.8, "y": 63.6, "facing": E},
    {"kind": "peon", "x": 14.8, "y": 64.0, "facing": W},
    {"kind": "townsman", "x": 13.2, "y": 64.9, "facing": NORTH},
    {"kind": "townswoman", "x": 18.4, "y": 58.6, "facing": W},
    # Silverhand's guests, glass in hand: two knots out on the forecourt for the air,
    # and a few come over to the yard to see how the other half has its fun. They
    # mingle at their own end of it, and run for the big house at any trouble.
    {"kind": "party_gent", "x": 67.4, "y": 35.0, "facing": W, "refuge": BIG_HOUSE},
    {"kind": "party_lady", "x": 68.2, "y": 35.6, "facing": NORTH, "refuge": BIG_HOUSE},
    {"kind": "party_gent", "x": 66.8, "y": 36.2, "facing": E, "refuge": BIG_HOUSE},
    {"kind": "party_gent", "x": 71.6, "y": 34.8, "facing": S, "refuge": BIG_HOUSE},
    {"kind": "party_lady", "x": 72.4, "y": 35.8, "facing": W, "refuge": BIG_HOUSE},
    {"kind": "party_lady", "x": 71.2, "y": 36.4, "facing": NORTH, "refuge": BIG_HOUSE},
    {"kind": "party_gent", "x": 60.2, "y": 46.0, "facing": E, "refuge": BIG_HOUSE},
    {"kind": "party_lady", "x": 61.0, "y": 46.6, "facing": NORTH, "refuge": BIG_HOUSE},
    {"kind": "party_gent", "x": 67.0, "y": 53.4, "facing": E, "refuge": BIG_HOUSE},
    {"kind": "party_lady", "x": 67.8, "y": 52.8, "facing": SW, "refuge": BIG_HOUSE},
    # the waiters, out of the big house's door with their trays and back for more
    {"kind": "waiter", "x": 71.4, "y": 33.0, "facing": S, "refuge": BIG_HOUSE},
    {"kind": "waiter", "x": 72.2, "y": 33.3, "facing": S, "refuge": BIG_HOUSE, "palette": 1},
    # hired for the party: the band on their stools south of the feast table, facing
    # the dance floor and the fire, and the girls, who'd sooner dance than stand
    {"kind": "fiddler", "x": 64.6, "y": 46.9, "facing": S, "refuge": BIG_HOUSE},
    {"kind": "guitarist", "x": 65.6, "y": 46.8, "facing": S, "refuge": BIG_HOUSE},
    {"kind": "cornetist", "x": 66.6, "y": 46.9, "facing": S, "refuge": BIG_HOUSE},
    {"kind": "saloon_girl", "x": 63.0, "y": 47.8, "facing": S},
    {"kind": "saloon_girl", "x": 66.0, "y": 51.4, "facing": W},
]

HOLDOUTS = [{"name": "big house", "x": 70.0, "y": 32.4}, {"name": "bunkhouse", "x": 60.0, "y": 68.6},
            {"name": "toll", "x": 28.5, "y": 36.2}]
ENTRIES = [{"name": "the west road", "x": 0.7, "y": 38.5}, {"name": "the east road", "x": 83.3, "y": 38.5},
           {"name": "the mine road", "x": 51.5, "y": 0.7}]
# The party: its heart in the yard, and as far as it reaches (the forecourt too, not
# the bridge): the men posted within it drink (see Enemy, "party").
PARTY = {"x": 65.0, "y": 46.0, "r": 13.0}
# The band: where it plays from and how far it's heard (tiles), and the dance floor
# before it, where the girls take the drunk men to turn (see Band).
BAND = {"x": 65.6, "y": 46.9, "r": 18.0, "floor": [65.6, 49.3], "floor_r": 1.5}
# The party turning out (see Turnout): the rocket's stand; the forecourt, whose men
# stay by Silverhand and his door ("keep": x, y, r); and the spots round the bridge
# and the ford a search party's round goes by, in a loop, each party starting a step
# further on (the east bridgehead, the deck, the toll, the ford's two banks, the
# powder hut).
TURNOUT = {"rocket": [52.6, 44.8], "keep": [70.0, 34.5, 6.0],
           "spots": [[45.6, 38.4], [38.0, 38.4], [30.0, 38.0], [32.4, 33.0], [44.8, 32.2], [48.6, 36.4]]}
# The fireworks (see Fireworks): let off from the rockets' stand, a volley every 40 s,
# two rockets to it, each to one of these places (name, x, y, weight), so each burst
# lights a different part of the night: the party most, then the forecourt and the
# bridge, and now and then behind the big house, the powder hut, the stable's corral,
# the bunkhouse or the near bank below the bridge.
FIREWORKS = {"stand": [52.6, 44.8], "every": 40.0, "volley": 2, "first": 25.0,
             "places": [["the yard", 64.0, 51.0, 3.0], ["the forecourt", 70.0, 36.0, 2.0],
                        ["the bridge", 39.0, 38.4, 2.0], ["behind the big house", 69.0, 20.5, 1.0],
                        ["the powder hut", 48.0, 34.0, 1.0], ["the corral", 77.0, 52.0, 1.0],
                        ["the bunkhouse", 58.0, 61.0, 1.0], ["below the bridge", 47.0, 48.0, 1.0]]}
CENTER = {"x": 60.0, "y": 38.5}   # (the road before the ore wagons)
PLAYER = {"x": 1.6, "y": 60.4}    # in on the trail past the camp

BUILDING_KINDS = {k for k, *_ in BUILDINGS_AT}


def wet(x, y, pad=0.0):
    """Is (x, y) in the deep water (not the ford, not on the deck)? `pad` tiles of
    the bank counted in."""
    bk = RIVER["banks"]
    for (y0, w0, e0), (y1, w1, e1) in zip(bk, bk[1:]):
        if y0 <= y <= y1:
            k = (y - y0) / (y1 - y0) if y1 > y0 else 0.0
            xw, xe = w0 + (w1 - w0) * k, e0 + (e1 - e0) * k
            if not (xw - pad < x < xe + pad):
                return False
            return not (RIVER["ford"][0] <= y <= RIVER["bridge"][1]) \
                and not any(s0 <= y < s1 for s0, s1 in RIVER.get("shallows", []))
    return False


def check_river(objects, people):
    """Exit if anyone stands, walks or is placed solid in the deep water."""
    errors = []
    for o in objects:
        if layout.BUILDINGS[o["type"]][2] == "none":
            continue
        fp = layout.footprint(o["type"], o["x"], o["y"])
        if any(wet(x, y, 0.2) for x in (fp[0], fp[2]) for y in (fp[1], fp[3])):
            errors.append(f"{o['type']} at {o['x']},{o['y']} stands in the river")
    for e in people:
        pts = [(e["x"], e["y"])] + [tuple(q) for q in e.get("patrol", [])]
        for a, b in zip(pts, pts[1:] + pts[-1:]):
            for i in range(11):
                x, y = a[0] + (b[0] - a[0]) * i / 10, a[1] + (b[1] - a[1]) * i / 10
                if wet(x, y, 0.3):
                    errors.append(f"{e.get('kind', e.get('name'))} at {x:.1f},{y:.1f} is in the river")
                    break
    if errors:
        print("\n".join(errors))
        sys.exit(1)


def main():
    objects = [{"type": k, "x": x, "y": y} for k, x, y in BUILDINGS_AT + TENTS + PROPS]
    objects += [dict({"type": "campfire", "x": x, "y": y, "fuel": f}, **({"size": k} if k != 1.0 else {}))
                for x, y, f, k in FIRES]
    solid = layout.check(N, objects, ENEMIES + CIVILIANS + ENTRIES + HOLDOUTS
                         + [dict(CENTER, kind="centre"), dict(PLAYER, kind="stranger")]
                         + [{"kind": "plunger", "x": BRIDGE["plunger"][0], "y": BRIDGE["plunger"][1]},
                            {"kind": "powder", "x": BRIDGE["powder"][0] + 0.4, "y": BRIDGE["powder"][1] + 0.28}]
                         + [{"kind": "search spot", "x": x, "y": y} for x, y in TURNOUT["spots"]])
    check_river(objects, ENEMIES + CIVILIANS + ENTRIES + HOLDOUTS + [PLAYER])
    posts = [p for p in layout.make_posts(N, STREETS, solid, ENEMIES, PLAYER, BUILDING_KINDS, wanted=80)
             if not any(wet(x, y, 0.4) for x, y in [(p["x"], p["y"])] + [tuple(q) for q in p.get("patrol", [])])][:64]
    layout.write("puente.json", {
        "name": "Puente de Plata",
        "size": N,
        "ground": "ground_puente",
        "streets": STREETS,
        "mud": [],
        "river": RIVER,
        "objects": objects,
        "player": PLAYER,
        "enemies": ENEMIES,
        "civilians": CIVILIANS,
        "holdouts": HOLDOUTS,
        "posts": posts,
        "entries": ENTRIES,
        "center": CENTER,
        "posse": False,
        "party": PARTY,
        "band": BAND,
        "turnout": TURNOUT,
        "fireworks": FIREWORKS,
        "bridge": BRIDGE,
        "foe_count": "COMPANY MEN",   # (the count at the top of the screen)
    })
    print("Puente de Plata: %d buildings, %d tents, %d props, %d company men, %d folk, %d guard posts" % (
        len(BUILDINGS_AT), len(TENTS), len(PROPS), len(ENEMIES), len(CIVILIANS), len(posts)))


if __name__ == "__main__":
    main()
