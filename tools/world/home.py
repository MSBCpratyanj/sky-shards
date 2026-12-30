"""Home: the Anchor Sanctuary. python tools/world/home.py [picture.png]

A wide meadow to build on around the start, a starter forest in the north-west, farm terraces in the south-west, a crystal
mountain in the north-east, a tarn that runs down into a lake and over the edge, and the sanctuary on the ridge in the
north. Five headlands are the places where islands dock. The middle 20 metres are exactly as they always were.
"""
import numpy as np

from kit import Design
from land import curve, erode, fbm, mix, near_line, old_core, ridged, sample, settle, step, terraces

SEED = 20261229
BERTHS = [np.radians(-90 + 36 + 72 * i) for i in range(5)]
SANCTUARY = (0.0, -104.0, 19.0)  # x, z, height
LAKE = (84.0, 2.0, 29.0, -1.3)  # x, z, radius, level
TARN = (44.0, -78.0, 10.0, 13.6)

I = Design("home", 11, SEED)
I.set_rim(150.0, 0.13, SEED + 3)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far

# --- Height ---
away = step(38, 95, np.hypot(x - 4, (z - 12) * 1.05) + wob * 14)
h = 0.12 + fbm(x, z, 70, SEED + 4, 3) * 0.9 * step(20, 60, I.r) + away * (3.0 + fbm(x, z, 58, SEED + 5, 4) * 9.5)
north = step(58, 104, -z + wob * 26 - np.abs(x) * 0.10)
h = h + north * (15.5 + wob * 5)
forest = step(62, 22, at(-78, -46) + wob * 14)
h = h + forest * (2.5 + ridged(x, z, 52, SEED + 6, 4) * 6.0)
farm = step(52, 26, at(-66, 66) + wob * 10)
h = mix(h, 1.2 + step(0, 1, (x * -0.6 + z * 0.5 - 28) / 60) * 7.5 + fine * 0.3, farm * 0.8)
peak = step(58, 6, at(84, -84) + wob * 12)
h = h + peak * (6 + ridged(x, z, 44, SEED + 7, 5) * 25)
south = step(46, 14, at(40, 104) + wob * 12)
h = h + south * (5.5 + ridged(x, z, 34, SEED + 8, 4) * 5)
west = step(30, 8, at(-124, 8) + wob * 8)
h = h + west * 5
east = step(44, 12, at(122, 62) + wob * 14)
h = h + east * (3 + ridged(x, z, 40, SEED + 17, 4) * 9)
h = h * mix(1.0, 0.72, step(0.80, 1.0, I.edge))

# Layered cliffs where the ground is high; the forest and the farm stay softer.
craggy = np.clip(np.maximum(north, peak) * 0.9 + step(3, 8, h) * 0.35 - farm - forest * 0.25, 0, 0.95)
h = terraces(h, 4.6, craggy * step(-0.35, 0.15, fbm(x, z, 38, SEED + 9, 3)), wob * 0.35 + fine * 0.12)
h = mix(h, terraces(h, 1.5, 0.92, wob * 0.2), farm)
hold = np.maximum(step(46, 34, np.hypot(x - 4, z - 10)), farm * 0.7)
h = erode(h, hold, 54000, SEED % 1000)
I.h = settle(h, np.maximum(hold, craggy), 24, 0.85)

I.level("sanctuary", *SANCTUARY, 21, 31)
I.headlands(BERTHS)

# Water: the tarn, the stream over three falls, the lake, and the way over the edge.
lx, lz, lr, level = LAKE
tx, tz, tr, tl = TARN
lake_far = I.lake("lake", lx, lz, lr, level)
I.h = np.maximum(I.h, level + 1.0 - at(lx + 9, lz + 7) * 0.32 + fine * 0.4)  # a small islet
tarn_far = at(tx, tz) / (tr * (1 + 0.2 * fine))
I.h = mix(I.h, tl + 0.7, step(2.1, 1.15, tarn_far) * step(60, -20, z + 40))
I.h = np.where(tarn_far < 1.1, np.minimum(I.h, tl + mix(-1.3, 0.6, step(0.6, 1.08, tarn_far))), I.h)
I.shore = np.minimum(I.shore, tarn_far)
stream = curve([(tx + 5, tz + 8, tl - 0.02), (50, -65, tl - 0.15), (52, -60, 9.2), (58, -53, 8.8), (62, -47, 8.6), (65, -43.5, 4.6), (69, -37, 4.2), (72, -31, 3.9), (75, -27, 0.9), (78, -23, level + 0.05)], 0.7)
outlet = I.over_the_edge(lx + 14, lz + 24, level, 0.68, [(lx + 18, lz + 33, level - 0.08)])
I.stream(stream, 3.4)
I.stream(outlet[outlet[:, 2] > level - 1.0], 5.0)

# The old middle, blended in last.
half, core, _ = old_core("home")
old = sample(core, (np.clip(x, -half, half) + half) * 2, (np.clip(z, -half, half) + half) * 2)
I.h = mix(I.h, old, step(27, 19.5, I.r))

rim = lambda i, k=0.985: I.rim_at(BERTHS[i], k)
lines = I.roads({
    "sanctuary": [(0.4, -1.5), (1.2, -4.5), (3.6, -9), (9, -24), (2, -38), (-14, -50), (-26, -62), (-22, -76), (-9, -80), (0, -84), (0, -92)],
    "north_east": [(9, -24), (22, -36), (34, -48), (42, -58), (60, -64), rim(0, 0.8), rim(0)],
    "east": [(1.4, 0.8), (9.6, 4), (30, 14), (52, 30), (74, 38), (100, 40), rim(1, 0.88), rim(1)],
    "south": [(-1.2, 0.8), (-4.2, 3.2), (-6, 14), (2, 38), (-4, 70), (3, 108), rim(2)],
    "farm": [(-6, 14), (-22, 34), (-44, 46), (-66, 60), (-92, 60), rim(3, 0.9), rim(3)],
    "forest": [(-14, -50), (-36, -44), (-58, -40), (-80, -56), (-88, -76), rim(4, 0.9), rim(4)],
    "lake": [(30, 14), (46, 6), (58, -6), (60, -22), (52, -36), (42, -58)],
})
I.meta["way"] = [[round(float(v), 2) for v in p] for p in lines["sanctuary"][::6]]

# --- What lies where ---
I.pond(lx, lz, level, step(1.35, 1.3, lake_far), step(1.14, 1.12, lake_far))
I.pond(tx, tz, tl, step(1.35, 1.3, tarn_far), step(1.14, 1.12, tarn_far))
I.river(stream, 3.0)
I.river(outlet, mix(4.4, 5.2, np.linspace(0, 1, len(outlet))))
I.gravel = np.maximum(step(1.25, 1.04, lake_far) * step(0.7, -0.3, I.h - level) * 0.95, step(3.4, 1.6, I.wet_way + fine) * 0.9)
I.dirt = np.maximum(I.dirt, farm * step(0.30, 0.62, fbm(x, z, 10, SEED + 15, 2)) * 0.55)
I.moss = step(0.1, 0.5, fbm(x, z, 30, SEED + 16, 4)) * np.maximum(forest, north * 0.6)
sanctuary = at(SANCTUARY[0], SANCTUARY[1])
I.bare = np.maximum(step(15, 12, sanctuary), I.keep)
rock = I.paint()
I.begin_things([step(24, 22, sanctuary), step(24.5, 23.5, I.r)])
town = step(50, 40, np.hypot(x - 6, (z - 14) * 1.15) + wob * 6)
clumps = I.patch(26, 20, -0.1, 0.35)
high = step(7, 13, I.h)
open_ = (1 - town) * (1 - farm * 0.8)
I.grow("tree", 120, forest * (0.4 + clumps) * open_, 1.7, 0.75, (1.15, 2.1))
I.grow("tree", 26, south * clumps * open_, 1.8, 0.7, (1.1, 1.8))
I.grow("green", 90, (step(0.35, 0.6, clumps) * (1 - forest * 0.7) * (1 - peak) * (1 - high * 0.6) + 0.05) * open_, 2.0, 0.7, (0.8, 1.45))
I.grow("green", 14, step(1.9, 1.2, lake_far), 2.2, 0.8, (0.7, 1.1))
I.grow("pine", 85, (high * (0.3 + clumps) + forest * 0.12) * (1 - peak * 0.4) * open_, 1.5, 0.95, (0.8, 1.5))
I.grow("big_crystal", 9, peak * step(8, 14, I.h), 3.2, 1.2, (1.0, 2.3), 0.12)
I.grow("crystal", 34, peak + rock * 0.12, 1.8, 1.4, (0.9, 1.5))
I.grow("big_boulder", 24, (0.15 + rock + high * 0.4) * open_, 3.0, 1.1, (0.9, 1.7), 0.2)
I.grow("boulder", 64, (0.12 + rock * 0.6 + high * 0.3) * (1 - town * 0.8), 1.8, 1.1, (0.8, 1.5), 0.1)
I.grow("bush", 44, (0.15 + forest * 0.4 + farm) * (1 - town * 0.6), 1.5, 0.6, (0.9, 1.25))

# Small plants, also in the old middle.
I.keep = np.where(I.r < 24.5, 0, I.keep)
meadow = (1 - forest) * (1 - rock) * (1 - 0.6 * high)
damp = step(2.0, 1.1, I.shore) + step(9, 3, I.wet_way)
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
I.sow("sprout", 3000, I.patch(14, 30, -0.1) * free, (0.7, 1.35), I.rng)
I.sow("flower_pink", 3000, I.patch(18, 31, 0.05) * meadow * free, (0.8, 1.3), I.rng, 0.55)
I.sow("flower_blue", 2600, (I.patch(18, 32, 0.05) * meadow + 0.4 * damp) * free, (0.8, 1.3), I.rng, 0.55)
I.sow("fern_green", 3000, (I.patch(12, 33) * (0.12 + forest + 0.5 * north) + 0.5 * damp) * free, (0.8, 1.7), I.rng, 0.8)
I.sow("fern_red", 1300, I.patch(12, 34) * (0.05 + forest + south) * free, (0.8, 1.5), I.rng, 0.8)
I.sow("mushroom", 1300, I.patch(9, 35) * (0.04 + forest) * free, (0.8, 1.9), I.rng, 0.8)
I.sow("pebbles", 3000, (0.10 + rock + I.gravel * 1.5) * (I.edge < 0.97), (0.7, 2.0), I.rng, 1.4)
I.cliffs(200, 60, step(23, 22, sanctuary))

I.meta["berths"] = [round(float(a), 4) for a in BERTHS]
I.places |= {"peak": [84, float(I.at(I.h, 84, -84)), -84], "farm": [-66, float(I.at(I.h, -66, 66)), 66],
             "forest": [-78, float(I.at(I.h, -78, -46)), -46], "lookout": [40, float(I.at(I.h, 40, 104)), 104]}
I.finish(19.0, 62.0, 15)
