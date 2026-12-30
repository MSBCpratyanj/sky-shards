"""Salt: the Prism Flats. White plates of salt with thin pools that mirror the sky, and in their middle a cathedral of
leaning prisms. East of it basins of pink brine climb a hill, west of it the wind has carved chimneys and gates, and in the
north lies a broken geode: a crater full of crystals with the way down at its bottom."""
import numpy as np

from kit import SOUTH, Design
from land import curve, erode, fbm, mix, near_line, ridged, settle, step, terraces

SEED = 616161
FLAT = 2.0
HEX = 4.6  # as in scripts/biomes/salt.gd
I = Design("salt", 13, SEED)
I.set_rim(176.0, 0.12, SEED + 3)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far

LANDING = (0.0, 134.0, 8.6)
GATE = (42.0, 116.0, 6.4)
GEODE = (-8.0, -110.0, -3.4)
CHIMNEYS = (-108.0, 14.0, 5.2)
TOP = (124.0, -44.0, 21.5)
PRISMS = (0.0, 4.0)

# --- The ground ---

h = 5.0 + fbm(x, z, 84, SEED + 4, 4) * 5.0 + fbm(x, z, 26, SEED + 5, 3) * 1.1
west = step(74, 104, -x + wob * 14) * step(-90, -40, z)
h = h + west * (2.0 + ridged(x, z, 34, SEED + 6, 3) * 5)
hill = at(118, -48)
h = h + step(62, 14, hill + wob * 6) * 15
north = step(52, 84, -z + wob * 8)
h = mix(h, 6.5 + fbm(x, z, 40, SEED + 7, 3) * 2.5, north * step(84, 60, x))
bowl = at(*GEODE[:2])
ring = step(66, 41, bowl + wob * 5) * step(-0.35, 0.25, (-z - 96) / 30 + np.abs(x + 8) / 34 - 0.3)
h = h + ring * (6.5 + ridged(x, z, 12, SEED + 8, 3) * 3.0)
h = mix(h, 3.4 + fine * 0.3, step(66, 44, np.abs(x)) * step(70, 88, z))  # the view from the landing
h = terraces(h, 2.6, 0.75 * np.maximum(west, step(6, 9, h)), wob * 0.35 + fine * 0.1)
h = erode(h, np.clip(ring + west * 0.5, 0, 1), 30000, 61)
I.h = settle(h, np.maximum(ring, west * 0.7), 16, 1.0)

flat = np.hypot(x / 82, (z - 24) / 74) + wob * 0.16  # the dry sea, 1 = its shore
I.h = mix(I.h, FLAT, step(1.16, 0.97, flat))
I.h = mix(I.h, GEODE[2] + (I.h - GEODE[2]) * step(21, 38, bowl + fine * 2.0), step(44, 38, bowl))
I.level("dungeon", *GEODE, 18, 22)
I.level("landing", *LANDING, 17, 36)
I.level("gate", *GATE, 11, 22)
I.level("chimneys", *CHIMNEYS, 10, 20)

# Basins of brine, each a step above the one below it: x, z, radius, height of the water.
steps_ = [(72, -8, 10, 4.2), (86, -16, 9, 6.6), (74, -26, 8, 6.0), (90, -32, 9, 9.4), (101, -18, 8, 9.0), (78, -42, 8, 9.2), (103, -37, 8.5, 12.6), (92, -50, 9, 13.0), (114, -24, 7, 12.0), (106, -56, 9, 16.4), (118, -66, 8, 18.6)]
basins = []
natural = I.h.copy()
for i, (cx, cz, wide, level) in enumerate(steps_):
    turn = np.arctan2(z - cz, x - cx)
    edge = wide * (1 + 0.20 * fbm(np.cos(turn) * 1.7, np.sin(turn) * 1.7, 1.0, SEED + 40 + i, 3))
    out = at(cx, cz) - edge
    natural = np.where(out < 1.5, np.minimum(natural, level), natural)
    basins.append((out, level))
I.h = natural
for out, level in basins:
    I.h = np.maximum(I.h, level + 0.16 - np.maximum(out - 0.8, 0) * 1.9)
for out, level in basins:
    I.h = np.where((out < 0) & (I.h < level + 0.9), level + 0.10 - 0.75 * step(0, -2.2, out), I.h)
I.level("terraces", *TOP, 8, 15)

# Thin water on the flats.
pools = [(-24, 66, 15), (22, 78, 10), (32, 46, 14), (-46, 30, 13), (-26, 6, 10), (30, 8, 11), (4, -28, 13), (52, 24, 8), (-6, 44, 8), (-54, 58, 7)]
shallow = np.full_like(h, 9.0)
for i, (cx, cz, wide) in enumerate(pools):
    turn = np.arctan2(z - cz, x - cx)
    shallow = np.minimum(shallow, at(cx, cz) / (wide * (1 + 0.34 * fbm(np.cos(turn) * 1.8, np.sin(turn) * 1.8, 1.0, SEED + 70 + i, 3))))
mirror = (shallow < 1.15) & (flat < 0.94)
I.h = np.where(mirror, FLAT - 0.42 * step(1.08, 0.80, shallow), I.h)

I.roads({
    "gate": [(0, 132), (20, 124), (42, 116)],
    "dungeon": [(0, 132), (2, 108), (4, 88), (8, 62), (14, 36), (18, 14), (18, -8), (20, -34), (12, -50), (-4, -60, 5.4), (-10, -72, 1.4), (-9, -86, -3.4), (-8, -92, -3.4), (-8, -108)],
    "terraces": [(42, 114), (62, 92), (78, 68), (96, 46), (112, 18), (132, 2), (142, -24), (136, -42), (124, -44)],
    "brine": [(18, 12), (40, -4), (56, -12)],
    "chimneys": [(-2, 132), (-28, 114), (-54, 98), (-84, 74), (-104, 44), (-108, 14)],
    "shell": [(-108, 14), (-112, -14), (-98, -44), (-66, -62), (-34, -58), (-6, -60, 5.4)],
}, 0.36, 1.8, -10)
I.level("dungeon", *GEODE, 17, 22)  # once more: the road had pulled its edge up
I.places["prisms"] = [PRISMS[0], FLAT, PRISMS[1]]
I.pond(0, 0, FLAT - 0.10, mirror.astype(float), (shallow < 1.1).astype(float))
I.tinted = {0: {"deep": [0.36, 0.58, 0.80], "middle": [0.52, 0.72, 0.88], "shore": [0.86, 0.92, 0.97], "mirror": 0.9}}
for i, (out, level) in enumerate(basins):
    I.pond(0, 0, level - 0.06, (out < 0.3).astype(float), (out < -0.1).astype(float))
    I.tinted[i + 1] = {"deep": [0.80, 0.26, 0.40], "middle": [0.94, 0.44, 0.52], "shore": [1.0, 0.76, 0.76], "mirror": 0.45}

# --- What it is made of ---

terraced = np.min([np.abs(out) for out, _ in basins], axis=0)
brine = step(26, 10, np.min([out for out, _ in basins], axis=0) + wob * 5)
I.wild_moss = 0.0
I.dirt = np.maximum.reduce([I.dirt * 0.8, brine * 0.75, 0.75 * step(0.2, 0.5, fbm(x, z, 30, SEED + 16, 4)) * step(0.9, 1.15, flat), step(1.0, 1.12, flat) * step(1.3, 1.16, flat) * 0.5])
I.gravel = I.gravel * 0
I.bare = np.ones_like(h)
rock = I.paint()

# --- The great things ---

stand = I.stand
stand("salt_cathedral", *PRISMS, 0.35, 1.55, 0.0, FLAT, 12)
for px, pz, turn, size, kind in ((-34, -14, 1.1, 0.62, 2), (46, 60, 2.2, 0.66, 1), (-60, 12, 0.4, 0.7, 3), (-14, 92, 2.8, 0.5, 2), (60, 4, 0.9, 0.55, 0), (-40, 84, 1.9, 0.6, 1), (-70, -34, 0.2, 0.85, 0), (34, -56, 2.6, 0.75, 1), (134, 36, 1.2, 0.8, 0), (-132, -44, 0.7, 0.9, 2), (76, 112, 0.5, 0.55, 3), (56, -96, 0.9, 0.9, 0), (-72, -104, 1.7, 0.8, 2)):
    stand("salt_great", px, pz, turn, size, 0.3, None, 9 * size)
for degree, size in ((-146, 1.25), (-90, 1.55), (-34, 1.3), (176, 0.95), (6, 0.9)):
    a = np.radians(degree)
    px, pz = GEODE[0] + np.cos(a) * 41, GEODE[1] + np.sin(a) * 41
    stand("salt_shell", px, pz, np.pi / 2 - a + np.pi, size, 0.6, None, 9)
rng = I.rng
for ring_, count, size in ((24.0, 15, 0.9), (29.0, 19, 1.1), (34.0, 20, 1.2)):  # the walls of the geode
    for k in range(count):
        a = 2 * np.pi * (k + rng.uniform(-0.25, 0.25)) / count
        px, pz = GEODE[0] + np.cos(a) * ring_, GEODE[1] + np.sin(a) * ring_
        if float(I.at(I.road, px, pz)) > 5.0:
            stand("salt_lining", px, pz, np.pi / 2 - a + np.pi, size * rng.uniform(0.8, 1.2), 0.0, None, 2.5)
for px, pz, turn, size in ((-96, 58, 0.8, 1.1), (-110, 30, 0.1, 0.95), (-111, -6, 0.2, 1.15), (-84, -52, 1.1, 1.0)):
    stand("salt_arch", px, pz, turn, size, 0.2, None, 8)
# Plates: a grid of hexagons over the flat part.
wide_, high_ = HEX * np.sqrt(3), HEX * 1.5
for row in range(-14, 15):
    for col in range(-12, 13):
        px, pz = (col + 0.5 * (row % 2)) * wide_, 24 + row * high_
        if float(I.at(flat, px, pz)) < 0.93 and float(I.at(I.road, px, pz)) > 3.5 and np.hypot(px - PRISMS[0], pz - PRISMS[1]) > 9:
            I.things.setdefault("salt_plate", []).append([px, FLAT, pz, 0.0, 1.0])
for i, (out, level) in enumerate(basins):  # rims, only where the ground falls away outside
    cx, cz, wide, _ = steps_[i]
    count = int(2 * np.pi * wide / 3.5)
    for k in range(count):
        a = 2 * np.pi * k / count
        away = np.arange(wide * 0.6, wide * 1.5, 0.25)
        r = away[np.argmin(np.abs(I.at(out, cx + np.cos(a) * away, cz + np.sin(a) * away)))] + 0.2
        px, pz = cx + np.cos(a) * r, cz + np.sin(a) * r
        if min(float(I.at(o, px, pz)) for j, (o, l) in enumerate(basins) if l > level) > 0.5 if i < len(basins) - 1 else True:
            if float(I.at(I.h, cx + np.cos(a) * (r + 1.8), cz + np.sin(a) * (r + 1.8))) < level + 0.3:
                I.things.setdefault("salt_lip", []).append([px, level + 0.02, pz, np.pi / 2 - a, rng.uniform(0.92, 1.12)])

I.begin_things([step(24, 22, bowl), step(19, 17, at(*LANDING[:2])), step(11, 10, at(*GATE[:2])), step(9, 8, at(*TOP[:2])), shallow < 1.15, step(1.5, 0.5, np.min([out for out, _ in basins], axis=0))])
dry = step(0.96, 1.12, flat)
ahead = 134 - z  # the view from the landing
I.keep = np.where((ahead > 0) & (ahead < 90) & (np.abs(x) < 8 + ahead * 0.16), 1, I.keep)

# --- What grows ---

field = step(46, 18, at(*CHIMNEYS[:2]) + wob * 9)
I.grow("salt_chimney", 40, field * step(3.8, 5.5, I.road), 4.4, 0.8, (0.6, 1.25), 0.1)
I.grow("salt_chimney", 26, dry * step(-60, -90, x) * step(4, 7, I.road) + dry * 0.05, 6.0, 0.8, (0.45, 1.0), 0.1)
I.grow("salt_prism", 26, dry * step(6, 12, I.road) * 0.5 + 0.10 * (flat < 0.9), 8.0, 0.7, (0.8, 1.6), 0.05)
I.grow("salt_prism", 8, step(37, 26, bowl) * 1.0, 4.0, 1.4, (0.8, 1.4), 0.1)
I.grow("salt_block", 80, dry * (0.1 + rock), 3.0, 0.9, (0.7, 1.7), 0.15)
I.grow("salt_tree", 46, dry * (0.1 + I.patch(30, 21)) * (1 - field) * (1 - ring), 4.6, 0.6, (0.75, 1.4), 0.1)
I.grow("salt_bush", 60, dry * (0.12 + I.patch(22, 22) + brine * 0.6) * (1 - ring), 2.4, 0.6, (0.8, 1.6), 0.02)
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
near_flat = step(0.90, 1.0, flat) * step(1.35, 1.1, flat)
I.sow("salt_wort", 5200, dry * free * (0.06 + I.patch(16, 30) + near_flat * 1.0 + brine * 0.5), (0.9, 2.0), rng, 0.8)
I.sow("salt_wort_pale", 4200, dry * free * (0.10 + I.patch(13, 31)), (0.9, 1.9), rng, 0.8)
I.sow("salt_bloom", 2200, dry * free * I.patch(12, 32, 0.05, 0.3), (0.8, 1.5), rng, 0.6)
I.sow("salt_grain", 6500, free * (0.25 + rock), (0.8, 2.6), rng, 1.4)
I.sow("salt_glint", 2600, (0.10 + step(38, 24, bowl) * 1.0 + step(22, 6, at(*PRISMS))) * (I.edge < 0.97), (0.8, 2.4), rng, 1.4)
I.cliffs(150, 12, np.maximum.reduce([step(39, 37, bowl), step(4, 3, terraced), step(17, 16, at(*TOP[:2])), (ahead > -10) & (ahead < 90) & (np.abs(x) < 12 + ahead * 0.16)]), kind="salt_cliff", size=(0.7, 1.4))
I.meta["look"] = {"grass": "salt", "dirt": "salt", "grass_hue": [0.70, 0.73, 0.80], "rock_tint": [1.30, 1.10, 1.20], "earth_tint": [0.90, 0.60, 0.66]}
I.finish(20.0, 62.0, 15)
