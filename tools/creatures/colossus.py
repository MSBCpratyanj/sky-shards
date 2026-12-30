"""Helpers for creatures of 5 to 9 metres (bosses): the surfaces of kit.py made coarser, and shapes that the big ones share.
Use  from colossus import *  in place of  from kit import *  and call big(k) first."""
import kit
from kit import *
from kit import _bm
from riftclaw import lit, chip, limb, shard, blade, kit_bm, almond

_plain = kit.material


def big(k, factor=2.0, texture=2048):
    """Cells, edges and grain grow with the creature; the shade in the corners reaches further."""
    k.texture = texture
    for o in KINDS.values():
        if o.get('_big'): continue
        for key in ('cell', 'width'): o[key] = o[key] * factor
        o['noise'] = o['noise'] / factor ** .7; o['fine'] = o.get('fine', .001) * factor * .8; o['_big'] = 1
        if 'dome' in o: o['dome'] *= factor
    def material(kind):
        m = _plain(kind)
        for n in m.node_tree.nodes:
            if n.type == 'AMBIENT_OCCLUSION': n.inputs['Distance'].default_value = .45 * factor
        return m
    kit.material = material


def polar(angle, r=1.0, z=0.0):
    """Around the upright axis: 0 = ahead (+Y), 90 = to its right (+X)."""
    a = math.radians(angle); return V(math.sin(a) * r, math.cos(a) * r, z)


def roots(path, radii, strands=3, twist=1.4, sides=5, rings=14, seed=0, bump=.10, spread=.62):
    """Limb of several strands that wind around each other. M.t 0..1 along it."""
    r = np.random.default_rng(seed + 50); c = curve([np.concatenate([V(p), [q]]) for p, q in zip(path, radii)], rings); pos, rad = c[:, :3], c[:, 3]
    way = np.gradient(pos, axis=0); side = None; F = []
    for i in range(rings):
        w = unit(way[i])
        if side is None:
            side = np.cross(w, V(0, 0, 1)); side = np.cross(w, V(0, 1, 0)) if np.linalg.norm(side) < .1 else side
        side = unit(side - w * (side @ w)); F.append((side, np.cross(side, w)))
    out, ts = [], []
    for s in range(strands):
        a0 = 2 * math.pi * s / strands + r.uniform(-.3, .3); q = []; g = r.uniform(.8, 1.15)
        for i in range(rings):
            a = a0 + twist * 2 * math.pi * i / rings; d = F[i][0] * math.cos(a) + F[i][1] * math.sin(a)
            q.append(pos[i] + d * rad[i] * spread * (1 - .5 * (i / (rings - 1)) ** 4))
        m = tube(q, [max(rad[i] * g * .62 * (1 + bump * math.sin(i * 1.9 + s * 2)), .004) for i in range(rings)], sides, rings); out.append(m); ts.append(m.t)
    m = join(out); m.t = np.concatenate(ts); return m


def shelf(angle, spread, a, b, sag=.3, thick=.10, ruffle=.10, waves=3, rows=11, cols=13, seed=0, curl=.10, round_=.35, bow=0.0):
    """Fan shaped cap of a bracket fungus around the upright axis. a, b = (radius, height) of its root and its rim.
    Returns top (with .t from root to rim), underside and lamellae below."""
    r = np.random.default_rng(seed); ph = r.uniform(0, 6.28, 4); A = np.linspace(-1, 1, cols); T = np.linspace(0, 1, rows)
    def at(u, t, down=0.0):
        reach = 1 - round_ * abs(u) ** 2.6 * .5 + .035 * math.sin(u * 5 + ph[0]) + .02 * math.sin(u * 11 + ph[1])
        q = t * reach; R = a[0] + (b[0] - a[0]) * q; z = a[1] + (b[1] - a[1]) * (q ** 1.7 * (1 - sag) + q * sag)
        z += ruffle * t ** 2.2 * math.sin(u * math.pi * waves + ph[2]) + bow * (1 - abs(u) ** 2) * t * .5 - curl * smooth(.86, 1, t)
        R -= curl * .35 * smooth(.92, 1, t)
        return polar(angle + spread * .5 * u * (1 - .18 * (1 - t)), R, z - down)
    v = [at(u, t) for t in T for u in A]; f = [(j * cols + i, j * cols + i + 1, (j + 1) * cols + i + 1, (j + 1) * cols + i) for j in range(rows - 1) for i in range(cols - 1)]
    top = M(v, f); top.t = np.repeat(T, cols)
    n2 = max(rows // 2, 4); T2 = np.linspace(0, 1, n2)
    v = [at(u, t, thick * (1 - t * .75) if 0 < abs(u) < 1 or t < 1 else 0) for t in T2 for u in A]
    f = [(j * cols + i, (j + 1) * cols + i, (j + 1) * cols + i + 1, j * cols + i + 1) for j in range(n2 - 1) for i in range(cols - 1)]
    under = M(v, f); under.t = np.repeat(T2, cols)
    def gills(count, depth, glow_rows=6):
        ms = []
        for u in np.linspace(-.93, .93, count):
            S = np.linspace(.02, .93, glow_rows); v, t = [], []
            for s in S:
                p = at(u, s, thick * (1 - s * .75) - .01); v += [p, p - V(0, 0, depth * math.sin(math.pi * min(1, .25 + s * .72)))]; t += [s, s]
            m = M(v, [(i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1) for i in range(glow_rows - 1)]); m.t = np.array(t); ms.append(m)
        m = join(ms); return m
    return top, under, gills, at


def bands(t, stops, seed=0, wobble=.0, v=None):
    """Colours in rings, like on a bracket fungus."""
    r = np.random.default_rng(seed); q = np.asarray(t, float)
    if wobble and v is not None: q = q + wobble * np.sin(v[:, 0] * 3.1 + r.uniform(0, 6)) * np.sin(v[:, 1] * 2.7 + r.uniform(0, 6)) * q
    cols = np.array([rgb(s[1]) for s in stops]); return np.stack([np.interp(q, [s[0] for s in stops], cols[:, i]) for i in range(3)], 1)


_shoot = kit.shoot


def shoot(path, k, objects, shown, angle=0, **kw):
    """FOCUS=x0,y0,z0,x1,y1,z1 in the environment looks only at that box, ONLY=a,b shows only those meshes."""
    q = os.environ.get('FOCUS', '')
    if q: q = [float(x) for x in q.split(',')]; kw['box_'] = [q[:3], q[3:]]
    _shoot(path, k, objects, os.environ['ONLY'].split(',') if os.environ.get('ONLY') else shown, angle, **kw)

kit.shoot = shoot

_report = kit.report


def report(k, objects):
    """Also says which bones and surfaces have most of the triangles."""
    n = {}
    for p in k.parts:
        key = (p['kind'], sorted(p['weights'])[0].rstrip('0123456789')); n[key] = n.get(key, 0) + sum(len(f) - 2 for f in p['mesh'].f)
    print('REPORT most:', sorted(n.items(), key=lambda q: -q[1])[:14]); return _report(k, objects)

kit.report = report
KINDS['flesh'] = dict(cell=.5, crease=0, jitter=.05, tilt=.04, noise=7, grain=.24, stretch=(1, 1, .16), edge=.25, width=.010, rough=.58, fine=.003)


# ---------------------------------------------------------------- the sea

def branch(k, p, d, L, w, depth, colors, bone, seed=0, glow=.2, open_=30, up=.22, top=None):
    """Branching coral. colors = foot, tips."""
    q = np.random.default_rng(seed); top = top or depth; p, d = V(p), unit(d); e = p + d * L; t0 = 1 - depth / max(top, 1); t1 = 1 - max(depth - 1, 0) / max(top, 1)
    a, b = mix(colors[0], colors[1], t0 * .8), mix(colors[0], colors[1], min(1, t1 * .8 + (.2 if depth == 0 else 0)))
    m = tube([p - d * w * .4, (p + e) / 2 + q.normal(0, L * .07, 3), e], [w, w * .82, w * .70 if depth else w * .35], 5 if depth else 4, 4 if depth else 3)
    k.add(m, mix(a, b, m.t), 'skin', bone, smooth=True, glow=glow * t0)
    if depth:
        for s in (-1, 1) if depth < top or top < 3 else (-1, 0, 1):
            ax = unit(np.cross(d, q.normal(size=3))); branch(k, e - d * w * .3, unit(rot(ax, s * q.uniform(open_ * .65, open_ * 1.15)) @ d + V(0, 0, up)), L * q.uniform(.62, .84), w * .70, depth - 1, colors, bone, seed * 3 + s + 2, glow, open_, up, top)


def lathe(prof, sides, at=(0, 0, 0), up=(0, 0, 1), wob=0.0, seed=0, start=0.0):
    """Body of revolution from (radius, height) pairs. M.t = index of the ring, 0..1."""
    r = np.random.default_rng(seed); v = []
    for R, z in prof:
        for i in range(sides): a = 2 * math.pi * (i + start) / sides; q = 1 + r.uniform(-wob, wob); v.append((R * q * math.cos(a), R * q * math.sin(a), z))
    f = [(j * sides + i, j * sides + (i + 1) % sides, (j + 1) * sides + (i + 1) % sides, (j + 1) * sides + i) for j in range(len(prof) - 1) for i in range(sides)]
    m = kit_bm(M(v, f)).at(frame(at, up)); m.t = np.repeat(np.linspace(0, 1, len(prof)), sides); return m


def barnacles(k, spots, bone, seed=0, size=.12, color='#e9d9c0'):
    r = np.random.default_rng(seed); ms, cs = [], []
    for p, n in spots:
        s = size * r.uniform(.6, 1.4); m = lathe([(1.0 * s, -.1 * s), (.80 * s, .45 * s), (.52 * s, .95 * s), (.38 * s, .92 * s), (.30 * s, .35 * s)], 7, p, unit(V(n) + r.normal(0, .12, 3)), .08, int(r.integers(9999)))
        ms.append(m); cs.append(mix(color, '#7a5a60', np.where(m.t > .8, .9, .25 * (1 - m.t))))
    k.add(join(ms), np.vstack(cs), 'bone', bone, smooth=False)
