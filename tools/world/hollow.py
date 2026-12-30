"""Hollow: the Forgotten Depths. A mountain with a great hall in it that is open to the south and to the sky. From there one
way goes down to a lake in the dark, a crystal chamber and out in the west, another up to a gallery in the east, and a third,
hidden one connects the lake with the back of the hall."""
import numpy as np

from kit import SOUTH, Design
from caves import Caves
from land import erode, fbm, mix, ridged, settle, step, terraces

SEED = 212121
FLOOR = 5.0
I = Design("hollow", 11, SEED)
I.set_rim(152.0, 0.14, SEED + 3)
I.even_front()
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
ruin = (0.0, -98.0, FLOOR)

town = step(50, 32, np.hypot(x, z - 10) + wob * 8)
h = 1.0 + (1 - town) * (2.5 + fbm(x, z, 60, SEED + 4, 5) * 11 + ridged(x, z, 48, SEED + 5, 4) * 4)
h = mix(h, 0.8 + fine * 0.4, town)
dome = np.hypot((x + 4) / 108, (z + 90) / 62) + wob * 0.10
mountain = step(1.0, 0.52, dome)
h = h + mountain * (27 + ridged(x, z, 50, SEED + 6, 5) * 19)
h = h * mix(1.0, 0.45, step(0.86, 1.0, I.edge))
craggy = np.clip(mountain * 0.9 + step(6, 12, h) * 0.3, 0, 0.9) * (1 - town)
h = terraces(h, 5.0, craggy * step(-0.3, 0.1, fbm(x, z, 36, SEED + 9, 3)), wob * 0.5 + fine * 0.1)
h = erode(h, np.maximum(town, mountain * 0.5), 42000, 21)
I.h = settle(h, np.maximum(town, craggy), 18, 1.0)
I.headlands([SOUTH])
# The valleys that lead to the cave mouths.
for px, pz, y, r in ((0, -40, 2.6, 13), (-100, -20, 3.0, 9), (80, -48, 12.0, 7)):
    I.h = mix(I.h, y, step(r + 9, r - 2, at(px, pz) + fine * 2))
pool = I.lake("pool", 62, 42, 15, -0.2, 1.3, 0.3, 0.4)
outlet = I.over_the_edge(72, 50, -0.2, 0.60)
I.stream(outlet[outlet[:, 2] > -1.3], 4.4)

C = Caves(I)
ways = {}
C.room(0, -98, FLOOR, 29, 27, 24)
C.room(-66, -86, -8.0, 23, 18, 15)
C.room(-74, -42, -1.0, 14, 13, 12)
C.room(-34, -128, -8.0, 9.5, 9, 8)
C.room(60, -86, 12.0, 16, 13, 12)
C.shaft(10, -106, 24.0, 5.5)
# A tunnel must be level as long as it is inside a room, or there would be a ledge at the wall.
ways["hall"] = C.tunnel([(0, -38, 2.6, 13, 15), (0, -52, 3.2, 12.5, 15), (0, -66, 4.4, 12, 15), (0, -82, FLOOR, 13, 16)])
ways["lake"] = C.tunnel([(-20, -88, FLOOR, 4.6, 6.5), (-29, -80, FLOOR, 4.3, 6), (-38, -72, 1.5, 4.3, 6), (-46, -64, -2.2, 4.3, 6), (-54, -60, -5.2, 4.3, 6), (-60, -64, -7.9, 4.3, 6), (-62, -74, -8.0, 4.6, 6)])
ways["crystals"] = C.tunnel([(-82, -82, -8.0, 4.4, 6), (-91, -77, -8.0, 4.2, 5.8), (-97, -66, -5.6, 4.2, 5.8), (-96, -54, -2.8, 4.2, 5.8), (-89, -45, -1.0, 4.2, 5.8), (-80, -42, -1.0, 4.4, 6)])
ways["west"] = C.tunnel([(-80, -39, -1.0, 4.4, 6), (-89, -33, -1.0, 4.3, 6), (-97, -23, 3.0, 4.6, 6), (-103, -17, 3.2, 5, 7)])
ways["hidden"] = C.tunnel([(-68, -96, -8.0, 4.2, 5.4), (-66, -107, -8.0, 3.9, 5.2), (-54, -117, -8.0, 3.8, 5.2), (-44, -122, -8.0, 3.8, 5.2), (-37, -126, -8.0, 4.0, 5.4)])
ways["back"] = C.tunnel([(-32, -130, -8.0, 4.0, 5.4), (-23, -134, -8.0, 3.8, 5.2), (-13, -138, -4.6, 3.8, 5.2), (-2, -138, -1.2, 3.8, 5.2), (7, -133, 2.2, 3.8, 5.2), (10, -125, FLOOR, 3.9, 5.4), (9, -119, FLOOR, 4.2, 6)])
ways["up"] = C.tunnel([(22, -99, FLOOR, 4.4, 6), (31, -103, FLOOR, 4.3, 6), (39, -112, 7.6, 4.3, 6), (50, -114, 10.0, 4.3, 6), (58, -108, 12.0, 4.3, 6), (60, -96, 12.0, 4.6, 6)])
ways["gallery"] = C.tunnel([(64, -78, 12.0, 5.0, 7), (74, -62, 12.0, 5.0, 7), (80, -50, 12.0, 6, 8)])
C.lake(-74, -80, 11, -8.32, 0.9)
C.roof(4.5)
I.core(9.0, 17)
rim = lambda a, k=0.985: I.rim_at(a, k)
I.roads({
    "dock": [(0, 9), (5, 28), (-4, 54), (3, 86), (0, 112), rim(SOUTH)],
    "hall": [(0, -9), (-3, -20), (0, -32, 2.6), (0, -40, 2.6)],
    "west": [(-9, 2), (-34, 10), (-62, 6), (-88, -8, 3.0), (-100, -20, 3.0)],
    "east": [(9, 0), (32, -6), (56, -10, 6.0), (78, -18, 9.0), (86, -34, 11.7), (80, -48, 12.0)],
    "pool": [(5, 28), (24, 34), (42, 34)],
}, 0.42, 1.8, 14)
C.carve()
I.places["ruin"] = [0.0, FLOOR, -98.0]
I.places |= {"cavern": [-58, -8.0, -88], "crystals": [-74, -1.0, -42], "hidden": [-34, -8.0, -128], "gallery": [60, 12.0, -86], "mouth": [0, 2.6, -40]}
I.pond(62, 42, -0.2, step(1.35, 1.3, pool), step(1.14, 1.12, pool))
I.river(outlet, 4.2)

I.gravel = np.maximum(np.maximum(step(1.25, 1.04, pool) * 0.8, step(3.6, 1.6, I.wet_way + fine) * 0.9), C.open * 0.8)
I.moss = step(-0.1, 0.35, fbm(x, z, 30, SEED + 16, 4)) * (1 - town * 0.7)
I.rock = mountain * step(18, 34, I.h) * 0.7
I.bare = np.maximum(I.keep, C.open)
rock = I.paint()
I.begin_things([C.open, step(15, 14, I.r)])
low = (1 - mountain) * (1 - town)
I.grow("pine", 90, (low * 0.5 + mountain * 0.35) * I.patch(28, 21, -0.1, 0.3), 1.7, 0.95, (0.8, 1.5))
I.grow("tree", 60, low * I.patch(26, 22), 2.3, 0.7, (1.0, 1.8))
I.grow("green", 60, low * 0.7, 2.4, 0.7, (0.8, 1.4))
I.grow("big_crystal", 20, mountain * rock + 0.02, 3.2, 1.3, (0.9, 1.9), 0.12)
I.grow("crystal", 50, 0.06 + mountain * rock, 1.8, 1.4, (0.9, 1.6))
I.grow("big_boulder", 46, 0.12 + mountain * 0.5 + rock, 3.0, 1.2, (0.8, 1.8), 0.2)
I.grow("boulder", 80, 0.15 + rock, 1.8, 1.3, (0.8, 1.6), 0.1)
I.grow("bush", 40, low + 0.05, 1.5, 0.6, (0.9, 1.2))
I.keep = np.where(I.r < 14, 0, I.keep)
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
I.sow("sprout", 2400, I.patch(14, 30, -0.1) * free, (0.7, 1.35), I.rng)
I.sow("fern_green", 3400, I.patch(12, 33) * (0.2 + low) * free, (0.8, 1.7), I.rng, 0.8)
I.sow("flower_blue", 2600, I.patch(18, 32, -0.05) * (low + town * 0.4) * free, (0.8, 1.4), I.rng, 0.6)
I.sow("mushroom", 2400, I.patch(9, 35, -0.05) * (0.1 + low) * free, (0.8, 2.2), I.rng, 0.8)
I.sow("pebbles", 3600, (0.10 + rock + I.gravel) * (I.edge < 0.97), (0.8, 2.4), I.rng, 1.5)
I.cliffs(330, 24, np.maximum(C.open, step(30, 26, at(0, -40)) * 0), size=(0.9, 1.7))

# In the caves: crystals, stones and glowing mushrooms along the walls.
rng = I.rng
floor, high = C.floor(x, z)
inside = ~np.isnan(floor)
rows = C.plan(x, z)
wall = np.min([r[0] for r in rows if r[2] is not None], 0)  # 0.8 = at the wall
hall = at(0, -98)
wet_cave = np.zeros_like(h)
for level, wet, _ in I.cave_waters:
    wet_cave = np.maximum(wet_cave, wet)


def put(kind, count, wish, gap, size, sink):
    w = np.clip(wish, 0, 1) * inside * (wet_cave < 0.5) * (hall > 21) * (I.road > 5)
    made, taken = [], np.zeros((0, 2))
    for index in rng.choice(w.size, count * 12, p=(w / w.sum()).ravel()):
        if len(made) >= count:
            break
        px, pz = x.flat[index], z.flat[index]
        if len(taken) and (np.hypot(taken[:, 0] - px, taken[:, 1] - pz) < gap).any():
            continue
        taken = np.vstack([taken, [px, pz]])
        s = rng.uniform(*size)
        made.append([px, floor.flat[index] - sink * s, pz, rng.uniform(0, 2 * np.pi), s])
    return made


edge = step(0.56, 0.70, wall) * step(0.80, 0.77, wall)
gems = step(18, 8, at(-74, -42))
I.things["big_crystal"] += put("big_crystal", 9, edge * gems, 3.4, (1.0, 2.2), 0.12) + put("big_crystal", 12, edge * (high > 7), 7.0, (0.9, 1.6), 0.12)
I.things["crystal"] += put("crystal", 16, edge * gems, 1.8, (1.0, 1.8), 0.05) + put("crystal", 34, edge, 4.0, (0.9, 1.6), 0.05)
I.things["boulder"] += put("boulder", 26, edge, 4.0, (0.7, 1.3), 0.1)
for kind, count, size in (("mushroom", 900, (1.0, 2.8)), ("pebbles", 900, (0.8, 2.4)), ("fern_green", 260, (0.8, 1.5))):
    w = (inside & (wet_cave < 0.5) & (hall > 16)) * step(0.35, 0.7, wall) * step(0.80, 0.76, wall) * step(-0.05, 0.3, fbm(x, z, 7, SEED + count + len(kind), 3))
    index = rng.choice(w.size, count, p=(w / w.sum()).ravel())
    px, pz = x.flat[index] + rng.uniform(-0.4, 0.4, count), z.flat[index] + rng.uniform(-0.4, 0.4, count)
    f, _ = C.floor(px, pz)
    good = ~np.isnan(f)
    more = np.stack([px, f - 0.02, pz, rng.uniform(0, 6.28, count), rng.uniform(*size, count)], 1)[good]
    I.flora[kind] = np.vstack([I.flora[kind], more])
I.meta["caves"] = ways
I.meta["look"] = {"grass_hue": [0.58, 1.0, 0.58], "rock_tint": [0.72, 0.68, 0.90], "earth_tint": [0.90, 0.82, 0.82]}
I.finish(26.0, 60.0, 14)
