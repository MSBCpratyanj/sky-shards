"""Jungle: the Verdant Maw. A round hole 114 m wide in the middle of a dense jungle. Three streams fall into it, a ledge winds
down along its wall over log bridges, and at its bottom lies a lake with the way down on its northern shore. A stepped temple
stands in the west, a stone face in the east, and the greatest tree of the isle leans over the hole in the north."""
import numpy as np

from kit import SOUTH, Design
from land import curve, erode, fbm, mix, near_line, ridged, settle, step, terraces

SEED = 717171
I = Design("jungle", 13, SEED)
I.set_rim(182.0, 0.12, SEED + 3)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far

LANDING = (0.0, 140.0, 7.0)
GATE = (42.0, 116.0, 6.6)
HOLE = (0.0, -58.0)
TOP, LEDGE, SHORE = 58.0, 47.0, 40.0  # how far the rim, the way down and the bottom reach from the middle of the hole
FLOOR, LAKE = -12.6, -14.0
TEMPLE = (-104.0, 6.0, 11.0)

# --- The ground ---

h = 7.0 + fbm(x, z, 78, SEED + 4, 4) * 6.0 + fbm(x, z, 26, SEED + 5, 3) * 1.8
h = h + step(34, 90, -z + wob * 14) * 2.5
hills = step(0.12, 0.45, fbm(x, z, 58, SEED + 7, 3)) * step(66, 90, at(*HOLE)) * step(1.0, 0.8, I.edge)
h = h + hills * (2.0 + ridged(x, z, 30, SEED + 8, 4) * 6.5)
h = terraces(h, 3.0, hills * 0.8, wob * 0.3)
h = erode(h, np.clip(hills * 0.5, 0, 1), 42000, 71)
deep = at(*HOLE)
turn = np.degrees(np.arctan2(z - HOLE[1], x - HOLE[0]))  # 90 = south, 180 = west, -90 = north
h = mix(h, 9.0 + fine * 0.4, step(TOP + 20, TOP + 5, deep + wob * 4))
I.h = settle(h, hills * 0.6, 16, 0.95)
I.level("landing", *LANDING, 17, 34)
I.level("gate", *GATE, 11, 22)
I.level("temple", *TEMPLE, 23, 38)
I.level("overlook", 74, -58, 10.0, 7, 15)
I.level("face", 122, 6, 8.0, 12, 22)
I.level("bank", -84, 62, 9.4, 9, 30)  # the way to the temple crosses the stream from here
del I.places["bank"]
I.level("clearing", 60, 74, 7.0, 13, 24)  # room for a house

# Where the water comes from, and where it falls.
springs = {"west": (-100, 50, 8, 9.6), "north": (-112, -92, 8, 10.2), "east": (92, -112, 9, 10.4)}
falls_at = {"west": 124.0, "north": 206.0, "east": -36.0}
wet_ = {}
for name, (sx, sz, wide, level) in springs.items():
    wet_[name] = I.lake(name, sx, sz, wide, level, 1.2, 0.22, 0.3)
    del I.places[name]


def spot(angle, r):
    a = np.radians(angle)
    return HOLE[0] + np.cos(a) * r, HOLE[1] + np.sin(a) * r


uppers = {}
for name, a in falls_at.items():
    sx, sz, wide, level = springs[name]
    mx, mz = spot(a, TOP + 16)
    bend = 7 if name != "north" else -7
    uppers[name] = curve([(sx, sz, level), ((sx * 2 + mx) / 3 + bend, (sz * 2 + mz) / 3 + bend, level - 0.3), ((sx + mx * 2) / 3 - bend, (sz + mz * 2) / 3 + bend * 0.5, level - 0.6), (mx, mz, 8.7), (*spot(a, TOP + 5), 8.3), (*spot(a, TOP - 1), 8.0)], 0.7)
    I.stream(uppers[name], 4.6, 0.5)

# The hole: its bottom, a ledge that winds down from the south-east over south and west to the north, and the walls.
START, END = 34.0, 262.0
along = np.mod(turn - START + 20, 360) - 20  # degrees on the way down; below 0 it is still on the rim
share = np.clip(along / (END - START), 0, 1)


def ledge_height(degree):
    """Slopes down, but level where a bridge crosses a fall."""
    s = np.clip((np.asarray(degree, float) - START) / (END - START), 0, 1)
    y = 9.0 + (FLOOR - 9.0) * s
    for a in (falls_at["west"], falls_at["north"]):
        t = (a - START) / (END - START)
        y = mix(y, 9.0 + (FLOOR - 9.0) * t, step(13, 8, np.abs(np.asarray(degree, float) - a)))
    return y


ledge = ledge_height(START + along)
on = (along > -20) & (along < END - START + 4)
r = deep + fine * 0.9 + wob * 1.6 * step(3.4, 6.0, np.abs(deep - LEDGE))
floor = np.where(deep < SHORE + 2, FLOOR + 0.0, FLOOR)
basin = step(SHORE - 1, SHORE - 9, np.hypot(x - HOLE[0], (z - HOLE[1] - 6)) + wob * 3)
floor = mix(floor + 0.2 + fine * 0.2, LAKE - 5.2 + fbm(x, z, 14, SEED + 9, 3) * 1.4, basin)
wall_in = mix(floor, ledge, step(SHORE + 0.5, LEDGE - 3.2, r))
with_ledge = np.where(r < LEDGE, wall_in, mix(ledge, I.h, step(LEDGE + 3.6, LEDGE + 6.8, r)))
plain = mix(floor, I.h, step(TOP - 9, TOP - 4, r))
inside_ = np.where(on, with_ledge, plain)
I.h = np.where(deep < TOP + 1, inside_, I.h)
I.level("dungeon", HOLE[0], HOLE[1] - 23, FLOOR, 16, 19)

down = [(*spot(a, LEDGE), float(ledge_height(a))) for a in np.arange(START + 14, END - 6, 9.0)]
way = {
    "gate": [(0, 138), (20, 128), (42, 116)],
    "dungeon": [(0, 138), (4, 112), (18, 84), (22, 56), (42, 30), (62, 4), (66, -16), (*spot(START - 4, LEDGE + 9), 9.0), *down, (-6, -98, FLOOR), (0, -84, FLOOR)],
    "temple": [(0, 138), (-24, 120), (-44, 96), (-62, 86), (-80, 82, 8.0), (-86, 66, 9.6), (-84, 40, 10.6), (-90, 34), (-104, 32, 11.0)],
    "overlook": [(42, 114), (74, 98), (104, 72), (116, 38), (118, 10), (108, -18), (90, -44), (74, -58)],
    "round": [(-104, 32, 11.0), (-130, 26), (-138, -10), (-134, -52), (-126, -78), (-116, -114), (-84, -138), (-40, -148), (4, -150), (48, -146), (92, -136), (116, -106), (108, -70), (92, -46)],
}
lines = I.roads(way, 0.40, 1.7, -10)
# Notches in the ledge, through which the water falls past the way; a log lies across each of them.
deck = []
falling = np.zeros_like(I.h)
for name, a in falls_at.items():
    px, pz = np.cos(np.radians(a)), np.sin(np.radians(a))
    forward = (x - HOLE[0]) * px + (z - HOLE[1]) * pz
    side = np.abs(-(x - HOLE[0]) * pz + (z - HOLE[1]) * px)
    if name != "east":
        y = float(ledge_height(a))
        near = (np.abs(deep - LEDGE) < 3.0) & (side < 8.5) & (forward > 0)
        I.h = np.where(near, mix(y - 0.05, I.h, step(6.8, 8.5, side)), I.h)
        bx, bz = spot(a, LEDGE)
        d = np.array([-pz, px])
        I.bridges.append([bx, y, bz, float(np.arctan2(d[0], d[1])), 1.0])
        deck.append((bx, bz))
    notch = (forward > 0) & (deep < TOP - 5.5) & (deep > SHORE - 12)
    I.h = np.where(notch, np.minimum(I.h, mix(LAKE - 1.0, 40.0, step(2.9, 4.6, side + fine * 0.8))), I.h)
    lip = (forward > 0) & (deep >= TOP - 5.5) & (deep < TOP + 5) & (side < 2.2)
    I.h = np.where(lip, np.minimum(I.h, 7.5), I.h)
    fx, fz = lambda q: spot(a, q)[0], lambda q: spot(a, q)[1]
    line = [tuple(p) for p in uppers[name][:-4:6]] + [(*spot(a, TOP - 0.5), 8.0), (*spot(a, TOP - 4.4), 7.9), (*spot(a, TOP - 6.2), 6.8), (*spot(a, TOP - 7.2), 2.6), (*spot(a, TOP - 7.7), -4.0), (*spot(a, TOP - 8.0), LAKE + 1.0), (*spot(a, TOP - 9.4), LAKE + 0.1), (*spot(a, SHORE), LAKE + 0.02), (*spot(a, SHORE - 8), LAKE)]
    I.river(curve(line, 0.7), 4.4 if name != "east" else 5.4)
    falling = np.maximum(falling, (forward > 0) & (side < 7.0) & (deep < TOP + 4) & (deep > SHORE - 4))
    wet = (forward > 0) & (side < 4.6) & (deep < TOP)
    I.wet_way = np.where(wet, np.minimum(I.wet_way, side), I.wet_way)
for name, (sx, sz, wide, level) in springs.items():
    I.pond(sx, sz, level, step(1.35, 1.3, wet_[name]), step(1.14, 1.12, wet_[name]))
lake = (deep < SHORE + 14) & (I.h < LAKE + 0.0)
I.pond(*HOLE, LAKE, lake.astype(float), (deep < SHORE + 14).astype(float))
I.tinted = {3: {"deep": [0.03, 0.22, 0.24], "middle": [0.10, 0.42, 0.38], "shore": [0.40, 0.66, 0.50]}}

# --- What it is made of ---

wall = step(TOP + 1, TOP - 2, deep) * step(SHORE - 1, SHORE + 2, deep)
place = at(*TEMPLE[:2])
I.mud = np.maximum(step(SHORE + 3, SHORE - 4, deep) * 0.5 * (I.h > LAKE), sum(step(1.3, 1.05, w) for w in wet_.values()) * 0.6)
I.wild_moss = 0.0  # the moss of the ground is violet
I.dirt = np.maximum(I.dirt, 0.75 * step(0.16, 0.42, fbm(x, z, 19, SEED + 16, 4)))
I.bare = np.maximum(I.keep, step(17, 14, at(HOLE[0], HOLE[1] - 23)))
rock = I.paint()

# --- What stands there ---

stand, rng = I.stand, I.rng
stand("jungle_temple", TEMPLE[0], TEMPLE[1] - 1, 0.0, 1.0, 0.0, TEMPLE[2] - 0.1, 24)
stand("jungle_face", 126, 0, -0.5, 1.15, 0.0, 7.8, 6)
stand("jungle_giant", 6, -134, 0.6, 2.0, 0.6, None, 13)  # the greatest of all, seen from everywhere
for px, pz, size in ((-30, 100, 1.0), (28, 98, 1.08), (-22, 62, 1.12), (46, 52, 1.0), (-52, 22, 1.15), (22, 22, 0.95), (76, 26, 1.05), (-64, -110, 1.2), (72, -112, 1.2), (-140, 44, 1.0), (100, 104, 0.95), (134, -48, 1.1), (-76, 112, 1.0), (-60, -4, 0.9), (142, 44, 0.95), (-24, 16, 1.0), (14, 60, 0.9), (-44, 62, 0.95), (-10, 34, 1.05), (60, 0, 0.9), (88, 62, 1.1), (-98, 82, 1.05), (-134, -28, 1.1), (-100, -60, 1.1), (-36, -122, 1.0), (40, -124, 1.05), (112, -84, 1.0), (-128, 84, 0.95), (66, 122, 0.95), (24, 118, 0.85), (-20, 122, 0.9), (124, 74, 1.05)):
    if float(I.at(I.road, px, pz)) < 6.5 * size + 1:  # its roots would lie across the way
        near_ = float(I.at(I.road, px, pz))
        gx, gz = (float(I.at(I.road, px + 1, pz)) - near_), (float(I.at(I.road, px, pz + 1)) - near_)
        push = (6.5 * size + 1.5 - near_) / max(np.hypot(gx, gz), 0.3)
        px, pz = px + gx * push, pz + gz * push
    stand("jungle_giant", px, pz, rng.uniform(0, 6.28), size, 0.3, None, 7.5 * size)
for name, share_ in (("dungeon", 0.10), ("temple", 0.55), ("overlook", 0.34), ("round", 0.62), ("round", 0.12)):
    l = lines[name]
    i = int(share_ * len(l))
    d = l[i + 3, :2] - l[i - 3, :2]
    stand("jungle_root", *l[i, :2], float(np.arctan2(d[0], d[1])), 1.0, 0.2, float(l[i, 2]) - 0.2, 5)
for k in range(46):  # lianas over the edge of the hole
    a = k * 360 / 46 + rng.uniform(-2, 2)
    px, pz = spot(a, TOP - 4.2)
    if float(I.at(I.wet_way, px, pz)) > 4.5 and float(I.at(I.road, px, pz)) > 4:
        q = np.radians(a)
        I.things.setdefault("jungle_liana", []).append([px, float(I.at(I.h, *spot(a, TOP - 2.6))) + 0.05, pz, float(np.arctan2(-np.cos(q), -np.sin(q))), rng.uniform(0.85, 1.35)])
for k in range(26):  # and over the edge of the way down
    a = START + 16 + k * (END - START - 40) / 26
    px, pz = spot(a, LEDGE - 3.3)
    if all(abs(a - b) > 8 for b in falls_at.values()):
        q = np.radians(a)
        I.things["jungle_liana"].append([px, float(ledge_height(a)) - 0.1, pz, float(np.arctan2(-np.cos(q), -np.sin(q))), rng.uniform(0.7, 1.0) * min(1.0, 0.35 + (float(ledge_height(a)) - FLOOR) / 14)])
for px, pz in ((-116, 40), (-92, 40), (-78, 22), (-132, 12), (-84, -18), (-122, -20), (-112, 46), (-96, 47), (108, 14), (134, 14), (116, -8), (-14, -92), (15, -90), (-19, -80), (19, -77)):
    stand("jungle_pillar", px, pz, rng.uniform(0, 6.28), rng.uniform(0.8, 1.2), 0.1, None, 3)

I.begin_things([step(19, 18, at(*LANDING[:2])), step(11, 10, at(*GATE[:2])), step(24, 23, place), step(13, 12, at(60, 74)), step(8, 7, at(74, -58)), (np.abs(z + 58) < 9) & (x > 50) & (x < 76), step(11, 10, at(122, 8)), step(19, 18, at(HOLE[0], HOLE[1] - 23)), (deep < TOP + 2) & (deep > SHORE - 2) & (I.h > FLOOR + 1.5), I.h < LAKE + 0.4])
bottom = (deep < TOP) * 1.0
jungle = np.clip(0.35 + I.patch(30, 20, -0.25, 0.2), 0, 1) * (1 - bottom)
I.grow("jungle_resin", 16, (1 - bottom) * step(4, 7, I.road), 5.0, 0.6, (0.9, 1.3), 0.1)
I.grow("jungle_tree", 290, jungle * step(3.2, 4.8, I.road), 3.7, 0.8, (0.75, 1.45), 0.1)
I.grow("jungle_fern", 190, jungle * step(3.2, 4.6, I.road) + bottom * 0.5, 2.6, 0.9, (0.7, 1.35), 0.1)
I.grow("jungle_rock", 70, 0.1 + rock + bottom, 2.6, 1.1, (0.6, 1.5), 0.2)
I.grow("jungle_leaves", 500, np.clip(jungle + 0.2, 0, 1) * step(2.7, 3.6, I.road) + bottom * 0.7, 1.5, 0.9, (0.65, 1.35), 0.03)
I.grow("bush", 34, jungle, 2.0, 0.6, (0.9, 1.4))
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
I.sow("jungle_grass", 5600, (0.3 + I.patch(18, 30)) * free, (0.8, 1.7), rng, 0.9)
I.sow("jungle_broad", 3800, (0.2 + I.patch(12, 31)) * free, (0.8, 2.0), rng, 1.0)
I.sow("jungle_fernlet", 3900, (0.2 + I.patch(14, 32) + wall) * free, (0.9, 2.2), rng, 1.2)
I.sow("jungle_painted", 1900, I.patch(10, 33, 0.05, 0.3) * free, (0.9, 1.8), rng, 0.8)
I.sow("jungle_torch", 1300, (I.patch(11, 34, 0.1, 0.3) + bottom * 0.2) * free, (0.9, 1.6), rng, 0.8)
I.sow("jungle_orchid", 1500, (I.patch(9, 35, 0.1, 0.3) + bottom * 0.3) * free, (0.9, 1.5), rng, 0.9)
I.sow("jungle_cap", 900, (I.patch(9, 36, 0.1, 0.3) + bottom * 0.4) * free, (0.8, 1.8), rng, 1.0)
I.sow("pebbles", 1600, (0.05 + rock + I.gravel) * (I.edge < 0.97), (0.8, 2.0), rng, 1.5)
I.cliffs(330, 6, np.maximum.reduce([step(26, 25, place), (deep < SHORE + 1) * 1.0, falling, (np.abs(z + 58) < 15) & (x > HOLE[0] + LEDGE + 2)]), kind="jungle_cliff", size=(0.8, 1.7))
I.meta["look"] = {"tall": 1.12, "grass_hue": [0.50, 1.06, 0.30], "rock_tint": [0.80, 0.84, 0.72], "earth_tint": [0.62, 0.52, 0.40]}
I.bridge = "jungle_log"
I.finish(24.0, 70.0, 16)
