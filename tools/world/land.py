"""Building blocks for the large islands: noise, erosion, water, meshes and the island file.

A design (home.py ...) makes a height field on a grid of one metre and says what lies where. `Island.write()` cuts it
into chunks with four levels of detail, adds the rocky underside and stores everything in assets/world/<id>.land,
which scripts/world/land.gd reads. Nothing here runs in the game.

Directions as in Godot: x to the right, z towards the viewer, angles as atan2(z, x).
"""
import json
import zlib
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent.parent
OUT = ROOT / "assets" / "world"
OLD = Path(__file__).resolve().parent / "old"
CHUNK = 32  # cells along one side of a chunk
STEPS = (1, 2, 4, 8)  # grid steps of the levels of detail
FLORA_CELL = 24  # as in scripts/world/land_flora.gd


# --- Noise --------------------------------------------------------------------

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def soft_min(a, b, k):
    """The lower of two grids, with a rounded edge where they meet."""
    t = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return mix(b, a, t) - k * t * (1 - t)


def noise(x, y, seed):
    """Gradient noise, about -1..1, one cell per unit."""
    ix, iy = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    tx, ty = x - ix, y - iy

    def corner(ox, oy):
        h = ((ix + ox) * 374761393 + (iy + oy) * 668265263 + seed * 974634777) & 0xffffffff
        h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
        a = (h ^ (h >> 16)) / 0xffffffff * 2 * np.pi
        return np.cos(a) * (tx - ox) + np.sin(a) * (ty - oy)

    u, v = tx ** 3 * (tx * (tx * 6 - 15) + 10), ty ** 3 * (ty * (ty * 6 - 15) + 10)
    return mix(mix(corner(0, 0), corner(1, 0), u), mix(corner(0, 1), corner(1, 1), u), v) * 1.5


def fbm(x, y, size, seed, octaves=5, gain=0.5):
    """Layered noise; `size` is the width of the largest hills in metres."""
    total, amp, norm = 0.0, 1.0, 0.0
    for i in range(octaves):
        total = total + noise(x / size * 2 ** i + i * 17.3, y / size * 2 ** i - i * 9.1, seed + i) * amp
        norm += amp
        amp *= gain
    return total / norm


def ridged(x, y, size, seed, octaves=5, gain=0.55):
    """0..1 with sharp crests."""
    total, amp, norm, weight = 0.0, 1.0, 0.0, 1.0
    for i in range(octaves):
        n = (1.0 - np.abs(noise(x / size * 2 ** i + i * 5.7, y / size * 2 ** i + i * 3.3, seed + i))) ** 2
        total = total + n * amp * weight
        weight = np.clip(n * 1.6, 0, 1)
        norm += amp
        amp *= gain
    return total / norm


def cells(x, y, size, seed):
    """Distance to the nearest point, to the second one, and a random value per cell."""
    fx, fy = x / size, y / size
    ix, iy = np.floor(fx).astype(np.int64), np.floor(fy).astype(np.int64)
    d1, d2, cid = np.full(fx.shape, 9.0), np.full(fx.shape, 9.0), np.zeros(fx.shape)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            h = ((ix + ox) * 73856093 ^ (iy + oy) * 19349663 ^ seed * 83492791) & 0xffffffff
            h = ((h ^ (h >> 15)) * 2246822519) & 0xffffffff
            px, py = (h & 0xffff) / 65535.0, (h >> 16) / 65535.0
            d = np.hypot(ix + ox + px - fx, iy + oy + py - fy)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            cid = np.where(near, (px * 7.3 + py) % 1.0, cid)
            d1 = np.minimum(d1, d)
    return d1 * size, d2 * size, cid


def blur(a, radius):
    """Gaussian blur of a grid (edges repeat)."""
    r = int(np.ceil(radius * 2.5))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / radius) ** 2)
    k /= k.sum()
    for axis in (0, 1):
        padded = np.pad(a, [(r, r) if i == axis else (0, 0) for i in (0, 1)], mode="edge")
        a = sum(k[j] * np.take(padded, np.arange(j, j + a.shape[axis]), axis) for j in range(2 * r + 1))
    return a


def sample(grid, gx, gy):
    """Reads a grid between its points."""
    n = grid.shape[0] - 1
    gx, gy = np.clip(gx, 0, n - 1e-4), np.clip(gy, 0, n - 1e-4)
    ix, iy = gx.astype(int), gy.astype(int)
    tx, ty = gx - ix, gy - iy
    return mix(mix(grid[iy, ix], grid[iy, ix + 1], tx), mix(grid[iy + 1, ix], grid[iy + 1, ix + 1], tx), ty)


# --- Shapes -------------------------------------------------------------------

def curve(points, spacing=1.0):
    """A smooth line through points of any dimension, evenly spaced."""
    p = np.asarray(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        t = np.linspace(0, 1, max(int(np.linalg.norm(p[i + 1][:2] - p[i][:2]) / 0.5), 2), endpoint=False)[:, None]
        out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2
                          + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    line = np.vstack(out + [p[-2][None]])
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line[:, :2], axis=0), axis=1))])
    at = np.linspace(0, far[-1], max(int(far[-1] / spacing), 2))
    return np.stack([np.interp(at, far, line[:, c]) for c in range(p.shape[1])], 1)


def near_line(x, z, line):
    """Distance to the nearest point of a line and the index of that point."""
    best, index = np.full(x.shape, 1e9), np.zeros(x.shape, int)
    for i, p in enumerate(line):
        d = (x - p[0]) ** 2 + (z - p[1]) ** 2
        near = d < best
        best = np.where(near, d, best)
        index = np.where(near, i, index)
    return np.sqrt(best), index


def terraces(h, high, sharp, wobble):
    """Turns slopes into layered steps of `high` metres; `sharp` 0..1 (a grid or a number)."""
    t = h / high + wobble
    base = np.floor(t)
    f = t - base
    return mix(h, (base + step(0.34, 0.66, f) * 0.86 + f * 0.14 - wobble) * high, sharp)


def erode(h, hold, drops=60000, seed=1, steps=70):
    """Rain: drops run downhill, take soil from steep ground and leave it below. `hold` 0..1 keeps ground as it is."""
    rng = np.random.default_rng(seed)
    n = h.shape[0]
    h = h.copy()
    batch = 6000
    for _ in range(drops // batch):
        p = rng.random((batch, 2)) * (n - 3) + 1
        way, speed, water, load = np.zeros((batch, 2)), np.ones(batch), np.ones(batch), np.zeros(batch)
        live = np.ones(batch, bool)
        for _ in range(steps):
            gx = (sample(h, p[:, 0] + 0.5, p[:, 1]) - sample(h, p[:, 0] - 0.5, p[:, 1]))
            gy = (sample(h, p[:, 0], p[:, 1] + 0.5) - sample(h, p[:, 0], p[:, 1] - 0.5))
            way = way * 0.25 - np.stack([gx, gy], 1) * 0.75
            long = np.linalg.norm(way, axis=1)
            live &= long > 1e-5
            way = way / np.maximum(long, 1e-6)[:, None]
            to = p + way
            live &= (to > 1).all(1) & (to < n - 2).all(1)
            before = sample(h, p[:, 0], p[:, 1])
            fall = sample(h, np.clip(to[:, 0], 0, n - 1), np.clip(to[:, 1], 0, n - 1)) - before
            room = np.maximum(-fall, 0.012) * speed * water * 5.0
            give = np.where(fall > 0, np.minimum(fall, load), np.maximum(load - room, 0) * 0.25)
            take = np.where(fall > 0, 0.0, np.minimum(np.maximum(room - load, 0) * 0.22, -fall * 0.5))
            change = np.where(live, give - take, 0.0)
            ix, iy = np.rint(p[:, 0]).astype(int), np.rint(p[:, 1]).astype(int)
            change = change * (1 - hold[iy, ix])
            np.add.at(h, (iy, ix), change * 0.4)
            for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                np.add.at(h, (np.clip(iy + oy, 0, n - 1), np.clip(ix + ox, 0, n - 1)), change * 0.15)
            load = np.clip(load - change, 0, None)
            speed = np.sqrt(np.maximum(speed ** 2 - fall * 1.5, 0.01))
            water *= 0.985
            p = np.where(live[:, None], to, p)
    return h


def settle(h, hold, rounds=30, steep=0.9):
    """Loose ground slides until it is not steeper than `steep`."""
    h = h.copy()
    for _ in range(rounds):
        for axis in (0, 1):
            d = np.diff(h, axis=axis)
            move = np.sign(d) * np.maximum(np.abs(d) - steep, 0) * 0.25
            if axis == 0:
                h[:-1] += move * (1 - hold[:-1])
                h[1:] -= move * (1 - hold[1:])
            else:
                h[:, :-1] += move * (1 - hold[:, :-1])
                h[:, 1:] -= move * (1 - hold[:, 1:])
    return h


def old_core(name):
    """The small island that was here before: (half size, heights every 0.5 m)."""
    data = np.fromfile(OLD / (name + ".bin"), np.float32)
    n = int(data[1])
    return float(data[0]), data[2:2 + n * n].reshape(n, n), data[2 + n * n:]


# --- The island ---------------------------------------------------------------

class Island:
    def __init__(self, name, chunks, seed):
        self.name, self.seed = name, seed
        self.n = chunks * CHUNK + 1
        self.half = chunks * CHUNK / 2
        axis = np.arange(self.n) - self.half
        self.x, self.z = np.meshgrid(axis, axis)
        self.r = np.hypot(self.x, self.z)
        self.angle = np.arctan2(self.z, self.x)
        self.h = np.zeros((self.n, self.n))
        self.wild_moss = 1.0  # 0: no moss but what the island asks for
        self.dirt, self.moss, self.gravel, self.mud = (np.zeros((self.n, self.n)) for _ in range(4))
        self.rock = np.zeros((self.n, self.n))
        self.bare = np.zeros((self.n, self.n))  # no grass here
        self.keep = np.zeros((self.n, self.n))  # nothing grows here (roads, water, places)
        self.meta = {"id": name, "cells": self.n - 1, "half": self.half}
        self.waters, self.falls, self.things, self.flora, self.blobs = [], [], {}, {}, {}
        self.sheets = []  # the waters as they are drawn
        self.cave_waters = []  # level, where, floor
        self.crusts, self.flows = [], {}  # lava and ice: look, level, where, depth; number of a fall -> what it is instead of water
        self.deep = {}  # chunks with caves, see caves.py

    # The outline is a function of the angle, so a point is either inside or outside.
    def set_rim(self, radius, bays, seed):
        a = np.linspace(0, 2 * np.pi, 1441)[:-1]
        c, s = np.cos(a), np.sin(a)
        self.rims = radius * (1 + bays * fbm(c * 1.7 + 9, s * 1.7, 1.0, seed, 3)) + fbm(c * 9, s * 9, 1.0, seed + 9, 3) * 3.0
        self.edge = self.r / self.rim(self.angle)

    def rim(self, angle):
        a = np.mod(angle, 2 * np.pi) / (2 * np.pi) * len(self.rims)
        i = np.floor(a).astype(int) % len(self.rims)
        return mix(self.rims[i], self.rims[(i + 1) % len(self.rims)], a - np.floor(a))

    def at(self, grid, x, z):
        return sample(grid, np.asarray(x, float) + self.half, np.asarray(z, float) + self.half)

    def slope(self):
        gz, gx = np.gradient(self.h)
        return np.hypot(gx, gz)

    # --- Water ---

    def pond(self, x, z, level, inside, seen=None):
        """Still water at `level`; `inside` is a grid that says where it may be: nothing grows there. What is `seen` of it
        ends where the ground drops, or it would hang in the air: running water goes on from there, see _stream()."""
        old = (self.h < level) & (inside > 0)
        self.waters.append((level, old))
        self.keep[blur(old.astype(float), 1.0) > 0.05] = 1  # changing this would move everything that grows
        inside = inside if seen is None else seen
        low = self.h
        for _ in range(2):
            low = np.minimum.reduce([low] + [np.roll(low, d, a) for a in (0, 1) for d in (-1, 1)])
        drop = low < level - 1.75 if seen is None else np.zeros_like(old)  # lakes have a shore of their own
        wet = (self.h < level) & (inside > 0) & ~drop
        for line, wide in getattr(self, "streams", []):
            far, index = near_line(self.x, self.z, line)
            height = line[index, 2]
            along = (far < wide * 0.8) & (self.h < level) & (height > level - 0.2) & (height < level + 1.5)
            wet = (wet & ~((far < wide * 1.3) & (height < level - 0.2))) | (along & (height > level - 0.07) & (low > level - 1.75))
        self.sheets.append((level, wet))
        return old

    def river(self, line, width):
        """A ribbon of running water along [x, z, height] points."""
        self.falls.append((np.asarray(line, float), width))

    def crust(self, look, level, where, depth=None):
        """A lake that is no water: "lava", which hurts, or "ice", which one walks on. `where` is a mask. The ground of lava must
        lie lower than `level`; ice covers level ground, and `depth` is how deep it looks there."""
        self.crusts.append((look, float(level), where, depth))
        self.keep[blur(np.asarray(where, float), 1.0) > 0.05] = 1

    def flow(self, look, line, width):
        """Like river(), of "lava" or "sand"."""
        self.flows[len(self.falls)] = look
        self.river(line, width)

    def _heat(self):
        """How high lava stands at each point of the grid, or -1000: lakes and streams."""
        heat = np.full((self.n, self.n), -1000.0)
        for look, level, where, _ in self.crusts:
            if look == "lava":
                heat = np.where((where > 0) & (self.h < level), level, heat)
        for i in [i for i, look in self.flows.items() if look == "lava"]:
            line, width = self.falls[i]
            far, index = near_line(self.x, self.z, line)
            heat = np.where((far < np.max(width) * 0.45) & (self.edge < 1.0), np.maximum(heat, line[index, 2] + 0.05), heat)
        return heat

    # --- Meshes ---

    def _grid_mesh(self, cx, cz, by):
        """One chunk with a grid step of `by`: points (with a skirt around it) and triangles."""
        x0, z0 = cx * CHUNK, cz * CHUNK
        side = np.arange(0, CHUNK + 1, by)
        gx, gz = np.meshgrid(x0 + side, z0 + side)
        px, pz = gx - self.half, gz - self.half
        r, a = np.hypot(px, pz), np.arctan2(pz, px)
        rim = self.rim(a)
        out = r > rim
        if out.all():
            return None
        k = np.where(out, rim / np.maximum(r, 1e-6), 1.0)
        px, pz = px * k, pz * k
        y = self.at(self.h, px, pz)
        m = len(side)
        points = np.stack([px, y, pz], -1).reshape(-1, 3)
        ids = np.arange(m * m).reshape(m, m)
        o = out
        a0, b0, c0, d0 = ids[:-1, :-1].ravel(), ids[:-1, 1:].ravel(), ids[1:, :-1].ravel(), ids[1:, 1:].ravel()
        oa, ob, oc, od = o[:-1, :-1].ravel(), o[:-1, 1:].ravel(), o[1:, :-1].ravel(), o[1:, 1:].ravel()
        flip = np.abs(points[a0, 1] - points[d0, 1]) > np.abs(points[b0, 1] - points[c0, 1])
        t1 = np.where(flip[:, None], np.stack([a0, b0, c0], 1), np.stack([a0, b0, d0], 1))
        t2 = np.where(flip[:, None], np.stack([b0, d0, c0], 1), np.stack([a0, d0, c0], 1))
        some = ~(oa & ob & oc & od)
        tris = np.vstack([t1[some], t2[some]])
        # Triangles whose three corners were all moved onto the rim have no area worth drawing.
        moved = out.ravel()[tris].all(1)
        if not getattr(self, "whole_rim", False):  # isles without rocks on their rim keep them: there one would see gaps
            tris = tris[~moved]
        inner = points
        # A skirt hides the cracks between levels of detail.
        ring = np.concatenate([ids[0, :], ids[1:, -1], ids[-1, -2::-1], ids[-2:0:-1, 0]])
        low = points[ring] - [0, by * 1.1 + 0.3, 0]
        if getattr(self, "whole_rim", False):  # near the rim a deep skirt would look out of the cliff below
            inside = (rim - r).ravel()[ring]
            low[:, 1] = points[ring, 1] - np.clip(inside * 0.4, 0.2, by * 1.1 + 0.3)
        first = len(points)
        nxt = np.roll(np.arange(len(ring)), -1)
        s1 = np.stack([ring, first + np.arange(len(ring)), ring[nxt]], 1)
        s2 = np.stack([ring[nxt], first + np.arange(len(ring)), first + nxt], 1)
        fine = ~(out.ravel()[ring] | out.ravel()[ring[nxt]])
        points = np.vstack([points, low])
        skirt = np.vstack([s1[fine], s2[fine]])
        return points.astype(np.float32), tris.astype(np.int32), skirt.astype(np.int32), len(inner)

    def _chunks(self):
        list_ = []
        count = (self.n - 1) // CHUNK
        for cz in range(count):
            for cx in range(count):
                levels = []
                for by in STEPS:
                    made = self._grid_mesh(cx, cz, by)
                    if made is None or len(made[1]) == 0:
                        break
                    points, tris, skirt, _ = made
                    key = "c%d_%d_%d" % (cx, cz, by)
                    self.blobs[key + "v"] = points
                    self.blobs[key + "i"] = np.vstack([tris, skirt])
                    if by == 1:
                        self.blobs[key + "s"] = points[tris].reshape(-1, 3).astype(np.float32)  # for the collision
                    levels.append(key)
                if len(levels) == len(STEPS):
                    list_.append({"x": cx, "z": cz, "keys": levels})
                    deep = self.deep.get((cx, cz))
                    if deep and len(deep) == 3:  # caves: another mesh; the coarsest plain one stays for the hologram
                        list_[-1] |= {"keys": [deep[1], deep[2], deep[2], deep[4]], "deep": True, "far": levels[-1]}
                        for key in levels[:-1]:
                            for end in "vis":
                                self.blobs.pop(key + end, None)
        self.meta["chunks"] = list_

    def _underside(self, wall, depth, spikes):
        """Layered cliffs below the rim, then rock that hangs down in cones. In eight pieces, two levels of detail."""
        rng = np.random.default_rng(self.seed + 5)
        cones = []
        for i in range(spikes):
            a, k = rng.random() * 2 * np.pi, rng.random() ** 0.7 * 0.78
            r = self.rim(a) * k
            cones.append((np.cos(a) * r, np.sin(a) * r, rng.uniform(0.10, 0.2) * self.meta["radius"], depth * rng.uniform(0.25, 0.75) * (1.1 - k)))

        def bottom(x, z, k):
            body = wall + depth * 0.55 * (1 - k ** 1.7) * (0.6 + 0.55 * ridged(x, z, 60, self.seed + 40, 4))
            for cx, cz, wide, long in cones:
                body = body + long * np.exp(-(np.hypot(x - cx, z - cz) / wide) ** 1.4)
            return body + fbm(x, z, 14, self.seed + 41, 3) * 2.2

        for level, (count, rows, shells) in enumerate(((512, 15, 22), (176, 8, 9))):
            a = np.arange(count) * 2 * np.pi / count
            rim = self.rim(a)
            c, s = np.cos(a), np.sin(a)
            top = self.at(self.h, c * rim * 0.995, s * rim * 0.995)
            loops = [np.stack([c * (rim - 1.4), top - 0.35, s * (rim - 1.4)], 1), np.stack([c * (rim + 0.25), top - 0.12, s * (rim + 0.25)], 1)]
            for row in range(1, rows + 1):
                t = row / rows
                down = t * wall * (0.86 + 0.25 * fbm(c * 2.2, s * 2.2, 1.0, self.seed + 21, 2))
                y = top - down * 0.5 - t * (down * 0.5 + top * step(0.2, 1.0, t))
                layer = np.floor((y + 2.5 * fbm(c * 3, s * 3, 1.0, self.seed + 22, 3)) / 3.6)
                ledge = noise(layer * 7.7 + 0.5, a / (2 * np.pi) * 9, self.seed + 23) * 1.7
                face = fbm(a * rim / 9.0, y / 7.0, 1.0, self.seed + 24, 4) * 3.0
                big = fbm(c * 6, s * 6, 1.0, self.seed + 25, 3) * 6.0
                inset = 0.6 + t ** 1.6 * 9.0 + (ledge + face - np.minimum(big, 0) * 1.2) * step(0.0, 0.3, t)
                r = np.maximum(rim - np.maximum(inset, 0.15), 4)
                loops.append(np.stack([c * r, y, s * r], 1))
            last = loops[-1]
            r_last = np.hypot(last[:, 0], last[:, 2])
            for shell in range(1, shells + 1):
                k = 1 - (shell / shells) ** 1.05
                r = r_last * k * (1 + 0.05 * fbm(c * 4 + shell * 0.4, s * 4, 1.0, self.seed + 26, 3) * step(0, 0.2, k))
                x, z = c * r, s * r
                y = -bottom(x, z, np.full(count, max(k, 0.0)))
                loops.append(np.stack([x, mix(last[:, 1], y, step(0.0, 0.22, shell / shells)), z], 1))
            grid = np.stack(loops)  # rows, count, 3
            grid = np.concatenate([grid, grid[:, :1]], 1)
            normals = self._normals(grid)
            pieces = 8
            each = count // pieces
            for piece in range(pieces):
                part, bend = grid[:, piece * each:(piece + 1) * each + 1], normals[:, piece * each:(piece + 1) * each + 1]
                rows_, m = part.shape[:2]
                ids = np.arange(rows_ * m).reshape(rows_, m)
                p, q, u, v = ids[:-1, :-1].ravel(), ids[:-1, 1:].ravel(), ids[1:, :-1].ravel(), ids[1:, 1:].ravel()
                tris = np.vstack([np.stack([p, v, q], 1), np.stack([p, u, v], 1)])
                y = part[..., 1].ravel()
                key = "u%d_%d" % (piece, level)
                self.blobs[key + "v"] = part.reshape(-1, 3).astype(np.float32)
                self.blobs[key + "n"] = bend.reshape(-1, 3).astype(np.float32)
                soil = step(-3.6, -1.2, y - np.repeat(part[0, :, 1][None], rows_, 0).ravel())
                dark = mix(1.0, 0.45, np.clip(-y / (wall + depth), 0, 1))
                self.blobs[key + "c"] = np.stack([soil * 0.9, 0 * soil, 1 - soil, dark], 1).astype(np.float32)
                self.blobs[key + "i"] = tris.astype(np.int32)

    @staticmethod
    def _normals(grid):
        du = np.roll(grid[:, :-1], -1, 1) - np.roll(grid[:, :-1], 1, 1)
        dv = np.gradient(grid[:, :-1], axis=0)
        n = np.cross(du, dv)
        n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-6)
        out = np.concatenate([n, n[:, :1]], 1)
        flat = grid * [1, 0, 1]
        wrong = (out * flat).sum(2).mean() < 0
        return -out if wrong else out

    def _water_mesh(self, level, wet):
        """Cells of still water, one metre beyond the shore so that no gap shows; UV.x is the depth."""
        low = (self.h < level + 0.02) & (self.h > level - 0.7)
        for _ in range(6 if (self.shore if hasattr(self, "shore") else np.full(1, 9.0)).min() > 8 else 0):  # as far as the ground is lower than the water, or one would see where the mesh ends
            more = wet.copy()
            for axis in (0, 1):
                more |= np.roll(wet, 1, axis) | np.roll(wet, -1, axis)
            wet = wet | (more & low)
        some = blur(wet.astype(float), 0.8) > 0.02
        cell = some[:-1, :-1] | some[1:, :-1] | some[:-1, 1:] | some[1:, 1:]
        held = wet | (self.h > level - 0.03)  # there is water or higher ground: it must not hang over lower ground
        cell &= held[:-1, :-1] & held[1:, :-1] & held[:-1, 1:] & held[1:, 1:]
        # In squares of four metres where all of it is deep water.
        used = np.zeros((self.n, self.n), int) - 1
        iz, ix = np.nonzero(cell)
        corners = np.stack([iz, ix, iz, ix + 1, iz + 1, ix, iz + 1, ix + 1], 1).reshape(-1, 2)
        keys, index = np.unique(corners[:, 0] * self.n + corners[:, 1], return_inverse=True)
        gz, gx = keys // self.n, keys % self.n
        points = np.stack([gx - self.half, np.full(len(gx), level), gz - self.half], 1)
        q = index.reshape(-1, 4)
        tris = np.vstack([q[:, [0, 1, 3]], q[:, [0, 3, 2]]])
        depth = np.clip(level - self.h[gz, gx], -1, 9)
        del used
        return points.astype(np.float32), np.stack([depth, np.zeros(len(depth))], 1).astype(np.float32), tris.astype(np.int32)

    def _shores(self, line, side, wide):
        """How far the water of a stream reaches to both sides until it meets the ground."""
        reach = np.arange(0.6, float(np.max(wide)) * 1.15, 0.2)
        both = []
        for sign in (-1, 1):
            x, z = line[:, 0, None] + side[:, 0, None] * reach * sign, line[:, 1, None] + side[:, 1, None] * reach * sign
            dry = self.at(self.h, x, z) > line[:, 2, None] - 0.02
            both.append(np.where(dry.any(1), reach[dry.argmax(1)] + 0.25, wide * 0.5))
        return both

    def _stream(self, line, width):
        """Running water as a body: flat where it runs, thick where it falls. UV.x -1..1 across, UV.y the seconds since the
        start, so that a pattern moving through it speeds up by itself; UV2.x how much it falls, UV2.y half its width in
        metres; COLOR.r foam, COLOR.g how much of it is there. Also returns where mist rises: x, y, z, size."""
        far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        at, steps = 0.0, [0.0]
        while at < far[-1]:
            slope = np.interp(at + 0.4, far[1:], -np.diff(line[:, 2]) / np.maximum(np.diff(far), 1e-6))
            at += mix(0.7, 1.3, np.clip(slope, 0, 1))
            steps.append(min(at, far[-1]))
        s = np.array(steps)
        width = np.interp(s, far, np.broadcast_to(np.asarray(width, float), (len(far),)))
        line = np.stack([np.interp(s, far, line[:, c]) for c in range(3)], 1)
        n = len(line)
        # Between two points it must not cut through the foot or the edge of a slope. Over the rim it falls freely.
        for t in (0.0, 0.25, 0.5, 0.75):
            at = line[:-1] * (1 - t) + line[1:] * t
            ground = self.at(self.h, at[:, 0], at[:, 1])
            on_land = np.hypot(at[:, 0], at[:, 1]) < self.rim(np.arctan2(at[:, 1], at[:, 0])) * 0.97
            short = np.where(on_land, np.clip(ground + 0.06 - at[:, 2], 0, 0.9), 0)
            line[:-1, 2] += short * (1 - t)
            line[1:, 2] += short * t
        way = np.gradient(line, s, axis=0)
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        flat = np.gradient(line[:, :2], axis=0)
        flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-6)
        side = np.stack([-flat[:, 1], flat[:, 0]], 1)
        up = np.stack([flat[:, 0] * -way[:, 2], np.hypot(way[:, 0], way[:, 1]), flat[:, 1] * -way[:, 2]], 1)  # x, y, z
        fall = step(0.35, 0.85, -way[:, 2])
        soft = np.array([1, 2, 3, 2, 1.0]) / 9
        smooth = lambda v: np.convolve(np.pad(v, 2, mode="edge"), soft, "valid")
        fall = np.maximum(smooth(fall), fall * 0.8)
        over = np.hypot(line[:, 0], line[:, 1]) > self.rim(np.arctan2(line[:, 1], line[:, 0])) * 0.995
        shores = [np.where(over, width * 0.5, w) for w in self._shores(line, side, width)]
        shores = [smooth(smooth(np.minimum(w, width * mix(1.1, 0.62, fall)))) for w in shores]
        ds = np.diff(s, prepend=0)
        speed, foam, seconds = np.full(n, 1.2), np.zeros(n), np.zeros(n)
        for i in range(1, n):
            drop = max(line[i - 1, 2] - line[i, 2], 0)
            v = np.sqrt(speed[i - 1] ** 2 + 5.0 * drop)
            speed[i] = min(1.2 + (v - 1.2) * np.exp(-ds[i] / 2.2 * (1 - fall[i])), 11.0)
            seconds[i] = seconds[i - 1] + ds[i] * 2 / (speed[i] + speed[i - 1])
            foam[i] = max(foam[i - 1] * np.exp(-ds[i] / 3.0), fall[i] * min(foam[i - 1] + 0.40 * drop, 1.0) if fall[i] > 0.2 else 0)
        there = np.ones(n)
        into_sky = line[-1, 2] < -20
        lakes = [level for level, _ in self.waters] + [c[1] for c in self.crusts]
        def inside(rows):
            """How far the stream runs at the height of the lake it begins or ends in: there it melts into it."""
            level = min(lakes, key=lambda v: abs(line[rows[0], 2] - v))
            if abs(line[rows[0], 2] - level) > 0.3:
                return 0.0
            last = next((i for i in rows if abs(line[i, 2] - level) > 0.06 + abs(line[rows[0], 2] - level)), rows[-1])
            return min(abs(s[last] - s[rows[0]]) * 0.9, 5.0)
        begin = inside(range(n))
        if begin > 0.3:
            there *= np.clip(s / begin, 0, 1)
        if into_sky:
            there *= np.clip((s[-1] - s) / 26.0, 0, 1) ** 0.7
            wider = 1 + 0.5 * np.clip((s - s[-1] + 40) / 40, 0, 1)
            shores = [w * wider for w in shores]
        elif line[-4, 2] - line[-1, 2] > 0.12 * (s[-1] - s[-4]):  # it pours into the water and goes on below the surface
            line[-1, :2] += flat[-1] * 1.2
            line[-1, 2] -= 0.7
            foam[-3:] = np.maximum(foam[-3:], (0.25, 0.6, 0.9))
        elif inside(range(n - 1, -1, -1)) > 0.3:
            there *= np.clip((s[-1] - s) / inside(range(n - 1, -1, -1)), 0, 1)
        if not into_sky:
            there = np.maximum(there, np.clip(fall * 8, 0, 1))  # only calm water melts into the lake
        front = np.linspace(-1, 1, 9)
        back = np.array([0.6, 0.0, -0.6])
        points, uv, uv2, color = [], [], [], []
        middle = np.stack([line[:, 0], line[:, 2] + 0.03, line[:, 1]], 1)
        for k, t in enumerate(np.concatenate([front, back])):
            reach = (shores[1] if t > 0 else shores[0]) * t
            lift = (0.03 + 0.62 * fall) * (1 - t * t) - 0.05 * t * t * (1 - fall) if k < 9 else -(0.25 + 0.45 * fall) * (1 - t * t)
            points.append(middle + np.stack([side[:, 0] * reach, np.zeros(n), side[:, 1] * reach], 1) + up * lift[:, None])
            uv.append(np.stack([np.full(n, t), seconds], 1))
            uv2.append(np.stack([fall, (shores[0] + shores[1]) * 0.5], 1))
            color.append(np.stack([foam, there, np.zeros(n), np.ones(n)], 1))
        count = 12
        points = np.stack(points, 1).reshape(-1, 3)
        uv, uv2, color = np.stack(uv, 1).reshape(-1, 2), np.stack(uv2, 1).reshape(-1, 2), np.stack(color, 1).reshape(-1, 4)
        ids = np.arange(n * count).reshape(n, count)
        tris = []
        for k in range(count):
            j = (k + 1) % count
            rows = np.arange(n - 1) if k < 8 else np.nonzero(np.maximum(fall[:-1], fall[1:]) > 0.02)[0]
            p, q, u, v = ids[rows, k], ids[rows, j], ids[rows + 1, k], ids[rows + 1, j]
            tris += [np.stack([p, v, q], 1), np.stack([p, u, v], 1)]
        mist = []
        for i in range(2, n - 1):
            if fall[i] <= 0.4 < fall[i - 1] and foam[i] > 0.35:  # it lands
                for k in range(5):
                    w = (k - 2) * 0.5
                    mist.append([line[i, 0] + side[i, 0] * w * shores[0][i], line[i, 2] + 0.35 + 0.25 * (k % 2), line[i, 1] + side[i, 1] * w * shores[0][i], 1.3 + 0.5 * (k % 3) + 0.5 * foam[i]])
        if into_sky:
            for k in range(9):
                i = int(np.searchsorted(s, s[-1] - 27 + 3.4 * k)) - 1
                w = (-1) ** k * 0.35 * shores[0][i]
                mist.append([line[i, 0] + side[i, 0] * w, line[i, 2], line[i, 1] + side[i, 1] * w, 2.6 + 0.75 * k])
        return (points.astype(np.float32), uv.astype(np.float32), uv2.astype(np.float32), color.astype(np.float32),
                np.vstack(tris).astype(np.int32), np.asarray(mist, np.float32).reshape(-1, 4))

    def sow(self, kind, count, wish, size, rng, steepest=0.7, sink=0.01):
        """Small plants wherever `wish` is high; they may stand close together."""
        w = (np.clip(wish, 0, 1) * (self.keep < 0.5) * (self.steep < steepest)).ravel()
        index = rng.choice(w.size, count, p=w / w.sum())
        x, z = self.x.flat[index] + rng.uniform(-0.5, 0.5, count), self.z.flat[index] + rng.uniform(-0.5, 0.5, count)
        self.flora[kind] = np.stack([x, self.at(self.h, x, z) - sink, z, rng.uniform(0, 2 * np.pi, count), rng.uniform(*size, count)], 1)

    # --- Colours ---

    def paint(self, soften=1.0):
        """What the ground is made of: from steepness, height and what the design asked for."""
        slope = self.slope()
        wob = fbm(self.x, self.z, 11, self.seed + 60, 4)
        rock = np.maximum(self.rock, step(0.75, 1.25, slope + wob * 0.35))
        near = blur(step(0.8, 1.2, slope), 1.8)
        gravel = np.maximum(self.gravel, np.clip(near * 1.5, 0, 0.9) * step(-0.1, 0.4, wob))
        dirt = np.maximum(self.dirt, 0.65 * step(0.42, 0.72, slope + wob * 0.25))
        moss = np.maximum(self.moss, self.wild_moss * step(0.18, 0.5, fbm(self.x, self.z, 34, self.seed + 61, 4)))
        inside = 1 - step(0.985, 1.0, self.edge)
        cover = 1 - np.clip(rock + dirt + gravel + self.mud, 0, 1)
        thin = mix(0.5, 1.0, step(-0.45, 0.1, fbm(self.x, self.z, 9, self.seed + 62, 3)))
        density = np.clip(cover * thin * inside * (1 - self.bare), 0, 1)
        # Hollows are darker: height compared with its surroundings.
        shade = np.clip(1 + (self.h - blur(self.h, 5.0)) * 0.10, 0.62, 1.0) * np.clip(1 + (self.h - blur(self.h, 1.6)) * 0.28, 0.7, 1.0)
        gz, gx = np.gradient(blur(self.h, 0.7) if soften else self.h)
        n = np.stack([-gx, np.ones_like(gx), -gz], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        byte = lambda *a: np.stack([np.clip(np.rint(v * 255), 0, 255) for v in a], -1).astype(np.uint8)
        self.blobs["splat"] = byte(dirt, moss, rock, gravel)
        self.blobs["extra"] = byte(n[..., 0] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5, self.mud, shade)
        self.blobs["grass"] = byte(density)[..., 0]
        self.density, self.steep = density, slope
        return rock

    # --- Writing ---

    def write(self, wall=16.0, depth=60.0, spikes=16):
        self.meta["radius"] = float(self.rims.max())
        self.meta["depth"] = float(wall + depth)
        self.blobs["heights"] = self.h.astype(np.float32)
        self.blobs["rims"] = self.rims.astype(np.float32)
        self._chunks()
        self._underside(wall, depth, spikes)
        self.meta["waters"], self.meta["falls"] = [], []
        for i, (level, wet) in enumerate(self.sheets):
            v, uv, t = self._water_mesh(level, wet)
            self.blobs.update({"w%dv" % i: v, "w%du" % i: uv, "w%di" % i: t})
            self.meta["waters"].append({"level": float(level), "key": "w%d" % i} | ({"spoiled": True} if i in getattr(self, "spoiled", []) else {}) | ({"tint": self.tinted[i]} if i in getattr(self, "tinted", {}) else {}))
        for level, wet, floor in self.cave_waters:
            keep, self.h = self.h, floor
            v, uv, t = self._water_mesh(level, wet)
            self.h = keep
            key = "w%d" % len(self.meta["waters"])
            self.blobs.update({key + "v": v, key + "u": uv, key + "i": t})
            self.meta["waters"].append({"level": float(level), "key": key, "cave": True})
        for i, (line, width) in enumerate(self.falls):
            v, uv, uv2, color, t, mist = self._stream(line, width)
            self.blobs.update({"r%dv" % i: v, "r%du" % i: uv, "r%dw" % i: uv2, "r%dc" % i: color, "r%dm" % i: mist, "r%di" % i: t})
            self.meta["falls"].append({"key": "r%d" % i} | ({"look": self.flows[i]} if i in self.flows else {}))
        if self.crusts:
            self.meta["crusts"] = []
        for i, (look, level, where, depth) in enumerate(self.crusts):
            keep = self.h
            if depth is not None:
                self.h = np.where(where > 0, level - depth, np.maximum(keep, level + 0.05))
            v, uv, t = self._water_mesh(level, (where > 0) & (self.h < level))
            self.h = keep
            self.blobs.update({"l%dv" % i: v, "l%du" % i: uv, "l%di" % i: t})
            self.meta["crusts"].append({"look": look, "level": level, "key": "l%d" % i})
        if "lava" in self.flows.values() or any(c[0] == "lava" for c in self.crusts):
            self.blobs["hot"] = self._heat().astype(np.float32)
        for kind, rows in self.things.items():
            self.blobs["t_" + kind] = np.asarray(rows, np.float32).reshape(-1, 5)  # x, y, z, turn, size
        self.meta["things"] = {k: len(v) for k, v in self.things.items()}
        # Small plants: ready-made rows for MultiMesh.buffer, sorted by squares of FLORA_CELL metres.
        rows, self.meta["flora"], first = [], [], 0
        for kind, plants in self.flora.items():
            x, y, z, turn, size = np.asarray(plants, float).reshape(-1, 5).T
            cell = np.floor(x / FLORA_CELL).astype(int) * 1000 + np.floor(z / FLORA_CELL).astype(int)
            order = np.argsort(cell, kind="stable")
            c, s, o = np.cos(turn) * size, np.sin(turn) * size, np.zeros(len(x))
            rows.append(np.stack([c, o, s, x, o, size, o, y, -s, o, c, z], 1)[order])
            names, begin, count = np.unique(cell[order], return_index=True, return_counts=True)
            for name, b, n in zip(names, begin, count):
                cx = int(np.round(name / 1000))
                self.meta["flora"].append([kind, cx, int(name - cx * 1000), int(first + b), int(n)])
            first += len(x)
        if rows:
            self.blobs["flora"] = np.vstack(rows).astype(np.float32)

        OUT.mkdir(parents=True, exist_ok=True)
        table, body, at = {}, [], 0
        for key, data in self.blobs.items():
            raw = data.tobytes()
            packed = zlib.compress(raw, 7)
            table[key] = [at, len(packed), len(raw)]
            body.append(packed)
            at += len(packed)
        self.meta["blobs"] = table
        head = json.dumps(self.meta, separators=(",", ":")).encode()
        path = OUT / (self.name + ".land")
        path.write_bytes(b"SKYL" + len(head).to_bytes(4, "little") + head + b"".join(body))
        tris = sum(len(self.blobs[c["keys"][0] + "i"]) for c in self.meta["chunks"])
        print("%s: %.1f MB, %d chunks, %d ground triangles near, %d things, radius %.0f" % (
            path.name, path.stat().st_size / 1e6, len(self.meta["chunks"]), tris, sum(map(len, self.things.values())), self.meta["radius"]))

    # --- A look from above, to judge a design without starting the game ---

    def picture(self, path, scale=3):
        from PIL import Image, ImageDraw
        gz, gx = np.gradient(self.h)
        light = np.clip((0.55 * -gx + 0.55 * -gz + 1) / np.sqrt(gx ** 2 + gz ** 2 + 1) / 1.25, 0.15, 1.3)
        c = np.empty((self.n, self.n, 3))
        c[:] = (104, 150, 74)
        s = self.blobs["splat"] / 255.0
        for i, color in ((1, (84, 132, 84)), (0, (150, 116, 84)), (3, (140, 132, 130)), (2, (112, 100, 122))):
            c = mix(c, np.array(color, float), s[..., i:i + 1])
        c = mix(c, np.array((80, 74, 66.0)), self.mud[..., None])
        c *= light[..., None]
        for level, wet in self.waters:
            c[wet] = mix(np.array((70, 170, 180.0)), np.array((24, 86, 120.0)), np.clip(level - self.h[wet], 0, 2.5)[:, None] / 2.5)
        for look, level, where, _ in self.crusts:
            c[(where > 0) & (self.h < level + 0.02)] = (255, 120, 30) if look == "lava" else (150, 205, 235)
        c[self.edge > 1] = (196, 214, 232)
        im = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).resize((self.n * scale,) * 2, Image.BICUBIC)
        d = ImageDraw.Draw(im)
        px = lambda x, z: ((x + self.half + 0.5) * scale, (z + self.half + 0.5) * scale)
        for line, _ in self.falls:
            d.line([px(p[0], p[1]) for p in line], fill=(120, 210, 230), width=scale * 2)
        colors = {"tree": (190, 70, 110), "green": (24, 96, 60), "pine": (12, 72, 66), "boulder": (70, 60, 84), "crystal": (60, 240, 250), "bush": (250, 90, 60), "cliff": (150, 138, 160), "big_boulder": (60, 50, 74), "big_crystal": (0, 255, 255)}
        for kind, rows in self.things.items():
            for x, _y, z, _t, size in np.asarray(rows, float).reshape(-1, 5):
                r = {"tree": 2.6, "green": 2.8, "pine": 1.8, "bush": 0.8, "crystal": 1.0, "cliff": 0.9}.get(kind, 1.2) * size * scale
                a, b = px(x, z)
                d.ellipse([a - r, b - r, a + r, b + r], fill=colors.get(kind, (255, 255, 0)))
        im.save(path)
