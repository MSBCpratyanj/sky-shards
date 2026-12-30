"""Emberfell: a volcano whose south side has broken away. A lake of lava stands in the crater, runs out through the breach, past
the landing and over the edge. Beside the lake lies the way down, one gets there up the east flank and through a notch in the
rim. In the west stand organ pipes of basalt behind a stone bridge, in the east sulphur terraces around a hot spring, in the
south-east a burnt wood in which embers still glow."""
import numpy as np

from land import blur, curve, fbm, mix, near_line, noise, ridged, settle, step
from wilds import Isle

SEED = 60318
I = Isle("ember", 12, SEED, 160.0, 0.26)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
landing, gate, dungeon = (6.0, 122.0, 5.0), (46.0, 98.0, 5.6), (7.0, -93.0, 23.5)
LAVA = 21.0

h = 4.6 + fbm(x, z, 70, SEED + 4, 4) * 4.0 + ridged(x, z, 34, SEED + 5, 4) * 2.2
h = h + step(30, 90, np.abs(x)) * 2.5
h = h * mix(1.0, 0.7, step(0.82, 1.0, I.edge))

# --- The volcano: metres outside of the crater's brink
turn = np.arctan2(z + 66, x - 6)
brink = 1 + 0.10 * fbm(np.cos(turn) * 2, np.sin(turn) * 2, 1.0, SEED + 6, 3)
out = (np.hypot((x - 6) / 35, (z + 66) / 45) / brink - 1) * 38
crest = 45 + 9 * fbm(np.cos(turn) * 2.6, np.sin(turn) * 2.6, 1.0, SEED + 7, 3) + 4 * np.sin(turn * 7 + 1)
gullies = ridged(np.cos(turn) * 5.5, np.sin(turn) * 5.5, 1.0, SEED + 8, 3)
flank = crest * np.clip(1 - np.maximum(out, 0) / 92, 0, 1) ** 1.75 - gullies * 5.0 * step(0, 12, out) * step(80, 40, out)
wall = np.interp(out + fine * 1.5, [-40, -17, -14.5, -9, -7, -1, 0], [0.0, 0.03, 0.34, 0.40, 0.74, 0.96, 1.0])
inside = LAVA + 1.6 + (crest - LAVA - 1.6) * wall
h = np.where(out < 0, inside, np.maximum(h, flank))
h = settle(h, step(8, -2, out), 24, 0.85)

# --- The stream of lava through the breach and over the edge
way = curve([(2, -50, LAVA), (3, -36, LAVA - 0.1), (2, -23, 18.0), (-2, -9, 13.8), (-12, 7, 9.8), (-27, 25, 6.8), (-42, 46, 5.0), (-58, 64, 4.2), (-74, 78, 3.6)], 1.0)
rx, rz = I.rim_at(np.arctan2(92, -90))
way = np.vstack([way, curve([(-74, 78, 3.6), (rx * 0.90, rz * 0.90, 2.8), (rx * 0.97, rz * 0.97, 2.3)], 1.0)[1:]])
far, index = near_line(x, z, way)
bed = way[index, 2]
room = 5.0 + 15.0 * step(-2, -34, way[index, 1]) + 6.0 * step(40, 5, way[index, 1]) + fine * 2  # the breach is wide at the top
valley = bed + 0.9 + np.maximum(far - room, 0) * 0.62 + np.maximum(far - room - 10, 0) ** 2 * 0.03
h = np.minimum(h, np.where(far < 60, valley, 999))
I.h = h
pool = np.hypot((x - 1) / 20, (z + 52) / 17) / (1 + 0.16 * fbm(np.cos(turn) * 2, np.sin(turn) * 2, 1.0, SEED + 9, 3))
I.h = np.where(pool < 1.12, np.minimum(I.h, LAVA + mix(-1.5, 0.7, step(0.70, 1.10, pool))), I.h)
I.shore = np.minimum(I.shore, pool)
I.places["crater"] = [1.0, LAVA, -52.0]

# --- Places
I.h = mix(I.h, landing[2] + fine * 0.15, step(31, 19, at(landing[0], landing[1]) + wob * 6))
I.pan("landing", *landing, 16, 26)
I.pan("gate", *gate, 9.5, 18)
I.pan("dungeon", *dungeon, 16.5, 21)
I.pan("camp", 30, 60, 6.0, 13, 24)
I.pan("wood", 84, 78, 7.0, 8, 24)
I.pan("organ", -92, 6, 9.0, 9, 24)
hill = step(46, 14, at(112, 14) + wob * 8)
steps = mix(I.h, 6.0 + hill * 9.0, step(0, 0.4, hill))
level = np.floor(steps / 1.3) * 1.3 + 1.3 * step(0.72, 1.0, steps / 1.3 % 1)
I.h = mix(I.h, level, step(0.05, 0.35, hill))
spring = I.lake("spring", 110, 14, 7.0, 13.4, 1.2, 0.2, 0.5)

down = I.over_the_edge(rx * 0.97, rz * 0.97, 2.3, np.arctan2(rz, rx))
line = np.vstack([way, down[1:]])
I.stream(line[line[:, 2] > 1.4], 7.0, 0.7)
I.roads({
    "dungeon": [(6, 120), (6, 108), (12, 94), (26, 76), (44, 54), (64, 30), (80, 2, 9.5), (88, -26, 17.0), (83, -54, 24.5), (68, -76, 29.5), (54, -90, 28.5), (40, -97, 25.5), (26, -97, 23.5), (7, -93, 23.5)],
    "gate": [(12, 94), (28, 94), (46, 98)],
    "wood": [(28, 94), (46, 86), (66, 80), (84, 78)],
    "organ": [(12, 94), (-6, 76), (-20, 54), (-37, 36), (-58, 24), (-76, 12), (-92, 6)],
    "spring": [(64, 30), (84, 26), (100, 24)],
    "camp": [(44, 54), (30, 60)],
}, 0.40, 1.9)
I.pond(110, 14, 13.4, step(1.35, 1.3, spring), step(1.14, 1.12, spring))
I.crust("lava", LAVA, (pool < 1.2) * 1.0)
widths = np.interp(np.arange(len(line)), [0, 12, 40, len(line)], [13.0, 9.0, 6.5, 6.5])
I.flow("lava", line, widths)

# --- What it is made of
slope = I.slope()
volcano = step(70, 30, out)
crag = np.maximum(step(0.95, 1.35, slope) * volcano, step(1.1, 1.5, slope))
near_lava = np.minimum(far - 3.0, (pool - 1.0) * 18)
veins = step(0.10, 0.02, np.abs(noise(x / 26 + wob * 0.5, z / 26, SEED + 30))) * step(-0.1, 0.25, noise(x / 60, z / 60, SEED + 31))
I.mud = np.clip(np.maximum(step(17, 1, near_lava + fine * 5), veins * 0.85 * step(6, 12, I.road) * step(24, 34, at(landing[0], landing[1]))), 0, 1)
I.moss = np.clip(np.maximum(I.mud * 1.6, step(0.1, 0.35, fbm(x, z, 28, SEED + 32, 3)) * 0.8 * volcano), 0, 1)
risers = step(0.30, 0.65, slope) * step(0, 0.1, hill)
sulphur = np.maximum(step(0.08, 0.35, hill) * (1 - risers * 0.92) * step(-0.45, -0.1, fbm(x, z, 12, SEED + 35, 3)), 0.8 * step(5, 1.5, np.abs(out - 3)) * step(0.0, 0.3, fbm(x, z, 14, SEED + 33, 3)))
I.gravel = np.maximum(I.road_dirt * 0.8, step(0.05, 0.4, fbm(x, z, 16, SEED + 34, 3)) * 0.35)
I.dirt = sulphur * (1 - I.road_dirt * 0.8)
I.moss = I.moss * (1 - np.maximum(sulphur, I.road_dirt))
I.rock = crag
I.bare = np.ones_like(h)
rock = I.paint(loose=(1 - crag) * 0.9)
I.mud = I.mud * (1 - I.road_dirt * 0.7)

free = lambda p, r: step(r, r - 1.5, at(I.places[p][0], I.places[p][2]))
hot = step(3.5, 1.5, near_lava)
I.begin_things([free("landing", 21), free("gate", 13), free("dungeon", 17.5), free("camp", 15), hot])
for i in range(13):  # black teeth on the brink
    a = -0.35 + i * 0.41
    if 1.25 < a % (2 * np.pi) < 2.65 or abs(a % (2 * np.pi) - 5.75) < 0.28:
        continue
    r = 1.03 + 0.03 * np.sin(i * 2.0)
    k = 1 + 0.10 * float(fbm(np.array([np.cos(a) * 2]), np.array([np.sin(a) * 2]), 1.0, SEED + 6, 3)[0])
    px, pz = 6 + np.cos(a) * 35 * r * k, -66 + np.sin(a) * 45 * r * k
    if I.at(I.edge, px, pz) < 0.97 and I.at(I.road, px, pz) > 6:
        I.put("ember_spine", px, pz, np.pi / 2 - a, 0.85 + 0.35 * np.sin(i * 1.7) ** 2, 1.6, 2)
for i in range(17):  # the organ
    a = 2.0 + i * 0.165
    r = 17 + 3.0 * np.sin(i * 2.1)
    px, pz = -92 + np.cos(a) * r * 1.15, 6 + np.sin(a) * r
    if I.at(I.edge, px, pz) < 0.97:
        I.put("ember_columns", px, pz, np.pi / 2 - a + np.pi, 0.9 + 0.35 * np.sin(i * 0.37) + 0.1 * np.sin(i * 2.3), 0.6, 2)
for px, pz, size in ((-22, 96, 0.8), (62, 112, 0.9), (-118, 52, 1.1), (134, -20, 1.0), (122, 62, 0.8), (-60, -40, 1.0), (-104, -62, 1.3), (-8, 34, 0.7)):
    if I.at(I.edge, px, pz) < 0.95 and I.at(near_lava, px, pz) > 6:
        I.put("ember_columns", px, pz, px * 0.7, size * 0.8, 0.8, 2)
for px, pz, s in ((30, -10, 1.2), (-44, -30, 1.4), (62, -30, 1.0), (-70, 40, 0.8), (54, 6, 0.8), (-12, 62, 0.7)):
    if I.at(near_lava, px, pz) > 5 and I.at(I.road, px, pz) > 5:
        I.put("ember_vent", px, pz, px, s, 0.3, 2)
I.things["ember_smoke"] = [[1.0, LAVA + 2.0, -52.0, 0.0, 1.0]]
woods = step(56, 22, at(84, 80) + wob * 12)
I.grow("ember_tree", 74, np.maximum(woods * 0.9, 0.05 * step(8, 14, near_lava)) * (1 - volcano * 0.8), 3.2, 0.7, (0.75, 1.5), 0.15)
I.grow("ember_crystal", 34, step(16, 5, near_lava) * 0.6 + crag * 0.5 + 0.02, 2.4, 1.0, (0.8, 1.6), 0.05)
I.grow("ember_basalt", 60, 0.12 + step(34, 18, at(-92, 6)) + volcano * 0.2, 2.4, 0.9, (0.8, 1.5), 0.15)
I.grow("ember_boulder", 80, 0.12 + volcano * 0.35, 2.2, 1.1, (0.7, 2.0), 0.2)
dust = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97) * (near_lava > 2.5)
I.sow("ember_grass", 4200, I.patch(15, 41, -0.05, 0.3) * dust * (0.25 + woods) * (1 - volcano * 0.7), (0.8, 1.6), I.rng, 0.6)
I.sow("ember_bloom", 900, (sulphur * 0.7 + woods * I.patch(10, 42, 0.1, 0.3) * 0.5) * dust * (spring > 1.1), (0.8, 1.5), I.rng, 0.5)
I.sow("ember_cinders", 4200, (0.10 + volcano * 0.3 + I.gravel) * dust, (0.8, 2.6), I.rng, 1.1)
I.cliffs(200, 0, np.maximum.reduce([hot, free("dungeon", 16), step(9, 7, far), step(4.5, 4.0, I.road)]), size=(0.9, 1.8), kind="ember_cliff", open_rim=0.70)
I.meta["look"] = {"grass": "ash", "moss": "crust", "dirt": "clay", "rock": "basalt", "grass_hue": [0.98, 0.90, 0.98], "rock_tint": [0.62, 0.54, 0.60], "earth_tint": [0.80, 0.63, 0.24],
                  "gravel_tint": [1.15, 1.0, 1.0], "gravel_moss": 1.0, "drift_share": 0.4, "heat": 1.0}
I.judge()
I.finish(26.0, 70.0, 15)
