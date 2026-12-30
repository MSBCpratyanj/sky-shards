"""Frostcrown: a glacier in the north that ends in a front of blue ice above a frozen lake. A waterfall is frozen to that front,
behind it a cave leads through the ice up to the back of the glacier. There the crown stands, a ring of leaning ice spires,
and in it lies the way down. A wood of firs in the west, a bridge of ice in the east."""
import numpy as np

from caves import Caves
from land import blur, curve, fbm, mix, near_line, noise, ridged, settle, step
from wilds import Isle

SEED = 50211
I = Isle("frost", 12, SEED, 162.0, 0.22)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
landing, gate, dungeon = (0.0, 124.0, 5.0), (42.0, 101.0, 5.2), (0.0, -112.0, 25.0)
LAKE = 2.0

# --- Snow: soft hills, wind has drawn long ridges into them
h = 5.0 + fbm(x, z, 80, SEED + 4, 4) * 5.0 + ridged(x * 0.45, z, 26, SEED + 5, 3) * 1.6
west = step(-40, -105, x + wob * 14) * step(-40, 0, z)
h = h + west * (6 + fbm(x, z, 40, SEED + 6, 3) * 5)
east = step(62, 118, x + wob * 10) * step(75, 40, z) * step(-30, 0, z)
h = h + east * 8.0
h = h * mix(1.0, 0.75, step(0.80, 1.0, I.edge))
h = settle(h, np.zeros_like(h), 40, 0.7)

# --- The glacier and its front, which comes forward in lobes
front = -34 - 14 * np.cos(x / 34.0) + 13 * fbm(x, z * 0, 40, SEED + 8, 3) - np.maximum(np.abs(x) - 75, 0) * 0.55 + fine * 1.5
back = front - z  # metres behind the front
ice_top = 21.0 + fbm(x, z, 60, SEED + 9, 3) * 4.0 + np.clip(back, 0, 70) * 0.06 + noise(x / 7, z / 40, SEED + 10) * 0.5
cliff = np.interp(back, [-6, 0, 1.6, 5.0, 6.8, 10.5, 12.2, 30, 200], [0, 0.03, 0.42, 0.47, 0.76, 0.80, 0.97, 1.0, 1.0])
ice_top = ice_top * mix(1.0, 0.72, step(0.86, 1.0, I.edge))
I.h = np.maximum(h * step(14, -4, back), 0) * (1 - step(0, 4, back)) + np.maximum(cliff * ice_top, h * step(4, -4, back)) * step(-6, 0, back) + h * 0
I.h = np.where(back < -4, h, np.maximum(I.h, mix(h, 0, step(-4, 2, back))))
crevasses = step(0.10, 0.0, np.abs(noise(x / 16 + z / 60, z / 34, SEED + 11))) * step(22, 34, back) * step(26, 34, at(dungeon[0], dungeon[1])) * step(0.90, 0.80, I.edge) * (x < -14)
I.h = I.h - crevasses * 5.5

# --- The lake
turn = np.arctan2(z - 32, x + 4)
lake = np.hypot((x + 4) / 48, (z - 32) / 40) / (1 + 0.16 * fbm(np.cos(turn) * 1.8, np.sin(turn) * 1.8, 1.0, SEED + 12, 3))
I.h = np.where(lake < 1.0, LAKE - 0.035, np.maximum(LAKE + 0.02 + (lake - 1) * 9.0, mix(LAKE + 0.4, I.h, step(1.0, 1.36, lake))))
I.shore = np.minimum(I.shore, lake)
I.places["lake"] = [-4.0, LAKE, 32.0]

I.h = mix(I.h, landing[2] + fine * 0.15, step(32, 19, at(landing[0], landing[1]) + wob * 6))
I.pan("landing", *landing, 16, 26)
I.pan("gate", *gate, 9.5, 18)
I.pan("dungeon", *dungeon, 21, 31)
I.pan("camp", 74, 82, 5.6, 14, 26)
I.pan("arch", 118, 20, 14.0, 9, 22)
I.pan("wood", -98, 34, 11.0, 8, 22)

C = Caves(I)
ways = {}
C.room(2, -72, 3.4, 15, 14, 13)
C.shaft(5, -76, 14.0, 4.5)
lip = float(I.at(front, 0.0, -40.0))
ways["blue_hall"] = C.tunnel([(0, lip + 7, 2.8, 5.5, 8), (0, lip, 3.0, 5.2, 7.6), (1, lip - 8, 3.3, 5.2, 7.6), (2, -66, 3.4, 5.5, 8)])
ways["blue_stairs"] = C.tunnel([(-6, -74, 3.4, 4.6, 6.5), (-17, -76, 3.6, 4.4, 6.2), (-28, -82, 8.0, 4.4, 6.2), (-34, -93, 13.0, 4.4, 6.2), (-33, -105, 18.0, 4.6, 6.5), (-26, -114, 22.4, 5, 7.5), (-17, -116, 25.0, 5.5, 9)])
I.places["blue_hall"] = [2.0, 3.4, -72.0]
C.roof(4.0)
I.h = mix(I.h, 2.7, step(9, 4, np.hypot(x, np.maximum(np.abs(z - (lip - 8) * 0.5) + (lip + 8) * 0.5, 0))) * step(4.0, -1.0, back))

I.roads({
    "dungeon": [(0, 122), (0, 110), (6, 96), (30, 72), (54, 44), (70, 18), (88, -10), (100, -36), (92, -62, 18.0), (70, -84, 23.5), (42, -100, 25.0), (18, -110, 25.0), (2, -112, 25.0)],
    "gate": [(6, 96), (22, 97), (42, 101)],
    "lake": [(6, 96), (0, 82), (-4, 66), (-4, 40), (-2, 14), (0, -8, 2.4), (0, (lip - 8) * 0.5, 2.6), (0, lip + 6, 2.8)],
    "wood": [(0, 82), (-30, 84), (-62, 72), (-86, 54), (-98, 34)],
    "arch": [(70, 18), (90, 22), (118, 20)],
    "camp": [(42, 101), (56, 93), (74, 82)],
}, 0.38, 1.9)
I.h = np.where(lake < 1.0, LAKE - 0.035, I.h)
C.carve()
frozen = (lake < 1.0) & (C.open < 0.5)
I.crust("ice", LAKE, frozen.astype(float), np.clip((1.0 - lake) * 5.5, 0.02, 2.6))

# --- What it is made of
slope = I.slope()
sheer = step(0.95, 1.25, slope) * step(-8, -2, back)
I.rock = np.maximum.reduce([sheer, frozen * 1.0, step(0.8, 1.2, slope) * step(0.93, 0.99, I.edge)])
I.dirt = I.dirt * 0.75 * (lake > 1.02)
blown = step(0.12, 0.4, fbm(x * 0.6, z, 30, SEED + 30, 3)) * step(16, 30, back) * (1 - step(24, 18, at(0, -112)))
I.moss = np.clip(blown * 0.9 + step(1.10, 1.0, lake) * 0.7, 0, 1) * (1 - I.rock)
I.gravel = step(6, 1, np.abs(back + 2)) * step(0.0, 0.5, fbm(x, z, 9, SEED + 31, 3)) * 0.5 * (lake > 1.04)
I.bare = np.ones_like(h)
rock = I.paint(loose=1 - sheer)

free = lambda p, r: step(r, r - 1.5, at(I.places[p][0], I.places[p][2]))
I.begin_things([C.open, free("landing", 21), free("gate", 13), free("dungeon", 22), free("camp", 16), free("arch", 8), (lake < 1.03) * 1.0])
for i in range(11):  # the crown
    a = np.pi / 2 + 0.42 + i * (2 * np.pi - 0.84) / 10
    r = 26.5 + 1.5 * np.sin(i * 2.4)
    px, pz = dungeon[0] + np.cos(a) * r, dungeon[1] + np.sin(a) * r * 0.92
    if I.at(I.edge, px, pz) < 0.985 and not (abs(px + 24) < 8 and abs(pz + 115) < 8):
        I.put("frost_crown", px, pz, np.pi / 2 - a + np.pi, 1.35 + 0.25 * np.cos(i * 1.9) + 0.30 * (i in (4, 5, 6)), 2.0, 2)
I.things.setdefault("frost_fall", []).append([0.0, 2.6, lip + 1.5, 0.0, 1.0])
I.put("frost_arch", 118, 20, 0.35, 1.0, 1.0, 6)
for px, pz, size in ((-66, 22, 0.8), (52, -12, 1.0), (-58, -14, 1.15), (30, 74, 0.6), (-116, -58, 1.3), (128, -34, 1.1), (-44, 100, 0.7), (104, 60, 0.75), (-134, 8, 0.95), (-70, -100, 1.2), (62, -124, 1.25)):
    if I.at(I.edge, px, pz) < 0.95:
        I.put("frost_spire", px, pz, px * 0.7, size, 0.8, 2)
woods = step(12, 50, 128 - np.abs(x + 100)) * step(-24, 6, z) * step(-48, -72, x + wob * 12)
I.grow("frost_pine", 150, np.maximum(woods * I.patch(24, 40, -0.35, 0.0), 0.10 * I.patch(20, 41) * step(6, -8, back)) * (back < -7), 2.5, 0.75, (0.75, 1.6), 0.15)
I.grow("frost_pine", 14, step(14, 24, back) * I.patch(24, 45, 0.0, 0.3) * (1 - sheer), 3.4, 0.5, (0.55, 0.9), 0.15)
I.grow("frost_bush", 44, (0.2 + woods) * (back < -6) * I.patch(18, 42, -0.2, 0.2), 1.8, 0.6, (0.8, 1.4), 0.05)
I.grow("frost_crystal", 26, step(18, 6, np.abs(back)) * 0.5 + (back > 14) * 0.25, 2.4, 1.0, (0.9, 1.6), 0.05)
I.grow("frost_boulder", 64, 0.12 + step(12, 2, np.abs(back + 4)) + west * 0.2, 2.4, 1.1, (0.7, 1.9), 0.2)
snow = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97) * (lake > 1.04) * (C.open < 0.5)
I.sow("frost_flower", 2600, I.patch(13, 46, 0.05, 0.35) * snow * (0.35 + woods + (lake < 1.35) * 0.8) * (back < 0), (0.8, 1.7), I.rng, 0.5)
I.sow("frost_tuft", 2600, I.patch(16, 47, 0.0, 0.3) * snow * (back < -6), (0.8, 1.6), I.rng, 0.6)
I.sow("frost_shards", 1500, snow * (step(9, 1, np.abs(back)) + (back > 14) * 0.12 + (lake < 1.12) * 0.5), (0.7, 2.2), I.rng, 0.9)
I.cliffs(200, 0, np.maximum.reduce([C.open, step(17, 15, np.abs(x)) * (z > lip - 20) * (z < 0), free("dungeon", 21), 1 - step(-4, 0, back)]) , size=(0.9, 1.8), kind="frost_cliff", open_rim=0.62)

# --- In the blue hall
floor, high = C.floor(x, z)
rows = C.plan(x, z)
wall = np.min([r[0] for r in rows if r[2] is not None], 0)
ring = (~np.isnan(floor)) * step(0.56, 0.70, wall) * step(0.80, 0.77, wall) * (I.road > 4)
w = ring * (0.25 + step(24, 12, at(2, -72)))
taken = []
for index in I.rng.choice(w.size, 400, p=(w / w.sum()).ravel()):
    px, pz = x.flat[index], z.flat[index]
    if all(np.hypot(px - a, pz - b) > 3.2 for a, b in taken):
        taken.append((px, pz))
        s = I.rng.uniform(0.9, 1.7)
        I.things.setdefault("frost_crystal" if len(taken) % 3 else "frost_ice", []).append([px, floor.flat[index] - 0.06, pz, I.rng.uniform(0, 6.28), s])
    if len(taken) >= 22:
        break
I.meta["caves"] = ways
I.meta["step"] = "grass"  # soft underfoot
I.meta["look"] = {"grass": "snow", "moss": "ice", "dirt": "snow", "rock": "ice", "grass_hue": [0.66, 0.74, 0.88], "rock_tint": [0.50, 0.86, 1.16], "earth_tint": [0.40, 0.47, 0.60],
                  "gravel_tint": [0.95, 1.25, 1.45], "drift_share": 0.30}
I.judge()
I.finish(26.0, 66.0, 15)
