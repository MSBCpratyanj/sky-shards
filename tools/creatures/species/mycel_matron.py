"""The Mycel Matron, a walking queen of fungus: a gown of heavy lobed shelves over a glowing heart, a veil of white lace, roots for legs.
The first part of this file (surfaces for bodies of 5 to 9 m, shelves, lace) is also used by tidecrown.py and facet.py."""
import sculpt
from sculpt import *

# ---------------------------------------------------------------- helpers for the large ones

PAINT['cap2'] = dict(cell=.34, line=.10, thin=.02, lip=.10, tone=.07, warm=.07, fade=.75, relief=.002, facet=.13, mottle=.16, big=3, stroke=.10, stretch=(1, 1, 1), fine=26, grain=.16, edge=.75, width=.018, rough=.76, sky=.22, bump=.0012, jag=.030, wob=.02)
PAINT['bark2'] = dict(cell=.22, line=.22, thin=.03, lip=.10, tone=.08, warm=.07, fade=.45, relief=.003, facet=.12, mottle=.18, big=4, stroke=.16, stretch=(1, 1, .30), fine=30, edge=.55, width=.014, rough=.82, sky=.22, bump=.003, jag=.05)
PAINT['ember'] = dict(cell=.12, tone=.10, facet=.03, mottle=.18, big=4, edge=.3, width=.01, rough=.35, sky=0, bump=0, ao=.15)
CAP = [(0, '#1d2c44'), (.26, '#1f3d54'), (.40, '#15233c'), (.46, '#3c9490'), (.52, '#2a6a74'), (.58, '#1b2c48'), (.65, '#8a4a70'), (.70, '#4c2a4e'), (.76, '#33244a'), (.82, '#d4785a'), (.88, '#b05a58'), (.93, '#f6c492'), (1, '#fff2da')]   # rings of the small things in court_things.py


def huge(k, f=1.8):
    """The paint of sculpt.py for a creature f times as large: larger cells, edges and strokes, shade that reaches further."""
    k.texture = 2048; k.warm = .1
    for name, o in PAINT.items():
        if o.get('_huge'): continue
        full = dict(BASE); full.update(o)
        for key in ('cell', 'width', 'bump', 'relief'): o[key] = full[key] * f
        o['big'] = full['big'] / f ** .7; o['fine'] = full['fine'] / f ** .7; o['_huge'] = 1
    for name in PAINT: kit.PAINTED[name] = sculpt._painted(name)
    plain = kit.material
    def material(kind):
        m = plain(kind)
        for n in m.node_tree.nodes:
            if n.type == 'AMBIENT_OCCLUSION': n.inputs['Distance'].default_value = .40 * f
        return m
    kit.material = material


def camera(k, **g):
    """k.guide; CLOSE=x,y,z,wide in the environment looks at one place from near."""
    if os.environ.get('CLOSE'): q = [float(x) for x in os.environ['CLOSE'].split(',')]; g.update(at=tuple(q[:3]), wide=q[3])
    k.guide = g


def polar(angle, r=1.0, z=0.0):
    """Around the upright axis: 0 = ahead (+Y), 90 = to its right (+X)."""
    a = math.radians(angle); return V(math.sin(a) * r, math.cos(a) * r, z)


def closed(m):
    """Faces turned outwards; keeps M.t and M.q."""
    o = kit._bm(m, lambda bm: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)); o.t, o.q = m.t, m.q; return o


def whole(m):
    """Closes the small holes that thinning out a clay can leave on its middle line."""
    def work(bm):
        e = [x for x in bm.edges if x.is_boundary]
        if e: bmesh.ops.holes_fill(bm, edges=e, sides=12); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._bm(m, work)


def lens(at, out, way, long_, high, bulge=.03, pinch=1.0, detail=3):
    """Almond with two pointed corners, `way` = from corner to corner."""
    m = ball((0, 0, 0), 1, detail); v = m.v
    return M(np.stack([v[:, 0] * high / 2 * (1 - np.abs(v[:, 1]) ** 2 * .55 * pinch), v[:, 1] * long_ / 2, v[:, 2] * bulge], 1), m.f).at(frame(at, out, way))


def lathe(prof, sides, at=(0, 0, 0), up=(0, 0, 1), wob=0.0, seed=0, start=0.0):
    """Body of revolution from (radius, height) pairs. M.t = index of the ring, 0..1."""
    r = np.random.default_rng(seed); v = []
    for R, z in prof:
        for i in range(sides): a = 2 * math.pi * (i + start) / sides; q = 1 + r.uniform(-wob, wob); v.append((R * q * math.cos(a), R * q * math.sin(a), z))
    f = [(j * sides + i, j * sides + (i + 1) % sides, (j + 1) * sides + (i + 1) % sides, (j + 1) * sides + i) for j in range(len(prof) - 1) for i in range(sides)]
    m = M(v, f); m.t = np.repeat(np.linspace(0, 1, len(prof)), sides); m = closed(m); t = m.t; m = m.at(frame(at, up)); m.t = t; return m


def shelf(angle, spread, a, b, thick=.2, lobes=3, sag=.25, rows=6, cols=20, seed=0, notch=.13, round_=.30, jitter=.012, under=5, roll=.35, arch=0.0):
    """Heavy bracket of a fungus around the upright axis, closed, with a thick rolled lip and round lobes. a, b = (radius, height) of its
    root and its rim. M.t = 0..1 from root to rim on top, 1..1.3 round the lip, 1.3..2.3 below back to the root. Also returns at(u, t, down)."""
    r = np.random.default_rng(seed); ph = r.uniform(-.35, .35); tall = r.uniform(.93, 1.05, lobes + 3)
    U = np.linspace(-1, 1, cols + 1)
    def reach(u):
        q = (u + 1) / 2 * lobes + ph; i = int(math.floor(q)) + 1; hump = abs(math.sin(math.pi * q)) ** .55
        return (1 - round_ * abs(u) ** 3.2) * (1 - notch * (1 - hump)) * tall[i % len(tall)]
    def at(u, t, down=0.0, out=0.0):
        w = reach(u); s = t * (1 - (1 - w) * t ** 1.3); R = a[0] + (b[0] - a[0]) * s + out; z = a[1] + (b[1] - a[1]) * (s ** 2.0 * (1 - sag) + s * sag) - arch * abs(u) ** 2.2 * s
        return polar(angle + spread * .5 * u * (1 - .15 * (1 - t)), R, z - down)
    v, ts, us = [], [], []; edge = lambda u: max(1 - abs(u) ** 7, 0) if abs(u) < 1 else 0
    for t in np.linspace(0, 1, rows + 1):
        for u in U: v.append(at(u, t)); ts.append(t); us.append(u)
    for q, d, o in ((1.08, .30, .20), (1.18, .75, .16), (1.30, 1.0, -.12)):
        for u in U: v.append(at(u, 1, thick * d * (.35 + .65 * edge(u)), thick * roll * o * 2)); ts.append(q); us.append(u)
    for i, t in enumerate(np.linspace(.90, 0, under)):
        for u in U: v.append(at(u, t, thick * (.85 - .30 * (1 - t)) * (.35 + .65 * edge(u)) if t else thick * .3)); ts.append(1.30 + (1 - t)); us.append(u)
    n = cols + 1; m_ = len(v) // n; v = np.array(v); v += r.normal(0, jitter, v.shape) * (np.array(ts) > .1)[:, None]
    f = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(m_ - 1) for i in range(cols)]
    f += [tuple(j * n + s for j in range(m_)) for s in (0, cols)]
    m = M(v, f); m.t = np.array(ts); q = np.clip(m.t, 0, 1); m.q = np.stack([q * (b[0] - a[0]) * .5, np.array(us) * .5 + .5, np.full(len(v), 1.0), np.full(len(v), (seed * .618) % 1)], 1)
    return closed(m), at


def gills(at, thick, count, depth, rows=5, span=.90, start=.04, end=.90):
    """Blades below a shelf. M.t from its root to its rim."""
    ms = []
    for u in np.linspace(-span, span, count):
        v, t = [], []
        for s in np.linspace(start, end, rows):
            p = at(u, s, thick * (.55 + .30 * s)); v += [p + V(0, 0, .02), p - V(0, 0, depth * math.sin(math.pi * min(1, .22 + s * .74)))]; t += [s, s]
        m = M(v, [(i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1) for i in range(rows - 1)]); m.t = np.array(t); ms.append(m)
    return join(ms)


def ramp(t, *stops):
    c = np.array([rgb(s[1]) for s in stops]); return np.stack([np.interp(t, [s[0] for s in stops], c[:, i]) for i in range(3)], 1)


def turned(m, R, at): o = M(m.v @ R.T + V(at), m.f); o.t, o.q = m.t, m.q; return o


# ---------------------------------------------------------------- the Matron

BARK, BARK2, PLUM, MAUVE, SAND, BONE = '#4f3850', '#7a566e', '#6b4a70', '#a17a90', '#dcb48c', '#f3dfc4'
CREAM_, AMBER, MINT, ROSE = '#f7cfa6', '#ffa63c', '#9affd8', '#e88a96'
DUSKS = ((0, '#2c5c66'), (.24, '#35607a'), (.40, '#4b4078'), (.62, '#7a4a8a'), (.78, '#b0608e'), (.90, '#d97f80'), (1, '#ea9f78'))


def build(k):
    huge(k); k.zoom = .98; r = np.random.default_rng(4)
    camera(k, size=(720, 860), turn=55, high=6, at=(0, 0, 4.1), wide=9.6, lens=70)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, 0, 3.0), 'root', (0, 0, 3.8))
    k.chain(['neck1', 'neck2', 'head'], [(0, 0, 4.55), (0, .02, 5.65), (0, .08, 6.12), (0, .1, 6.9)], 'body')
    k.bone('eye_l', (-.125, .43, 6.22), 'head')
    k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], [(-.56, .0, 5.36), (-1.28, .10, 4.62), (-1.46, 1.02, 4.22), (-1.40, 1.85, 4.02)], 'neck1')
    N1, N2 = 8, 7
    for i in range(N1): a = 22.5 + 45 * i; k.bone('petal%d' % (i + 1), polar(a, .62, 4.02), 'body', polar(a, 2.9, 2.75))
    for i in range(N2): a = 360 / N2 * i; k.bone('lap%d' % (i + 1), polar(a, .50, 4.62), 'body', polar(a, 1.9, 3.75))
    for i in range(8): a = 45 * i; k.chain(['tent%d_1' % (i + 1), 'tent%d_2' % (i + 1)], [polar(a, 1.55, 2.95), polar(a, 1.85, 1.9), polar(a, 2.0, .7)], 'body')
    if os.environ.get('OPEN'):                                              # OPEN=1: the gown lifted, as in the fight
        k.guide_pose = {}
        for n, b in k.bones.items():
            much = 50 if n.startswith('petal') else 31 if n.startswith('lap') else 0 if not n.startswith('tent') else 52 if n.endswith('_1') else 20
            if much: x, y, _ = unit(b['at'] * V(1, 1, 0)); k.guide_pose[n] = tuple(math.degrees(q) for q in Matrix.Rotation(math.radians(much), 3, Vector((y, -x, 0))).to_euler('XYZ'))
    legs = []
    for i, a in enumerate((32, 88, 146)):
        p = [polar(-a, .42, 2.55), polar(-a, 1.55, 2.30), polar(-a, 1.98, .30), polar(-a, 2.55, .06)]; legs.append((a, p))
        k.chain(['leg%d_l_%s' % (i + 1, q) for q in 'abc'], p, 'body')

    # One skin: hips, waist, bust, arms and the roots she walks on ----------------------------------
    c = Clay(.036); up = V(0, 0, 1)
    c.ball((0, 0, 2.55), (.72, .72, .46), .15, tag='trunk')
    c.limb([(0, 0, 2.5), (0, 0, 3.1), (0, 0, 3.9), (0, 0, 4.55), (0, .02, 5.05)], [.50, .46, .42, .30, .36], .2, 'trunk')
    c.ball((0, .02, 5.22), (.46, .32, .36), .15, tag='bust'); c.ball((-.18, .22, 5.22), (.18, .15, .20), .10, tag='bust')
    c.limb([(-.08, .20, 5.50), (-.34, .17, 5.53), (-.56, .02, 5.44)], [.05, .06, .10], .08, 'bust')            # collarbones
    c.limb([(0, .0, 5.38), (0, .04, 5.75), (0, .10, 6.2)], [.21, .145, .15], .12, 'bust')
    for x in (-.045, -.13): c.limb([(x * 2.6, .16, 5.44), (x, .17, 5.95)], [.035, .045], .05, 'bust')         # sinews of the throat
    c.limb([(-.50, 0, 5.38), (-.92, .02, 5.06), (-1.28, .10, 4.62)], [.21, .155, .13], .10, 'arm')
    c.ball((-1.30, .08, 4.60), (.17, .16, .17), .06, tag='arm'); c.limb([(-1.30, .02, 4.60), (-1.44, -.22, 4.66)], [.11, .02], .05, 'arm')
    c.limb([(-1.28, .10, 4.62), (-1.42, .55, 4.44), (-1.46, 1.02, 4.22), (-1.46, 1.12, 4.18)], [.13, .155, .105, .11], .08, 'arm')
    c.ball((-1.45, 1.22, 4.17), (.19, .20, .10), .08, tag='hand')
    for x, L, z in ((-.17, .74, .02), (-.055, .92, .05), (.065, .88, .05), (.175, .70, .02)):
        q = V(-1.45 + x, 1.34, 4.18 + z * .5); c.limb([q, q + V(x * .5, L * .42, .12), q + V(x * .9, L * .74, .02), q + V(x * .9, L, -.20)], [.065, .062, .050, .018], .035, 'hand', count=9)
        c.ball(q + V(x * .5, L * .42, .125), .078, .03, tag='hand')
    q = V(-1.30, 1.16, 4.14); c.limb([q, q + V(.17, .20, .0), q + V(.20, .44, -.14)], [.075, .06, .018], .04, 'hand')
    for i, (a, p) in enumerate(legs):
        o = unit(p[3] * V(1, 1, 0)); sd = np.cross(o, up)
        c.limb([p[0], p[0] * .45 + p[1] * .55 + up * .26, p[1] + up * .05], [.33, .30, .30], .14, 'leg'); c.ball(p[1] + up * .06 + o * .04, (.33, .33, .31), .10, tag='leg')
        c.limb([p[1], p[1] * .5 + p[2] * .5 + o * .15, p[2] + up * .05], [.30, .17, .23], .10, 'leg')
        for w in range(3):                                                  # roots that wind down around the shin
            q = [p[1] * (1 - t) + p[2] * t + o * (.15 * math.sin(math.pi * t)) + (sd * math.cos(b) + o * math.sin(b)) * (.24 - .10 * math.sin(math.pi * t)) + up * .08 for t in np.linspace(-.02, 1, 7) for b in (math.radians(120 * w + 230 * t + 40 * i),)]; c.limb(q, [.13, .125, .11, .10, .11, .12, .12], .025, 'leg')
        c.limb([p[1] + o * .20 + up * .20, p[1] + o * .42 + up * .44, p[1] + o * .45 + up * .60], [.16, .10, .015], .06, 'leg')      # a thorn on the knee
        for da, L in ((-72, .60), (-36, .82), (0, .95), (36, .82), (72, .60), (165, .5)):
            d = o * math.cos(math.radians(da)) + sd * math.sin(math.radians(da)); c.limb([p[2] + up * .02 + d * .12, p[2] + d * L * .50 + up * .06, p[2] + d * L * .82 - up * .10, p[2] + d * L - up * .29], [.17, .125, .085, .03], .06, 'toe', count=9)
    c.floor(); body = whole(c.mesh(9600))
    BODY = ['body', 'neck1', 'neck2'] + ['arm_%s_%s' % (s, q) for s in 'lr' for q in 'abc'] + ['leg%d_%s_%s' % (i, s, q) for i in (1, 2, 3) for s in 'lr' for q in 'abc']
    def hide(v, n):
        z = v[:, 2]; trunk, bust, arm, hand, leg, toe = (c.near(t, v) for t in ('trunk', 'bust', 'arm', 'hand', 'leg', 'toe')); x = np.abs(v[:, 0])
        out = mix(mix(BARK, MAUVE, smooth(2.6, 4.3, z)), BONE, smooth(4.6, 5.35, z))
        arms = mix(mix(BONE, MAUVE, smooth(.55, .95, x)), PLUM, smooth(.95, 1.32, x)); arms = mix(arms, mix(PLUM, SAND, smooth(1.45, 2.15, v[:, 1])), smooth(.06, -.04, hand - arm))
        out = mix(out, arms, smooth(.08, -.06, np.minimum(arm, hand) - np.minimum(trunk, bust)))
        l = mix(mix('#5f4258', BARK2, smooth(.2, 1.4, z)), MAUVE, .7 * smooth(1.7, 2.6, z)); l = mix(l, SAND, smooth(.40, .06, z) * smooth(.10, -.02, toe - leg)); return mix(out, l, smooth(.10, -.06, np.minimum(leg, toe) - np.minimum(trunk, arm)))
    k.add(body, hide, 'bark2', BODY, fit=True, smooth=True, power=7); skin_of(k, body)
    for i in range(9):                                                      # a basket of roots around the heart
        a = i * 40 + 20; k.add(tube([polar(a, .60, 2.30), polar(a + 6, .95, 2.75), polar(a + 14, 1.0, 3.25), polar(a + 20, .62, 3.80), polar(a + 22, .36, 4.15)], [.13, .10, .085, .085, .06], 6, 11, .8), lambda v, n: mix(BARK, '#c69a92', smooth(2.4, 3.9, v[:, 2])), 'bark2', 'body', smooth=True)
    H = V(0, 0, 3.12); k.bone('heart', H, 'body')
    k.add(ball(H, (.76, .76, .66), 3).bend(lambda v: H + (v - H) * (1 + .07 * np.sin(np.arctan2(v[:, 1], v[:, 0]) * 6))[:, None]), lambda v, n: mix('#ff8a28', '#ffd37a', smooth(-.2, .8, n[:, 2])), 'ember', 'heart', glow=.95, group='weak', smooth=True)

    # The gown: three tiers of heavy shelves, smaller ones grown onto them -----------------------------
    def fan(angle, spread, a, b, bone, seed, thick=.22, lobes=3, blades=9, depth=.17, weak=True, cols=20, rows=6, kin=0, stops=DUSKS, light=1.0, place=None, **kw):
        m, at = shelf(angle, spread, a, b, thick, lobes, seed=seed, cols=cols, rows=rows, **kw); q = np.random.default_rng(seed + 90); tone = q.uniform(.90, 1.10)
        t = m.t; col = ramp(np.minimum(t, 1), *stops) * tone; below = smooth(1.30, 1.5, t)[:, None]; low = ramp(t, (1.3, '#b0708a'), (1.75, '#8a4a5e'), (2.3, '#d9793a')); col = col * (1 - below) + low * below
        put = (lambda x: x) if place is None else place
        rim = lambda v, n, t=t: np.where(t < 1.02, t - .975, np.where(t < 1.25, .2, -.2))
        k.add(put(m), col, 'cap2', bone, smooth=48, glow=.35 * smooth(1.7, 2.3, t), over=(CREAM_, rim, .035))
        if blades:
            g = gills(at, thick, blades, depth); k.add(put(g), mix('#ffb648', '#e8857a', smooth(.1, .95, g.t)), 'ember', bone, smooth=True, glow=.80 - .55 * g.t, group='weak' if weak else None)
        for i in range(kin):                                              # daughters
            u, h = q.uniform(-.55, .55), q.uniform(.30, .50); p = at(u, h); s = (b[0] - a[0]) * q.uniform(.24, .34); aa = angle + spread * .5 * u; R = rot('z', -aa) @ rot('x', q.uniform(-14, -4))
            d, _ = shelf(0, 170, (.02, .16), (s, .06), .11, 2 + i % 2, seed=seed * 7 + i, cols=14, rows=4, under=3, jitter=.008); d = turned(d, R, p + V(0, 0, .02)); td = d.t
            k.add(put(d), ramp(np.minimum(td, 1), (0, '#6a4478'), (.6, '#a765a0'), (1, '#dc98a8')), 'cap2', bone, smooth=48, over=('#fae4c4', lambda v, n, t=td: np.where(t < 1.02, t - .95, np.where(t < 1.25, .2, -.2)), .035))
        return at
    ats = []
    for i in range(N1):
        lift = .20 * (i % 2); ats.append(fan(22.5 + 45 * i, 66, (.42, 4.06 + lift), (3.12 + .20 * math.sin(i * 2.1), 2.66 + lift), 'petal%d' % (i + 1), 10 + i, .27, 3, 11, .20, kin=1 + i % 2, cols=24, rows=7, arch=.22 * (1 - i % 2)))
    for i in range(N2):
        lift = .16 * (i % 2); fan(360 / N2 * i, 72, (.32, 4.70 + lift), (2.16 + .14 * math.sin(i * 1.7), 3.70 + lift), 'lap%d' % (i + 1), 30 + i, .22, 3, 7, .12, kin=i % 2, cols=20, arch=.18 * (1 - i % 2))
    for i in range(6): fan(30 + 60 * i, 80, (.20, 5.05 + .05 * (i % 2)), (1.24 + .09 * math.sin(i * 2.6), 4.46 + .14 * (i % 2)), 'neck1', 50 + i, .17, 3, 5, .07, cols=17, rows=5, under=4, arch=.12 * (1 - i % 2))
    for sx, s in ((-1, 'l'), (1, 'r')):                                     # shoulders: a stack of brackets
        for j, (R, z, out) in enumerate(((.68, -.04, .12), (.53, .14, .03), (.36, .30, -.05))):
            m, _ = parasol(R, .10, -.10, .15, 6 - j, 70 + j + (sx > 0) * 5, cols=22 - 2 * j, rows=4, below=2); m = turned(m, rot('y', sx * (24 - 7 * j)), V(sx * (.54 + out), 0, 5.42 + z)); t = m.t
            k.add(m, mix(ramp(np.minimum(t, 1), *DUSKS), '#a85e72', smooth(1.3, 1.5, t)), 'cap2', 'arm_%s_a' % s, smooth=48, over=(CREAM_, lambda v, n, t=t: np.where(t < 1.02, t - .97, np.where(t < 1.25, .2, -.2)), .035))

    # Drops of light below the rim, small mushrooms and moss on top --------------------------------------
    for i in range(N1):
        for u in (-.55, .02, .55):
            p = ats[i](u, .97, .22); L = r.uniform(.30, .85); e = p - V(0, 0, L); b = 'petal%d' % (i + 1); s = r.uniform(.065, .10)
            k.add(tube([p, e], .014, 4, 2), CREAM_, 'velvet', b, glow=.2); k.add(orb(e, (s, s, s * 1.45), 8, 6), AMBER if r.random() < .7 else MINT, 'ember', b, glow=1.0)
            k.add(cone(e + V(0, 0, s * .8), e + V(0, 0, s * 2.6), s * .75, sides=6, rings=3), '#8a4f72', 'cap2', b)
    def shroom(at, up_, h, w, bone, seed, face=0):
        q = np.random.default_rng(seed); u = unit(up_); e = V(at) + u * h + q.normal(0, h * .06, 3); k.add(tube([V(at) - u * .06, V(at) + u * h * .5 + q.normal(0, h * .07, 3), e], [w * .30, w * .22, w * .22], 6, 5), '#f2d9ba', 'velvet', bone)
        m = lathe([(.10, .02), (.80, -.08), (1.02, -.12), (1.03, .04), (.84, .32), (.48, .56), (.02, .66)], 10, e, u, .04, seed); m2 = M(V(e) + (m.v - e) * w, m.f); m2.t = m.t
        k.add(m2, ramp(m.t, (0, '#ffc06a'), (.30, '#f8d2b0'), (.5, '#e2768a'), (1, '#c4506e')), 'cap2', bone, smooth=True, glow=np.interp(m.t, [0, .2, .35], [.8, .4, 0]))
    for i, (b, u, t, h, w) in enumerate(((0, .4, .62, .36, .22), (0, .22, .70, .22, .14), (2, -.5, .62, .32, .20), (3, .45, .55, .42, .25), (3, .62, .63, .24, .15), (5, .1, .66, .36, .22), (6, .5, .58, .32, .19), (7, -.5, .62, .38, .23), (7, -.3, .72, .22, .13))):
        shroom(ats[b](u, t), polar(22.5 + 45 * b + u * 30, .3, 1), h, w, 'petal%d' % (b + 1), i)

    # The veil: lace with round holes ---------------------------------------------------------------------
    bones = ['tent%d_%d' % (i + 1, j) for i in range(8) for j in (1, 2)]; nu, nr = 26, 7; rr = np.random.default_rng(9); W = 360 / nu; ms = []
    def cloth(x, y):                                                       # x in cells around, y 0..1 downwards
        a = math.radians(x * W); low = .56 + .26 * math.sin(a * 4 + .6); return polar(x * W, 1.40 + .66 * max(y, 0) ** .7 + .10 * math.sin(a * 8) * y, 3.10 + (low - 3.10) * y)
    dy = 1 / nr; noise = {}
    def node(x, y):
        key = (round((x % nu) * 6), round(y * nr * 6))
        if key not in noise: noise[key] = rr.uniform(-.09, .09, 2)
        d = noise[key]; return V(x + d[0], y + d[1] * dy)
    v, f, tt = [], [], []
    for j in range(nr):
        for i in range(nu):
            cx, cy = i + .5 * (j % 2), (j + .5) * dy; ring_ = [(0, -2 / 3), (.5, -1 / 3), (.5, 1 / 3), (0, 2 / 3), (-.5, 1 / 3), (-.5, -1 / 3)]; P = [node(cx + x, cy + y * dy) for x, y in ring_]; O = []
            for q in range(6): O += [P[q], (P[q] + P[(q + 1) % 6]) / 2]
            mid = np.mean(P, 0); hole = (.60 + .16 * (j / nr)) * rr.uniform(.94, 1.06); n0 = len(v)
            for q, p in enumerate(O): v.append(cloth(*p)); tt.append(p[1])
            for q, p in enumerate(O): d = p - mid; d = d / max(np.linalg.norm(d * V(1, nr)), .01) * .52; p2 = mid + d * hole / .6 * .62; v.append(cloth(*p2)); tt.append(p2[1])
            for q in range(12): f.append((n0 + q, n0 + (q + 1) % 12, n0 + 12 + (q + 1) % 12, n0 + 12 + q))
    m = M(v, f); k.add(m, mix('#fff3dc', '#c79db0', smooth(.35, 1.0, np.array(tt))), 'velvet', bones, smooth=True, glow=.12, power=5)

    # Knees with bark shields, brackets on the shins ---------------------------------------------------------
    for i, (a, p) in enumerate(legs):
        for sx, s in ((-1, 'l'), (1, 'r')):
            q = [w * V(-sx, 1, 1) for w in p]; o = unit(q[3] * V(1, 1, 0)); n = 'leg%d_%s_' % (i + 1, s); ang = math.degrees(math.atan2(o[0], o[1]))
            for h, sc, th in ((.12, .46, .16), (.36, .34, .12)):
                at_ = q[1] * (1 - h) + q[2] * h + o * (.06 + .10 * (h > .1)) + V(0, 0, .12); d, _ = shelf(ang, 190, (.04, .10), (sc, -.06), th, 3, seed=i * 9 + int(h * 50) + (sx > 0), cols=14, rows=4, under=3, jitter=.008); d = turned(d, np.eye(3), at_); t = d.t
                k.add(d, ramp(np.minimum(t, 1), *DUSKS), 'cap2', n + 'b', smooth=48, over=(CREAM_, lambda v, n_, t=t: np.where(t < 1.02, t - .95, np.where(t < 1.25, .2, -.2)), .04))

    # Head: a long ivory mask ----------------------------------------------------------------------------------
    S = 1.22; o0 = V(0, .10, 6.25); at = lambda x, y, z: o0 + (V(x, y, z) - o0) * S; h = Clay(.017)
    h.ball(at(0, .10, 6.32), V(.29, .29, .36) * S, .05); h.ball(at(-.155, .28, 6.17), V(.095, .10, .10) * S, .07); h.ball(at(0, .25, 5.98), V(.145, .15, .19) * S, .08)
    h.limb([at(0, .32, 5.88), at(0, .37, 5.76), at(0, .37, 5.66)], [.085 * S, .055 * S, .015], .05)
    h.limb([at(-.015, .425, 6.33), at(-.13, .43, 6.40), at(-.27, .32, 6.50), at(-.37, .16, 6.63)], [.045 * S, .052 * S, .04 * S, .012], .035)      # brows that rise like horns
    h.limb([at(0, .40, 6.42), at(0, .455, 6.26), at(0, .475, 6.12)], [.030 * S, .032 * S, .044 * S], .035)
    h.ball(at(-.138, .425, 6.265), V(.115, .10, .060) * S, .03, ('y', 24), cut=True); h.limb([at(0, .43, 5.985), at(-.085, .39, 6.005)], [.020 * S, .010 * S], .015, cut=True)
    h.limb([at(-.05, .40, 5.935), at(0, .415, 5.93)], [.02 * S, .024 * S], .03)
    face = whole(h.mesh(3200, 1)); e = at(-.135, .372, 6.268)
    def mask(v, n):
        x = np.abs(v[:, 0]); d = np.linalg.norm((v - e * V(-1, 1, 1) * V(0, 1, 1) - np.stack([np.sign(v[:, 0]) * -e[0], v[:, 0] * 0, v[:, 0] * 0], 1)) * V(.8, .6, 1.15), axis=1); y = (v[:, 1] - .1) / S
        out = mix(MAUVE, '#fff0d8', smooth(-.05, .20, y)); out = mix(out, '#b5788c', .5 * smooth(6.0, 5.6, v[:, 2])); out = mix(out, '#5a3558', .92 * smooth(.19, .085, d)); m = np.linalg.norm((v - at(0, .40, 5.99)) * V(.55, .3, 1.7), axis=1); return mix(out, '#5b2a44', smooth(.075, .035, m))
    k.add(face, mask, 'smooth', 'head', smooth=True, fit=True, glow=lambda v, n: .07 * smooth(.15, .45, v[:, 1]))
    k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    k.add(lens(e, (-.34, 1, -.05), (1, 0, -.42), .235, .088, .035), '#8dffd6', 'ember', 'eye_l', glow=.9, mirror=True); k.add(lens(e + V(-.010, .030, -.002), (-.34, 1, -.05), (.25, 0, 1), .085, .030, .014, detail=2), '#20303c', 'eye', 'eye_l', mirror=True)
    for x in (-.075, -.03, .03, .075): p = at(x, .405, 6.0); k.add(cone(p + V(0, 0, .02), p - V(0, -.01, .055), .013, sides=5, rings=3), '#fff0d2', 'horn2', 'head')
    for sx in (-1, 1):
        for j in range(3): k.add(tube([at(sx * (.165 + .045 * j), .345 - .05 * j, 6.13 - .01 * j), at(sx * (.155 + .035 * j), .33 - .04 * j, 6.02), at(sx * (.11 + .03 * j), .30 - .03 * j, 5.90)], [.004, .016, .003], 5, 6), MINT, 'ember', 'head', glow=.9)
    for i in range(18):                                                      # hair: pale fleshy locks
        a = 58 + 244 * i / 17; L = r.uniform(1.2, 1.8) * (1.0 if 100 < a < 260 else .90); w = r.uniform(.050, .075); s = r.uniform(-10, 10)
        k.add(tube([polar(a, .24, 6.62), polar(a, .43, 6.25), polar(a + s, .50 + .08 * r.random(), 5.85), polar(a - s, .56 + .14 * r.random(), 6.62 - L * .85), polar(a + s, .60 + .16 * r.random(), 6.62 - L)], [w * .8, w, w * 1.05, w * .8, .006], 5, 9), lambda v, n: mix('#fbe9cd', '#b98299', smooth(6.3, 5.0, v[:, 2])), 'velvet', ['head', 'neck2', 'neck1'], smooth=True)

    # The hat: one broad cap, a second on it, and a crown of coral fungus -------------------------------------------
    tilt_ = rot('x', 12); put = lambda m: turned(M_t(m, m.v - V(0, 0, 6.5)), tilt_, V(0, 0, 6.64))
    for (R, z, zr, th, lob, sd, bl, tt_) in ((1.56, 6.98, 6.44, .24, 9, 3, 26, DUSKS), (.92, 7.22, 6.98, .19, 6, 5, 0, ((0, '#3f6f78'), (.35, '#4a4a74'), (.65, '#8a5290'), (1, '#d0849c')))):
        m, at_ = parasol(R, z, zr, th, lob, sd); t = m.t; below = smooth(1.30, 1.5, t)[:, None]; col = ramp(np.minimum(t, 1), *tt_) * (1 - below) + ramp(t, (1.3, '#d99a86'), (1.8, '#c9744e'), (2.3, '#ffb14a')) * below
        k.add(put(m), col, 'cap2', 'head', smooth=48, glow=.38 * smooth(1.6, 2.3, t), over=(CREAM_, lambda v, n, t=t: np.where(t < 1.02, t - .97, np.where(t < 1.25, .2, -.2)), .035))
        if bl: g = gills(at_, th, bl, .13, 4, 1 - 1 / bl); k.add(put(g), mix('#ffb648', '#f0a07e', g.t), 'ember', 'head', smooth=True, glow=.70 - .4 * g.t); brim = at_
    k.add(put(lathe([(.30, 7.10), (.34, 7.24), (.24, 7.40), (.10, 7.50), (.01, 7.52)], 9, wob=.05, seed=2)), lambda v, n: mix('#94588f', '#f0b8a4', smooth(7.25, 7.6, v[:, 2])), 'cap2', 'head', smooth=48)
    for i in range(12):
        p = put(M([brim(-1 + (i + .5) / 6, .97, .2)], [])).v[0]; L = r.uniform(.14, .40); e_ = p - V(0, 0, L); s = r.uniform(.045, .065)
        k.add(tube([p, e_], .010, 4, 2), CREAM_, 'velvet', 'head', glow=.3); k.add(orb(e_, (s, s, s * 1.45), 7, 5), AMBER if i % 3 else MINT, 'ember', 'head', glow=1.0)
    def coral(p, d, L, w, depth, seed, top):
        q = np.random.default_rng(seed); e = p + d * L; t0, t1 = 1 - (depth + 1) / (top + 1), 1 - depth / (top + 1); cs = ((0, '#8f3f62'), (.5, '#d0607a'), (.85, '#f29a86'), (1, '#ffe6bc'))
        m = tube([p - d * w * .3, (p + e) / 2 + q.normal(0, L * .06, 3), e], [w, w * .84, w * .78 if depth else w * .45], 7 if depth > 1 else 6, 5 if depth else 4); k.add(m, ramp(t0 + (t1 - t0) * m.t, *cs), 'coral2', 'head', smooth=True, glow=.20 * (t0 + (t1 - t0) * m.t) ** 2)
        if depth:
            for s in (-1, 1) if depth < top or top < 3 else (-1, 0, 1):
                ax = unit(np.cross(d, q.normal(size=3))); coral(e - d * w * .35, unit(rot(ax, s * q.uniform(20, 36)) @ d + V(0, 0, .22)), L * q.uniform(.62, .84), w * .72, depth - 1, seed * 3 + s + 2, top)
    for i, (a, R, L, dd, out, w) in enumerate(((-68, .62, .52, 3, .62, .125), (68, .62, .52, 3, .62, .125), (-125, .66, .38, 2, .6, .10), (125, .66, .38, 2, .6, .10), (-22, .60, .24, 2, .35, .075), (24, .62, .28, 2, .35, .075), (180, .62, .38, 2, .5, .09))):
        p = put(M([polar(a, R, 7.05)], [])).v[0]; coral(p, unit(polar(a, out, 1)), L, w, dd, 100 + i * 7, dd)
    k.bone('mouth', (0, .5, 5.98), 'head'); k.bone('top', (0, 0, 7.5), 'head')


def M_t(m, v): o = M(v, m.f); o.t, o.q = m.t, m.q; return o


def parasol(R, z, zr, thick, lobes, seed, cols=44, rows=6, notch=.10, below=4):
    """The same as shelf(), all the way around."""
    r = np.random.default_rng(seed); tall = r.uniform(.94, 1.04, lobes); ph = r.uniform(0, 1)
    def reach(u):
        q = (u + 1) / 2 * lobes + ph; i = int(math.floor(q)) % lobes; hump = abs(math.sin(math.pi * q)) ** .55; return 1 - notch * (1 - hump) + (tall[i] - 1) * hump
    def at(u, t, down=0.0, out=0.0): s = t * (1 - (1 - reach(u)) * t ** 1.3); return polar(180 * u, R * s + out + .004, z + (zr - z) * s ** 2.2 - down)
    v, ts, us = [], [], []; U = np.linspace(-1, 1, cols, endpoint=False)
    for t in np.linspace(0, 1, rows + 1):
        for u in U: v.append(at(u, t)); ts.append(t); us.append(u)
    for q, d, o in ((1.08, .30, .20), (1.18, .75, .16), (1.30, 1.0, -.12)):
        for u in U: v.append(at(u, 1, thick * d, thick * o * .7)); ts.append(q); us.append(u)
    for t in np.linspace(.88, .02, below):
        for u in U: v.append(at(u, t, thick * (.55 + .30 * t))); ts.append(1.30 + (1 - t)); us.append(u)
    v = np.array(v) + r.normal(0, .012, (len(v), 3)) * (np.array(ts) > .1)[:, None]; n = len(v) // cols
    m = M(v, [(j * cols + i, j * cols + (i + 1) % cols, (j + 1) * cols + (i + 1) % cols, (j + 1) * cols + i) for j in range(n - 1) for i in range(cols)]); m.t = np.array(ts)
    m.q = np.stack([np.clip(m.t, 0, 1) * R * .5, np.abs((np.array(us) * 2.5 + .5) % 2 - 1), np.full(len(v), 1.0), np.full(len(v), .3)], 1); return closed(m), at
