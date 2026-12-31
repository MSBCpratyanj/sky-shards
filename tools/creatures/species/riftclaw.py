"""Riftclaw, a mantis of dark chitin. The faceted helpers at the top are also used by the other hostile species."""
from sculpt import *
from kit import _bm
import sculpt

# ---------------------------------------------------------------- faceted helpers

def lit(dark, light, lo=-.6, hi=.8):
    """Colour by how much a surface looks up."""
    return lambda v, n: mix(dark, light, smooth(lo, hi, n[:, 2]))

def chip(m, amount=.01, seed=0):
    """Small random dents, so that flat faces catch the light differently."""
    r = np.random.default_rng(int(seed) % 99991); o = m.copy(); o.v = o.v + r.uniform(-amount, amount, o.v.shape); return o

def limb(points, radii, sides=6, rings=None, dent=.008, seed=0, **kw):
    return chip(tube(points, radii, sides, rings or len(points) * 2, **kw), dent, seed)

def shard(at, way, up, length, width, thick=.05, seed=0, bevel=.006, ridge=1.0, blunt=0.0):
    """Pointed scale with a ridge: starts at `at`, points along `way`, its outer side looks along `up`."""
    r = np.random.default_rng(int(seed) % 99991); w, l = width / 2, length; j = lambda a: a * r.uniform(.9, 1.1)
    p = [(-w * j(.62), 0, 0), (w * j(.62), 0, 0), (-w * j(1), l * j(.36), 0), (w * j(1), l * j(.36), 0),
         (-w * j(.66), l * j(.72), 0), (w * j(.66), l * j(.72), 0), (w * r.uniform(-.1, .1) - w * blunt, l, 0), (w * blunt, l, .001),
         (0, l * .02, thick * .7), (w * r.uniform(-.15, .15), l * j(.42), thick * ridge), (w * r.uniform(-.1, .1), l * .75, thick * ridge * .7),
         (-w * .5, l * .10, -thick * .5), (w * .5, l * .10, -thick * .5), (0, l * .6, -thick * .5)]
    y = unit(way); z = unit(V(up) - y * (V(up) @ y)); fr = np.eye(4)
    fr[:3, 0], fr[:3, 1], fr[:3, 2], fr[:3, 3] = np.cross(y, z), y, z, V(at)
    return hull(p, bevel).at(fr)

def blade(points, widths, thicks, across, rings=10, dent=0.0, seed=0, ridge=.15):
    """Curved blade, horn or fin with a sharp front and back edge. widths = half widths along `across`. M.t 0..1."""
    c = curve([np.concatenate([V(p), [w, t]]) for p, w, t in zip(points, widths, thicks)], rings)
    pos, way = c[:, :3], np.gradient(c[:, :3], axis=0); v, f, t = [], [], []
    for i in range(rings):
        d = unit(way[i]); a = unit(V(across) - d * (V(across) @ d)); s = np.cross(d, a); w, h = max(c[i, 3], .001), max(c[i, 4], .001)
        for x, y in ((1, 0), (ridge, 1), (-1, 0), (ridge, -1)): v.append(pos[i] + a * w * x + s * h * y); t.append(i / (rings - 1))
    for i in range(rings - 1):
        for s in range(4):
            a, b = i * 4 + s, i * 4 + (s + 1) % 4; f.append((a, a + 4, b + 4, b))
    f += [(0, 1, 2, 3), tuple(range((rings - 1) * 4, rings * 4))[::-1]]
    m = M(v, f); m.t = np.array(t)
    return chip(m, dent, seed) if dent else m

def outward(m):
    """Faces turned so that they look outwards."""
    return kit_bm(m)

def kit_bm(m):
    def work(bm): bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    t = m.t; o = _bm(m, work); o.t = t
    return o

def crack(k, points, width=.022, color='#45f0ee', bone='body', seed=0, jag=.03, glow=1.0, lift=.004, step=.07):
    """Glowing crack that lies on the fit=True parts near the given points."""
    r = np.random.default_rng(int(seed) % 99991); q = []
    for a, b in zip(points[:-1], points[1:]):
        a, b = V(a), V(b); n = max(2, int(np.linalg.norm(b - a) / step))
        for i in range(n): q.append(a + (b - a) * i / n + (r.uniform(-jag, jag, 3) if len(q) else 0))
    q.append(V(points[-1])); near = [k.nearest(p) for p in q]
    P = np.array([p + n * lift for p, n in near]); N = np.array([k_nor(k, p) for p in q]); T = np.gradient(P, axis=0); v, f = [], []
    for i in range(len(P)):
        a = unit(np.cross(unit(T[i]), N[i])); w = width * (.35 + .65 * math.sin(math.pi * min(.97, max(.12, i / (len(P) - 1))))) * r.uniform(.8, 1.2)
        for x, z in ((-1, -.012), (-.6, .004), (.6, .004), (1, -.012)): v.append(P[i] + a * x * w * .5 + N[i] * z)
    for i in range(len(P) - 1):
        for s in range(3): f.append((i * 4 + s, i * 4 + s + 1, i * 4 + s + 5, i * 4 + s + 4))
    k.add(M(v, f), color, 'glow', bone, smooth=True, glow=glow)

def skin(k, center, d, lift=0.0):
    """Where the body's surface is, seen from a point inside it in direction d."""
    d = unit(d); return k.on_body(V(center) + d * 1.2, -d, lift)

def k_nor(k, p):
    hit, n, _, _ = k._fit().find_nearest(Vector(tuple(V(p)))); n = V(tuple(n)); d = V(p) - V(tuple(hit))
    return -n if n @ d < 0 and np.linalg.norm(d) > .003 else n

def almond(at, out, along_, length, height, bulge=.03, pinch=1.0, detail=3):
    """Lens-shaped eye with two pointed corners."""
    o = unit(out); fr = frame(at, o, along_)
    m = ball((0, 0, 0), (1, 1, 1), detail)
    v = m.v; v = np.stack([v[:, 0] * height / 2 * (1 - np.abs(v[:, 1]) ** 2 * .55 * pinch), v[:, 1] * length / 2, v[:, 2] * bulge], 1)
    return M(v, m.f).at(fr)

def shield(k, at, out, up, w, h, bone, gem='#4ff0ee', body='#6b5a52', rim=GOLD, thick=.05, layer2='advanced'):
    """Pointed shield with a golden rim and a crystal star."""
    fr = frame(at, out, up); q = [(-.55 * w, h * .8), (0, h), (.55 * w, h * .8), (w, h * .1), (.5 * w, -h * .72), (0, -h), (-.5 * w, -h * .72), (-w, h * .1)]
    k.add(hull([(x, y, 0) for x, y in q] + [(x * .8, y * .84, thick) for x, y in q], .006).at(fr), rim, 'metal', bone)
    k.add(hull([(x * .74, y * .78, thick * .9) for x, y in q] + [(x * .45, y * .5, thick * 1.5) for x, y in q], .005).at(fr), body, 'metal', bone)
    old = k.layer; k.layer = layer2 or old
    k.gem((fr @ V(0, 0, thick * 1.45, 1))[:3], out, up, min(w, h) * .42, gem, bone); k.layer = old


# ---------------------------------------------------------------- carved plates, for Riftclaw, Gloomskitter and Sporefang

# Chitin and stone as a painter cuts them: flat faces, light edges, a soft brush inside. 'scute' is dull, 'edge2' (claws, blades) is smoother.
PAINT['scute'] = dict(cell=.24, line=.12, thin=.016, lip=.08, tone=.07, warm=.07, fade=.65, relief=.0010, facet=.055, mottle=.18, big=4, stroke=.11, stretch=(1, 1, 1), fine=30, edge=1.7, width=.017, rough=.66, sky=.26, bump=.0008)
PAINT['edge2'] = dict(cell=.30, line=.05, thin=.016, lip=.04, tone=.05, warm=.05, fade=.8, relief=.0006, facet=.035, mottle=.12, big=4, stroke=.12, stretch=(1, 1, .3), fine=30, edge=1.2, width=.014, rough=.42, sky=.16, bump=.0006, ao=.6)
for _k in ('scute', 'edge2'): kit.PAINTED[_k] = sculpt._painted(_k)

CUTS = {'shield': (.62, .96, 1.0, .74, .03), 'broad': (.80, .98, 1.0, .86, .34), 'lance': (.55, 1.0, .82, .46, .02), 'claw': (.50, .95, 1.0, .62, .02), 'notch': (.70, .92, 1.0, .92, .12)}

def scute(at, way, up, length, width, cut='shield', thick=.05, ridge=.12, wrap=.10, curl=.10, seed=0, rows=4, dent=.035, skew=0):
    """One carved plate: a ridge down its middle, flat faces, a thick border; open below. ridge and wrap (how far its sides bend
    down) are parts of the width, curl bends the tip down. M.t 0..1 along it, M.q for the paint."""
    r = np.random.default_rng(int(seed) % 99991 + 5); w = unit(way); n = unit(V(up) - w * (V(up) @ w)); s = np.cross(w, n); prof = CUTS.get(cut, cut); X = (-1, -.52, 0, .52, 1); v, a_, c_ = [], [], []
    for i in range(rows + 1):
        t = i / rows; half = np.interp(t, np.linspace(0, 1, len(prof)), prof) * width / 2; tip = i == rows
        for j, x in enumerate(X):
            u = t + (0 if tip or i == 0 else r.uniform(-dent, dent)) - .10 * abs(x) * (.25 < t < .95) * (1 if j in (0, 4) else .4); d = 0 if tip or j in (0, 4) else r.uniform(-dent, dent) * .4
            v.append(V(at) + w * length * u + s * (half * x + skew * width * u * u) + n * (width * (ridge * (1 - abs(x)) - wrap * x * x + d) * (.45 + .55 * math.sin(math.pi * min(.25 + t * .75, 1))) - curl * length * u * u)); a_.append(u); c_.append(x)
    k_ = 5; f = []
    for i in range(rows):
        for j in range(4):
            a, b, c, d = i * k_ + j, i * k_ + j + 1, (i + 1) * k_ + j + 1, (i + 1) * k_ + j; f += [(a, b, c), (a, c, d)] if (j < 2) ^ (i % 2) else [(a, b, d), (b, c, d)]
    rim = [i * k_ for i in range(rows)] + [rows * k_ + j for j in range(5)] + [i * k_ + 4 for i in range(rows - 1, -1, -1)]; o = len(v); mid = V(at) + w * length * .5
    for q in rim: p = V(v[q]); v.append(p - n * thick + ((mid - p) - n * ((mid - p) @ n)) * .10); a_.append(a_[q]); c_.append(c_[q])
    for i in range(len(rim) - 1): f.append((rim[i], rim[i + 1], o + i + 1, o + i))
    m = M(v, f); p = m.v[list(m.f[8])]
    if np.cross(p[1] - p[0], p[2] - p[0]) @ n < 0: m.f = [q[::-1] for q in m.f]
    sculpt._place(m, a_, c_); m.t = np.clip(m.t, 0, 1); return m

def cuff(a, b, ra, rb, out, sides=7, reach=.25, flat=1.0, belly=1.06, seed=0, dent=.03, tail=0.0, lip=.76, power=1.0):
    """Armour around a limb from a to b, wider at its end, which reaches further on the side `out` and ends there in a point.
    tail = the same on the other side. flat = thinner across. M.t along it."""
    r = np.random.default_rng(int(seed) % 99991 + 3); a, b = V(a), V(b); w = unit(b - a); L = np.linalg.norm(b - a); o = unit(V(out) - w * (V(out) @ w)); s = np.cross(w, o); v, t_ = [], []
    ang = [2 * math.pi * i / sides for i in range(sides)]; far = [reach * max(math.cos(x), 0) ** power + tail * max(-math.cos(x), 0) ** 2 for x in ang]
    for t, rad, k_ in ((0, ra * .88, 0), (.12, ra, 0), (.55, (ra * .45 + rb * .55) * belly, .5), (1, rb, 1), (.94, rb * lip, .9), (.6, rb * lip * .8, .3)):
        for i, x in enumerate(ang): q = rad * (1 + (r.uniform(-dent, dent) if t < .97 else 0)); v.append(a + w * L * (t + far[i] * k_) + (o * math.cos(x) + s * math.sin(x) * flat) * q); t_.append(t if k_ < .9 else 1)
    f = [tuple(range(sides))[::-1]]
    for j in range(5):
        for i in range(sides): c, d = j * sides + i, j * sides + (i + 1) % sides; f += [(c, d, d + sides), (c, d + sides, c + sides)] if (i + j) % 2 else [(c, d, c + sides), (d, d + sides, c + sides)]
    m = M(v, f); m.t = np.array(t_)
    if not sculpt._outward(M(m.v[:sides * 4], [q for q in f if max(q) < sides * 4])): m.f = [q[::-1] for q in m.f]
    return m

def tint(dark, light, tip=None, foot=.55, lo=-.5, hi=.85, pale=.0):
    """Colour of a plate: dark where it comes out from under the one before, lighter to the tip and where it looks up."""
    def make(m, up=None):
        def f(v, n):
            c = mix(dark, light, np.clip(smooth(lo, hi, n[:, 2]) * .65 + .45 * m.t - .05, 0, 1)); c = c * (foot + (1 - foot) * smooth(0, .45, m.t))[:, None]
            return c if tip is None else mix(c, tip, (pale + (1 - pale) * smooth(.55, 1, m.t)) * .75)
        return f
    return make


# ---------------------------------------------------------------- the creature

DARK_, MID, LIGHT, ROSE, CYAN = '#46304e', '#6e4a7c', '#9b689e', '#c78bbd', '#54f1ee'
PLUM, CORE = '#5a3c66', '#3d2a42'

def build(k):
    k.texture = 2048; k.warm = .1
    k.guide = dict(size=(720, 598), turn=38, high=6, at=(0, .42, 1.36), wide=5.4, lens=130)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.05, 1.50), 'root', (0, .30, 1.55))
    k.chain(['neck1', 'neck2', 'head'], [(0, .42, 1.66), (0, .66, 2.08), (0, .86, 2.46), (0, 1.25, 2.52)], 'body')
    k.bone('jaw', (0, 1.06, 2.42), 'head', (0, 1.34, 2.26)); k.bone('eye_l', (-.20, 1.10, 2.56), 'head')
    k.chain(['tail1', 'tail2', 'tail3'], [(0, -.55, 1.56), (0, -.98, 1.58), (0, -1.36, 1.46), (0, -2.00, 1.20)], 'body')
    S, E, W = V(-.19, .60, 1.98), V(-.42, .98, 1.40), V(-.60, 1.60, 2.10)
    scy = [W + V(.0, -.04, -.02), V(-.64, 1.86, 1.96), V(-.68, 2.04, 1.55), V(-.69, 2.05, 1.02), V(-.66, 1.84, .24)]
    k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], [S, E, W, scy[4]], 'neck1')
    legs = {'leg1': (V(-.18, .24, 1.40), V(-.42, .52, 1.10), V(-.86, .86, 1.56), V(-1.14, 1.10, 0)),
            'leg2': (V(-.18, -.20, 1.40), V(-.46, -.26, 1.08), V(-.94, -.54, 1.64), V(-1.26, -.98, 0))}
    for n, (h, d, e, f) in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [h, e, e + (f - e) * .90, f], 'body')
    ant = [V(-.075, 1.06, 2.80), V(-.12, .96, 3.04), V(-.20, .66, 3.28), V(-.30, .22, 3.40), V(-.37, -.12, 3.36), V(-.42, -.36, 3.20)]
    k.chain(['ant_l_1', 'ant_l_2', 'ant_l_3', 'ant_l_4'], ant[:4] + [ant[5]], 'head')
    SPINE = ['body', 'neck1', 'neck2', 'head', 'tail1', 'tail2', 'tail3']; r = np.random.default_rng(3)
    def add(m, c, b, kind='scute', **kw): k.add(m, c(m) if callable(c) and getattr(c, '__name__', '') == 'make' else c, kind, b, smooth=kw.pop('smooth', False), **kw)
    top_, side_, low_ = tint('#54336a', '#a56cb0', '#d08fc6'), tint('#3a2446', '#69417a', '#8f5f94'), tint('#2f1e34', '#513359', '#654070')

    # Trunk: chest, waist and abdomen -----------------------------------------
    c = Clay(.022)
    c.ball((0, .12, 1.56), (.25, .42, .27)); c.ball((0, .36, 1.68), (.20, .24, .26), .10); c.limb([(0, .36, 1.62), (0, .54, 1.92), (0, .72, 2.24), (0, .90, 2.50)], [.23, .180, .132, .112], .10)
    c.limb([(0, -.30, 1.56), (0, -.66, 1.60), (0, -1.05, 1.58), (0, -1.50, 1.44), (0, -1.98, 1.20)], [.20, .33, .32, .21, .05], .08); trunk_ = c.mesh(1900, 3)
    k.add(chip(trunk_, .006, 4), lambda v, n: mix(CORE, mix('#553a60', '#6a4875', smooth(1.6, 2.3, v[:, 2])), smooth(-.5, .8, n[:, 2])), 'scute', SPINE, smooth=False, fit=True)

    # Abdomen: rows of broad overlapping plates, from the end forwards -------------
    rows = [(-1.72, .56, .26, 3, 80, 'tail3'), (-1.38, .66, .40, 3, 92, 'tail3'), (-1.00, .74, .50, 5, 124, 'tail2'), (-.64, .76, .56, 5, 128, 'tail1'), (-.34, .66, .54, 3, 84, 'tail1')]
    for i, (y, L, w, count, fan, b) in enumerate(rows):
        cz = np.interp(-y, [.3, .66, 1.05, 1.50, 1.98], [1.56, 1.60, 1.58, 1.44, 1.20])
        for j in sorted(range(count), key=lambda j: -abs(j - (count - 1) / 2)):
            side = abs(j - (count - 1) / 2); a = math.radians((j - (count - 1) / 2) * fan / (count - 1) * 1.5 + r.uniform(-3, 3)); d = V(math.sin(a), 0, math.cos(a))
            p, n = k.on_body(V(0, y + .20, cz) + d * 1.2, -d); p = p + d * .012; way = V(-d[0] * .16, -1, -(0, .0, .08, .24, .34)[4 - i]) + d * (.06, .09, .13, .15, .15)[i]
            m = scute(p, way, d, L * (1.10 - .08 * side), w * r.uniform(.98, 1.08), (.66, .98, .98, .64, .03), .06, .14, .07, .15, i * 9 + j); add(m, top_ if side < 1.2 else side_, b, vary=.05, group='bare' if i == 4 and side == 0 else None)
    add(cuff((0, -1.60, 1.38), (0, -2.12, 1.11), .185, .045, (0, 0, 1), 6, .3, .9), side_, 'tail3')
    for i, (y, z) in enumerate(((-.62, 1.3), (-.90, 1.3), (-1.18, 1.3), (-1.42, 1.3))):          # light between the plates of the belly
        for sx in (-1, 1):
            p, n = k.on_body((sx * .15, y, .5), (0, 0, 1), .004); add(scute(p, (sx * .25, -1, -.10), n, .26, .15, 'lance', .02, .10, .0, .0, i), CYAN, ['tail1', 'tail2'][i > 1], 'glow', glow=.9)
            q, n = k.on_body((sx * 1.2, y + .10, z + .04), (-sx, 0, .10), .008); add(scute(q, (sx * -.10, -1, -.18), n, .40, .26, 'shield', .03, .10, .06, .02, i + 40), low_, ['tail1', 'tail2'][i > 1])

    # Glowing cracks of the waist ------------------------------------------------
    for sx in (-1, 1):
        c = lambda *p: [(sx * x, y, z) for x, y, z in p]
        crack(k, c((.25, .44, 1.98), (.30, .32, 1.82), (.34, .14, 1.68), (.36, .02, 1.60)), .026, CYAN, 'body', 1, .016)
        crack(k, c((.36, .02, 1.60), (.34, .12, 1.48), (.30, .17, 1.38)), .030, CYAN, 'body', 2, .016)
        crack(k, c((.36, .02, 1.60), (.38, -.16, 1.52), (.38, -.28, 1.42), (.32, -.34, 1.30)), .034, CYAN, 'body', 3, .016)
        for i, (y, z, L, w, b) in enumerate(((.34, 1.60, .42, .26, 'body'), (.52, 1.86, .40, .24, 'neck1'), (.66, 2.10, .36, .20, 'neck2'))):    # flank of the thorax
            p, n = k.on_body((sx * 1.0, y, z + .12), (-sx, 0, 0), .006); add(scute(p, (-sx * .04, -.38, -1), n, L, w, 'shield', .035, .12, .08, .02, 20 + i), side_, b)
    # Breast and nape ---------------------------------------------------------------
    for i, (y, z, b) in enumerate(((.36, 1.58, 'body'), (.44, 1.74, 'neck1'), (.55, 1.93, 'neck1'), (.68, 2.14, 'neck2'), (.80, 2.33, 'neck2'))):
        p, n = skin(k, (0, y, z), (0, 1, -.30), .004); add(scute(p, (0, -.40, -1), n, .30, .22 - .015 * i, 'shield', .035, .16, .12, .04, 50 + i), low_, b)
    for i, (y, z, L, w, b) in enumerate(((.42, 1.86, .40, .30, 'neck1'), (.55, 2.06, .42, .32, 'neck1'), (.68, 2.26, .40, .31, 'neck2'), (.80, 2.43, .30, .26, 'neck2'))):
        for x in (-1, 1, 0):
            p, n = skin(k, (0, y, z), (x * .95, -1, .45)); add(scute(p - n * .02, (x * .16, -1.05 if x == 0 else -.80, -.50), n, L * (1.1 if x == 0 else 1), w * (1.1 if x == 0 else .9), (.75, 1.0, .96, .62, .03), .06, .16, .16, .02, 30 + i * 3 + x), top_ if i > 0 else side_, b, vary=.05)

    # Head: a carved wedge, brows that sweep back to horns -----------------------------
    H = np.eye(4); H[:3, :3] = rot('x', -12) * 1.10; H[:3, 3] = (0, .98, 2.60)
    hp = lambda *p: (H @ np.append(V(*p), 1))[:3]
    def head(m, c, b='head', kind='scute', **kw): k.add(m.at(H), c, kind, b, smooth=kw.pop('smooth', False), **kw)
    up_c = lambda v, n: mix(mix(DARK_, '#8a5c92', smooth(-.5, .5, n[:, 2])), '#c08bb8', smooth(.45, 1, n[:, 2]) * .75)
    sk = [(.055, .42, -.08), (.045, .43, -.16), (.17, .20, .06), (.12, .04, .17), (.11, -.24, .14), (.17, -.24, .0), (.205, .02, -.05), (.12, -.18, -.14), (.10, .22, -.17), (.05, .20, -.21)]
    head(hull([(s * x, y, z) for x, y, z in sk for s in (-1, 1)], .008), up_c)
    head(hull([(s * x, y, z) for x, y, z in ((.055, .40, -.06), (.095, .16, .125), (.07, -.10, .20), (.03, -.26, .17), (.10, -.06, .14), (.05, .38, -.12)) for s in (-1, 1)] + [(0, .10, .185), (0, .33, .03)], .007), up_c)      # crown and nose
    for sx in (-1, 1):
        head(hull([(sx * x, y, z) for x, y, z in ((.075, .33, .035), (.205, .20, .050), (.255, -.04, .085), (.220, -.42, .195), (.08, -.22, .185), (.085, .10, .165), (.18, .0, .165), (.215, -.16, .01), (.16, .20, .01))], .008), up_c)     # brow and horn
        head(hull([(sx * x, y, z) for x, y, z in ((.09, .30, -.12), (.205, .08, -.11), (.235, -.10, -.045), (.19, -.26, .05), (.12, -.12, -.17), (.09, .22, -.19), (.20, -.10, .03), (.16, .10, -.05))], .007), lambda v, n: mix(DARK_, MID, smooth(-.6, .7, n[:, 2])))   # cheek
    e = hp(-.222, .095, -.026); eo = unit(H[:3, :3] @ V(-1, .42, .06)); ea = H[:3, :3] @ V(-.40, -1, .42)
    k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    k.add(almond(e - unit(eo) * .014, eo, ea, .38, .175, .040, .9), '#2c1b33', 'smooth', 'eye_l', smooth=True, mirror=True)
    m = almond(e, eo, ea, .315, .128, .048, .9, 4); q = (m.v - e) @ unit(ea); k.add(m, mix('#8ffaf5', '#22cfd6', smooth(.03, .17, np.abs(q - .02))), 'glow', 'eye_l', smooth=True, glow=.70, mirror=True)
    k.add(almond(e + unit(eo) * .034 + unit(ea) * .02, eo, ea, .12, .058, .018), '#e4fffc', 'glow', 'eye_l', smooth=True, glow=.95, mirror=True)
    for sx in (-1, 1):                                                                  # beak
        k.add(hull([hp(sx * x, y, z) for x, y, z in ((.0, .43, -.10), (.055, .41, -.11), (.075, .27, -.14), (.0, .43, -.20), (.045, .40, -.23), (.015, .37, -.33), (.06, .28, -.22), (.0, .30, -.23))], .006), up_c, 'scute', 'jaw', smooth=False)

    # Feelers --------------------------------------------------------------------------
    a = tube(ant, [.036, .038, .034, .028, .020, .003], 6, 26); a.v = a.v + r.uniform(-.003, .003, a.v.shape)
    k.add(a, mix(mix(mix('#7c4f87', '#d5708f', smooth(.08, .34, a.t)), '#e58aa2', smooth(.4, .7, a.t)), '#8f3f62', smooth(.86, 1, a.t)), 'edge2', [f'ant_l_{i}' for i in range(1, 5)], smooth=False, mirror=True)
    add(cuff(ant[0] - V(0, -.02, .12), ant[0] + V(-.004, -.02, .07), .056, .046, (0, 1, .3), 6, .3), side_, 'ant_l_1', mirror=True)

    # Arms ---------------------------------------------------------------------------------
    def arm(m, c, b, kind='scute', **kw): add(m, c, b, kind, mirror=True, **kw)
    arm(ball(S, (.11, .13, .14), 2), '#5a3d66', 'arm_l_a')
    fwd = V(0, 1, .4)
    arm(cuff(S + V(0, 0, .06), E + (E - S) * .02, .095, .080, (-.4, -1, 0), 6, .10, 1, 1.12, 1), side_, 'arm_l_a')
    arm(ball(E, (.088, .092, .088), 2), '#4a3254', 'arm_l_b')
    arm(cuff(E - (W - E) * .02, W + (W - E) * .01, .086, .130, (-.2, -.7, .8), 7, .06, .92, 1.10, 2), side_, 'arm_l_b'); arm(chip(ball(W + V(0, .01, -.01), (.112, .135, .125), 2), .006, 8), lit('#50315f', '#a56cb0', -.3, .9), 'arm_l_c')
    p = E + (W - E) * .30; arm(scute(p + V(-.03, -.05, .09), W - E, (-.35, -.8, .8), .60, .24, 'shield', .05, .16, .22, .0, 13), top_, 'arm_l_b')
    # Scythes: a long blade under layers of plates like feathers, ragged behind
    sc = curve(scy, 60); at = lambda t: sc[int(np.clip(t, 0, 1) * 59)]; dirn = lambda t: unit(sc[min(int(max(t, 0) * 59) + 5, 59)] - sc[min(int(max(t, 0) * 59), 54)]); wid = lambda t: np.interp(t, [0, .22, .5, .75, 1], [.11, .22, .20, .125, .0])
    def fw(t): w = dirn(t); return unit(V(0, 1, .25) - w * (V(0, 1, .25) @ w))
    ice = lambda t: mix(mix(mix('#7c5084', '#a07cad', smooth(.32, .52, t)), '#8cc6d6', smooth(.46, .60, t)), '#7ff5f2', smooth(.56, .74, t))
    bl = kit_bm(blade(scy, [.10, .21, .19, .12, .003], [.075, .080, .060, .038, .003], (0, 1, .25), 16, .003, 3, .25)); arm(bl, ice(bl.t), 'arm_l_c', 'edge2', glow=smooth(.55, .85, bl.t) * .70)
    for i, t in enumerate((.40, .27, .14, .01)):
        w, f, wd = dirn(t), fw(t), wid(t)
        for sd, q, L, W_, up in ((-1, -.52, .58, .32, -.22), (1, -.52, .58, .32, -.22), (-1, .42, .62, .38, .30), (1, .42, .62, .38, .30)):
            m = scute(at(t) + V(sd * (.050 - .012 * abs(q)), 0, 0) + f * wd * q, w * 1.0 + V(sd * .045, 0, 0) + f * (.10 * q), V(sd, 0, 0) + f * up, L * (1 - .12 * (i == 0)), W_ * (.75 + wd), (.72, .96, 1.0, .78, .03), .028, .09, .10, .03, i * 7 + int(q * 5) + sd, dent=.022)
            a_ = np.clip(t + (m.v - at(t)) @ w / 2.0, 0, 1); lead = (m.v - at(t)) @ f / wd
            col = mix(mix('#5d3d69', '#b07cae', np.clip(smooth(-.9, 1.1, lead) * .6 + m.t * .5, 0, 1)), ice(a_ + .03), smooth(.36, .60, a_)); arm(m, col * (.62 + .38 * smooth(0, .4, m.t))[:, None], 'arm_l_c', glow=smooth(.56, .85, a_) * .55, vary=.05)
    for i, t in enumerate((-.04, .10, .22)):                                              # crest of the bend
        w, f = dirn(t), fw(t); arm(scute(at(t) + f * wid(t) * .62 - w * (.16 if i == 0 else .10), w + f * .04, f, .60, .27, (.55, .95, 1.0, .74, .03), .04, .20, .34, .12, 90 + i), top_, 'arm_l_c')
    for i, t in enumerate((.36, .46, .56, .66)):                                         # light on the ragged edge behind
        w, f = dirn(t), fw(t); arm(scute(at(t) - f * wid(t) * .50, w - f * .62, (-1, 0, 0), .36 - .035 * i, .20 - .02 * i, 'lance', .025, .12, .0, -.10, 60 + i), CYAN, 'arm_l_c', 'glow', glow=.75)

    # Walking legs: thin limbs, narrow plates one out of the other ----------------------------
    for n, (h, d, e, f) in legs.items():
        a, b, c = n + '_l_a', n + '_l_b', n + '_l_c'; out = unit(V(f[0], f[1] - h[1], 0)); g = f - e; w = unit(g); o = unit(out - w * (out @ w))
        arm(cuff(h + V(.05, 0, .04), d, .105, .080, (0, 0, -1), 6, .06, 1, 1.0, 4), low_, a); arm(ball(d, .088, 2), '#4a3254', a)
        arm(cuff(d - (e - d) * .02, e, .078, .088, (0, 0, 1), 6, .10, 1, 1.05, 5), side_, a)
        P = lambda t: e + g * t + o * .012 * math.sin(math.pi * t)
        arm(tube([P(.02), P(.30), P(.62), P(.90), f], [.074, .082, .072, .038, .003], 6, 9), lambda v, n_: mix(mix('#4c3355', '#6c4a78', smooth(-.5, .6, n_[:, 2] + n_[:, 0] * -.6)), '#43304c', smooth(.5, .0, v[:, 2])), [b, c], 'edge2')
        for i, (t0, t1, r0, r1, rc) in enumerate(((.36, .56, .088, .092, .55), (.17, .38, .106, .108, .50), (-.09, .20, .042, .124, .50))):
            m = cuff(P(t0) if t0 > 0 else e - g * .09, P(t1), r0, r1, o, 6, rc, .90, 1.14, 70 + i, .03, .20); arm(m, side_, b if i else [b, c], vary=.05)
            m = scute(P(max(t0, -.06)) + o * r0 * .8, g / np.linalg.norm(g) + o * (.10 if i < 2 else .16), o, (.44, .48, .60)[i], (.17, .20, .23)[i], 'shield', .03, .20, .22, .06, 80 + i); arm(m, tint(DARK_, '#855a8c', '#a87aa6'), b if i else [b, c], vary=.05)

    # Saddle -------------------------------------------------------------------
    gear = inflate(trunk_, .045); trunk(k, gear)
    zt = 2.0; top = V(0, -.30, zt); LE, RIM = '#6e3f3d', '#c9a24a'; HIDE = '#54373a'
    k.sockets(top, top + V(-.17, .42, .22), (-.42, -.06, 1.36), 'body', hp(0, .42, -.26), 'head', (0, 1.0, 3.06))
    ray = around(0, 1.60)
    k.layer = 'saddle'
    def pad(u, v): return ray(90 + (u * 2 - 1) * np.interp(v, [0, .2, .55, .8, 1], [52, 74, 80, 66, 46]), .20 - .80 * v)
    m, B, O, on = drape(k, pad, 14, 10, .012, .028, 2); k.add(m, HIDE, 'leather', 'skin', smooth=50); trim(k, B, O, .017, '#8a5a48', 'leather')
    k.seat(top, .62, .44, .46, color=LE, shell='#4d2f2f', rim=RIM, rim_kind='metal', panel='#5d3537', emblem=None, caps=GOLD, lean=18)
    k.handle(top + V(-.17, .42, -.10), top + V(.17, .42, -.10), .26, (0, .14, 1), .030, grip=LE)
    k.add(hull([(x, y, z) for x in (-.20, .20) for y, z in ((-.60, zt - .05), (.14, zt - .06), (-.56, zt - .22), (.10, zt - .22))], .03), '#4d2f2f', 'leather', 'seat')
    k.girth((0, .02, 1.58), (0, 1, 0), 170, 370, .10, .006, 34, buckles=(), color=LE); k.girth((0, -.42, 1.58), (0, 1, 0), 170, 370, .09, .006, 34, color=LE)
    for sx in (-1, 1):
        q, n = k.on_body((sx * 2, -.06, 1.74), (-sx, 0, 0), .05); q = V(sx * .42, -.06, 1.74); a, b_ = on(.5 + sx * .34, .33); k.strap([a, (a + q) / 2 + V(sx * .03, 0, .03), q, q - V(0, 0, .04)], [b_, V(sx, 0, .5), V(sx, 0, 0), V(sx, 0, 0)], .07, bone='body', color=LE); k.stirrup(q, .24, 'body', size=.095, width=.06, side=sx)
    k.layer = 'reinforced'; trim(k, B, O, .021)
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .25, .40, -.09), top + V(sx * .275, .10, -.13), top + V(sx * .275, -.28, -.08), top + V(sx * .22, -.42, .02)], .032, 6, 14), GOLD, 'metal', 'seat', smooth=35)
        k.buckle(top + V(sx * .30, .06, -.13), (sx, 0, 0), (0, 0, 1), .060, GOLD, 'seat')
        for a in (.20,): p, n = on(.5 + sx * .46, .30); k.buckle(p + n * .01, n, (0, .2, 1), .05, GOLD, 'body')
    k.layer = 'advanced'
    k.gem(top + V(0, .475, .02), (0, 1, .1), (0, 0, 1), .05, bone='seat')
    k.layer = 'armor'
    for sx in (-1, 1):                                                                   # long shields on the arms, a crystal star in each
        bn = 'arm_l_b' if sx < 0 else 'arm_r_b'; F = V(-sx, 1, 1); q = (E + (W - E) * .40) * F; aw = unit((W - E) * F); o = unit(V(sx, -.25, .05) - aw * (V(sx, -.25, .05) @ aw))
        shield(k, q + o * .15, o, V(0, .30, 1), .19, .42, bn, body='#6b5560')
        for t in (-.13, .13): k.add(ring(q + aw * t, aw, .138, .024, 10, 5), LE, 'leather', bn)
    ray2 = around(0, 1.72); plates(k, [lambda u, v, a0=a0, a1=a1: ray2(a0 + (a1 - a0) * u, .30 + .16 * v - .10 * abs(u * 2 - 1) * v) for a0, a1 in ((28, 86), (94, 152))], '#6f5a66', lift=.03, bone=['body', 'neck1'], radius=.012)
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.68, 1.80), (-sx, 0, 0), .0); p = V(sx * max(abs(p[0]) + .05, .36), -.68, 1.78); k.bag(p, (sx, -.1, .25), (0, 0, 1), (.29, .22, .14), bone='body')
        a, b_ = on(.5 + sx * .36, .92); k.strap([a, (a + p) / 2 + V(sx * .03, 0, .07), p + V(sx * .04, 0, .12)], [b_, V(sx * .6, 0, 1), V(sx, 0, .4)], .06, .014, LE, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        a, b_ = on(.5 + sx * .47, .62); k.banner(a + b_ * .012 + V(sx * .02, 0, 0), (sx, 0, .10), (0, 0, 1), (.24, .40), '#7b3f6b', bone='body')
        r0 = hp(sx * .10, .16, -.20); k.add(ring(r0, (sx, 0, .1), .055, .016, 12, 6), GOLD, 'metal', 'head'); h1 = top + V(sx * .15, .46, .10)
        k.rein([r0 + V(sx * .01, -.03, -.05), V(sx * .28, .84, 2.02), V(sx * .30, .46, 1.92), h1], .013, LE, ['head', 'neck2', 'neck1', 'seat'])
    k.rein([hp(-.10, .16, -.25), hp(0, .24, -.36), hp(.10, .16, -.25)], .012, LE, ['jaw', 'head'])
