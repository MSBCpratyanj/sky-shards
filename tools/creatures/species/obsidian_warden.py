from kit import *


# ---- helpers of this file

def blade(base, way, up, length, width, ridge=.3, droop=.1, prof=(.35, .8, 1, .8, .02), rows=4, thick=.012, notch=0.0, under=True):
    """Faceted feather, leaf or blade with a sharp middle ridge. notch: the foot edges reach back (zigzag seam)."""
    w = unit(way); n = unit(V(up) - w * (V(up) @ w)); s = np.cross(w, n); v, f, t = [], [], []; q = 4 if under else 3
    for i in range(rows + 1):
        a = i / rows; half = np.interp(a, np.linspace(0, 1, len(prof)), prof) * width * .5
        back = w * notch * length if i == 0 else 0
        mid = V(base) + w * length * a - n * droop * length * a * a
        v += [mid - s * half - back, mid + n * ridge * half, mid + s * half - back]; t += [a] * 3
        if under: v.append(mid - n * thick * (1 - .7 * a)); t.append(a)
    for i in range(rows):
        a, b = i * q, i * q + q; f += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1)]
        if under: f += [(a + 2, a + 3, b + 3, b + 2), (a + 3, a, b, b + 3)]
    m = M(v, f); m.t = np.array(t); m.q = q
    return m

def blade_color(m, c0, c1, rim=1.22):
    """From foot to tip c0 -> c1, lighter towards the edges."""
    c = mix(c0, c1, m.t); e = np.arange(len(m.v)) % m.q
    return np.clip(c * np.where((e == 0) | (e == 2), rim, .96)[:, None], 0, 1)

def coat(k, center, axis, count, start, length, width, colors, bone, flow, lift=.14, skip=None, seed=0, kind='feather', rows=3, turn=0, sink=.015, fit=True, prof=(.5, 1, .9, .03), ridge=.35, droop=.1, smooth=22, thick=.012):
    """One row of overlapping blades around the body."""
    r = np.random.default_rng(seed); ax = unit(axis); w = unit(V(0, 0, 1) - ax * ax[2]); u = np.cross(ax, w); ms, cs = [], []
    for i in range(count):
        a = math.radians(turn) + 2 * math.pi * (i + start) / count; d = u * math.cos(a) + w * math.sin(a)
        if skip and skip(d): continue
        try: p, n = k.on_body(V(center) + d * 3, -d)
        except AssertionError: continue
        fl = V(flow); fl = unit(fl - n * (fl @ n))
        m = blade(p - n * sink, unit(fl + n * lift + r.normal(0, .035, 3)), n, length * r.uniform(.9, 1.12), width * r.uniform(.92, 1.1), ridge, droop, prof, rows, thick)
        c0, c1 = colors(d, r) if callable(colors) else colors
        ms.append(m); cs.append(blade_color(m, c0, c1) * r.uniform(.88, 1.14))
    if ms: k_later.append((join(ms), np.vstack(cs), kind, bone, smooth, fit))

k_later = []   # rows are laid on the bare body first and added together afterwards
def coat_done(k):
    for m, c, kind, bone, smooth, fit in k_later: k.add(m, c, kind, bone, smooth=smooth, fit=fit)
    k_later.clear()

def wrap(k, stations, start, end, count=28, lift=.02, thick=.016, color=BROWN, kind='leather', piping=GOLD, pipe=.011, bone='skin', pipe_kind='metal'):
    """Blanket or cuirass around the body: stations = (center, axis) from one edge to the other."""
    L = [k.loop(c, a, start if np.ndim(start) == 0 else start[i], end if np.ndim(end) == 0 else end[i], count, lift) for i, (c, a) in enumerate(stations)]
    n = len(L); v = []
    for P, O in L: v += list(P + O * thick)
    for P, O in L: v += list(P - O * .01)
    N = n * count; f = []
    for i in range(n - 1):
        for j in range(count - 1):
            a, b = i * count + j, (i + 1) * count + j
            f += [(a, a + 1, b + 1, b), (N + a, N + b, N + b + 1, N + a + 1)]
    rim = [j for j in range(count)] + [i * count + count - 1 for i in range(1, n)] + [(n - 1) * count + j for j in range(count - 2, -1, -1)] + [i * count for i in range(n - 2, 0, -1)]
    for i in range(len(rim)): a, b = rim[i], rim[(i + 1) % len(rim)]; f.append((b, a, a + N, b + N))
    m = M(v, f); mid = V(stations[n // 2][0]); q = len(f) and m.f[0]; nn = np.cross(m.v[q[1]] - m.v[q[0]], m.v[q[3]] - m.v[q[0]])
    if nn @ (m.v[q[0]] - mid) < 0: m.f = [x[::-1] for x in m.f]
    k.add(m, color, kind, bone, smooth=50)
    if piping:
        e = m.v[rim + [rim[0]]]; k.add(tube(e, pipe, 5, len(e)), piping, pipe_kind, bone, smooth=True)
    return L

def shield(k, at, out, down, size, color='#6d6677', trim=GOLD, bone='skin', point=.55, thick=.022, gem=None, bulge=.35):
    """Armour plate with a golden rim: size = half width, half height."""
    w, h = size; o = [(-.8, -1), (0, -1.12), (.8, -1), (1, -.55), (.92, .25), (0, 1 + point * .3), (-.92, .25), (-1, -.55)]
    fr = frame(at, out, down)
    k.add(slab([(x * w, y * h) for x, y in o], thick, .005).at(fr), trim, 'metal', bone)
    v = [(x * w * .84, y * h * .84, thick) for x, y in o] + [(x * w * .5, y * h * .5, thick + w * bulge * .6) for x, y in o]
    k.add(hull(v, .004).at(fr), color, 'metal', bone, smooth=False)
    if gem: k.gem((fr @ np.append(V(0, 0, thick + w * bulge * .55), 1))[:3], out, down, w * .30, gem, bone)

def lay(k, pts, lift=.03, count=16):
    """Path over the body near the given points: (points, normals), for straps that run across."""
    P = np.array([k.nearest(p, lift)[0] for p in curve(pts, count)])
    for _ in range(2): P[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4
    N = np.array([k.nearest(p)[1] for p in P]); T = np.gradient(P, axis=0)
    return P, np.array([unit(n - unit(t) * (n @ unit(t))) for n, t in zip(N, T)])

def grip(k, a, b, height=.2, way=(0, 0, 1), thick=.024, leather='#8a5145', metal=GOLD, bone='seat', coils=5):
    """Lighter version of k.handle: metal arch with a wrapped leather grip."""
    a, b, w = V(a), V(b), unit(way)
    pts = [a, a + w * height * .75, a + (b - a) * .16 + w * height, (a + b) / 2 + w * height * 1.05, b - (b - a) * .16 + w * height, b + w * height * .75, b]
    k.add(tube(pts, thick, 6, 15), metal, 'metal', bone, smooth=True)
    c = curve(pts, 41)[13:28]; k.add(tube(c[::2], thick * 1.45, 7, 8), leather, 'leather', bone, smooth=True)
    for i in np.linspace(0, 14, coils).astype(int): k.add(ring(c[i], c[min(i + 1, 14)] - c[max(i - 1, 0)], thick * 1.45, thick * .28, 7, 3), DARK if 0 < i < 14 else metal, 'leather' if 0 < i < 14 else 'metal', bone, smooth=True)
    for p in (a, b): k.add(box(p, (thick * 1.9, thick * 1.9, thick * .9), .006, segments=1), metal, 'metal', bone)

def rivets(k, pts, outs, size=.016, color=GOLD, bone='skin'):
    k.add(join([ball(V(p) + unit(o) * size * .3, size, 1) for p, o in zip(pts, outs)]), color, 'metal', bone, smooth=True)

def wide_stirrup(k, top, length, side=-1, size=.10, color=GOLD, bone='body', width=.05):
    """Strap with a big three-cornered golden stirrup. Returns the place of the foot."""
    top = V(top); e = top - V(0, 0, length); a = size
    k.strap([top, (top + e) / 2, e], V(side, 0, 0), width, .014, bone=bone)
    k.buckle(top * .45 + e * .55 + V(side, 0, 0) * .014, (side, 0, 0), (0, 0, 1), width * .62, color, bone)
    pts = [e + V(0, y * a, z * a) for y, z in ((-.35, .05), (.35, .05), (1.05, -1.55), (.85, -1.75), (-.85, -1.75), (-1.05, -1.55), (-.35, .05))]
    for p, q in zip(pts[:-1], pts[1:]): k.add(tube([p, q], a * .15, 6, 2), color, 'metal', bone, smooth=True)
    k.add(box(e + V(0, 0, -a * 1.70), (.055, a * .85, a * .09), .006), color, 'metal', bone)
    k.add(box(e + V(0, 0, -a * 1.58), (.045, a * .72, a * .06), .004), DARK, 'leather', bone)
    return e + V(0, 0, -a * 1.5)

# calm stone without cobbles, with bright chipped edges
KINDS['slate'] = dict(cell=.42, crease=.07, jitter=.10, tilt=.09, noise=5, grain=.26, edge=.70, width=.020, rough=.80, fine=.0025)

def block(at, half, seed=0, turn=None, taper=1.0, jitter=.24, bulge=.36, bevel=.026):
    """Rough hewn block: eight shifted corners and a hump on every side. taper = size of the top against the foot."""
    r = np.random.default_rng(seed); h = V(half); p = []
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1): q = V(x, y, z) * (1 + r.uniform(-jitter, jitter * .4, 3)); p.append(q)
    for a in range(3):
        for s in (-1, 1): q = r.uniform(-.45, .45, 3); q[a] = s * (1 + r.uniform(.5, 1) * bulge); p.append(q)
    p = np.array(p); g = 1 + (taper - 1) * (p[:, 2:] + 1) / 2; p[:, :2] *= g; p = p * h
    if turn is not None: p = p @ (rot(*turn) if isinstance(turn, tuple) else turn).T
    return hull(p + V(at), bevel)

def shatter(m, seeds, gap=.03, bevel=.02):
    """Breaks a convex body into blocks with gaps: one piece per seed point."""
    seeds = [V(s) for s in seeds]; out = []
    for i, a in enumerate(seeds):
        def work(bm):
            for j, b in enumerate(seeds):
                if i == j or not bm.verts: continue
                n = unit(b - a)
                bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=tuple((a + b) / 2 - n * gap / 2), plane_no=tuple(n), clear_outer=True)
        q = _raw(m, work)
        if len(q) > 5: out.append(hull(q, bevel))
    return out

def _raw(m, work):
    bm = bmesh.new(); vs = [bm.verts.new(tuple(p)) for p in m.v]
    for f in m.f:
        try: bm.faces.new([vs[i] for i in f])
        except ValueError: pass
    work(bm); q = np.array([tuple(v.co) for v in bm.verts]); bm.free(); return q

STONE, STONE2, DARKST, BROWNST, SHARD, PINK, VIOLET = '#6d5a7e', '#7d6a8c', '#4a3c58', '#96776a', '#b0786a', '#ff58d2', '#a95ae6'
SEAT, HULL = '#83363f', '#5c3a3c'

def build(k):
    k.zoom = 1.05
    k.bone('root', (0, 0, 0)); k.bone('body', (0, 0, 1.95), 'root', (0, 0, 2.5)); k.bone('neck1', (0, .30, 2.86), 'body'); k.bone('head', (0, .46, 2.94), 'neck1', (0, .8, 3.0)); k.bone('eye_l', (-.13, .86, 2.97), 'head')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.46, .0, 1.58), (-.55, .06, .98), (-.58, .0, .16), (-.58, .42, .06)], 'body')
    k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], [(-1.0, .0, 2.66), (-1.36, .06, 2.08), (-1.62, .14, 1.62), (-1.70, .22, .75)], 'body')
    r = np.random.default_rng(2)
    def put(m, color=STONE, bone='body', fit=False, mirror=False, kind='slate', glow=0.0, vary=.10): k.add(m, lighter(color, r.uniform(1 - vary, 1 + vary)), kind, bone, smooth=False, fit=fit, mirror=mirror, glow=glow)
    core = '#33283f'

    # Dark core that joins the blocks
    k.add(tube([(0, 0, 1.40), (0, 0, 1.75), (0, .0, 2.2), (0, -.02, 2.7), (0, -.05, 3.0)], [.26, .30, .48, .66, .50], 10, 10, .72, up=(0, 1, 0)), core, 'slate', 'body', smooth=False, fit=True)
    for sx, s in ((-1, 'l'), (1, 'r')):
        P = lambda n: k.bones[n.replace('_l_', '_%s_' % s)]['at']
        k.add(tube([P('arm_l_a') + V(-sx * .3, 0, 0), P('arm_l_a'), P('arm_l_b'), P('arm_l_c')], [.24, .22, .17, .20], 8, 8), core, 'slate', ['arm_%s_a' % s, 'arm_%s_b' % s, 'arm_%s_c' % s], smooth=False, power=8)
        k.add(tube([P('leg1_l_a') + V(0, 0, .1), P('leg1_l_a'), P('leg1_l_b'), P('leg1_l_c')], [.22, .23, .20, .26], 8, 8), core, 'slate', ['leg1_%s_a' % s, 'leg1_%s_b' % s], smooth=False, power=8)

    # Trunk ------------------------------------------------------------------
    # chest: its right side (+x) and left side (-x) are built differently, like the picture
    put(block((.46, .30, 2.44), (.30, .30, .42), 11, ('y', -14)), STONE2, fit=True)
    put(block((.40, .16, 2.98), (.33, .36, .20), 12, ('y', 20)), STONE, fit=True)
    put(block((-.58, .20, 2.84), (.46, .42, .24), 13, ('y', -16)), STONE2, fit=True)
    put(block((-.44, .28, 2.34), (.34, .30, .26), 14, ('y', 8)), DARKST, fit=True)
    put(block((.0, .24, 1.96), (.36, .28, .16), 15), DARKST, fit=True)
    put(hull([(-.44, .30, 1.90), (.44, .30, 1.90), (.36, .36, 1.70), (-.36, .36, 1.70), (0, .40, 1.72), (.40, -.24, 1.88), (-.40, -.24, 1.88), (.34, -.26, 1.66), (-.34, -.26, 1.66)], .025), STONE, fit=True)
    put(hull([(-.30, .26, 1.70), (.30, .26, 1.70), (0, .34, 1.62), (-.12, .20, 1.30), (.12, .20, 1.30), (0, .24, 1.24), (-.28, -.24, 1.68), (.28, -.24, 1.68), (0, -.18, 1.32)], .025), DARKST, fit=True)
    # recess of the heart: broken glowing rock around a crystal
    put(block((0, .40, 2.24), (.20, .10, .24), 16, bulge=.0), '#6a2a66', glow=.12, vary=0)
    for x, z, a in ((-.17, 2.36, 30), (.18, 2.30, -40), (-.13, 2.06, 120), (.14, 2.05, -120)): put(crystal((x, .45, z), (-x * .8, .5, (2.2 - z) * .8), .13, .035, 5), PINK, kind='crystal', glow=.75, vary=0)
    H = V(0, .52, 2.21); o = [(math.cos(a) * .135, .0, math.sin(a) * .20) for a in np.linspace(0, 2 * math.pi, 6, endpoint=False) + math.pi / 2]
    v = [H + V(q) for q in o] + [H + V(0, .15, .02), H - V(0, .15, 0)]; k.add(M(v, [(i, 6, (i + 1) % 6) for i in range(6)] + [((i + 1) % 6, 7, i) for i in range(6)]), lambda v, n: mix(PINK, '#ffd0f6', smooth(.05, .20, np.abs(v[:, 1] - H[1]))), 'crystal', 'body', smooth=False, glow=.85)
    # back
    put(block((-.34, -.34, 2.72), (.40, .28, .36), 17, ('y', -8)), STONE, fit=True); put(block((.38, -.34, 2.68), (.38, .28, .38), 18, ('y', 10)), STONE2, fit=True)
    put(block((0, -.34, 2.18), (.42, .22, .28), 19), DARKST, fit=True); put(block((0, -.42, 2.98), (.34, .22, .18), 20), STONE, fit=True)
    k.crystals((-.42, -.62, 2.72), (-.2, -1, .55), .42, VIOLET, 3, 'body', .35, .6, 3); k.crystals((.36, -.62, 2.50), (.3, -1, .4), .30, VIOLET, 2, 'body', .35, .6, 4)

    # Shoulders --------------------------------------------------------------
    put(block((-1.08, .02, 2.86), (.38, .40, .28), 21, ('y', -14)), STONE2, 'arm_l_a'); put(block((-1.34, -.04, 2.66), (.24, .32, .24), 22, ('y', -30)), STONE, 'arm_l_a')
    put(block((1.12, .04, 2.80), (.29, .31, .33), 23, ('y', 10)), STONE2, 'arm_r_a'); put(block((.86, -.22, 2.96), (.28, .28, .26), 24, ('y', 12)), STONE, 'arm_r_a')
    def shards(at, list_, bone):
        for w, l, rad, c, g in list_:
            m = crystal(at + V(w) * V(.16, .1, 0), w, l, rad, 6, .42, .8); k.add(m, mix(lighter(c, .62), lighter(c, 1.3), m.t), 'crystal' if g else 'slate', bone, smooth=False, glow=m.t * g + g * .4)
    shards(V(-1.06, -.10, 3.02), [((-.25, -.05, 1), .82, .19, VIOLET, .45), ((.62, .1, 1), .48, .10, VIOLET, .45), ((-1.1, .1, .9), .50, .115, VIOLET, .45), ((-.5, -.9, .9), .44, .11, VIOLET, .45)], 'arm_l_a')
    shards(V(.80, -.20, 3.10), [((.30, -.1, 1), .72, .17, SHARD, 0), ((.02, .30, 1), .42, .13, '#87709a', 0), ((1.0, -.2, .9), .40, .11, '#87709a', 0)], 'arm_r_a')

    # Arms: brown upper arms, enormous fists -----------------------------------
    for sx, s in ((-1, 'l'), (1, 'r')):
        e = k.bones['arm_%s_a' % s]['at'] * .42 + k.bones['arm_%s_b' % s]['at'] * .58
        put(block(e + V(0, .02, 0), (.24, .25, .33), 31 + sx, ('y', 32 * -sx)), BROWNST, 'arm_%s_a' % s)
        put(block(k.bones['arm_%s_b' % s]['at'] + V(sx * .02, 0, -.10), (.21, .23, .17), 36 + sx, ('y', -28 * sx)), DARKST, 'arm_%s_b' % s)
    def fist(c, size, seed, tilt):
        q = np.random.default_rng(seed); p = q.normal(size=(34, 3)); p /= np.linalg.norm(p, axis=1)[:, None]; p = np.sign(p) * np.abs(p) ** .62
        return hull((p * V(size) * q.uniform(.90, 1.04, (34, 1))) @ rot('y', tilt).T + c, 0)
    # its left, split by glowing cracks
    c = V(-1.78, .20, 1.36); f = fist(c, (.64, .60, .86), 5, -10)
    seeds = [c + V(x, y, z) for x, y, z in ((.24, .34, .52), (-.30, .36, .56), (.36, .30, -.02), (-.02, .42, -.34), (-.48, .30, -.06), (-.30, .30, -.74), (.36, .22, -.62), (.0, -.40, .45), (-.12, -.42, -.35))]
    for i, m in enumerate(shatter(f, seeds, .062, .024)): put(m, (STONE, STONE2, DARKST)[i % 3 if i else 1], 'arm_l_c')
    g = M(c + (f.v - c) * .915, f.f); put(g, PINK, 'arm_l_c', kind='glow', glow=.85, vary=0)
    for x, y, z in ((.60, .22, -.10), (.58, .20, -.42)): put(block(c + V(x, y, z), (.15, .20, .15), int(z * -100)), STONE, 'arm_l_c')
    # its right, whole, with finger blocks and brown shards
    c = V(1.74, .20, 1.34); f = fist(c, (.52, .50, .80), 9, 12)
    seeds = [c + V(x, y, z) for x, y, z in ((.05, .25, .35), (.35, .2, -.15), (-.15, .3, -.35), (.15, -.35, .2), (-.05, -.3, -.5), (.2, .25, -.75))]
    for i, m in enumerate(shatter(f, seeds, .010, .024)): put(m, (STONE2, STONE, STONE2)[i % 3], 'arm_r_c')
    for x, y, z, s in ((-.46, .34, -.30, .19), (-.34, .42, -.62, .21), (-.52, .02, .10, .24), (-.45, -.05, -.45, .19)): put(block(c + V(x, y, z), (s, s, s * .95), int(s * 1000 + z * 10)), STONE2, 'arm_r_c')
    shards(c + V(.36, -.02, .52), [((.10, .0, 1), .62, .16, SHARD, 0), ((.60, .1, 1), .55, .15, '#87709a', 0)], 'arm_r_c')
    shards(c + V(.50, .02, .10), [((.65, .1, .9), .42, .14, '#87709a', 0)], 'arm_r_c')

    # Legs ---------------------------------------------------------------------
    for sx, s in ((-1, 'l'), (1, 'r')):
        n = 'leg1_%s_' % s
        put(block((sx * .50, .05, 1.36), (.29, .30, .34), 41 + sx, ('y', -9 * sx)), BROWNST, n + 'a'); put(block((sx * .42, .22, 1.24), (.20, .16, .24), 44 + sx, ('y', -9 * sx)), BROWNST, n + 'a')
        put(block((sx * .54, .20, 1.0), (.18, .16, .15), 47 + sx), DARKST, n + 'b')
        put(block((sx * .58, -.02, .52), (.42, .40, .50), 50 + sx, taper=.74, jitter=.12), STONE, n + 'b')
        put(block((sx * .56, .20, .72), (.24, .20, .28), 53 + sx, taper=.8), STONE2, n + 'b')
        for x, y, h, w, c_ in ((.74, .40, .20, .24, STONE2), (.42, .44, .24, .25, '#8d7880'), (.60, -.34, .17, .26, STONE)): put(block((sx * x, y, h - .01), (w, .24, h), int(x * 100) + sx, taper=.62, jitter=.14), c_, n + 'c')

    # Chips and edges that stand out
    for x, y, z, sz, c_, b in ((-.80, .52, 3.02, .13, STONE, 'body'), (-.25, .52, 2.93, .11, STONE2, 'body'), (.62, .50, 2.78, .13, STONE, 'body'), (.68, .46, 2.36, .13, DARKST, 'body'), (-.66, .50, 2.20, .11, STONE, 'body'), (.20, .46, 1.90, .09, STONE2, 'body'), (-.16, .48, 1.92, .08, STONE, 'body'),
            (-1.20, .36, 2.98, .15, STONE, 'arm_l_a'), (-1.46, .16, 2.80, .13, STONE2, 'arm_l_a'), (1.32, .28, 2.98, .12, STONE, 'arm_r_a'), (1.02, .36, 2.58, .12, DARKST, 'arm_r_a'), (.98, .10, 3.12, .13, STONE2, 'arm_r_a'),
            (.80, .22, .84, .13, STONE2, 'leg1_r_b'), (.36, .30, .46, .12, STONE, 'leg1_r_b'), (.90, .10, .40, .14, STONE, 'leg1_r_b'), (-.82, .20, .80, .13, STONE2, 'leg1_l_b'), (-.36, .32, .52, .13, STONE, 'leg1_l_b'), (-.90, .06, .36, .14, STONE, 'leg1_l_b'), (.70, .24, 1.50, .12, BROWNST, 'leg1_r_a'), (-.70, .24, 1.48, .12, BROWNST, 'leg1_l_a'),
            (.55, -.40, .70, .16, STONE2, 'leg1_r_b'), (-.60, -.40, .66, .17, STONE2, 'leg1_l_b'), (.62, -.60, 2.86, .15, STONE2, 'body'), (-.66, -.56, 2.98, .14, STONE2, 'body'), (.10, -.62, 2.72, .14, DARKST, 'body'), (.22, -.52, 2.16, .13, STONE, 'body'), (-.26, -.50, 2.06, .12, STONE, 'body'),
            (2.10, .52, 1.62, .15, STONE2, 'arm_r_c'), (1.62, .66, 1.86, .14, STONE, 'arm_r_c'), (1.95, -.34, 1.40, .17, STONE, 'arm_r_c'), (-1.44, -.38, 1.72, .15, STONE2, 'arm_l_c')):
        put(rock((x, y, z), (sz, sz * .9, sz * .85), int(abs(x * 700 + z * 90)), 13, .014), c_, b)

    # Head -----------------------------------------------------------------------
    h = V(0, .66, 2.98); hd = lambda pts, bev=.014: hull([h + V(sx * x, y, z) for x, y, z in pts for sx in (-1, 1)], bev)
    put(hd([(.25, .12, .06), (.31, -.06, .13), (.04, .24, .12), (.17, .11, .28), (.04, .03, .35), (.21, -.26, .30), (.05, -.32, .36), (.28, -.26, .02), (.1, -.26, -.12)]), STONE2, 'head')
    put(hd([(.035, .245, -.03), (.20, .15, .02), (.035, .17, -.37), (.13, .13, -.24), (.05, -.05, -.26), (.22, -.02, -.06), (.035, .26, -.16)]), STONE, 'head')
    k.add(hull([h + V(*p) for p in ((-.01, .29, .025), (-.01, .22, .12), (-.31, .10, .175), (-.31, .13, .105), (-.27, -.02, .20), (-.15, .245, .06), (-.17, .19, .14))], .010), lighter(STONE2, 1.1), 'slate', 'head', smooth=False, mirror=True)
    e = h + V(-.125, .205, -.012); k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1); fr = frame(e, (-.32, 1, -.05), (-.30, 0, 1))
    k.add(hull([(x, y, z) for x, y in ((-.095, .010), (-.02, .036), (.075, .018), (.10, -.012), (.02, -.042), (-.055, -.030)) for z in (-.03, .022)], .004).at(fr), PINK, 'glow', 'eye_l', smooth=False, glow=1.0, mirror=True)
    k.add(ball((0, 0, .020), (.022, .012, .008), 2).at(fr), '#ffe0fa', 'eye', 'eye_l', glow=1.0, mirror=True)
    for b, t, w in (((-.20, -.06, .24), (-.34, -.34, .48), .10), ((-.27, -.06, .06), (-.40, -.20, .15), .065)):
        k.add(cone(h + V(b), h + V(t), w, (-.03, .02, 0), 5, 4, power=.9), along(h + V(b), h + V(t), (0, STONE), (1, '#a98c9c')), 'slate', 'head', smooth=False, mirror=True)

    # Saddle: a pilot's seat on the shoulders ---------------------------------------
    top = V(0, -.30, 3.70); red = SEAT
    k.sockets(top, top + V(-.17, .43, .22), top + V(-.25, .38, -.46), 'body', h + V(0, .42, -.28), 'head', h + V(0, -.1, .72))
    k.layer = 'saddle'
    k.seat(top, .62, .56, .66, red, HULL, GOLD, 'metal', red, emblem=None, caps=None, lean=11)
    for z in (.20, .40):
        for x in (-.14, .0, .14): k.add(box(top + V(x, -.325 - (z - .02) * .19, z), (.062, .030, .085), .022, ('x', 11), 1), lighter(red, 1.15), 'leather', 'seat', smooth=True)
    k.add(box(top + V(0, 0, -.16), (.34, .36, .055), .015, segments=1), HULL, 'wood', 'seat')
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .30, -.34, -.16), top + V(sx * .33, .0, -.13), top + V(sx * .33, .30, -.14), top + V(sx * .36, .46, -.30), top + V(sx * .38, .50, -.52)], .040, 7, 14, 1.2), GOLD, 'metal', 'seat', smooth=True)
        k.add(tube([top + V(sx * .31, -.30, -.16), top + V(sx * .36, -.38, -.36), top + V(sx * .36, -.38, -.62)], .038, 7, 7), GOLD, 'metal', 'seat', smooth=True)
        k.add(tube([top + V(sx * .33, -.30, .26), top + V(sx * .335, .02, .26), top + V(sx * .335, .10, .22), top + V(sx * .33, .12, -.10)], .028, 6, 12, 1.2), HULL, 'leather', 'seat', smooth=True)
        k.add(box(top + V(sx * .25, .38, -.50), (.09, .13, .018), .006, segments=1), GOLD, 'metal', 'seat'); k.add(tube([top + V(sx * .25, .30, -.50), top + V(sx * .29, .20, -.30), top + V(sx * .31, .16, -.15)], .018, 6, 6), GOLD, 'metal', 'seat', smooth=True)
    grip(k, top + V(-.18, .44, -.18), top + V(.18, .44, -.18), .42, (0, 0, 1), .026)
    k.add(tube([top + V(-.34, .42, -.22), top + V(.34, .42, -.22)], .024, 6, 2), GOLD, 'metal', 'seat', smooth=True)
    for sx in (-1, 1):   # shoulder straps down to the belt
        ax = unit(V(1.45, 0, sx * .52)); cc = V(sx * .24, 0, 2.45)
        P, O = k.loop(cc, ax, 100, 246, 26, .022); k.strap(P, O, .125, .020, '#6e4638'); i = 13; k.buckle(P[i] + O[i] * .02, O[i], P[i] - P[i + 1], .095)
        P, O = k.loop(cc, ax, 90, -66, 18, .022); k.strap(P, O, .125, .020, '#6e4638')
    k.girth((0, 0, 1.79), (0, .03, 1), 0, 360, .135, .018, 34, color='#6e4638', buckles=(200, 340))
    P, O = k.loop((0, 0, 1.79), (0, .03, 1), 269, 271, 3, .05); belt = P[1]

    k.layer = 'reinforced'
    fr = frame(belt + V(0, 0, -.01), (0, 1, 0), (0, 0, 1)); q = [(-.17, .10), (-.10, .16), (.10, .16), (.17, .10), (.13, -.08), (0, -.20), (-.13, -.08)]
    k.add(slab(q, .035, .008).at(fr), GOLD, 'metal', 'body'); k.add(slab([(x * .72, y * .72) for x, y in q], .046, .004).at(fr), HULL, 'leather', 'body')
    for sx in (-1, 1):
        for y in (-.22, .18): k.buckle(top + V(sx * .372, y, -.13), (sx, 0, 0), (0, 0, 1), .055, GOLD, 'seat')
        k.add(tube([top + V(sx * .43, -.10, -.52), top + V(sx * .43, -.10, .30)], .036, 7, 4), '#6a4436', 'wood', 'seat', smooth=True)
        for z in (-.50, .0, .30): k.add(ring(top + V(sx * .43, -.10, z), (0, 0, 1), .040, .016, 8, 4), GOLD, 'metal', 'seat', smooth=True)
        k.add(tube([top + V(sx * .43, -.10, .30), top + V(sx * .43, -.10, .40)], [.045, .075], 7, 3), '#6a4436', 'wood', 'seat')
        k.add(tube([top + V(sx * .43, -.10, -.16), top + V(sx * .30, -.10, -.16)], .024, 6, 2), GOLD, 'metal', 'seat', smooth=True)
        P, O = k.loop(V(sx * .24, 0, 2.45), unit(V(1.45, 0, sx * .52)), 128, 226, 7, .044); rivets(k, P, O, .020)
    k.layer = 'advanced'
    k.gem(belt + V(0, .035, -.01), (0, 1, 0), (0, 0, 1), .085, PINK)
    for sx in (-1, 1):
        c = top + V(sx * .43, -.10, .40); m = crystal(c - V(0, 0, .02), (0, 0, 1), .26, .075, 6, .55, .5); k.add(m, mix(PINK, '#ffc4f2', m.t), 'crystal', 'seat', smooth=False, glow=.75)
        k.gem(top + V(sx * .30, .46, -.05), (sx * .3, 1, 0), (0, 0, 1), .04, PINK, 'seat')
    k.gem(top + V(0, -.40, .66), (0, 1, -.2), (0, 0, 1), .055, PINK, 'seat')
    k.layer = 'armor'
    for sx, s in ((-1, 'l'), (1, 'r')):
        shield(k, (sx * .58, .425, .66), (0, 1, .10), (0, 0, -1), (.20, .24), '#6d6478', bone='leg1_%s_b' % s, thick=.035, gem=PINK)
        shield(k, V(sx * 1.16, .485, 2.80) if sx < 0 else V(1.14, .46, 2.80), (sx * .2, 1, .15), (0, 0, -1), (.20, .22), '#6d6478', bone='arm_%s_a' % s, thick=.04)
        shield(k, V(sx * .50, .435, 1.42), (sx * .1, 1, .1), (0, 0, -1), (.17, .19), '#6d6478', bone='leg1_%s_a' % s, thick=.035)
    k.layer = 'bags'
    P, O = k.loop((0, 0, 1.79), (0, .03, 1), 221, 223, 3, .03); k.bag(P[1] + V(0, 0, -.02), O[1], (0, 0, 1), (.36, .28, .20), '#6e4638', 'body')
    P, O = k.loop((0, 0, 1.79), (0, .03, 1), 60, 62, 3, .03); k.bag(P[1] + V(0, 0, -.02), O[1], (0, 0, 1), (.30, .24, .16), '#6e4638', 'body')
    k.roll(top + V(-.30, -.52, -.16), top + V(.30, -.52, -.16), .095, '#6b5a86', 'seat')
    k.layer = 'decor'
    P, O = k.loop((0, 0, 1.79), (0, .03, 1), 193, 195, 3, .12); k.lantern(P[1] + V(0, 0, .02), .085, '#ff7ae0', 'body')
    k.banner((0, .435, 1.70), (0, 1, .1), (0, 0, 1), (.26, .44), '#6e3a78', bone='body')
    for sx in (-1, 1): k.banner(top + V(sx * .43, -.10, .27) + V(sx * .045, 0, 0), (sx, 0, 0), (0, 0, 1), (.20, .38), '#6e3a78', bone='seat')
