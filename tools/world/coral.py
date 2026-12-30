"""The Risen Reef: a coral reef that rose into the sky and took its lagoons along. From the beach in the south a bar of sand
leads between two lagoons, deep enough to dive in, to the old reef in the north, where pipes and arches of coral stand
around the way down. In the east three worn arches stand over the edge, in the west lie the shells of giants."""
import numpy as np

from kit import SOUTH, Design
from land import curve, erode, fbm, mix, ridged, settle, step, terraces

SEED = 727272
I = Design("coral", 12, SEED)
I.set_rim(160.0, 0.17, SEED + 3)
x, z, wob, fine, at = I.x, I.z, I.wob, I.fine, I.far
landing, gate, dungeon = (2.0, 122.0, 2.4), (-38.0, 99.0, 3.2), (0.0, -100.0, 12.0)
west, east, upper = (-72.0, 24.0), (74.0, -4.0), (52.0, -80.0)
shells, arches = (-94.0, -54.0), (104.0, 58.0)

h = 2.6 + fbm(x, z, 60, SEED + 4, 5) * 4.5
north = step(-38, -84, z + wob * 16 + np.abs(x) * 0.10)
h = h + north * 9.0 + north * ridged(x, z, 40, SEED + 5, 4) * 7
crown = step(20, 34, at(dungeon[0], dungeon[1] + 6) + wob * 4) * step(62, 44, at(dungeon[0], dungeon[1] + 6) + wob * 6) * step(-84, -100, z - np.abs(x) * 0.25)
h = h + crown * 9
reef = step(0.86, 0.95, I.edge + wob * 0.03) * step(-0.25, 0.1, fbm(x, z, 34, SEED + 7, 3)) * step(30, 46, at(*landing[:2]))
h = h + reef * 3.6  # the outer reef, with gaps
beach = step(40, 20, np.hypot((x - 2) * 0.7, z - 120) + wob * 6)
h = mix(h, 2.2 + fine * 0.25, beach)
h = terraces(h, 3.4, np.clip(north * 0.9 + reef * 0.6, 0, 0.92) * (1 - beach), wob * 0.35 + fine * 0.14)
h = erode(h, np.maximum(beach, 0.3), 26000, 5)
I.h = settle(h, np.maximum(beach, north * 0.9), 22, 0.9)
bar = step(15, 7, np.abs(x - 1 + wob * 4)) * step(-40, -20, z) * step(80, 60, z)
I.level("dungeon", *dungeon[:2], dungeon[2], 20, 30)
I.level("landing", *landing[:2], landing[2], 19, 34)
I.level("gate", *gate[:2], gate[2], 11, 20)
I.level("shells", *shells, 5.0, 15, 26)
I.level("arches", *arches, 4.2, 13, 24)

lag_w = I.lake("lagoon", *west, 42, 0.0, 7.6, 0.24, 0.16, 11)
lag_e = I.lake("blue_hole", *east, 34, 0.0, 8.4, 0.22, 0.18, 17)
pool = I.lake("high_pool", *upper, 11, 9.0, 1.6, 0.3, 0.4, 23)
I.h = np.maximum(I.h, mix(-20.0, 1.2 + fine * 0.3, bar))  # the bar of sand between the lagoons
brook = curve([(48, -74, 9.0), (46, -66, 8.8), (47, -58, 5.6), (52, -49, 5.2), (56, -42, 2.6), (60, -34, 1.6), (64, -26, 0.03)], 0.7)
out_w = I.over_the_edge(-104, 34, 0.0, 2.80)
out_e = I.over_the_edge(98, -8, 0.0, -0.10)
out_n = I.over_the_edge(60, -84, 9.0, -0.98)
I.stream(brook, 4.4)
for line, w, low in ((out_w, 6.5, -1.3), (out_e, 5.5, -1.3), (out_n, 3.6, 7.7)):
    I.stream(line[line[:, 2] > low], w)
I.roads({
    "gate": [(2, 118), (-10, 108), (-24, 102), (-38, 99)],
    "dungeon": [(2, 118), (6, 96), (2, 70), (-3, 44), (1, 16), (3, -12), (-2, -36), (4, -56), (0, -74), (0, -90)],
    "arches": [(3, 78), (14, 73), (32, 71), (54, 70), (80, 66), (102, 59)],
    "shells": [(-2, -36), (-24, -44), (-48, -46), (-70, -54), (-92, -54)],
    "high_pool": [(4, -56), (18, -60), (30, -72), (38, -82)],
    "west": [(-38, 99), (-66, 86), (-92, 76), (-104, 66)],
}, 0.38, 1.8, -20)
I.pond(*west, 0.0, step(1.35, 1.3, lag_w), step(1.14, 1.12, lag_w))
I.pond(*east, 0.0, step(1.35, 1.3, lag_e), step(1.14, 1.12, lag_e))
I.pond(*upper, 9.0, step(1.35, 1.3, pool), step(1.14, 1.12, pool))
for line, w in ((brook, 3.8), (out_w, 6.0), (out_e, 5.0), (out_n, 3.4)):
    I.river(line, w)

shore = I.shore
place, field = at(*dungeon[:2]), at(*landing[:2])
meadow = np.clip(np.maximum(step(0.0, 0.2, fbm(x, z, 34, SEED + 16, 3)), step(0.18, 0.4, fbm(x, z, 34, SEED + 61, 4))) * step(1.30, 1.6, shore) * (1 - beach) * step(2.4, 3.6, I.h), 0, 1)
I.gravel = np.clip(step(1.12, 0.9, shore) * step(-1.2, -3.0, I.h) * 0.6, 0, 1)
I.moss = meadow
I.rock = np.clip(north * 0.35 * step(0.1, 0.35, fbm(x, z, 18, SEED + 18, 3)) + reef * 0.5 + (place < 17) * 0.25, 0, 0.9)
I.bare = np.maximum(1 - meadow, I.keep)
rock = I.paint()
I.begin_things([place < 17.0, field < 18.5, at(*gate[:2]) < 9.5, at(*shells) < 9, at(*arches) < 9])
free_shore = step(1.12, 1.2, shore)


def stand(kind, px, pz, size, turn=0.0, sink=0.3, gap=4.0):
    """One thing at a place of its own."""
    I.things.setdefault(kind, []).append([px, float(I.at(I.h, px, pz)) - sink, pz, turn, size])
    I.taken = np.vstack([I.taken, [px, pz, gap * size]])


def below(kind, count, lagoon, size, sink, least=2.6, gap=3.0, most=9.0):
    """Things on the floor of a lagoon."""
    wet = np.nonzero(((lagoon < 1.0) & (I.h < -least) & (I.h > -most)).ravel())[0]
    left = count
    for index in I.rng.permutation(wet):
        px, pz = x.flat[index], z.flat[index]
        if left == 0:
            break
        if (np.hypot(I.taken[:, 0] - px, I.taken[:, 1] - pz) < I.taken[:, 2] + gap).any():
            continue
        stand(kind, px, pz, I.rng.uniform(*size), I.rng.uniform(0, 6.28), sink, gap)
        left -= 1


# Arches: one over the road to the old reef, three at the eastern edge, one at the western lagoon.
stand("coral_arch", 2, -66, 1.1, 0.05, 0.4, 9)
stand("coral_arch", 5, 90, 1.75, -0.12, 0.6, 9)
for px, pz, s, t in ((118, 48, 1.15, 1.2), (112, 72, 0.95, 0.55), (88, 78, 0.85, -0.1)):
    stand("coral_arch", px, pz, s, t, 0.5, 9)
stand("coral_arch", -40, 0, 0.9, 0.9, 0.4, 9)
# Stacks: in the lagoons, and beside the beach as a gate to the isle.
for px, pz, s, t in ((-82, 34, 1.15, 0.3), (-60, 12, 0.8, 2.0), (86, 8, 1.0, 1.0), (-34, 72, 1.25, 4.0), (34, 108, 1.1, 5.0), (44, 112, 0.7, 2.0), (-122, 6, 1.1, 1.0), (30, -34, 0.8, 0.4)):
    stand("coral_stack", px, pz, s, t, 0.6, 6)
# Pipes, fans and brains around the way down, open to the south.
for i in range(12):
    a = SOUTH + 0.42 + (2 * np.pi - 0.84) * i / 11
    r = 22.0 + (i % 3) * 1.8
    kind = ["coral_tube", "coral_fan", "coral_tube", "coral_branch"][i % 4]
    stand(kind, np.cos(a) * r, dungeon[1] + np.sin(a) * r, [1.45, 1.35, 1.15, 1.3][i % 4], float(np.pi / 2 - a), 0.3, 3.0)
# The shells of giants.
stand("coral_conch", -102, -64, 1.25, 0.6, 0.5, 7)
stand("coral_conch", -108, -46, 0.8, 3.4, 0.4, 6)
stand("coral_conch", 26, 126, 0.62, 2.2, 0.35, 5)
for px, pz, s, t in ((-90, -68, 1.5, 0.2), (-82, -44, 1.15, 5.2), (-100, -42, 1.0, 2.4)):
    stand("coral_clam", px, pz, s, t, 0.15, 2.5)

for lagoon in (lag_w, lag_e):
    below("coral_clam", 3, lagoon, (1.1, 1.6), 0.1, 5.0, 4.0)
    below("coral_branch", 9, lagoon, (0.7, 1.15), 0.2, 4.6)
    below("coral_brain", 9, lagoon, (0.7, 1.3), 0.3, 3.0)
    below("coral_fan", 7, lagoon, (0.6, 0.95), 0.2, 4.8, 2.0)
    below("coral_table", 4, lagoon, (0.6, 1.0), 0.2, 4.4)
    below("coral_tube", 4, lagoon, (0.5, 0.75), 0.2, 6.0)
gardens = I.patch(30, 20, -0.05, 0.25)
land = free_shore * (1 - beach * 0.7)
# Gardens: a great coral with others at its foot.
for i, (px, pz) in enumerate(((-22, 82), (26, 74), (20, 34), (-22, 38), (22, -14), (-26, -14), (-16, -52), (34, -48), (-52, -62), (76, 40), (118, 26), (-64, 78), (-112, 48), (-124, -22), (92, -52), (-58, -92), (72, 96), (-14, 106))):
    if I.at(I.road, px, pz) < 6 or I.at(I.h, px, pz) < 0.8:
        continue
    stand(["coral_tube", "coral_branch", "coral_fan", "coral_table"][i % 4], px, pz, [1.6, 2.1, 1.75, 1.6][i % 4], i * 1.3, 0.4, 2.6)
    for k in range(6):
        a, r = k * 1.05 + i, I.rng.uniform(4.6, 9.0)
        qx, qz = px + np.cos(a) * r, pz + np.sin(a) * r
        if I.at(I.road, qx, qz) > 3.6 and I.at(I.h, qx, qz) > 0.6 and I.at(I.keep, qx, qz) < 0.5:
            stand(["coral_brain", "coral_fan", "coral_branch", "coral_tube", "coral_brain", "coral_table"][(k + i) % 6], qx, qz, I.rng.uniform(0.55, 1.05), a * 2, 0.25, 2.2)
I.grow("coral_branch", 62, land * (0.10 + gardens), 3.6, 0.7, (0.6, 1.35), 0.15)
I.grow("coral_fan", 44, land * (0.08 + gardens), 3.0, 0.8, (0.6, 1.25), 0.15)
I.grow("coral_tube", 30, land * (0.03 + gardens * north + gardens * 0.3), 3.8, 0.7, (0.55, 1.15), 0.15)
I.grow("coral_table", 26, land * (0.05 + gardens), 5.0, 0.4, (0.6, 1.1), 0.15)
I.grow("coral_brain", 64, land * 0.4 + beach * 0.22, 3.2, 0.8, (0.35, 1.2), 0.25)
I.grow("coral_kelp", 120, land * (meadow * 0.9 + 0.12 * (1 - gardens)), 2.4, 0.6, (0.7, 1.25), 0.1)
I.grow("coral_clam", 8, land * step(1.5, 1.2, shore), 6.0, 0.4, (0.7, 1.0), 0.1)
I.grow("coral_stone", 70, 0.14 + rock * 0.6, 1.8, 1.0, (0.7, 1.5), 0.15)
I.grow("crystal", 14, rock + 0.03, 1.8, 1.3, (0.9, 1.3))
I.grow("bush", 34, meadow, 1.5, 0.5, (0.9, 1.3))
free = np.clip(1 - I.road_dirt, 0, 1) * (I.edge < 0.97)
near = np.clip(gardens + step(1.6, 1.2, shore) * 0.6, 0, 1)
I.sow("coral_anemone", 2600, (I.patch(8, 35) * near + 0.02) * free, (0.9, 2.4), I.rng, 0.9)
I.sow("coral_anemone_blue", 2200, (I.patch(8, 36) * near + 0.02) * free, (0.9, 2.4), I.rng, 0.9)
I.sow("coral_finger", 3400, (I.patch(9, 37) * near + rock * 0.2 + 0.03) * free, (0.9, 2.6), I.rng, 1.1)
I.sow("coral_finger_rose", 3000, (I.patch(9, 38) * near + rock * 0.2 + 0.03) * free, (0.9, 2.6), I.rng, 1.1)
I.sow("coral_star", 900, (step(1.5, 1.15, shore) + beach * 0.5 + 0.05) * free, (0.8, 1.6), I.rng, 0.5)
I.sow("coral_snail", 700, (step(1.5, 1.15, shore) + beach * 0.5 + 0.05) * free, (0.8, 1.7), I.rng, 0.5)
I.sow("coral_seagrass", 5600, (meadow + I.patch(11, 39, 0.05) * 0.4) * free, (0.8, 1.7), I.rng, 0.7)
I.sow("pebbles", 1200, (0.08 + rock) * free, (0.7, 1.6), I.rng, 1.2)
I.cliffs(210, 18, np.maximum(place < 19, (shore < 1.2) * 1.0), kind="coral_cliff")
I.meta["look"] = {"grass": "reefsand", "dirt": "reefsand", "moss": "grass", "rock": "reefrock", "grass_hue": [0.76, 0.70, 0.60], "rock_tint": [0.88, 0.76, 0.68], "earth_tint": [0.72, 0.60, 0.52],
                  "water": {"deep": [0.0, 0.30, 0.50], "middle": [0.02, 0.56, 0.62], "shore": [0.50, 0.86, 0.76], "murk": 0.24, "reef": 0.6}}
I.finish(17.0, 54.0, 15)
