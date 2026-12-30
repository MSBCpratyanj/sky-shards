"""Grove: the Living Forest. Wooded hills with a valley whose stream crosses the whole island, flowering clearings in the
east, trails between giant trees, and a garden temple among roots on the northern plateau."""
import numpy as np

from kit import SOUTH, Design
from land import curve, erode, fbm, mix, ridged, settle, step, terraces

SEED = 30303
I = Design("grove", 13, SEED)
I.set_rim(174.0, 0.14, SEED + 3)
I.even_front()
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
ruin = (0.0, -120.0, 15.0)

town = step(58, 34, np.hypot(x, (z - 6) * 0.9) + wob * 10)
h = 1.0 + (1 - town) * (4.5 + fbm(x, z, 78, SEED + 4, 5) * 15 + ridged(x, z, 60, SEED + 5, 4) * 5)
north = step(60, 116, -z + wob * 24)
h = h + north * 7
glade = step(46, 24, at(96, 22) + wob * 12)
h = mix(h, 4.2 + fine * 0.4, glade * 0.85)
h = h * mix(1.0, 0.6, step(0.82, 1.0, I.edge))
craggy = step(7, 14, h) * step(-0.05, 0.3, fbm(x, z, 44, SEED + 9, 3)) * 0.85
h = terraces(h, 4.2, craggy, wob * 0.4 + fine * 0.1)
h = erode(h, town, 66000, 3)
I.h = settle(h, np.maximum(town, craggy), 24, 0.9)
I.level("ruin", *ruin, 21, 33)
I.headlands([SOUTH])
I.level("glade", 96, 22, 4.2, 14, 30)

# The spring in the hills of the north-west, three pools on the way, and over the edge in the south-east.
pools = [("spring", -92, -70, 9, 11.0), ("pool", -58, -22, 11, 5.2), ("mere", 64, 74, 17, -0.9)]
fars = [I.lake(name, px, pz, r, lv, 1.2, 0.3, 0.42, 12 + i) for i, (name, px, pz, r, lv) in enumerate(pools)]
first = curve([(-87, -63, 11.0), (-84, -55, 10.8), (-81, -51, 7.6), (-75, -44, 7.3), (-70, -37, 7.1), (-67, -33, 5.25)], 0.7)
second = curve([(-55, -12, 5.2), (-56, -4, 5.05), (-57, 3, 2.9), (-54, 16, 2.6), (-44, 32, 2.3), (-26, 47, 1.7), (0, 55, 1.0), (24, 60, 0.3), (48, 68, -0.86)], 0.7)
outlet = I.over_the_edge(74, 86, -0.9, 0.80)
I.stream(first, 3.4)
I.stream(second, 4.2)
I.stream(outlet[outlet[:, 2] > -1.9], 4.6)
I.core()
rim = lambda a, k=0.985: I.rim_at(a, k)
I.roads({
    "dock": [(0, 7), (4, 24), (6, 46), (2, 58), (-3, 80), (0, 118), rim(SOUTH)],
    "ruin": [(2, -6), (10, -26), (30, -44), (38, -66), (22, -84), (4, -92), (0, -104), (0, -112)],
    "glade": [(10, 0), (34, -4), (60, 8), (84, 18), (112, 26), (132, 4), (120, -34), (86, -58), (52, -66), (36, -62)],
    "trail": [(-8, 4), (-28, 0), (-44, 8), (-70, 14), (-100, 4), (-122, -26), (-118, -66), (-84, -92), (-48, -98), (-20, -94), (4, -92)],
    "mere": [(2, 58), (24, 74), (44, 92), (66, 100)],
})
for f, (name, px, pz, r, lv) in zip(fars, pools):
    I.pond(px, pz, lv, step(1.35, 1.3, f), step(1.14, 1.12, f))
for line, w in ((first, 3.0), (second, 3.6), (outlet, 4.4)):
    I.river(line, w)

I.gravel = np.maximum(step(1.25, 1.04, I.shore) * 0.8, step(3.6, 1.6, I.wet_way + fine) * 0.9)
I.moss = np.clip(step(-0.15, 0.3, fbm(x, z, 30, SEED + 16, 4)) * (1 - town) * (1 - glade), 0, 1)
place = at(ruin[0], ruin[1])
I.bare = np.maximum(step(14, 10, place) * 0.6, I.keep)
rock = I.paint()
I.begin_things([step(22, 20, place), step(12.5, 11.5, I.r)])
clumps = I.patch(30, 20, -0.25, 0.2)
wood = (1 - town) * (1 - glade)
I.grow("giant", 26, wood * (0.3 + north + clumps) * step(6, 12, I.road), 7.0, 0.6, (0.8, 1.25), 0.3)
I.grow("root", 12, step(38, 26, place) * step(20, 23, place) * step(7, 8, I.road), 4.0, 1.5, (0.9, 1.5), 0.3)
I.grow("green", 230, wood * (0.25 + clumps), 1.9, 0.8, (0.9, 1.9))
I.grow("tree", 90, wood * I.patch(40, 22, 0.05, 0.3), 1.9, 0.8, (1.1, 2.0))
I.grow("pine", 80, wood * step(8, 15, I.h) * (0.3 + clumps), 1.6, 1.0, (0.9, 1.6))
I.grow("tree", 14, glade * step(16, 24, at(96, 22)), 4.0, 0.6, (1.3, 2.1))
I.grow("big_boulder", 22, 0.12 + rock, 3.0, 1.1, (0.8, 1.6), 0.2)
I.grow("boulder", 46, 0.12 + rock, 1.8, 1.1, (0.8, 1.5), 0.1)
I.grow("crystal", 22, rock + 0.03, 1.8, 1.3, (0.9, 1.4))
I.grow("big_crystal", 5, wood * rock + 0.01, 3.2, 1.2, (0.9, 1.4), 0.12)
I.grow("bush", 70, 0.2 + wood * clumps * 0.4 + glade * 0.4, 1.5, 0.6, (0.9, 1.3))
I.keep = np.where(I.r < 12.5, 0, I.keep)
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
damp = step(1.9, 1.1, I.shore) + step(9, 3, I.wet_way)
I.sow("fern_green", 7500, (0.15 + clumps * wood + damp * 0.6) * free, (0.9, 2.1), I.rng, 0.8)
I.sow("fern_red", 1800, I.patch(12, 34) * wood * free, (0.8, 1.6), I.rng, 0.8)
I.sow("mushroom", 3400, I.patch(9, 35) * wood * free, (0.8, 2.3), I.rng, 0.8)
I.sow("flower_pink", 5200, (glade * 1.5 + town * 0.25 * I.patch(16, 36) + 0.06) * free, (0.8, 1.5), I.rng, 0.55)
I.sow("flower_blue", 3600, (glade * I.patch(14, 37) + damp * 0.4 + 0.05) * free, (0.8, 1.5), I.rng, 0.55)
I.sow("sprout", 2600, I.patch(14, 30, -0.1) * free, (0.7, 1.35), I.rng)
I.sow("pebbles", 1800, (0.06 + rock + I.gravel) * free, (0.7, 1.8), I.rng, 1.4)
I.cliffs(150, 40, step(24, 23, place))
I.meta["look"] = {"grass_hue": [0.55, 1.12, 0.42], "rock_tint": [0.80, 0.84, 0.80], "earth_tint": [1.02, 0.86, 0.68]}
I.finish(20.0, 64.0, 16)
