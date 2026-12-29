"""Caves in an island: rooms and tunnels with a level floor, carved out of the ground as a volume.

Chunks with a cave in them get a mesh from surface nets instead of the plain height grid. Vertex colours tell the shader:
r = inside a cave (1) or outside (0), g = how damp and overgrown, a = how much light of the sky gets there.
"""
import numpy as np

from land import CHUNK, blur, fbm, near_line, noise, step


class Caves:
    def __init__(self, island):
        self.I = island
        self.parts = []
        self.lakes = []

    def room(self, x, z, floor, wide, long, high):
        self.parts.append(("room", x, z, floor, wide, long, high))

    def tunnel(self, points):
        """points: x, z, floor, half width, height."""
        rows = np.array(points, float)
        far = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(rows[:, :2], axis=0).T))])
        t = np.linspace(0, far[-1], int(far[-1]) + 2)
        line = np.stack([np.interp(t, far, rows[:, i]) for i in range(5)], 1)
        k = np.ones(7) / 7
        for i in (0, 1, 2):
            line[:, i] = np.convolve(np.pad(line[:, i], 3, mode="edge"), k, "valid")
        self.parts.append(("tunnel", line))
        return [[round(float(v), 2) for v in p[:3]] for p in line[::3]]

    def shaft(self, x, z, low, radius):
        self.parts.append(("shaft", x, z, low, radius))

    def lake(self, x, z, radius, level, deep=0.9):
        self.lakes.append((x, z, radius, level, deep))

    def plan(self, x, z):
        """For grids of places: per part the numbers that do not depend on the height."""
        rows = []
        for part in self.parts:
            if part[0] == "room":
                _, px, pz, floor, wide, long, high = part
                rows.append((np.hypot((x - px) / wide, (z - pz) / long), floor + self.uneven(x, z), high, min(wide, long, high)))
            elif part[0] == "tunnel":
                far, index = near_line(x, z, part[1])
                line = part[1][index]
                rows.append((far / line[..., 3], line[..., 2] + self.uneven(x, z) * 0.6, line[..., 4], np.minimum(line[..., 3], line[..., 4])))
            else:
                rows.append((np.hypot(x - part[1], z - part[2]) - part[4], part[3], None, None))
        return rows

    def uneven(self, x, z):
        y = fbm(x, z, 7, self.I.seed + 70, 3) * 0.35
        for lx, lz, r, level, deep in self.lakes:
            far = np.hypot(x - lx, z - lz) / (r * (1 + 0.3 * fbm(x, z, 11, self.I.seed + 71, 2)))
            y = y - (deep + 0.55) * step(1.05, 0.6, far)
        return y

    def void(self, rows, x, z, y):
        """Below 0 inside a cave, at one height `y`."""
        rough = fbm(x + y * 0.8, z + y * 0.55, 8.5, self.I.seed + 72, 4) * 2.4 + noise(np.floor((y + fbm(x, z, 20, self.I.seed + 73, 2) * 5) / 2.2) * 5.3 + 0.5, x * 0.02 + z * 0.025, self.I.seed + 74) * 0.9 - 0.3
        best = np.full(x.shape, 50.0)
        for flat, floor, high, small in rows:
            if high is None:
                best = np.minimum(best, np.maximum(flat + rough * 0.5, floor - y))
                continue
            up = np.maximum(y - floor, 0) / high
            q = (np.sqrt(flat ** 2 + up ** 2) - 1) * small + rough * np.clip(small / 9.0, 0.35, 1.0)
            best = np.minimum(best, np.maximum(q, floor - y))
        return best

    def floor(self, x, z):
        """The lowest cave floor below each place, or nan; and how high the cave is there."""
        low, high = np.full(np.shape(x), np.nan), np.zeros(np.shape(x))
        for flat, floor, h, small in self.plan(x, z):
            if h is None:
                continue
            inside = flat < 0.80
            take = inside & (np.isnan(low) | (floor < np.nan_to_num(low, nan=1e9)))
            low = np.where(take, floor, low)
            high = np.where(take, h, high)
        return low, high

    def roof(self, more=3.5):
        """Raises the ground so that every room has rock above it. Tunnels may come out where the ground is low."""
        I = self.I
        for part in self.parts:
            if part[0] == "room":
                _, px, pz, floor, wide, long, high = part
                far = np.hypot((I.x - px) / (wide + 3), (I.z - pz) / (long + 3))
                top = floor + (high + more) * np.sqrt(np.clip(1.25 - far ** 2, 0, 1))
                I.h = np.where(far < 1.1, np.maximum(I.h, top), I.h)

    def carve(self, low=-18):
        """Makes the meshes. Afterwards I.h is the ground one can stand on where a cave comes out into the open."""
        I = self.I
        hd = I.h.copy()
        gz, gx = np.gradient(hd)
        lean = np.sqrt(1 + gx ** 2 + gz ** 2)
        rows = self.plan(I.x, I.z)
        near = np.min([r[0] / (1 if r[2] is not None else 6) for r in rows], 0)
        count = (I.n - 1) // CHUNK
        chosen = [(cx, cz) for cz in range(count) for cx in range(count) if (near[cz * CHUNK:cz * CHUNK + CHUNK + 1, cx * CHUNK:cx * CHUNK + CHUNK + 1] < 1.5).any()]
        x0, x1 = min(c[0] for c in chosen) * CHUNK - 4, (max(c[0] for c in chosen) + 1) * CHUNK + 5
        z0, z1 = min(c[1] for c in chosen) * CHUNK - 4, (max(c[1] for c in chosen) + 1) * CHUNK + 5
        cut = (slice(z0, z1), slice(x0, x1))
        gx_, gz_ = I.x[cut], I.z[cut]
        ys = np.arange(low, int(hd[cut].max()) + 4)
        rows = self.plan(gx_, gz_)
        empty = np.stack([self.void(rows, gx_, gz_, float(y)) for y in ys]).astype(np.float32)  # y, z, x
        ground = np.stack([(hd[cut] - y) / lean[cut] for y in ys]).astype(np.float32)
        solid = np.minimum(np.clip(ground, -4, 4), np.clip(empty, -4, 4))
        solid[0] = 4.0
        # Light creeps in from outside.
        air = solid < 0
        light = np.where(air & (ground < 0), 1.0, 0.0).astype(np.float32)
        for _ in range(46):
            spread = light.copy()
            for axis in range(3):
                spread = np.maximum(spread, np.maximum(np.roll(light, 1, axis), np.roll(light, -1, axis)) * 0.945)
            light = np.where(air, spread, 0)
        for axis in range(3):  # onto the walls
            light = np.maximum(light, np.maximum(np.roll(light, 1, axis), np.roll(light, -1, axis)) * 0.97)
        inside = ((empty < 1.2) & (ground > 0.3)).astype(np.float32)
        self.origin = np.array([x0 - I.half, low, z0 - I.half], float)
        names = {}
        for by in (1, 2, 4):
            grid = solid if by == 1 else _smaller(solid, by)
            v, q, n = nets(grid)
            at = v * by + self.origin
            tint = np.stack([_pick(inside, v * by), step(-0.1, 0.35, fbm(at[:, 0], at[:, 2], 9, I.seed + 75, 3)), np.zeros(len(v)), np.clip(_pick(light, v * by), 0.03, 1)], 1)
            middle = at[q].mean(1)
            for cx, cz in chosen:
                a, b = cx * CHUNK - I.half, cz * CHUNK - I.half
                # Neighbours overlap a little: they may show another level of detail, whose quads end somewhere else.
                e = 0.6 * by
                some = (middle[:, 0] >= a - e) & (middle[:, 0] < a + CHUNK + e) & (middle[:, 2] >= b - e) & (middle[:, 2] < b + CHUNK + e)
                r = np.hypot(middle[:, 0], middle[:, 2])
                some &= r < I.rim(np.arctan2(middle[:, 2], middle[:, 0]))
                self._piece(names, cx, cz, by, at, q[some], n, tint)
        I.deep = names
        # What stands on the ground where the cave is open to the sky.
        level = np.clip(np.rint(hd[cut] - low).astype(int) - 1, 0, len(ys) - 1)
        open_ = np.take_along_axis(empty, level[None], 0)[0] < 0.4
        floor, _ = self.floor(gx_, gz_)
        top = I.h[cut].copy()
        I.h[cut] = np.where(open_ & ~np.isnan(floor), np.minimum(floor, top), top)
        self.open = np.zeros_like(I.h)
        self.open[cut] = blur(open_.astype(float), 1.0) > 0.05
        I.keep = np.maximum(I.keep, self.open)
        # How dark it is, for the light of the sky and for the game: every 4 m.
        block = light[: len(ys) // 4 * 4, : light.shape[1] // 4 * 4, : light.shape[2] // 4 * 4]
        block = np.where(air[: block.shape[0], : block.shape[1], : block.shape[2]], block, np.nan)
        s = block.shape
        block = block.reshape(s[0] // 4, 4, s[1] // 4, 4, s[2] // 4, 4)
        full = np.isnan(block).all(axis=(1, 3, 5))
        mean = np.where(full, 0.0, np.nanmean(np.where(full[:, None, :, None, :, None], 0.0, block), axis=(1, 3, 5)))
        I.blobs["dark"] = np.clip(np.rint((1 - mean) * 255), 0, 255).astype(np.uint8)
        I.meta["dark"] = {"from": [float(v) for v in self.origin], "size": [s[2] // 4, s[0] // 4, s[1] // 4]}
        for lx, lz, r, water, deep in self.lakes:
            ground_ = self.uneven(I.x, I.z)
            f, _ = self.floor(I.x, I.z)
            wet = (np.hypot(I.x - lx, I.z - lz) < r * 1.5) & (np.nan_to_num(f, nan=99) < water)
            I.cave_waters.append((water, wet, np.nan_to_num(f, nan=water)))
            del ground_

    def _piece(self, names, cx, cz, by, at, quads, normals, tint):
        if not len(quads):
            return
        used, index = np.unique(quads, return_inverse=True)
        q = index.reshape(-1, 4)
        p, n, c = at[used], normals[used], tint[used]
        # The shorter diagonal.
        flip = np.linalg.norm(p[q[:, 0]] - p[q[:, 2]], axis=1) > np.linalg.norm(p[q[:, 1]] - p[q[:, 3]], axis=1)
        tris = np.where(flip[:, None], q[:, [0, 1, 3, 1, 2, 3]], q[:, [0, 1, 2, 0, 2, 3]]).reshape(-1, 3)
        # Open edges get a lip into the rock, against cracks between levels of detail.
        edges = np.concatenate([q[:, [0, 1]], q[:, [1, 2]], q[:, [2, 3]], q[:, [3, 0]]])
        key = np.sort(edges, 1)
        _, first, times = np.unique(key[:, 0].astype(np.int64) * len(p) + key[:, 1], return_index=True, return_counts=True)
        rim = edges[first[times == 1]]
        ring, where = np.unique(rim, return_inverse=True)
        where = where.reshape(-1, 2) + len(p)
        p2 = np.vstack([p, p[ring] - n[ring] * (1.0 + by * 0.8)])
        lip = np.concatenate([np.stack([rim[:, 1], rim[:, 0], where[:, 0]], 1), np.stack([rim[:, 1], where[:, 0], where[:, 1]], 1)])
        name = "d%d_%d_%d" % (cx, cz, by)
        B = self.I.blobs
        B[name + "v"] = p2.astype(np.float32)
        B[name + "n"] = np.vstack([n, n[ring]]).astype(np.float32)
        B[name + "c"] = np.clip(np.rint(np.vstack([c, c[ring]]) * 255), 0, 255).astype(np.uint8)
        B[name + "i"] = np.vstack([tris, lip]).astype(np.int32)
        if by == 1:
            B[name + "s"] = p[tris].reshape(-1, 3).astype(np.float32)
        names.setdefault((cx, cz), {})[by] = name


def _smaller(grid, by):
    k = [np.arange(0, s, by) for s in grid.shape]
    soft = grid
    for axis in range(3):
        soft = (np.roll(soft, 1, axis) + 2 * soft + np.roll(soft, -1, axis)) / 4
    return soft[np.ix_(*k)]


def _pick(grid, v):
    i = np.clip(np.rint(v).astype(int), 0, np.array(grid.shape)[[2, 0, 1]] - 1)
    return grid[i[:, 1], i[:, 2], i[:, 0]]


def nets(d):
    """Surface nets of d (y, z, x), solid where d > 0. Returns points (x, y, z), quads and normals; front faces are clockwise."""
    s = d > 0
    ny, nz, nx = d.shape
    corners = [(a, b, c) for a in (0, 1) for b in (0, 1) for c in (0, 1)]
    cut = lambda g, o: g[o[0]:ny - 1 + o[0], o[1]:nz - 1 + o[1], o[2]:nx - 1 + o[2]]
    count = sum(cut(s, o).astype(np.int8) for o in corners)
    cells = np.nonzero((count > 0) & (count < 8))
    ids = np.full((ny - 1, nz - 1, nx - 1), -1, np.int32)
    ids[cells] = np.arange(len(cells[0]))
    total, many = np.zeros((len(cells[0]), 3)), np.zeros(len(cells[0]))
    value = {o: d[cells[0] + o[0], cells[1] + o[1], cells[2] + o[2]] for o in corners}
    for a in corners:
        for axis in range(3):
            if a[axis]:
                continue
            b = tuple(1 if i == axis else a[i] for i in range(3))
            va, vb = value[a], value[b]
            hit = (va > 0) != (vb > 0)
            t = np.where(hit, va / np.where(hit, va - vb, 1), 0)
            point = np.stack([np.full(len(va), float(v)) for v in a], 1)
            point[:, axis] = t
            total += point * hit[:, None]
            many += hit
    points = total / many[:, None] + np.stack(cells, 1)
    gy, gz, gx = np.gradient(d)
    at = np.rint(points).astype(int)
    n = -np.stack([g[at[:, 0], at[:, 1], at[:, 2]] for g in (gx, gy, gz)], 1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
    p = points[:, [2, 0, 1]]
    quads = []
    for axis in range(3):
        u, v = [i for i in range(3) if i != axis]
        lo = [slice(1, -1)] * 3
        lo[axis] = slice(0, -1)
        hi = list(lo)
        hi[axis] = slice(1, None)
        a, b = s[tuple(lo)], s[tuple(hi)]
        for turn in (False, True):
            where = np.stack(np.nonzero((a & ~b) if turn else (~a & b)), 1)
            if not len(where):
                continue
            where = where + [0 if i == axis else 1 for i in range(3)]
            def cell(du, dv):
                c = where.copy()
                c[:, u] -= du
                c[:, v] -= dv
                return ids[c[:, 0], c[:, 1], c[:, 2]]
            q = np.stack([cell(1, 1), cell(0, 1), cell(0, 0), cell(1, 0)], 1)
            q = q[(q >= 0).all(1)]
            # Clockwise seen from outside the rock. All quads between the same two neighbours turn the same way, so the
            # many decide: a single one may be too crooked to tell, and would be a hole.
            face = np.cross(p[q[:, 1]] - p[q[:, 0]], p[q[:, 2]] - p[q[:, 0]])
            quads.append(q[:, ::-1] if np.median((face * n[q].sum(1)).sum(1)) > 0 else q)
    return p, np.concatenate(quads), n
