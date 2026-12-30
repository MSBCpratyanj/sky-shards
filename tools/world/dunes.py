"""The Long Dunes: sand with sharp crests around a fallen ring of the builders. In the north-west red table mountains with a slot
canyon between them, in the east an oasis in a hollow, the ribs of a hall in the north-east, and one great dune in the west
that can be climbed. The way down lies in the north between two table mountains."""
import numpy as np

from land import blur, curve, fbm, mix, near_line, noise, settle, step
from wilds import Isle, dunes, signed

SEED = 40107
I = Isle("dunes", 12, SEED, 161.0, 0.24)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
landing, gate, dungeon = (0.0, 124.0, 3.4), (-40.0, 103.0, 4.2), (8.0, -120.0, 8.0)

# --- Sand
h = 2.2 + fbm(x, z, 90, SEED + 4, 3) * 2.0 + dunes(x, z, 0.35, 56, lambda n: 3.4 + 8.6 * step(-0.6, 0.4, n), SEED + 5)
great = curve([(-46, 88, 2), (-60, 86, 9), (-76, 80, 15), (-100, 62, 22), (-118, 36, 25), (-124, 8, 22), (-122, -14, 14), (-114, -30, 3)], 1.0)
side, index = signed(x, z, great)
top = great[index, 2] + noise(index / 14.0, index * 0 + 0.5, SEED + 6) * 0.8
high = np.where(side < 0, top + side * 0.62, top - side * 0.37 + np.maximum(side - 20, 0) * 0.12)
bump = blur(high, 2.5)  # the crest stays sharp, only what lies away from it gets even
high = mix(high, bump, step(1.5, 7.0, np.abs(side)))
h = np.maximum(h, high)
hollow = step(62, 26, at(98, 26) + wob * 10)
h = mix(h, 2.4 + fine * 0.3, hollow)
h = h * mix(1.0, 0.45, step(0.80, 1.0, I.edge))
h = settle(h, np.zeros_like(h), 60, 0.66)

# --- Table mountains: how far inside one is decides how high it is
inward = np.full_like(h, -99.0)
crown = np.zeros_like(h)
for px, pz, r, high in ((-104, -56, 40, 28.0), (-60, -108, 41, 35.0), (63, -116, 33, 27.0), (116, -84, 13, 19.0), (-30, -58, 10, 15.0), (134, -48, 9, 13.0)):
    s = r * (1 + 0.20 * fbm(np.arctan2(z - pz, x - px) * 1.6 + px, x * 0 + pz, 1.0, SEED + 20, 3)) - at(px, pz) + fine * 2.2 + wob * 4
    crown = np.where(s > inward, high, crown)
    inward = np.maximum(inward, s)
tiers = crown / 35.0
mesa = np.interp(inward, [-9, 0, 2.2, 6.5, 8.4, 12.5, 14.2, 40], [0, 5.0, 15.5, 17.2, 25.0, 26.2, 33.5, 35.5]) * tiers
mesa = mesa + fine * 0.6 * step(0, 2, inward)
rocky = step(-1.5, 0.5, inward)
canyon = curve([(-50, -26, 3.6), (-62, -40, 4.0), (-76, -52, 4.6), (-70, -68, 5.2), (-60, -80, 6.0), (-72, -94, 6.6), (-60, -108, 7.0), (-42, -106, 7.4), (-26, -112, 7.8), (-10, -116, 8.0)], 1.0)
far, index = near_line(x, z, canyon)
wide = 3.6 + 1.5 * fbm(index / 9.0, index * 0.0 + 3.5, 1.0, SEED + 22, 2) + fine * 0.8 + noise(np.floor(I.h * 0 + mesa / 3.0) * 3.1, index / 8.0, SEED + 23) * 0.8
hall = at(-64, -86) + fine * 2 + wob * 3
bed = canyon[index, 2] + fine * 0.25
floor = np.minimum(np.maximum(far - wide, 0), np.maximum(hall - 9.0, 0) * 1.0)
cut = bed + np.where(floor < 1.5, floor * 0.7, 1.05 + (floor - 1.5) * 7.5)
raised = h + np.maximum(mesa - np.maximum(h - 4, 0) * 0.5, 0)
raised = np.where(rocky > 0, np.maximum(h, mesa + 2.0), raised)
slot = (far < 24) | (hall < 24)
I.h = np.where(slot & (inward > -12), np.minimum(raised, np.maximum(cut, 0)), raised)

I.pan("dungeon", *dungeon, 17, 25)
I.h = mix(I.h, landing[2] + fine * 0.12, step(30, 19, at(landing[0], landing[1]) + wob * 6))
I.pan("landing", *landing, 16, 26)
I.pan("gate", *gate, 9.5, 17)
I.pan("ring", 8, 16, 3.6, 16, 30)
I.pan("ribs", 97, -45, 5.0, 12, 27)
I.pan("camp", 46, 78, 3.0, 13, 24)
I.places["canyon"] = [-64.0, float(I.at(I.h, -64, -86)), -86.0]
I.places["crest"] = [-118.0, 25.0, 36.0]
lake = I.lake("oasis", 100, 26, 16, 0.9, 2.3, 0.26, 0.16)

I.roads({
    "dungeon": [(0, 122), (0, 110), (3, 98), (10, 74), (12, 46), (8, 16), (4, -14), (14, -44), (12, -76), (8, -100), (8, -118)],
    "gate": [(0, 110), (-8, 104), (-22, 102), (-40, 103)],
    "oasis": [(12, 46), (34, 48), (58, 44), (76, 36), (82, 24)],
    "ribs": [(8, 16), (32, 6), (54, -14), (72, -26), (86, -38), (97, -45)],
    "crest": [(-40, 103), (-54, 95, 6), (-70, 84, 11), (-86, 74, 17), (-102, 61, 22), (-114, 46, 24.5), (-119, 32, 25)],
    "canyon": [(4, -14), (-20, -18), (-40, -20), *[(p[0], p[1], p[2]) for p in canyon[::6]], (-4, -117, 8.0), (8, -118, 8.0)],
    "camp": [(3, 98), (24, 88), (46, 78)],
}, 0.40, 1.8)
I.pond(100, 26, 0.9, step(1.35, 1.3, lake), step(1.14, 1.12, lake))

# --- What it is made of
rocky = np.maximum(rocky, step(9, 4, far) * step(-6, 0, inward))
flat = step(0.24, 0.10, I.slope())
low = step(5.0, 3.0, I.h) * flat * (1 - rocky)
clay = low * step(0.02, 0.22, fbm(x, z, 38, SEED + 30, 3))
clay = np.maximum(clay, step(27, 15, at(landing[0], landing[1]) + wob * 9) * 0.9)
clay = np.maximum(clay, step(1.75, 1.25, lake + fine * 0.2) * 0.9)
green = step(2.3, 1.45, lake + fine * 0.35) * step(1.02, 1.12, lake)
I.moss = np.clip(clay, 0, 1) * (1 - I.road_dirt) * (1 - green)
I.dirt = I.dirt * 0.85
I.bare = np.maximum(1 - green * 0.72, I.keep)
I.rock = rocky * step(0.42, 0.62, I.slope())
I.gravel = np.maximum(rocky * 0.35 * step(-0.2, 0.3, fbm(x, z, 14, SEED + 31, 3)), step(8, 5, far) * step(-6, 0, inward) * 0.30)
rock = I.paint(loose=np.maximum(1 - rocky, step(9, 7, far)))

free = lambda p, r: step(r, r - 1.5, at(I.places[p][0], I.places[p][2]))
I.begin_things([free("landing", 21), free("gate", 13), free("dungeon", 19), free("ring", 17), free("ribs", 12), free("camp", 15)])
I.put("dunes_ring", 8, 16, 0.10, 1.5, 0.6, 16)
for i in range(7):  # the ribs of a hall, half of them broken, in a row that bends
    a = -0.75 + i * 0.05
    px, pz = 68 + i * 8.2 * np.cos(a), -34 + i * 8.2 * np.sin(a)
    I.put("dunes_rib", px, pz, -a + np.pi / 2 + 0.03 * (i % 3), 1.0 + 0.10 * np.sin(i * 1.3), 0.6, 4)
for px, pz, turn, size in ((-12, 60, 0.6, 1.0), (32, 86, 2.2, 0.8), (-34, 12, 4.0, 1.1), (52, 18, 1.2, 0.9)):
    I.put("dunes_ruin", px, pz, turn, size, 0.5, 3)
for px, pz, size in ((-6, -84, 1.25), (24, -92, 1.1), (30, -140, 1.35), (-14, -146, 1.5), (128, 62, 1.1), (120, 76, 0.85), (-146, 58, 0.9), (52, -66, 1.0), (-92, -8, 0.9), (142, 18, 0.95)):
    if I.at(I.edge, px, pz) < 0.93:
        I.put("dunes_spire", px, pz, px * 0.7, size, 1.0, 2)
damp = step(2.0, 1.25, lake)
I.grow("dunes_palm", 34, damp * step(1.08, 1.2, lake) + 0.0, 2.6, 0.6, (0.85, 1.35), 0.15)
I.grow("dunes_palm", 7, step(0.3, 0.5, low * 0.6) * step(70, 40, at(98, 26)), 4.0, 0.4, (0.7, 1.05), 0.15)
I.grow("dunes_cactus", 46, (low + 0.15 * flat) * I.patch(40, 40, -0.2, 0.2) * (1 - damp), 3.0, 0.5, (0.8, 1.5), 0.1)
I.grow("dunes_bush", 60, (0.25 + low) * (1 - rocky) * I.patch(26, 41, -0.25, 0.2), 1.8, 0.55, (0.8, 1.4), 0.05)
I.grow("dunes_crystal", 12, step(13, 6, hall), 1.6, 1.0, (1.0, 1.7), 0.05)
I.grow("dunes_crystal", 26, rocky * 0.35 + step(-10, -2, inward) * 0.6, 2.4, 1.0, (0.8, 1.4), 0.05)
I.grow("dunes_boulder", 70, step(-14, -1, inward) * step(8, 0, inward) + rocky * 0.1 + 0.03, 2.2, 1.0, (0.7, 1.9), 0.15)
sand = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
line = np.array(I.meta["ways"]["dungeon"])
for i in range(3, len(line) - 1):  # what is left of a paved road
    if np.sin(i * 2.3) + np.sin(i * 0.61 + 1.0) > -0.35 and np.hypot(line[i, 0] - 8, line[i, 1] - 16) > 3 and all(np.hypot(line[i, 0] - p[0], line[i, 1] - p[1]) > 19 for p in (landing, dungeon)):
        d = line[min(i + 1, len(line) - 1)] - line[i - 1]
        I.things.setdefault("dunes_paving", []).append([line[i, 0], float(I.at(I.h, line[i, 0], line[i, 1])) - 0.05, line[i, 1], float(np.arctan2(d[0], d[1])), 1.0])
for turn, wide in ((2.62, 7.0), (0.42, 6.0), (-0.28, 5.0), (1.98, 5.0)):
    I.spill("sand", turn, wide)
I.sow("dunes_tuft", 4200, (I.patch(20, 42, -0.1, 0.35) * 0.35 * (1 - rocky) + damp * 0.5 + clay * 0.12) * sand, (0.8, 1.7), I.rng, 0.6)
I.sow("dunes_bloom", 1500, (damp * 0.8 + low * I.patch(12, 43, 0.1, 0.35) * 0.5) * sand, (0.8, 1.5), I.rng, 0.5)
I.sow("reed", 420, step(1.16, 1.05, lake) * step(0.93, 1.0, lake) * I.patch(9, 44, -0.2, 0.1), (0.9, 1.5), I.rng, 0.9)
I.sow("dunes_pebbles", 3400, (0.03 + rocky * 0.5 + I.gravel + clay * 0.2) * (I.edge < 0.97), (0.8, 2.6), I.rng, 1.2)
keep_free = np.maximum.reduce([step(6.0, 5.0, far) * (inward > -8), free("dungeon", 19), 1 - step(-3, -1, inward)])
I.cliffs(300, 0, keep_free * (I.edge < 0.93), size=(0.9, 1.7), kind="dunes_cliff", open_rim=0.75)
I.meta["look"] = {"grass": "sand", "moss": "clay", "dirt": "clay", "rock": "strata", "grass_hue": [1.30, 0.83, 0.45], "blade_hue": [0.95, 1.12, 0.42], "rock_tint": [1.22, 0.86, 0.70], "earth_tint": [0.90, 0.68, 0.49],
                  "gravel_tint": [1.7, 1.18, 0.85], "gravel_moss": 1.0, "drift_share": 0.35}
I.judge()
I.finish(22.0, 62.0, 15)
