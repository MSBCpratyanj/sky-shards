"""Quarry: the Lost Builders. A mountain cut into broad steps, with ramps from one to the next, a deep pit full of crystal,
and the old works on the highest step."""
import numpy as np

from kit import SOUTH, Design
from land import cells, erode, fbm, mix, ridged, settle, step

SEED = 80808
I = Design("quarry", 11, SEED)
I.set_rim(150.0, 0.15, SEED + 3)
I.even_front()
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
STEP = 6.5
ruin = (0.0, -108.0, STEP * 4)

town = step(50, 30, np.hypot(x, z - 8) + wob * 8)
# How high the ground would be if nobody had dug here; then it is cut into steps.
slope = step(34, 112, -z + wob * 16) * 28 + step(52, 118, -x + wob * 18) * 15 + step(70, 128, x - z * 0.4 + wob * 16) * 19
d1, d2, cid = cells(x + fine * 5, z + wob * 6, 34, SEED + 6)
slope = slope * (0.85 + 0.3 * cid) + (cid - 0.4) * 3 * (1 - town)
slope = np.maximum(slope, 0) * (1 - town)
t = slope / STEP
f = t - np.floor(t)
h = (np.floor(t) + step(0.42, 0.58, f)) * STEP + 0.2 + fine * 0.35
natural = step(0.80, 0.93, I.edge)  # the outside was never worked
h = mix(h, slope * 0.75 + ridged(x, z, 30, SEED + 8, 5) * 8 - 2, natural)
pit = at(78, 34) + wob * 9 + fine * 3
for r, low in ((30, 1.0), (22, -4.5), (13, -9.5)):
    h = np.where(pit < r + 1.8, mix(np.minimum(h, low + fine * 0.3), h, step(r - 0.6, r + 1.8, pit)), h)
h = erode(h, np.clip(1 - natural * 0.9, 0, 1), 30000, 8)
I.h = settle(h, 1 - natural, 20, 1.0)
I.level("ruin", *ruin, 22, 31)
I.headlands([SOUTH])
I.level("west_yard", -84, -24, STEP * 2, 15, 26)
far = I.lake("sump", 78, 34, 7.5, -8.9, 1.1, 0.2, 0.6)
I.core(7.5, 15)
rim = lambda a, k=0.985: I.rim_at(a, k)
I.roads({
    "dock": [(0, 6), (-4, 24), (4, 50), (-2, 84), (0, 112), rim(SOUTH)],
    "ruin": [(0, -7), (-6, -24), (-34, -36, STEP), (-58, -34, STEP * 1.6), (-84, -24, STEP * 2), (-88, -50, STEP * 2.4), (-66, -68, STEP * 3), (-38, -74, STEP * 3), (-16, -78, STEP * 3.5), (0, -86, STEP * 4), (0, -100, STEP * 4)],
    "pit": [(8, 2), (34, 8), (52, 20, 1.0), (60, 46, 1.0), (82, 60, -1.0), (102, 48, -4.0), (98, 26, -4.5), (84, 18, -5.5), (70, 22, -7.4), (68, 32, -9.0)],
    "east": [(34, 8), (52, -14), (62, -40, STEP), (82, -56, STEP * 2), (72, -82, STEP * 3), (44, -88, STEP * 3.6), (18, -92, STEP * 4)],
    "ledge": [(-84, -24, STEP * 2), (-104, -4, STEP * 1.6), (-104, 26, STEP), (-78, 48, 1.5), (-44, 46), (-14, 28)],
}, 0.42, 2.3, 13)
I.pond(78, 34, -8.9, step(1.35, 1.3, far), step(1.14, 1.12, far))
flat = step(0.35, 0.12, I.slope())
dig = np.clip((1 - town) * (1 - natural), 0, 1)
I.rock = dig * 0.45 * step(0.1, -0.25, fbm(x, z, 22, SEED + 14, 4)) + step(0.62, 0.9, I.slope())
I.gravel = np.maximum(dig * flat * step(-0.35, 0.2, fbm(x, z, 18, SEED + 15, 4)), step(36, 26, pit))
I.dirt = np.maximum(I.dirt, dig * flat * 0.6 * step(0.0, 0.3, fbm(x, z, 14, SEED + 17, 3)))
place = at(ruin[0], ruin[1])
I.bare = np.maximum(step(18, 14, place), I.keep)
rock = I.paint()
I.begin_things([step(22, 20, place), step(11, 10, I.r)])
ore = I.patch(20, 21, 0.1, 0.35)
I.grow("big_crystal", 26, step(30, 18, pit) + dig * ore * 0.5, 3.0, 1.3, (0.9, 2.2), 0.12)
I.grow("crystal", 60, step(32, 20, pit) + dig * ore, 1.7, 1.4, (0.9, 1.7))
I.grow("big_boulder", 60, 0.2 + dig * 0.8, 2.8, 1.1, (0.8, 1.7), 0.2)
I.grow("boulder", 110, 0.2 + dig, 1.7, 1.2, (0.8, 1.6), 0.1)
I.grow("pine", 70, natural * step(-0.1, 0.3, fbm(x, z, 24, SEED + 22, 3)) * (I.docks < 0.2) + 0.02, 1.7, 1.0, (0.8, 1.5))
I.grow("tree", 26, (1 - dig) * 0.5 + 0.05, 3.0, 0.6, (0.9, 1.7))
I.grow("green", 24, (1 - dig) * 0.5 + 0.03, 2.6, 0.6, (0.7, 1.2))
I.grow("bush", 22, (1 - dig) + 0.05, 1.6, 0.6, (0.9, 1.2))
I.keep = np.where(I.r < 11, 0, I.keep)
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
I.sow("pebbles", 6500, (0.12 + dig + I.gravel) * (I.edge < 0.97), (0.8, 2.6), I.rng, 1.5)
I.sow("sprout", 1500, I.patch(14, 30, -0.1) * free * (1 - dig), (0.7, 1.35), I.rng)
I.sow("flower_pink", 1200, I.patch(16, 31) * free * (1 - dig), (0.8, 1.3), I.rng, 0.55)
I.sow("fern_green", 900, (I.patch(12, 33) * (1 - dig) + 0.04) * free, (0.8, 1.5), I.rng, 0.8)
I.cliffs(420, 14, step(24, 23, place), size=(0.9, 1.7))
I.meta["look"] = {"grass_hue": [0.78, 1.10, 0.42], "rock_tint": [0.98, 0.84, 0.76], "earth_tint": [1.35, 1.0, 0.70]}
I.finish(24.0, 66.0, 13)
