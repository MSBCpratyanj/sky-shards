"""Sporewood: a forest of giant mushrooms. From the landing in the south a glade opens towards three tall caps on a knoll. West
of it lies a hollow with a dark lake that shines at night, east a wall that springy caps lead up, and in the north, on the
highest terrace, a ring of ancient caps stands around the way down. A fallen giant bridges the way there."""
import numpy as np

from kit import Design
from land import curve, erode, fbm, mix, near_line, ridged, settle, step, terraces

SEED = 616161
I = Design("mushroom", 12, SEED)
I.set_rim(160.0, 0.15, SEED + 3)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
landing, gate, dungeon = (4.0, 122.0, 3.0), (-38.0, 98.0, 4.6), (2.0, -100.0, 19.0)
mere, knoll, steps, ledge = (-88.0, 26.0), (4.0, 40.0), (90.0, 24.0), (112.0, -14.0)

h = 4.0 + fbm(x, z, 74, SEED + 4, 5) * 11 + ridged(x, z, 46, SEED + 5, 4) * 4
h = h + step(20, 92, -z + wob * 22) * 9  # it rises to the north
h = h + 9.0 * step(30, 10, at(*knoll) + wob * 6)
east = step(88, 100, x + wob * 7 + np.maximum(-z - 60, 0) * 0.5 + np.maximum(z - 52, 0) * 0.9)
h = h + east * 9.0
hollow = step(58, 20, np.hypot(x - mere[0], (z - mere[1]) * 0.85) + wob * 9)
h = mix(h, -2.6 + fine * 0.6, hollow)
glade = step(34, 18, np.hypot(x - 6, (z - 96) * 0.72) + wob * 6)  # the view from the landing
h = mix(h, 3.4 + (122 - z) * 0.02 + fine * 0.3, glade * 0.9)
h = h * mix(1.0, 0.6, step(0.84, 1.0, I.edge))
craggy = step(6, 12, h) * step(-0.12, 0.2, fbm(x, z, 40, SEED + 9, 3)) * 0.9 * (1 - glade)
h = terraces(h, 5.0, np.maximum(craggy, east * step(0.95, 0.4, east) * 0.9), wob * 0.4 + fine * 0.12)
h = erode(h, np.maximum(glade, east * 0.7), 52000, 5)
I.h = settle(h, np.maximum(glade, craggy), 22, 0.95)
I.level("dungeon", *dungeon[:2], dungeon[2], 23, 36)
I.level("landing", *landing[:2], landing[2], 19, 34)
I.level("gate", *gate[:2], gate[2], 11, 22)
I.level("ledge", *ledge, 17.0, 13, 22)
I.level("steps", *steps, 5.0, 11, 19)
I.level("halfway", 101, 11, 11.0, 5, 9)

lake = I.lake("mere", *mere, 25, -2.9, 3.4, 0.30, 0.34, 11)
spring = I.lake("spring", -42, -66, 8, 9.2, 1.3, 0.3, 0.42, 17)
brook = curve([(-47, -60, 9.2), (-53, -52, 9.0), (-57, -47, 5.9), (-62, -38, 5.5), (-68, -26, 4.9), (-73, -18, 1.4), (-76, -8, 0.8), (-80, 4, -2.86)], 0.7)
outlet = I.over_the_edge(-108, 34, -2.9, 2.72)
I.stream(brook, 3.6)
I.stream(outlet[outlet[:, 2] > -4.2], 4.6)
rim = lambda a, k=0.93: I.rim_at(a, k)
I.roads({
    "gate": [(4, 118), (-8, 108), (-24, 101), (-38, 98)],
    "dungeon": [(4, 118), (10, 96), (16, 76), (30, 56), (34, 34), (24, 12), (8, -2), (-2, -14), (0.5, -20), (5.5, -32), (10.5, -44), (14, -52), (21, -61), (20, -72), (8, -81), (2, -92)],
    "mere": [(16, 76), (-10, 74), (-34, 62), (-58, 44), (-62, 20), (-54, -6), (-34, -20), (-2, -14)],
    "steps": [(34, 34), (52, 34), (72, 32), (88, 25)],
    "ledge": [(8, -2), (40, -8), (62, -22), (78, -46), (98, -44), (110, -26), (112, -16)],
    "ring": [(78, -46), (68, -74), (44, -92), (24, -98), (12, -99)],
}, 0.38, 1.7, -20)
I.pond(*mere, -2.9, step(1.35, 1.3, lake), step(1.14, 1.12, lake))
I.pond(-42, -66, 9.2, step(1.35, 1.3, spring), step(1.14, 1.12, spring))
for line, w in ((brook, 3.0), (outlet, 4.2)):
    I.river(line, w)

I.gravel = step(3.0, 1.4, I.wet_way + fine) * 0.8
I.mud = np.clip(step(1.5, 1.05, lake) + hollow * 0.6 * step(0.0, 0.3, fbm(x, z, 13, SEED + 14, 3)), 0, 1) * (I.road > 2.4)
I.moss = np.clip(step(-0.2, 0.25, fbm(x, z, 30, SEED + 16, 4)) + hollow * 0.6 - glade * 0.5, 0, 1)
place, field = at(*dungeon[:2]), at(*landing[:2])
I.bare = np.maximum(step(16, 11, place) * 0.8, I.keep)
I.bare = np.maximum(I.bare, 0.34)  # the undergrowth covers it as well, and blades cost time
rock = I.paint()
I.begin_things([place < 17.5, field < 18.5, at(*gate[:2]) < 9.5, at(*ledge) < 11, at(*steps) < 9, at(101, 11) < 5])
wood = (1 - glade) * (I.edge < 0.93)
open_ = 1 - step(20, 34, at(40, 66) + wob * 8)  # a second glade, for a house
clumps = I.patch(34, 20, -0.2, 0.25)


def stand(kind, px, pz, size, turn=0.0, sink=0.3, high=None):
    """One thing at a place of its own."""
    I.things.setdefault(kind, []).append([px, (float(I.at(I.h, px, pz)) if high is None else high) - sink, pz, turn, size])
    I.taken = np.vstack([I.taken, [px, pz, 5.0 * size]])


# The three on the knoll, which one sees from the landing, and the gate below its own cap.
for px, pz, s, t in ((-3, 40, 1.34, 0.4), (9, 48, 0.92, 2.2), (10, 32, 1.08, 4.0), (-9, 50, 0.66, 5.0)):
    stand("mushroom_parasol", px, pz, s, t)
for px, pz, s in ((-20, 128, 0.95), (28, 116, 1.05), (31, 98, 0.8), (-19, 88, 0.72)):  # they frame the view
    stand("mushroom_parasol", px, pz, s, px)
stand("mushroom_parasol", -49, 88, 1.0, 1.1)
stand("mushroom_bell", -50, 104, 1.0, 0.2)
# The ring of ancient caps around the way down. It is open to the south.
for i in range(9):
    a = np.pi / 2 + 0.52 + (2 * np.pi - 1.04) * i / 8
    r = 25.5 + (i % 2) * 2.0
    stand("mushroom_parasol", dungeon[0] + np.cos(a) * r, dungeon[1] + np.sin(a) * r, [1.18, 0.98, 1.10][i % 3], i * 1.7, 0.4, dungeon[2])
# Springy caps up the eastern wall, each within reach of the one before.
for px, pz in ((92.0, 15.0), (100.5, 11.5)):
    stand("mushroom_bouncer", px, pz, 1.05, px, 0.1)
stand("mushroom_table", 122, -20, 1.0, 0.0)
stand("mushroom_table", 78, 16, 0.95, 1.0)
stand("mushroom_bouncer", 71, 20.5, 1.05, 0.0, 0.1)
stand("mushroom_table", -66, 52, 1.0, 2.0)
stand("mushroom_bouncer", -59.5, 57, 1.05, 0.0, 0.1)
# The fallen giant: the road goes through it.
way = np.array([p for p in I.meta["ways"]["dungeon"]])
k = int(np.argmin(np.hypot(way[:, 0] - 5.5, way[:, 1] + 32)))
d = way[k + 2] - way[k - 2]
stand("mushroom_log", way[k][0], way[k][1], 1.0, float(-np.arctan2(d[1], d[0])), 1.05, way[k][2])

dense = np.clip(clumps + step(0.1, 0.5, hollow) * 0.5, 0, 1)
I.grow("mushroom_parasol", 78, wood * (1 - open_) * (0.12 + dense) * step(4.5, 8, I.road), 4.6, 0.6, (0.62, 1.10), 0.4)
I.grow("mushroom_bell", 60, wood * (1 - open_) * (0.25 + hollow + clumps * 0.6) * step(4, 7, I.road), 3.6, 0.7, (0.7, 1.25), 0.3)
I.grow("mushroom_table", 7, wood * (1 - open_) * step(8, 12, I.road), 7.0, 0.4, (0.7, 0.95), 0.3)
I.grow("mushroom_stalks", 184, wood * (0.18 + clumps * 0.8 + 0.3 * step(20, 34, field) * glade), 2.4, 0.8, (0.7, 1.35), 0.1)
I.grow("mushroom_glowcap", 44, (0.12 + hollow + wood * (1 - clumps) * 0.3) * step(3.4, 5, I.road), 6.0, 0.6, (0.8, 1.3), 0.05)
I.grow("mushroom_bouncer", 12, wood * step(5, 8, I.road) * (0.3 + open_), 3.0, 0.35, (0.75, 1.15), 0.1)
I.grow("big_boulder", 20, wood * 0.12 + rock, 3.0, 1.1, (0.8, 1.5), 0.2)
I.grow("boulder", 44, 0.10 + rock, 1.8, 1.1, (0.8, 1.4), 0.1)
I.grow("crystal", 18, rock + 0.03, 1.8, 1.3, (0.9, 1.3))
I.grow("bush", 34, 0.15 + open_ * 0.5, 1.5, 0.6, (0.9, 1.3))
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
damp = np.clip(step(1.9, 1.1, I.shore) + step(9, 3, I.wet_way) + hollow, 0, 1)
I.sow("mushroom_lamps", 3900, (damp * 0.9 + I.patch(9, 35) * wood * 0.7 + 0.03) * free, (0.8, 2.6), I.rng, 0.9)
I.sow("mushroom_violets", 3200, (I.patch(8, 36) * wood + damp * 0.2) * free, (0.8, 2.6), I.rng, 0.9)
I.sow("mushroom_threads", 4300, (damp + I.patch(13, 37) * wood * 0.8 + 0.05) * free, (0.8, 1.7), I.rng, 0.8)
I.sow("mushroom_cups", 1600, I.patch(7, 38, 0.1, 0.35) * free, (0.8, 1.7), I.rng, 0.8)
I.sow("mushroom_fern", 5600, (0.12 + clumps * wood + damp * 0.4) * free, (0.9, 2.0), I.rng, 0.8)
I.sow("pebbles", 1200, (0.05 + rock + I.gravel) * free, (0.7, 1.8), I.rng, 1.4)
I.cliffs(190, 26, np.maximum.reduce([(place < 21) * 1.0, (field < 19) * 1.0, (at(101, 11) < 4) * 1.0]), kind="mushroom_cliff")
I.meta["look"] = {"grass": "mycel", "grass_hue": [0.50, 0.92, 0.98], "rock_tint": [0.60, 0.62, 0.80], "earth_tint": [0.62, 0.52, 0.66]}
I.finish(19.0, 60.0, 16)
