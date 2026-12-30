"""Storm: the Heart of the Storm. Two jagged ridges with a sheltered valley between them, needles that lean with the wind,
storm crystals, round resting places, and the conductor temple at the head of the valley."""
import numpy as np

from kit import SOUTH, Design
from land import curve, erode, fbm, mix, ridged, settle, step, terraces

SEED = 303030
I = Design("storm", 14, SEED)
I.set_rim(186.0, 0.17, SEED + 3)
I.even_front()
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
ruin = (0.0, -128.0, 24.0)

bend = np.sin(z / 58.0) * 14
valley = np.abs(x - bend) + wob * 12
town = step(52, 32, np.hypot(x, z - 6) + wob * 8)
ridge = ridged(x + z * 0.35, z * 0.55, 62, SEED + 5, 6, 0.6)
sides = step(34, 84, valley)
h = 1.2 + step(20, 130, -z) * 21 + sides * (9 + ridge * 44) * (1 - step(0.80, 0.99, I.edge) * 0.65)
h = h + (1 - sides) * fbm(x, z, 40, SEED + 6, 4) * 5
h = mix(h, 0.8 + fine * 0.4, town)
h = h * mix(1.0, 0.45, step(70, 130, z) * (1 - sides * 0.6))
craggy = np.clip(sides * 0.75, 0, 0.8)
h = terraces(h, 5.2, craggy * step(-0.1, 0.25, fbm(x, z, 40, SEED + 9, 3)), wob * 0.5 + x * 0.012)
h = erode(h, town, 72000, 30)
I.h = settle(h, np.maximum(town, craggy), 16, 1.05)
I.level("ruin", *ruin, 22, 34)
I.headlands([SOUTH])
rests = [("rest_1", -88, 42, 17.0), ("rest_2", 92, 30, 18.0), ("rest_3", -92, -66, 27.0), ("rest_4", 84, -84, 29.0)]
for name, px, pz, y in rests:
    I.level(name, px, pz, y, 9, 17)
far = I.lake("tarn", 34, -62, 12, 9.0, 1.3, 0.25, 0.4)
down = curve([(30, -51, 9.0), (28, -45, 8.8), (27, -40, 6.0), (24, -32, 5.7), (26, -24, 3.6), (34, -10, 3.0), (46, 6, 2.2), (54, 28, 1.4), (52, 54, 0.6), (60, 84, 0.0)], 0.7)
outlet = I.over_the_edge(60, 84, 0.0, 0.96)
I.stream(down, 3.6)
I.stream(outlet[outlet[:, 2] > -1.1], 4.4)
I.core(10.0, 20)
rim = lambda a, k=0.985: I.rim_at(a, k)
I.roads({
    "dock": [(0, 10), (-6, 30), (4, 56), (-2, 92), (0, 136), rim(SOUTH)],
    "ruin": [(0, -10), (-8, -28), (4, -46), (-6, -66), (-2, -90), (0, -110), (0, -120)],
    "west": [(-10, 2), (-32, 14), (-52, 34, 8.0), (-70, 48, 13.0), (-88, 42, 17.0), (-104, 14, 20.0), (-108, -24, 24.0), (-92, -66, 27.0), (-62, -92, 26.0), (-28, -116, 24.0), (-10, -122, 24.0)],
    "east": [(10, 4), (32, 16), (56, 14, 7.0), (76, 34, 13.0), (92, 30, 18.0), (108, 2, 21.0), (112, -40, 26.0), (84, -84, 29.0), (52, -106, 27.0), (22, -120, 24.0), (10, -124, 24.0)],
}, 0.40, 1.7, 16)
I.pond(34, -62, 9.0, step(1.35, 1.3, far), step(1.14, 1.12, far))
I.river(down, 3.2)
I.river(outlet, 4.2)
I.gravel = np.maximum(step(1.25, 1.04, far) * 0.8, step(3.6, 1.6, I.wet_way + fine) * 0.9)
I.rock = sides * step(0.05, 0.4, fbm(x, z, 26, SEED + 14, 4)) * 0.8 + step(26, 40, I.h) * 0.6
place = at(ruin[0], ruin[1])
clear = np.maximum.reduce([step(12, 10, at(px, pz)) for _, px, pz, _ in rests])
I.bare = np.maximum.reduce([step(17, 13, place), clear * 0.7, I.keep])
rock = I.paint()
I.begin_things([step(23, 21, place), clear, step(17, 16, I.r)])
low = 1 - sides
I.grow("needle", 90, sides * (0.2 + rock) * step(8, 12, I.road), 4.5, 1.6, (0.8, 2.4), 0.6)
I.grow("storm_crystal", 22, sides * rock + 0.02 * low, 4.0, 1.4, (0.8, 1.7), 0.2)
I.grow("pine", 150, (low * 0.35 + sides * 0.4) * I.patch(28, 21, -0.1, 0.3) * (1 - town), 1.7, 0.95, (0.8, 1.6))
I.grow("tree", 40, low * I.patch(24, 22) * (1 - town), 2.4, 0.7, (1.0, 1.7))
I.grow("green", 36, low * (1 - town) * 0.5, 2.6, 0.7, (0.8, 1.3))
I.grow("crystal", 50, 0.1 + sides * rock, 1.8, 1.4, (0.9, 1.6))
I.grow("big_crystal", 14, 0.02 + sides * rock, 3.2, 1.3, (0.9, 1.7), 0.12)
I.grow("big_boulder", 44, 0.1 + rock, 3.0, 1.2, (0.8, 1.8), 0.2)
I.grow("boulder", 80, 0.15 + rock, 1.8, 1.3, (0.8, 1.6), 0.1)
I.grow("bush", 36, low * 0.5 + 0.05, 1.5, 0.6, (0.9, 1.2))
I.keep = np.where(I.r < 17, 0, I.keep)
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
I.sow("sprout", 2600, I.patch(14, 30, -0.1) * free, (0.7, 1.35), I.rng)
I.sow("flower_blue", 4200, I.patch(18, 32, -0.05) * (low + 0.15) * free, (0.8, 1.4), I.rng, 0.6)
I.sow("fern_red", 2400, I.patch(12, 34) * (0.3 + low) * free, (0.8, 1.6), I.rng, 0.8)
I.sow("fern_green", 1600, I.patch(12, 33) * low * free, (0.8, 1.6), I.rng, 0.8)
I.sow("pebbles", 5200, (0.10 + rock + I.gravel) * (I.edge < 0.97), (0.8, 2.4), I.rng, 1.5)
I.cliffs(330, 30, np.maximum(step(25, 24, place), clear), size=(0.9, 1.8))
I.meta["look"] = {"grass_hue": [0.60, 0.98, 0.62], "rock_tint": [0.66, 0.70, 0.86], "earth_tint": [0.92, 0.84, 0.80]}
I.finish(26.0, 78.0, 20)
