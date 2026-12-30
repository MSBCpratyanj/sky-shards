"""Thousand Petals: from the landing in the south a stair climbs between pillars of karst to the plateau in the north, where the
way down lies. West of the stair the ground falls away into a valley full of mist, east of it pools lie above each other
like fields of rice. On half the way the lanterns of the builders stand in a court of their own."""
import numpy as np

from kit import SOUTH, Design
from land import curve, erode, fbm, mix, near_line, ridged, settle, step, terraces

SEED = 838383
I = Design("blossom", 12, SEED)
I.set_rim(160.0, 0.15, SEED + 3)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
landing, gate, dungeon = (2.0, 122.0, 4.0), (-38.0, 98.0, 5.0), (0.0, -102.0, 35.0)
court, valley, grove = (88.0, -62.0, 22.0), (-74.0, -34.0), (-78.0, 56.0)
RISE = 2.6  # metres from pool to pool

h = 5.0 + fbm(x, z, 66, SEED + 4, 5) * 6
climb = step(38, -74, z + wob * 14)
h = h + climb * 27 + climb * ridged(x, z, 44, SEED + 5, 4) * 6 * step(20, 60, np.abs(x))
h = mix(h, 35 + fine * 0.6, step(48, 30, at(*dungeon[:2]) + wob * 6))
low = np.hypot((x - valley[0]) / 44, (z - valley[1]) / 58)
deep = step(1.16, 0.74, low + wob * 0.12)
h = mix(h, -2.5 + fine * 0.8 + step(0.2, 0.8, low) * 2.5, deep)
fore = step(48, 22, np.hypot((x - 2) * 0.8, z - 112) + wob * 7)
h = mix(h, 4.4 + fine * 0.35, fore * 0.95)
h = h * mix(1.0, 0.72, step(0.88, 1.0, I.edge) * (h > 0))
wall = np.clip(climb * 0.55 + step(0.1, 0.5, deep) * step(0.95, 0.6, deep) * 0.9, 0, 0.95) * (1 - fore)
h = terraces(h, 6.0, wall, wob * 0.4 + fine * 0.12)
h = erode(h, np.maximum(fore, deep * 0.6), 40000, 5)
I.h = settle(h, np.maximum(fore, wall), 20, 0.95)

# The pools: a slope cut into steps, each with a bank around it.
px, pz = 82.0, 16.0
field = np.hypot((x - px) / 44, (z - pz) / 50) + wob * 0.34 + fine * 0.05
slope = 5.0 + np.clip((x - 42) * 0.12 - (z - 60) * 0.115 + wob * 1.7 + fine * 0.15, 0.01, 30)
number = np.floor(slope / RISE)
part = slope / RISE - number
floor = number * RISE
inside = step(1.04, 0.90, field)
bank = np.maximum(step(0.27, 0.20, part), step(0.80, 0.86, field))
stairs = mix(floor - 0.32, floor + 0.42 + fine * 0.1, bank)
I.h = mix(I.h, stairs, inside)

I.level("dungeon", *dungeon[:2], dungeon[2], 21, 30)
I.level("landing", *landing[:2], landing[2], 19, 34)
I.level("gate", *gate[:2], gate[2], 11, 20)
I.level("court", *court[:2], court[2], 15, 26)
I.level("grove", *grove, 5.5, 13, 26)
tarn = I.lake("valley", *valley, 21, -4.2, 2.6, 0.32, 0.22, 11)
brook = I.over_the_edge(-90, -26, -4.2, 2.95)
I.stream(brook[brook[:, 2] > -5.4], 4.6)
high = curve([(-28, -118, 32.6), (-38, -112, 32.0), (-45, -104, 30.5), (-51, -95, 22.0), (-55, -86, 12.0), (-59, -76, 3.0), (-64, -64, -2.0), (-69, -50, -4.17)], 0.7)
I.stream(high, 4.2, 0.9)
ways = I.roads({
    "gate": [(2, 118), (-10, 108), (-24, 102), (-38, 98)],
    "dungeon": [(2, 118), (4, 94), (-4, 74), (2, 54, 6.0), (10, 36, 9.0), (4, 16, 13.5), (-10, 0, 18.0), (-8, -18, 22.5), (12, -30, 27.0), (22, -46, 30.8), (12, -62, 33.8), (2, -76, 35.0), (0, -92, 35.0)],
    "court": [(-8, -18, 22.5), (12, -14, 22.0), (34, -24, 21.0), (54, -44, 21.6), (74, -58, 22.0), (86, -62, 22.0)],
    "terraces": [(4, 94), (24, 84), (40, 72), (46, 60)],
    "grove": [(-4, 74), (-24, 70), (-48, 62), (-70, 57), (-78, 56)],
    "valley": [(-78, 56), (-92, 40, 6.0), (-100, 22, 4.0), (-104, 2, 0.5), (-98, -14, -2.6)],
}, 0.42, 1.8, -20)
I.places["terraces"] = [46.0, float(I.at(I.h, 46, 60)), 60.0]
levels = [float(n) for n in np.unique(number[inside > 0.5])]
pools = np.zeros_like(I.h, bool)
for n in levels:
    own = (number == n) & (field < 0.86) & (I.road > 3.0)
    if own.sum() > 40:
        I.pond(px, pz, n * RISE, own.astype(float))
        pools |= own & (I.h < n * RISE)
I.pond(*valley, -4.2, step(1.35, 1.3, tarn), step(1.14, 1.12, tarn))
for line, w in ((brook, 4.2), (high, 3.4)):
    I.river(line, w)
falls = []
for n in levels[:-1]:  # water runs from pool to pool
    for shift in (-1, 1):
        edge = (number == n + 1) & (part < 0.10) & (field < 0.72) & (np.abs(z - pz - shift * 17 - 6 * np.sin(n * 2)) < 3)
        if edge.sum() < 2:
            continue
        i = np.nonzero(edge.ravel())[0][edge.sum() // 2]
        gz, gx = np.gradient(slope)
        d = -np.array([gx.flat[i], gz.flat[i]]) / np.hypot(gx.flat[i], gz.flat[i])
        o = np.array([x.flat[i], z.flat[i]])
        top = (n + 1) * RISE
        falls.append((float(o[0] + d[0] * 3), 0, float(o[1] + d[1] * 3)))
        I.river(np.array([[*(o + d * t), y] for t, y in ((-5.4, top + 0.03), (-3.0, top + 0.10), (-1.0, top + 0.46), (0.4, top + 0.50), (1.3, top + 0.2), (1.9, top - 0.9), (2.3, top - 2.1), (3.2, top - RISE + 0.05), (4.6, top - RISE + 0.03))]), 1.5)

mist = deep * step(1.0, 0.7, low)
I.moss = np.clip(step(0.0, 0.3, fbm(x, z, 30, SEED + 16, 4)) * 0.8 + mist * 0.6, 0, 1)
I.gravel = np.clip(step(3.0, 1.4, I.wet_way + fine) * 0.8 + step(1.2, 1.02, tarn) * 0.6, 0, 1)
I.mud = np.clip(pools * 1.0, 0, 1)
place, meadow = at(*dungeon[:2]), at(*landing[:2])
I.rock = step(17, 13, place) * 0.35
I.bare = np.maximum(I.keep, step(15, 11, place) * 0.7)
I.bare = np.maximum(I.bare, 0.28)  # a lawn, and blades cost time
rock = I.paint()
I.begin_things([place < 17.5, meadow < 18.5, at(*gate[:2]) < 12.5, at(*court[:2]) < 13, at(*grove) < 9])


def stand(kind, qx, qz, size, turn=0.0, sink=0.3, gap=4.0, high=None):
    """One thing at a place of its own."""
    I.things.setdefault(kind, []).append([qx, (float(I.at(I.h, qx, qz)) if high is None else high) - sink, qz, turn, size])
    I.taken = np.vstack([I.taken, [qx, qz, gap * size]])


# The stair: slabs along the steep part of the way up.
way = ways["dungeon"]
along = np.concatenate([[0], np.cumsum(np.hypot(np.diff(way[:, 0]), np.diff(way[:, 1])))])
s = float(along[np.argmin(np.hypot(way[:, 0] - 2, way[:, 1] - 56))])
end = float(along[np.argmin(np.hypot(way[:, 0] - 2, way[:, 1] + 78))])
turned = 0
while s < end:
    qx, qz, y = (float(np.interp(s, along, way[:, k])) for k in range(3))
    ax, az, ay = (float(np.interp(s + 1, along, way[:, k])) for k in range(3))
    I.things.setdefault("blossom_step", []).append([qx, float(I.at(I.h, qx, qz)) - 0.13, qz, float(np.arctan2(ax - qx, az - qz)), 1.0])
    s += 1.22
    turned += 1
# Lanterns beside it, in pairs, and around the court.
for share in (0.02, 0.18, 0.34, 0.50, 0.66, 0.82, 0.98):
    s = along[-1] * (0.36 + 0.62 * share)
    k = int(np.argmin(np.abs(along - s)))
    d = way[min(k + 2, len(way) - 1), :2] - way[k - 2, :2]
    d = d / np.hypot(*d)
    for side in (-1, 1):
        stand("blossom_lantern", way[k, 0] - d[1] * 3.1 * side, way[k, 1] + d[0] * 3.1 * side, 1.0, share * 9, 0.1, 1.0)
for i in range(9):
    a = 2 * np.pi * i / 9 + 0.2
    stand("blossom_lantern", court[0] + np.cos(a) * 11.5, court[1] + np.sin(a) * 11.5, 1.25 if i % 3 else 1.7, i, 0.1, 1.5)
for i in range(7):
    a = SOUTH + 0.5 + (2 * np.pi - 1.0) * i / 6
    stand("blossom_lantern", np.cos(a) * 17, dungeon[1] + np.sin(a) * 17, 1.6, i, 0.1, 1.5)
# Rings: over the foot of the stair, over its end, and one in the court.
for qx, qz, size, turn in ((2, 58, 0.95, 0.15), (1, -80, 1.0, 0.1), (103, -72, 0.85, 1.0)):
    stand("blossom_ring", qx, qz, size, turn, 0.5, 7)
# Pillars: two that frame the way, those of the valley, those behind the plateau, and lone ones.
for qx, qz, size, turn in ((-27, 30, 0.95, 0.4), (34, 22, 0.72, 2.0), (-34, 84, 0.62, 1.0), (44, 96, 0.80, 3.0), (-46, 10, 1.05, 4.0), (-112, -44, 0.98, 1.4), (-92, -78, 1.05, 2.6), (-62, 4, 0.8, 5.1), (-48, -52, 0.85, 0.2),
                           (-36, -128, 0.95, 0.9), (30, -132, 1.0, 1.9), (0, -141, 0.8, 5.5), (44, -96, 0.75, 3.3), (62, -112, 0.95, 4.2), (124, -36, 1.0, 5.0), (132, 22, 0.82, 0.7), (112, 74, 0.72, 2.2), (-124, 26, 0.85, 3.7), (-108, 82, 0.66, 4.8), (58, -20, 0.7, 1.1)):
    if I.at(I.edge, qx, qz) < 0.95:
        stand("blossom_pillar", qx, qz, size, turn, 1.0, 8)
for i in range(13):
    a, r = i * 2.4, 6 + 9.5 * np.sqrt(i)
    qx, qz = valley[0] + np.cos(a) * r, valley[1] + np.sin(a) * r * 1.2
    I.things.setdefault("blossom_mist", []).append([qx, max(float(I.at(I.h, qx, qz)), -4.0) + 0.6, qz, a, 1.0 + (i % 3) * 0.2])
# Stones and canes at the foot of the walls between the pools.
foot = np.argwhere((part > 0.86) & (part < 0.97) & (field < 0.98) & (I.road > 5))
dice = np.random.default_rng(SEED + 90)
stood = []
for row in dice.permutation(len(foot)):
    qx, qz = float(x[tuple(foot[row])]), float(z[tuple(foot[row])])
    if len(stood) < 46 and all(np.hypot(qx - a, qz - b) > 6.0 for a, b in stood) and all(np.hypot(qx - r[0], qz - r[2]) > 3.0 for r in falls):
        stood.append((qx, qz))
        cane = len(stood) % 4 == 0
        stand("blossom_cane" if cane else "blossom_stone", qx, qz, 0.8 if cane else float(dice.uniform(1.5, 2.6)), float(dice.uniform(0, 6.2)), 0.3, 1.5)
# Old trees of their own places.
for qx, qz, s, t in ((-13, 92, 1.55, 0), (18, 100, 1.35, 2), (50, 66, 1.4, 1), (88, -62, 2.0, 3), (-86, 48, 1.3, 1.5), (16, -96, 1.45, 0.6), (-17, -108, 1.6, 2.6), (-98, -24, 1.4, 4), (14, 70, 1.3, 5)):
    stand("blossom_tree", qx, qz, s, t, 0.2, 3.5)

off = step(0.98, 1.1, field)
garden = off * (1 - step(0.93, 0.96, I.edge))
groves = I.patch(32, 20, -0.12, 0.25)
canes = step(30, 14, at(*grove) + wob * 8) + I.patch(26, 23, 0.10, 0.3) * 0.7
I.grow("blossom_tree", 118, garden * (0.12 + groves * (1 - np.clip(canes, 0, 1)) + 0.25 * fore), 3.4, 0.7, (0.75, 1.45), 0.15)
I.grow("blossom_cane", 112, garden * (canes * (1 - 0.7 * fore)), 2.0, 0.7, (0.75, 1.2), 0.1)
I.grow("blossom_pillar", 5, garden * step(9, 14, I.road) * (at(*gate[:2]) > 22) * (1 - fore) * (I.edge > 0.7), 10, 1.2, (0.4, 0.7), 1.0)
I.grow("blossom_silk", 34, garden * (0.15 + groves * 0.4 + mist), 5.0, 0.6, (0.8, 1.3), 0.05)
I.grow("blossom_stone", 74, garden * (0.12 + rock), 1.8, 1.0, (0.7, 1.6), 0.15)
I.grow("crystal", 14, rock + 0.03, 1.8, 1.3, (0.9, 1.3))
I.grow("bush", 34, garden * 0.4, 1.5, 0.5, (0.9, 1.3))
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
I.sow("blossom_fallen", 5200, (groves * 0.6 + fore * 0.25 + 0.05) * free * off, (0.9, 1.9), I.rng, 0.8)
I.sow("blossom_bell", 3200, (I.patch(12, 35) * (0.2 + groves) + 0.04) * free * off, (0.8, 1.5), I.rng, 0.7)
I.sow("blossom_fern", 4000, (I.patch(12, 36) * 0.5 + np.clip(canes, 0, 1) * 0.6 + mist * 0.8) * free * off, (0.8, 1.8), I.rng, 0.9)
I.sow("sprout", 1600, I.patch(14, 30, -0.1) * free * off, (0.7, 1.35), I.rng)
I.sow("pebbles", 1000, (0.05 + rock + I.gravel) * free, (0.7, 1.6), I.rng, 1.2)
keep, I.keep = I.keep, np.zeros_like(I.keep)  # what grows in the water
odd = np.mod(number, 3) == 1
I.sow("blossom_rice", 5600, (pools & ~odd) * 1.0 * (step(0.2, 0.5, np.mod(slope * 3.2, 1.0))), (0.8, 1.4), I.rng, 3.0)
I.sow("blossom_lotus", 1500, np.clip((pools & odd) * I.patch(9, 41, -0.1, 0.2) + (tarn < 0.96) * I.patch(9, 42, 0.05, 0.25) * 0.7, 0, 1), (0.9, 2.0), I.rng, 3.0)
rows = I.flora["blossom_lotus"]
rows[:, 1] = np.where(np.hypot(rows[:, 0] - valley[0], rows[:, 2] - valley[1]) < 40, -4.2, I.at(floor, rows[:, 0], rows[:, 2])) + 0.03
I.keep = keep
I.cliffs(250, 20, np.maximum.reduce([(place < 20) * 1.0, (at(*gate[:2]) < 13) * 1.0, (field < 1.06) * 1.0, (tarn < 1.15) * 1.0]), kind="blossom_cliff")
I.meta["look"] = {"rock": "karst", "moss": "grass", "grass_hue": [0.74, 1.16, 0.62], "rock_tint": [0.86, 0.90, 0.84], "earth_tint": [0.92, 0.88, 0.86],
                  "water": {"deep": [0.03, 0.27, 0.27], "middle": [0.12, 0.48, 0.44], "shore": [0.50, 0.72, 0.62], "murk": 1.1}}
I.finish(20.0, 64.0, 17)
