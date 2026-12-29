"""Marsh: the Silent Wetlands. Shallow water between low, dry islets on two levels, old causeways, reeds and willows. The
water in the west is spoiled. The temple that cleans it stands on a mound in the north."""
import numpy as np

from kit import SOUTH, Design
from land import blur, curve, fbm, mix, near_line, ridged, settle, step, terraces

SEED = 141414
LOW, HIGH = -0.75, 3.3
I = Design("marsh", 13, SEED)
I.set_rim(172.0, 0.13, SEED + 3)
I.even_front()
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
ruin = (0.0, -118.0, 6.6)

town = step(46, 27, np.hypot(x, z - 4) + wob * 9)
north = (-z - 52 + wob * 30 + np.abs(x) * 0.12) / 7  # in steps of 7 m from the edge of the terrace
upper = step(-0.5, 0.5, north)  # the northern half lies four metres higher
ground = fbm(x, z, 44, SEED + 4, 4) * 3.6 + fbm(x, z, 15, SEED + 5, 3) * 0.9 - 0.75
wet = np.maximum(ground, -1.55)
h = mix(wet, wet + HIGH - LOW, upper)
hills = step(0.18, 0.5, fbm(x, z, 64, SEED + 7, 3)) * step(50, 80, I.r)
h = h + hills * (2.0 + ridged(x, z, 36, SEED + 8, 4) * 6)
h = mix(h, 0.7 + fine * 0.3, town)
shore = step(0.86, 0.95, I.edge)  # a dam of ground keeps the water in
h = mix(h, np.maximum(h, mix(0.35, HIGH + 1.0, upper) + fine * 0.4), shore)
h = np.maximum(h, mix(h, HIGH + 0.55 + fine * 0.3, step(-0.3, 0.15, north) * step(1.7, 1.1, north)))  # a dam along the terrace
I.h = settle(terraces(h, 3.0, step(4, 6, h) * 0.8, wob * 0.3), town, 14, 0.9)
I.level("ruin", *ruin, 22, 33)
I.headlands([SOUTH])
I.level("rest_east", 104, -6, 1.6, 12, 22)
I.level("rest_west", -100, 40, 1.4, 12, 22)

# Where the upper water runs down, and three ways over the edge.
def fall_at(low, high):
    """The best place between two x for a fall: water above the edge and water below it."""
    best = None
    for px in np.arange(low, high, 2.0):
        column = int(np.argmin(np.abs(x[0] - px)))
        edge = float(z[np.argmin(np.abs(north[:, column])), column])
        score = sum(float(I.at(ground, px, edge + d)) < -0.9 for d in (12, 16, 20, 24)) + sum(float(I.at(ground, px, edge - d)) < -0.9 for d in (13, 17, 21, 25))
        if best is None or score > best[0]:
            best = (score, px, edge)
    _, px, e = best
    return curve([(px, e - 24, HIGH), (px + 1, e - 11, HIGH - 0.04), (px, e - 3.5, HIGH - 0.3), (px, e + 0.5, LOW + 0.7), (px - 1, e + 8, LOW + 0.05), (px, e + 20, LOW)], 0.7)


falls = [fall_at(-74, -22), fall_at(16, 78)]
outs = [I.over_the_edge(*[v * 0.86 for v in I.rim_at(a)], LOW, a) for a in (0.30, 2.62, 0.98)]
for line in falls:
    I.stream(line, 5.0, 0.4)
for line in outs:
    I.stream(line[line[:, 2] > LOW - 1.1], 5.5, 0.4)
I.core(8.0, 18)
rim = lambda a, k=0.985: I.rim_at(a, k)
before = I.h.copy()
ways = {
    "dock": [(0, 8), (6, 26), (-4, 52), (4, 86), (0, 124), rim(SOUTH)],
    "ruin": [(0, -8), (-10, -28), (-6, -50), (4, -72), (0, -96), (0, -110)],
    "east": [(8, 2), (30, 12), (58, 4), (82, -8), (104, -6), (112, -34), (92, -62), (84, -96), (50, -110), (20, -106), (2, -98)],
    "west": [(-8, 4), (-32, 16), (-58, 18), (-80, 36), (-100, 40), (-122, 12), (-116, -28), (-92, -60), (-84, -98), (-48, -112), (-18, -106), (-2, -98)],
    "south": [(-4, 52), (-34, 66), (-62, 86), (-84, 62), (-100, 40)],
}
# Causeways: the ground is raised under the paths before they are laid.
for points in ways.values():
    line = curve([(p[0], p[1], 0) for p in points], 1.0)
    far, _ = near_line(x, z, line)
    dry = mix(LOW, HIGH, upper) + 0.75
    I.h = np.where(I.r > 14, np.maximum(I.h, dry - np.maximum(far - 2.2, 0) * 0.45), I.h)
for line in falls:
    I.stream(line, 5.0, 0.4)
I.roads(ways, 0.34, 1.6, 14)

inner = step(0.965, 0.95, I.edge) * step(8, 9, I.r)
bad = step(-0.2, 0.2, (-x - 62 + wob * 26) / 12)
low_area = (upper < 0.5) & (I.h < 1.5)
I.pond(0, 0, LOW, inner * (bad < 0.5) * low_area)
I.pond(0, 0, LOW - 0.02, inner * (bad >= 0.5) * low_area)
I.pond(0, 0, HIGH, inner * (north > 0.6) * (I.h > 0.8))
I.spoiled = [1]
for line, w in ((falls[0], 4.6), (falls[1], 4.6), *((o, 5.0) for o in outs)):
    I.river(line, w)
wet = np.zeros_like(h)
for _, w in I.waters:
    wet = np.maximum(wet, w)
near = blur(wet.astype(float), 3.0)
place = at(ruin[0], ruin[1])
I.mud = np.clip(near * 1.5 - 0.1, 0, 1) * step(0.35, -0.3, fbm(x, z, 12, SEED + 14, 3)) * (1 - town * 0.6)
I.moss = step(-0.2, 0.25, fbm(x, z, 26, SEED + 15, 3))
I.bare = np.maximum(step(16, 12, place), I.keep)
rock = I.paint()
I.begin_things([step(23, 21, place), step(15.5, 14.5, I.r)])
dry = (wet < 0.5) * (1 - town)
I.grow("willow", 74, dry * step(0.02, 0.3, near), 4.2, 0.6, (0.8, 1.5), 0.1)
I.grow("tree", 46, dry * I.patch(30, 21), 2.6, 0.7, (1.0, 1.8))
I.grow("green", 60, dry * (0.2 + hills), 2.4, 0.7, (0.8, 1.4))
I.grow("pine", 40, dry * hills, 1.8, 0.9, (0.8, 1.4))
I.grow("bush", 90, dry * 0.6 + town * 0.05, 1.5, 0.6, (0.9, 1.35))
I.grow("boulder", 60, dry * 0.3 + rock, 1.8, 1.0, (0.8, 1.4), 0.1)
I.grow("big_boulder", 22, dry * 0.2 + rock, 3.0, 1.0, (0.8, 1.4), 0.2)
I.grow("crystal", 30, dry * 0.2 + rock, 1.8, 1.2, (0.9, 1.4))
I.grow("big_crystal", 5, dry * 0.2 + hills, 3.0, 1.0, (0.9, 1.4), 0.1)
I.keep = np.where(I.r < 15.5, 0, np.where(wet > 0, 0, I.keep))
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
bank = np.clip(near * (1 - near) * 4, 0, 1)
I.sow("reed", 9000, bank * I.patch(12, 30, -0.2, 0.2) * free, (0.8, 1.8), I.rng)
at_level = np.where(upper > 0.5, HIGH, LOW)
I.sow("lily", 3200, wet * step(0.5, 0.95, near) * I.patch(14, 31, -0.05, 0.25) * (bad < 0.5), (0.8, 2.2), I.rng, 3.0)
I.flora["lily"][:, 1] = I.at(at_level, I.flora["lily"][:, 0], I.flora["lily"][:, 2]) + 0.03
I.sow("fern_green", 3600, (bank * 0.6 + dry * I.patch(12, 33)) * free * (wet < 0.5), (0.8, 1.7), I.rng, 0.8)
I.sow("flower_blue", 3600, (bank * 0.7 + town * 0.2) * free * (wet < 0.5), (0.8, 1.5), I.rng, 0.6)
I.sow("mushroom", 2000, dry * I.patch(9, 35) * free, (0.8, 2.0), I.rng, 0.8)
I.sow("sprout", 2600, dry * I.patch(14, 36, -0.1) * free + town * 0.2, (0.7, 1.35), I.rng)
I.cliffs(120, 26, step(25, 24, place))
I.meta["look"] = {"grass_hue": [0.62, 1.02, 0.50], "rock_tint": [0.78, 0.82, 0.84], "earth_tint": [0.86, 0.80, 0.66]}
I.finish(17.0, 52.0, 17)
