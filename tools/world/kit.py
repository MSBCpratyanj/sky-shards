"""What the designs of the islands have in common: roads, lakes, streams, places that must be level, and spreading things.

All islands but home are laid out alike: the old small island is in the middle at (0, 0), where people may have built;
the headland that docks at home lies to the south (+z), and the ruin stands on its plateau in the north (-z).
"""
import sys

import numpy as np

from land import Island, blur, curve, fbm, mix, near_line, noise, old_core, sample, soft_min, step

SOUTH = np.pi / 2


class Design(Island):
    def __init__(self, name, chunks, seed):
        super().__init__(name, chunks, seed)
        self.rng = np.random.default_rng(seed)
        self.taken = np.zeros((0, 3))
        self.road = np.full_like(self.h, 1e9)  # distance to the nearest road
        self.wet_way = np.full_like(self.h, 1e9)  # to the nearest stream
        self.shore = np.full_like(self.h, 9.0)  # to the nearest lake, 1 = its shore
        self.docks = np.zeros_like(self.h)
        self.places = {}
        self.streams, self.bridges = [], []
        self.bridge = "footbridge"  # what lies over the streams
        self.wob = fbm(self.x, self.z, 46, seed + 1, 4)
        self.fine = fbm(self.x, self.z, 12, seed + 2, 4)

    def even_front(self, front=SOUTH):
        """The side that docks must not bulge, or it would reach into home beside the seam. Call right after set_rim()."""
        count = len(self.rims)
        turn = np.arange(count) * 2 * np.pi / count - front
        turn = np.abs(np.arctan2(np.sin(turn), np.cos(turn)))
        most = float(self.rim(np.array(front))) * (1 + 0.16 * turn ** 2)
        self.rims = np.where(turn < 0.75, mix(np.minimum(self.rims, most), self.rims, step(0.55, 0.75, turn)), self.rims)
        self.edge = self.r / self.rim(self.angle)

    def far(self, x, z):
        return np.hypot(self.x - x, self.z - z)

    def rim_at(self, angle, share=1.0):
        r = float(self.rim(np.array(angle))) * share
        return np.cos(angle) * r, np.sin(angle) * r

    def level(self, name, x, z, height, inner, outer):
        """A flat place."""
        self.h = mix(self.h, height, step(outer, inner, self.far(x, z) + self.fine * 2))
        self.places[name] = [float(x), float(height), float(z)]

    def headlands(self, angles, inner=17, outer=40):
        for a in angles:
            x, z = self.rim_at(a)
            self.docks = np.maximum(self.docks, step(outer, inner, self.far(x, z) + self.fine * 3))
        self.h = mix(self.h, 0.25 + self.fine * 0.15, self.docks)

    def lake(self, name, x, z, radius, level, deep=1.45, bays=0.24, bank=0.27, seed=12):
        """Carves a basin. Returns the distance to its middle, 1 = the shore. Call pond() after everything is carved."""
        turn = np.arctan2(self.z - z, self.x - x)
        far = self.far(x, z) / (radius * (1 + bays * fbm(np.cos(turn) * 1.6, np.sin(turn) * 1.6, 1.0, self.seed + seed, 3)))
        self.h = np.where(far < 4, soft_min(self.h, level + 0.80 + (far - 1.1) * radius * bank + np.maximum((far - 1.1) * radius, 0) ** 2 * 0.012, 2.0), self.h)
        self.h = np.where(far < 1.10, np.minimum(self.h, level + mix(-deep, 0.75, step(0.62, 1.10, far)) + self.fine * 0.15), self.h)
        self.h = np.where((far > 1.02) & (far < 1.6), np.maximum(self.h, level + 0.35 * step(1.02, 1.12, far)), self.h)  # it must not run out
        self.shore = np.minimum(self.shore, far)
        self.places[name] = [float(x), float(level), float(z)]
        return far

    def stream(self, line, wide, soft=0.5):
        far, index = near_line(self.x, self.z, line)
        bed = line[index, 2]
        cut = np.where(far < wide * 0.75, bed - 0.55 * (1 - (far / (wide * 0.75)) ** 2), soft_min(self.h, bed + 0.35 + (far - wide * 0.75) * soft, 1.5))
        self.h = mix(self.h, cut, step(wide * 0.5 + 14, wide * 0.5 + 6, far))
        self.wet_way = np.minimum(self.wet_way, far)
        self.streams.append((line, wide))

    def over_the_edge(self, x, z, level, angle, along=()):
        """The way of a stream from a lake to the rim at `angle` and down. `along` are points between."""
        rx, rz = self.rim_at(angle)
        points = [(x, z, level), *along, (rx * 0.92, rz * 0.92, level - 0.35), (rx, rz, level - 0.6), (rx * 1.012, rz * 1.012, level - 1.8), (rx * 1.026, rz * 1.026, level - 9),
                  (rx * 1.033, rz * 1.033, level - 26), (rx * 1.036, rz * 1.036, level - 48)]
        self.gap = (rx, rz)
        return curve(points, 0.7)

    def roads(self, ways, steepest=0.36, wide=1.7, middle=17, pinned=None):
        """Lays paths over the ground: `ways` is name -> points. They cut into hills so that one can always walk.
        `pinned(x, z)`: metres in which a path keeps the height that is there at its end, so that it does not lift a place or a
        path from which it starts."""
        before = self.h.copy()
        lines = {}
        for name, points in ways.items():
            line = curve([(p[0], p[1], 0) for p in points], 1.0)
            y = self.at(self.h, line[:, 0], line[:, 1])
            for i, p in enumerate(points):  # a third number gives the height at a point, to climb terraces
                if len(p) > 2:
                    y[np.argmin(np.hypot(line[:, 0] - p[0], line[:, 1] - p[1]))] = p[2]
            k = np.ones(17) / 17
            raw, along = y, np.arange(len(y))
            keeps = (along < pinned(*line[0, :2])) | (along[::-1] < pinned(*line[-1, :2])) if pinned else None
            for _ in range(3):
                y = np.convolve(np.pad(y, 8, mode="edge"), k, "valid")
            for _ in range(900):
                if pinned:
                    y = np.where(keeps, raw, y)
                d = np.clip(np.diff(y), -steepest, steepest) - np.diff(y)
                y[1:] += d * 0.5
                y[:-1] -= d * 0.5
            for water, w in self.streams:  # a footbridge where it crosses running water
                away, index = near_line(line[:, 0], line[:, 1], water)
                for i in range(1, len(line) - 1):
                    if away[i] < 1.2 and away[i] <= away[i - 1] and away[i] < away[i + 1] and np.hypot(line[i, 0], line[i, 1]) > middle + 4:
                        near = np.hypot(line[:, 0] - line[i, 0], line[:, 1] - line[i, 1])
                        top = max(float(water[index[i], 2]) + 0.75, float(y[near < 7].max()))
                        y = np.where(near < 14, mix(top, y, step(6.5, 14, near)), y)
                        d = line[min(i + 3, len(line) - 1), :2] - line[max(i - 3, 0), :2]
                        self.bridges.append([line[i, 0], top, line[i, 1], float(np.arctan2(d[0], d[1])), 1.0])
            line[:, 2] = y
            far, index = near_line(self.x, self.z, line)
            self.h = mix(self.h, y[index], step(wide * 3.8, wide, far) * step(middle, middle + 7, self.r))
            self.road = np.minimum(self.road, far)
            lines[name] = line
        self.meta["ways"] = {k: [[round(float(v), 2) for v in p] for p in l[::4]] for k, l in lines.items()}
        self.h = np.where((self.wet_way < 1.9) & (self.r > 28), np.minimum(self.h, before), self.h)
        self.road_dirt = step(2.0, 0.9, self.road + self.fine * 1.1)
        self.dirt = np.maximum(self.dirt, 0.95 * self.road_dirt)
        return lines

    def core(self, radius=9.0, outer=17.0):
        """Puts the old small island back into the middle, exactly as it was up to `radius`."""
        half, core, rims = old_core(self.name)
        turn = np.mod(np.degrees(self.angle), 360).astype(int) % 360
        inside = self.r / rims[turn]
        old = sample(core, (np.clip(self.x, -half, half) + half) * 2, (np.clip(self.z, -half, half) + half) * 2)
        self.h = mix(self.h, old, step(outer, radius, self.r) * step(0.98, 0.72, inside))

    def begin_things(self, keep_out):
        """After paint(): `keep_out` are grids or masks where nothing grows."""
        self.keep = np.maximum.reduce([self.keep, step(3.4, 2.6, self.road), step(4.2, 3.0, self.wet_way), *[step(6.5, 5.5, self.far(b[0], b[2])) for b in self.bridges], self.docks > 0.75, self.edge > 0.955, *[np.asarray(k, float) for k in keep_out]])

    def grow(self, kind, count, wish, gap, steepest, size, sink=0.05):
        """Spreads things where `wish` is high, with room between them."""
        w = np.clip(wish, 0, 1) * (self.keep < 0.5) * (self.steep < steepest)
        if w.sum() <= 0:
            return
        rows, rng = [], self.rng
        for index in rng.choice(w.size, count * 14, p=(w / w.sum()).ravel()):
            if len(rows) >= count:
                break
            px, pz = self.x.flat[index] + rng.uniform(-0.5, 0.5), self.z.flat[index] + rng.uniform(-0.5, 0.5)
            if len(self.taken) and (np.hypot(self.taken[:, 0] - px, self.taken[:, 1] - pz) < self.taken[:, 2] + gap).any():
                continue
            self.taken = np.vstack([self.taken, [px, pz, gap]])
            s = rng.uniform(*size)
            rows.append([px, float(self.at(self.h, px, pz)) - sink * s, pz, rng.uniform(0, 2 * np.pi), s])
        self.things[kind] = self.things.get(kind, []) + rows

    def cliffs(self, most, outcrops, avoid=0, rim=True, size=(0.7, 1.45), kind="cliff"):
        """Layered rock along the steps of the ground, here and there in the open, and around the rim."""
        rng, x, z = self.rng, self.x, self.z
        gz, gx = np.gradient(blur(self.h, 1.0))
        steep = np.hypot(gx, gz)
        free = (self.edge < 0.985) & (self.wet_way > 3.2) & (self.road > 3.6) & (self.r > 27) & (np.asarray(avoid) < 0.5)
        crest = step(0.85, 1.5, steep) * free
        rows, put = [], np.zeros((0, 2))
        for index in rng.permutation(np.nonzero(crest.ravel() > 0.35)[0]):
            px, pz, s = x.flat[index], z.flat[index], rng.uniform(*size)
            up = 3.2 * s / steep.flat[index]
            if self.at(self.h, px + gx.flat[index] * up, pz + gz.flat[index] * up) < self.h.flat[index]:
                continue  # a needle: nothing behind it to lean on
            if len(put) and (np.hypot(put[:, 0] - px, put[:, 1] - pz) < 3.6 * s).any():
                continue
            put = np.vstack([put, [px, pz]])
            rows.append([px, self.h.flat[index] - 1.0 * s, pz, np.arctan2(-gx.flat[index], -gz.flat[index]) + rng.uniform(-0.18, 0.18), s])
            if len(rows) >= most:
                break
        most = len(rows) + outcrops
        for index in rng.permutation(np.nonzero(((noise(x / 17, z / 17, self.seed + 40) > 0.62) & free & (self.road > 6) & (self.wet_way > 5) & (self.shore > 1.35) & (self.docks < 0.4) & (self.r > 34)).ravel())[0]):
            px, pz, s = x.flat[index], z.flat[index], rng.uniform(0.6, 1.3)
            if len(rows) >= most:
                break
            if len(put) and (np.hypot(put[:, 0] - px, put[:, 1] - pz) < 5.0 * s).any():
                continue
            put = np.vstack([put, [px, pz]])
            rows.append([px, self.h.flat[index] - rng.uniform(0.6, 1.8) * s, pz, np.arctan2(-gx.flat[index], -gz.flat[index]) + rng.uniform(-0.5, 0.5), s])
        a = 0.0
        while rim and a < 2 * np.pi:
            s = rng.uniform(0.9, 1.7)
            r = float(self.rim(np.array(a))) - 0.9 * s
            px, pz = np.cos(a) * r, np.sin(a) * r
            falls = [np.hypot(px - l[-1, 0] / 1.036, pz - l[-1, 1] / 1.036) for l, _ in self.falls if l[-1, 2] < -20]
            if self.at(self.docks, px, pz) < 0.6 and (not falls or min(falls) > 7):
                rows.append([px, float(self.at(self.h, px, pz)) - 3.1 * s + rng.uniform(-0.2, 0.7), pz, np.pi / 2 - a + rng.uniform(-0.2, 0.2), s])
            a += 4.3 * s / r
        self.things[kind] = self.things.get(kind, []) + rows

    def stand(self, kind, x, z, turn=0.0, size=1.0, sink=0.0, y=None, gap=1.0):
        """One thing at a chosen place; what grow() spreads later keeps `gap` metres from it."""
        y = float(self.at(self.h, x, z)) - sink * size if y is None else y
        self.things.setdefault(kind, []).append([float(x), y, float(z), float(turn), float(size)])
        self.taken = np.vstack([self.taken, [x, z, gap]])

    def crest(self, line, top, side, blunt=2.0):
        """Raises the ground to a ridge along points of x, z, height: `top` metres wide on both sides, then falling by `side`."""
        far, index = near_line(self.x, self.z, line)
        ridge = line[index, 2] - np.maximum(far - top + self.fine * 1.5, 0) * side
        self.h = -soft_min(-self.h, -ridge, blunt)
        return far

    def patch(self, size, seed, low=0.0, high=0.3):
        return step(low, high, fbm(self.x, self.z, size, self.seed + seed, 3))

    def outlet_bridges(self):
        """A footbridge near every place where a stream goes over the edge, so that one can walk on there."""
        standing = np.vstack([np.asarray(rows, float)[:, [0, 2]] for rows in self.things.values() if len(rows)])
        for line, _ in self.falls:
            if line[-1, 2] > -20:
                continue
            share = np.hypot(line[:, 0], line[:, 1]) / self.rim(np.arctan2(line[:, 1], line[:, 0]))
            if any(np.hypot(b[0] - line[-1, 0], b[2] - line[-1, 1]) < 45 for b in self.bridges):
                continue
            best = None
            for i in np.nonzero((share > 0.80) & (share < 0.955))[0]:
                d = line[min(i + 2, len(line) - 1), :2] - line[max(i - 2, 0), :2]
                d = np.array([-d[1], d[0]]) / np.linalg.norm(d)
                ends = [line[i, :2] + d * e for e in (-5.0, 5.0)]
                high = [float(self.at(self.h, *e)) for e in ends]
                deck = max(*high, float(line[i, 2]) + 0.8)
                way = np.linspace(-6.5, 6.5, 14)[:, None] * d + line[i, :2]
                close = np.hypot(standing[:, 0, None] - way[:, 0], standing[:, 1, None] - way[:, 1]).min()
                cost = sum(deck - h for h in high) + max(0.0, 2.2 - close) * 2
                if best is None or cost < best[0]:
                    best = cost, [line[i, 0], deck, line[i, 1], float(np.arctan2(d[0], d[1])), 1.0]
            if best:
                print("    bridge at an outlet, %.2f" % best[0], [round(v, 1) for v in best[1]])
                self.bridges.append(best[1])

    def finish(self, wall, depth, spikes):
        self.outlet_bridges()
        apart = []
        for b in self.bridges:
            if all(np.hypot(b[0] - a[0], b[2] - a[2]) > 5 for a in apart):
                apart.append(b)
        if apart:
            self.things[self.bridge] = apart
        self.meta["places"] = {k: [round(float(v), 3) for v in p] for k, p in self.places.items()}
        self.write(wall, depth, spikes)
        inside = self.edge < 1
        print("   ", {k: len(v) for k, v in self.things.items()}, "%.1f to %.1f m high, %d m2 level enough to build on" % (
            self.h[inside].min(), self.h[inside].max(), ((self.steep < 0.12) & (self.keep < 0.5) & (self.edge < 0.95)).sum()))
        if len(sys.argv) > 1:
            self.picture(sys.argv[1])
