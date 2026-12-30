"""What the designs of the dunes, the frost and the ember isle have in common: no old middle, no docking side, ground that is
not turf, and landmarks that are set by hand. Everything else comes from kit.py."""
import numpy as np

from kit import Design
from land import blur, fbm, mix, near_line, noise, step


class Isle(Design):
    def __init__(self, name, chunks, seed, radius, bays=0.12):
        super().__init__(name, chunks, seed)
        self.set_rim(radius, bays, seed + 3)
        self.whole_rim = True
        self.wob = fbm(self.x, self.z, 46, seed + 1, 4)

    def roads(self, ways, steepest=0.36, wide=1.7, middle=-20):
        def place(px, pz):
            """A road does not climb before it has left the level ground of a place."""
            for name, p in self.places.items():
                if np.hypot(px - p[0], pz - p[2]) < 3:
                    return {"landing": 14, "dungeon": 16.5}.get(name, 9)
            return 3
        return super().roads(ways, steepest, wide, middle, place)

    def cliffs(self, *args, open_rim=0.0, **more):
        """`open_rim`: how much of the shore is free of rocks, 0 to 1."""
        before = self.r  # only there to keep the old middle of the other islands free
        self.r = self.r + 60
        super().cliffs(*args, **more)
        self.r = before
        kind = more.get("kind", "cliff")
        rows = []
        for row in self.things[kind]:
            turn = np.arctan2(row[2], row[0])
            if self.at(self.edge, row[0], row[2]) > 0.95:
                gap = float(fbm(np.array([np.cos(turn) * 3.0]), np.array([np.sin(turn) * 3.0]), 1.0, self.seed + 77, 2)[0])
                if gap < open_rim * 0.9 - 0.45:
                    continue
                row[1] -= 0.9 * row[4]  # not like a wall
            rows.append(row)
        self.things[kind] = rows

    def spill(self, look, turn, wide, level=None):
        """Sand or lava that runs over the edge in this direction."""
        x, z = self.rim_at(turn, 0.90)
        level = float(self.at(self.h, x, z)) if level is None else level
        line = self.over_the_edge(x, z, level, turn)
        ground = self.at(self.h, line[:, 0], line[:, 1])
        on = np.hypot(line[:, 0], line[:, 1]) < self.rim(np.arctan2(line[:, 1], line[:, 0])) * 0.985
        line[:, 2] = np.where(on, ground + 0.06, np.minimum(line[:, 2], ground + 0.02))
        self.flow(look, line, np.full(len(line), float(wide)))
        return line

    def outlet_bridges(self):
        """Not the wooden ones of the other islands."""
        for b in self.bridges:
            near = self.things.setdefault(self.name + "_bridge", [])
            if all(np.hypot(b[0] - a[0], b[2] - a[2]) > 5 for a in near):
                near.append(b)
        self.bridges = []

    def pan(self, name, x, z, height, inner, outer):
        """A level place with an even border: for what is built there."""
        self.h = mix(self.h, height, step(outer, inner, self.far(x, z) + self.fine))
        self.places[name] = [float(x), float(height), float(z)]

    def mound(self, x, z, radius, slope, top):
        """Raises the ground to `top` around a place, with sides of this slope."""
        far = self.far(x, z) + self.wob * 6
        self.h = np.maximum(self.h, top - np.maximum(far - radius, 0) * slope)

    def put(self, kind, x, z, turn=0.0, size=1.0, sink=0.2, room=None):
        """One thing at one place. Its foot goes to the lowest ground around it, `room` metres wide."""
        around = [float(self.at(self.h, x + np.cos(a) * (room or 0.5), z + np.sin(a) * (room or 0.5))) for a in np.linspace(0, 6.28, 9)]
        self.things.setdefault(kind, []).append([float(x), min(around) - sink, float(z), float(turn), float(size)])
        self.taken = np.vstack([self.taken, [x, z, (room or 1.0) + 1.0]])

    def paint(self, loose=0.0, soften=1.0, thin=0.0):
        """As in land.py, but steep ground that is `loose` (sand, snow, ash) stays what it is: no earth, no rock."""
        slope = self.slope()
        firm = 1 - np.clip(loose, 0, 1)
        wob = fbm(self.x, self.z, 11, self.seed + 60, 4)
        rock = np.maximum(self.rock, step(0.75, 1.15, slope + wob * 0.3) * firm)
        near = blur(step(0.9, 1.3, slope) * firm, 2.2)
        gravel = np.maximum(self.gravel, np.clip(near * 1.6, 0, 0.9) * step(-0.25, 0.3, wob))
        dirt, moss = self.dirt, self.moss
        inside = 1 - step(0.985, 1.0, self.edge)
        cover = 1 - np.clip(rock + dirt + gravel, 0, 1)
        density = np.clip(cover * inside * (1 - self.bare), 0, 1)
        shade = np.clip(1 + (self.h - blur(self.h, 5.0)) * 0.10, 0.62, 1.0) * np.clip(1 + (self.h - blur(self.h, 1.6)) * 0.28, 0.7, 1.0)
        shade = mix(shade, np.clip(1 + (self.h - blur(self.h, 6.0)) * 0.05, 0.80, 1.0), np.clip(loose, 0, 1))
        gz, gx = np.gradient(blur(self.h, 0.7) if soften else self.h)
        n = np.stack([-gx, np.ones_like(gx), -gz], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        out = step(0.996, 1.008, self.edge)[..., None]  # the border hangs down: there it is rock that looks outwards
        n = mix(n, np.stack([self.x / np.maximum(self.r, 1), np.full_like(self.x, 0.15), self.z / np.maximum(self.r, 1)], -1), out)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        rock = np.maximum(rock, out[..., 0])
        dirt, moss, gravel = (v * (1 - out[..., 0]) for v in (dirt, moss, gravel))
        byte = lambda *a: np.stack([np.clip(np.rint(v * 255), 0, 255) for v in a], -1).astype(np.uint8)
        self.blobs["splat"] = byte(dirt, moss, rock, gravel)
        self.blobs["extra"] = byte(n[..., 0] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5, self.mud, shade)
        self.blobs["grass"] = byte(density)[..., 0]
        self.density, self.steep = density, slope
        return rock

    def judge(self):
        """What the rules ask for, in numbers."""
        steep = {}
        for name, line in self.meta["ways"].items():
            p = np.array(line)
            on = self.at(self.h, p[:, 0], p[:, 1])
            d = np.hypot(np.diff(p[:, 0]), np.diff(p[:, 1]))
            steep[name] = "%.0f deg, off %.1f" % (np.degrees(np.arctan((np.abs(np.diff(on)) / np.maximum(d, 0.1)).max())), np.abs(on - p[:, 2]).max())
        print("    roads", steep)
        for name, r in (("landing", 14), ("gate", 8), ("dungeon", 15)):
            x, y, z = self.places[name]
            near = self.far(x, z) < r
            things = [k for k, rows in self.things.items() for t in rows if np.hypot(t[0] - x, t[2] - z) < (18 if name == "landing" else r)]
            print("    %s: %.2f m uneven, things on it: %s" % (name, np.ptp(self.h[near]), things))
            if np.ptp(self.h[near]) > 0.8:
                for what in (np.argmin, np.argmax):
                    i = what(np.where(near, self.h, 1e9 if what is np.argmin else -1e9))
                    print("        %.1f m high at %d, %d" % (self.h.flat[i], self.x.flat[i], self.z.flat[i]))
        a, b = self.places["landing"], self.places["gate"]
        print("    landing to gate %.0f m; rim %.0f to %.0f m" % (np.hypot(a[0] - b[0], a[2] - b[2]), self.rims.min(), self.rims.max()))


def signed(x, z, line):
    """Distance to a line, below 0 on its left side, and the place along it."""
    far, index = near_line(x, z, line)
    ahead = np.minimum(index + 1, len(line) - 1)
    back = np.maximum(ahead - 1, 0)
    dx, dz = line[ahead, 0] - line[back, 0], line[ahead, 1] - line[back, 1]
    side = dx * (z - line[index, 1]) - dz * (x - line[index, 0])
    return np.where(side < 0, -far, far), index


def dunes(x, z, wind, long, high, seed):
    """Transverse dunes: a gentle side towards the wind, a sharp crest, a steep lee. `high` is a function of a noise -1..1."""
    c, s = np.cos(wind), np.sin(wind)
    u, v = x * c + z * s, -x * s + z * c
    t = (u + 26 * fbm(u * 0.5, v, 95, seed, 3) + 5 * fbm(x, z, 34, seed + 1, 3)) / long
    crest, f = np.floor(t), t - np.floor(t)
    top = 0.73
    shape = np.where(f < top, (f / top) ** 1.5, 1 - (f - top) / (1 - top))
    return shape * high(noise(crest * 3.7 + 0.5, v / 70 + crest * 0.37, seed + 2))
