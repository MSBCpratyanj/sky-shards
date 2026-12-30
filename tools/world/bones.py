"""Bones: the Ribs of Oru. A golden plain across which the skeleton of a giant of the sky lies on its back: the tail and the
spine are a road along a ridge in the east, the ribs a hall without a roof in the middle, and the skull on its hill in the
north keeps the way down. In the west a town of clay towers and rock hills, in the south a pool under umbrella trees."""
import numpy as np

from kit import SOUTH, Design
from land import curve, erode, fbm, mix, near_line, ridged, settle, step, terraces

SEED = 515151
I = Design("bones", 13, SEED)
I.set_rim(178.0, 0.13, SEED + 3)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far

LANDING = (4.0, 134.0, 10.5)
GATE = (48.0, 114.0, 8.0)
SKULL = (-6.0, -122.0, 21.0)
POOL = (-58.0, 84.0, 1.6)
TOWERS = (-108.0, 6.0, 7.0)
CAGE = 5.0

# --- The ground ---

h = 5.2 + fbm(x, z, 96, SEED + 4, 4) * 5.5 + fbm(x, z, 30, SEED + 5, 3) * 1.3
north = step(48, 118, -z + wob * 14 - np.abs(x + 6) * 0.10)
h = h + north * 10
hills = [(-84, -62, 15.0, 24), (-128, -40, 11.0, 17), (-52, -34, 8.0, 13), (92, -60, 13.0, 23), (124, -28, 9.0, 16), (66, -96, 10.0, 18), (134, 70, 7.0, 15)]
rocky = np.zeros_like(h)
for hx, hz, high, wide in hills:  # hills of piled rock
    d = at(hx, hz) + wob * 7 + fine * 2
    top = step(wide * 1.25, wide * 0.30, d)
    h = h + top * high * (0.85 + 0.3 * ridged(x, z, 15, SEED + 8, 3))
    rocky = np.maximum(rocky, step(wide * 1.45, wide * 0.9, d))
h = terraces(h, 3.4, rocky * 0.92, wob * 0.35 + fine * 0.12)
h = mix(h, h * 0.72 + 0.6, step(0.84, 1.0, I.edge) * (1 - north))
h = erode(h, np.clip(rocky * 0.7, 0, 1), 42000, 51)
I.h = settle(h, rocky, 16, 1.0)

# The giant: the line of its spine from the tail in the east to the neck in the north.
tail = curve([(146, 62, 9.0), (134, 42, 12.0), (116, 22, 13.5), (92, 8, 13.0), (68, 4, 11.0), (46, 8, 8.2), (30, 9, 5.8)], 1.0)
chest = curve([(30, 9, CAGE), (18, 0, CAGE), (8, -18, CAGE), (2, -40, CAGE), (-2, -62, CAGE), (-4, -78, CAGE + 1.5)], 1.0)
neck = curve([(-4, -78, CAGE + 1.5), (-5, -88, 10.0), (-6, -98, 15.5), (-6, -104, 19.0)], 1.0)
I.crest(tail, 5.0, 0.62)
far, _ = near_line(x, z, chest)
I.h = mix(I.h, CAGE + fine * 0.25 + step(19, 29, far) * 2.4, step(37, 26, far + fine * 2))
I.level("dungeon", *SKULL, 27, 45)
I.level("landing", *LANDING, 17, 40)
I.level("gate", *GATE, 11, 22)
I.level("towers", *TOWERS, 13, 40)
I.level("camp", 78, 60, 5.2, 13, 24)  # room for a house
I.level("watch", -70, -98, 15.0, 7, 15)
pool = I.lake("pool", *POOL[:2], 17, POOL[2], 1.7, 0.26, 0.17)
I.places["cage"] = [2.0, CAGE, -38.0]
I.places["spine"] = [116.0, 13.5, 22.0]

on_spine = [tuple(p) for p in tail[8::16]]
I.roads({
    "gate": [(4, 134), (22, 126), (48, 116)],
    "dungeon": [(4, 134), (10, 108), (20, 80), (34, 52), (36, 28), (22, 7), (9, -16), (3, -40, CAGE), (-2, -64, CAGE), (-4, -80, CAGE + 2), (-6, -100, 17.5), (-6, -112, 21.0)],
    "spine": [(48, 114), (66, 90), (78, 62), (104, 66), (130, 66), (144, 60, 9.0), *on_spine[:-1], (32, 11, 5.6)],
    "pool": [(2, 134), (-16, 118), (-30, 98), (-34, 78), (-50, 58), (-76, 46), (-96, 24), (-108, 6)],
    "watch": [(-108, 6), (-116, -14), (-106, -40), (-104, -66), (-90, -88), (-70, -98), (-57, -86), (-42, -76), (-24, -71), (-3, -66, CAGE)],  # between the last rib and the jaw
}, 0.40, 1.8, -10)
I.pond(*POOL[:2], POOL[2], step(1.35, 1.3, pool), step(1.14, 1.12, pool))
I.tinted = {0: {"deep": [0.10, 0.24, 0.22], "middle": [0.24, 0.44, 0.36], "shore": [0.74, 0.70, 0.50]}}

# --- What it is made of ---

lines = np.minimum(near_line(x, z, tail)[0], far)
town = at(*TOWERS[:2])
I.wild_moss = 0.0
I.gravel = np.maximum(step(1.3, 1.05, pool) * 0.0, rocky * step(0.1, 0.4, fbm(x, z, 14, SEED + 15, 3)) * 0.7)
I.mud = step(1.22, 1.02, pool) * 0.6
I.dirt = np.maximum.reduce([I.dirt, step(26, 10, town + wob * 14) * 0.85, step(9, 3, lines + fine * 3) * 0.45, step(26, 18, at(*SKULL[:2]) + wob * 4) * 0.7])
I.dirt = np.maximum(I.dirt, 0.7 * step(0.22, 0.45, fbm(x, z, 26, SEED + 16, 4)))
I.bare = np.maximum.reduce([I.keep, step(20, 14, at(*SKULL[:2])), 0.5 * step(8, 5, far)])
rock = I.paint()

# --- The bones ---

I.stand("bones_skull", SKULL[0], SKULL[2 - 1], 0.0, 1.0, 0.0, SKULL[2] - 0.2, 30)
rng = I.rng


def beside(line, share):
    """A point of a line, the direction there and the one to its side."""
    i = int(np.clip(share * (len(line) - 1), 2, len(line) - 3))
    d = line[i + 2, :2] - line[i - 2, :2]
    d = d / np.linalg.norm(d)
    return line[i], d, np.array([-d[1], d[0]])


sizes = [0.74, 1.00, 1.22, 1.38, 1.46, 1.42, 1.28, 1.08, 0.86]
for i, s in enumerate(sizes):
    p, d, side = beside(chest, 0.10 + 0.098 * i)
    for sign in (-1, 1):
        # The foot stands out, the arch leans back in: +x of the model looks to the spine.
        foot = p[:2] + side * sign * (14.0 + 6.6 * s)
        way = -side * sign
        turn = float(np.arctan2(-way[1], way[0])) + rng.uniform(-0.06, 0.06)
        kind = "bones_stump" if (i, sign) in ((1, 1), (5, -1), (8, 1)) else "bones_rib"
        I.stand(kind, *foot, turn, s * rng.uniform(0.96, 1.04), 0.0, CAGE + 1.0, 3.5)
p, d, side = beside(chest, 0.60)
fallen = p[:2] + side * -34
I.stand("bones_stump", *fallen, 0.7, 0.8, 1.2, None, 5)
step_ = 5
for line, first, last, s0, s1 in ((tail, 3, len(tail) - 2, 0.62, 1.06), (chest, 5, len(chest) - 6, 0.0, 0.0), (neck, 5, len(neck) - 2, 1.0, 1.15)):
    i = first
    while i < last:
        t = i / (len(line) - 1)
        s = mix(s0, s1, t) if s0 else 0.92
        q, d, _ = beside(line, t)
        ground = float(I.at(I.h, *q[:2]))
        rise = float(I.at(I.h, *(q[:2] + d * 1.5))) - float(I.at(I.h, *(q[:2] - d * 1.5)))
        if abs(rise) < 0.55:  # on a slope they would be steps too high to walk over
            I.stand("bones_spine", *q[:2], float(np.arctan2(d[0], d[1])), s, 0.05 if s0 else 0.10, ground, 5.0)
        i += int(round(5.0 * s)) if s0 else 8

place = at(*SKULL[:2])
I.begin_things([step(29, 27, place), step(19, 17, at(*LANDING[:2])), step(11, 10, at(*GATE[:2])), step(13, 12, at(78, 60)), step(5.4, 4.6, lines), (far < 27) * 1.0])
open_ = np.clip(1 - rocky, 0, 1)
# The view from the landing to the ribs stays free, with trees on both sides of it.
ahead = 134 - z
vista = step(-4, 8, ahead) * step(150, 130, ahead) * step(1.25, 0.8, np.abs(x - 4 + ahead * 0.03) / (9 + ahead * 0.16) + wob * 0.2)

# --- What grows ---

city = step(34, 14, town + wob * 8)
I.grow("bones_tower", 34, city * step(4.5, 6.5, I.road), 3.6, 0.5, (0.55, 1.35), 0.1)
I.grow("bones_tower", 16, open_ * I.patch(40, 20, 0.12, 0.3) * step(10, 16, I.road), 7.0, 0.5, (0.45, 0.95), 0.1)
I.grow("bones_bottle", 9, open_ * (1 - vista) * step(9, 15, I.road) * step(150, 60, I.r) * step(34, 46, far), 16.0, 0.4, (0.85, 1.3), 0.1)
grove = I.patch(34, 21, 0.0, 0.3)
near_pool = step(3.2, 1.5, pool) * step(1.25, 1.4, pool)
I.grow("bones_acacia", 22, near_pool, 4.6, 0.6, (0.95, 1.5), 0.1)
I.grow("bones_acacia", 120, open_ * (0.10 + grove) * (1 - city) * (1 - vista) * step(4.5, 8, I.road), 5.0, 0.6, (0.75, 1.55), 0.1)
I.grow("bones_marrow", 16, step(70, 24, lines) * step(6, 12, I.road) + 0.04, 9.0, 0.7, (0.8, 1.5), 0.05)
I.grow("bones_marrow", 6, step(44, 32, place) * 1.0, 8.0, 0.9, (0.9, 1.7), 0.05)
I.grow("bones_carcass", 14, open_ * I.patch(44, 23, -0.1, 0.3), 9.0, 0.4, (0.9, 1.8), 0.02)
I.grow("bones_rock", 90, 0.05 + rocky * 0.9 + rock, 2.6, 1.1, (0.7, 1.9), 0.15)
I.grow("bones_sheaf", 900, open_ * (0.12 + I.patch(24, 24, -0.15, 0.25)) * (1 - city * 0.8) * step(2.6, 4.0, I.road), 1.5, 0.6, (0.8, 1.35), 0.02)
I.grow("bush", 20, open_ * grove + near_pool, 2.0, 0.5, (0.9, 1.3))
I.keep = np.where((lines < 5) | (far < 27), 0, I.keep)
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97) * (1 - I.bare)
I.sow("bones_grass", 15000, (0.18 + I.patch(20, 30, -0.2, 0.25)) * open_ * free, (0.75, 1.5), rng, 0.8)
I.sow("bones_sedge", 7000, (0.2 + I.patch(12, 31)) * free, (0.8, 1.6), rng, 0.9)
I.sow("bones_poppy", 3000, I.patch(15, 32, 0.05, 0.3) * open_ * free, (0.9, 1.6), rng, 0.6)
I.sow("bones_star", 2600, (I.patch(13, 33, 0.05, 0.3) + near_pool) * free, (0.9, 1.5), rng, 0.6)
I.sow("bones_shard", 1500, (step(20, 8, lines) + 0.03) * (I.edge < 0.97), (0.8, 2.6), rng, 1.0)
I.sow("reed", 900, step(1.02, 1.08, pool) * step(1.3, 1.15, pool), (0.8, 1.5), rng)
I.sow("pebbles", 2600, (0.05 + rock + I.gravel) * (I.edge < 0.97), (0.8, 2.2), rng, 1.5)
I.cliffs(170, 10, np.maximum.reduce([step(29, 28, place), (lines < 12) * 1.0, (I.road < 8.5) * 1.0]), kind="bones_cliff", size=(0.7, 1.5))
I.meta["look"] = {"grass": "savanna", "tall": 1.75, "moss": "savanna", "grass_hue": [1.42, 0.92, 0.27], "rock_tint": [1.02, 0.78, 0.60], "earth_tint": [1.32, 1.0, 0.70]}
I.finish(20.0, 62.0, 15)
