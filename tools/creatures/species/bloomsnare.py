from sculpt import *
import sculpt

# Colours of the field guide
ROOT, ROOT2, ROOTD, LEAF, LEAF2, OLIVE, OLIVE2 = '#83504f', '#b3766f', '#482a36', '#0f3736', '#3a806f', '#2c3f33', '#5f764a'
PETAL, PETAL2, PETAL3, BULB, BULB2, AMBER, TOOTH, TOOTH2 = '#a82454', '#f4566f', '#ff97a0', '#c23a56', '#f47a7c', '#f59a1c', '#d99a88', '#fff0e0'
SEAT, VINE, VINE2, HULL, GREEN1, GREEN2 = '#6d3a4c', '#7f5a3e', '#6f8246', '#5c3a34', '#3c7a48', '#93c069'
X = V(1, 0, 0)
PAINT['root'] = dict(cell=.15, line=.24, thin=.022, lip=.18, tone=.08, warm=.07, fade=.45, relief=.0024, facet=.13, mottle=.15, big=3, stroke=.12, stretch=(1, 1, .3), fine=34, edge=.60, width=.016, rough=.84, sky=.24, bump=.0014)
PAINT['bough'] = dict(cell=.16, line=.12, thin=.018, lip=.12, tone=.10, warm=.07, fade=.5, relief=.001, facet=.16, mottle=.16, big=3, grain=.50, edge=.85, width=.016, rough=.84, sky=.24, bump=.0060)
for _k in ('root', 'bough'): kit.PAINTED[_k] = sculpt._painted(_k)

def shield(k, at, out, down, size, color='#6d6677', trim=GOLD, bone='skin', point=.55, thick=.022, gem=None, bulge=.35):
    """Armour plate with a golden rim: size = half width, half height."""
    w, h = size; o = [(-.8, -1), (0, -1.12), (.8, -1), (1, -.55), (.92, .25), (0, 1 + point * .3), (-.92, .25), (-1, -.55)]
    fr = frame(at, out, down)
    k.add(slab([(x * w, y * h) for x, y in o], thick, .005).at(fr), trim, 'metal', bone)
    v = [(x * w * .84, y * h * .84, thick) for x, y in o] + [(x * w * .5, y * h * .5, thick + w * bulge * .6) for x, y in o]
    k.add(hull(v, .004).at(fr), color, 'metal', bone, smooth=False)
    if gem: k.gem((fr @ np.append(V(0, 0, thick + w * bulge * .55), 1))[:3], out, down, w * .30, gem, bone)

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

def heal(m, rounds=12):
    """Triangles that the simplification folded over become dark slits: their corners move to the middle of their neighbours."""
    for _ in range(4):                                                                      # edges with more or fewer than two faces: folds inside the skin
        e = {}
        for q in m.f:
            for i in range(len(q)): x = tuple(sorted((q[i], q[(i + 1) % len(q)]))); e[x] = e.get(x, 0) + 1
        odd = [x for x, n in e.items() if n != 2]; to = np.arange(len(m.v))
        if not odd: break
        for a, b in odd:
            if to[a] == a and to[b] == b: m.v[a] = (m.v[a] + m.v[b]) / 2; to[b] = a
        faces = {}
        for q in m.f:
            q = [int(to[i]) for i in q]; q = tuple(x for i, x in enumerate(q) if x != q[i - 1])
            if len(q) > 2 and len(set(q)) == len(q): faces.setdefault(tuple(sorted(q)), []).append(q)
        used = [q[0] for q in faces.values() if len(q) == 1]; keep = sorted({i for q in used for i in q}); new = {i: j for j, i in enumerate(keep)}; m = M(m.v[keep], [tuple(new[i] for i in q) for q in used])
    F = [q[:3] for q in m.f] + [(q[0], q[2], q[3]) for q in m.f if len(q) > 3]; F = np.array(F); near = [set() for _ in m.v]
    for a, b, c in F: near[a] |= {b, c}; near[b] |= {a, c}; near[c] |= {a, b}
    for _ in range(rounds):
        n = np.cross(m.v[F[:, 1]] - m.v[F[:, 0]], m.v[F[:, 2]] - m.v[F[:, 0]]); N = np.zeros_like(m.v)
        for i in range(3): np.add.at(N, F[:, i], n)
        N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]; u = n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
        mid = np.array([m.v[list(q)].mean(0) if q else m.v[i] for i, q in enumerate(near)]); span = np.array([np.linalg.norm(m.v[list(q)] - m.v[i], axis=1).mean() if q else 1 for i, q in enumerate(near)])
        pit = np.sum((mid - m.v) * N, 1) > .45 * span; m.v[pit] = mid[pit]                              # single corners that sank in
        N2 = np.array([N[list(q)].mean(0) if q else N[i] for i, q in enumerate(near)]); bad = np.sum(u * N2[F].mean(1), 1) < .30
        if not bad.any(): break
        for i in np.unique(F[bad]): m.v[i] = m.v[list(near[i])].mean(0)
    return m

def build(k):
    k.view = 'right'; k.guide_pose = {'neck1': (0, 0, -10), 'head': (0, 0, -24)}; k.texture = 2048; k.warm = True
    k.guide = dict(size=(720, 660), turn=27, high=7, at=(0, -.05, 1.27), wide=4.35, lens=110)
    # Bones
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.25, 1.12), 'root', (0, .3, 1.15)); k.bone('neck1', (0, .48, 1.22), 'body'); k.bone('head', (0, .78, 1.38), 'neck1', (0, 1.5, 1.45))
    k.chain(['tail1', 'tail2'], [(0, -.95, 1.18), (0, -1.25, 1.16), (0, -1.62, 1.02)], 'body')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.36, .36, 1.02), (-1.14, .60, .98), (-1.24, .96, .16), (-1.30, 1.24, .05)], 'body')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.36, -.78, 1.02), (-1.04, -1.16, .88), (-1.14, -1.38, .16), (-1.20, -1.20, .05)], 'body')
    B, mv = V(0, 1.13, 1.45), unit(V(0, 1, -.12)); up = V(0, -mv[2], mv[1])
    k.bone('jaw', B - mv * .22 - up * .16, 'head', B + mv * .35 - up * .42)
    r = np.random.default_rng(8)

    # A knot of roots that stands on four legs of plaited strands -------------------------------------
    core = Clay(.03)
    for q in (core,): q.ball((0, -.28, 1.12), (.42, .80, .33)); q.ball((0, .30, 1.16), (.34, .40, .30)); q.limb([(0, .4, 1.18), (0, .60, 1.30), (0, .80, 1.38)], [.28, .24, .19], .10); q.limb([(0, -.8, 1.15), (0, -1.15, 1.15), (0, -1.4, 1.10)], [.28, .16, .06], .10)
    trunk_ = core.mesh(1800); c = Clay(.018); ways = []; c.items = list(core.items)
    limbs, r_ = [], np.random.default_rng(5)
    def bough_(pts, radii, sides=6, turn=0.0):
        """A root with flat sides that breaks at every point, not a smooth pipe."""
        p = np.array([V(q) for q in pts]); T = np.gradient(p, axis=0); side = None; v, f, al, ac = [], [], [], []; L = np.append(0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1)))
        for i, w in enumerate(T):
            w = unit(w); side = np.cross(w, V(.1, .2, 1)) if side is None else side; side = unit(side - w * (side @ w)); o = np.cross(side, w)
            for s in range(sides): g = turn + 2 * math.pi * s / sides; q = radii[i] * r_.uniform(.86, 1.14); v.append(p[i] + (side * math.cos(g) + o * math.sin(g)) * q); al.append(L[i]); ac.append(math.cos(g))
        for i in range(len(p) - 1):
            for s in range(sides): x, y = i * sides + s, i * sides + (s + 1) % sides; f.append((x, x + sides, y + sides, y))
        m = M(v + [p[0], p[-1]], f + [(s, (s + 1) % sides, len(v)) for s in range(sides)] + [((len(p) - 1) * sides + (s + 1) % sides, (len(p) - 1) * sides + s, len(v) + 1) for s in range(sides)])
        sculpt._place(m, al + [0, L[-1]], ac + [0, 0]); x, y, z = m.v[list(f[0][:3])]
        if np.cross(y - x, z - x) @ (x - p[0]) < 0: m.f = [q[::-1] for q in m.f]
        return m
    for n, sy in (('leg1', 1), ('leg2', -1)):                                                  # out to a high knee, then down to broad root feet
        a, b, e = [k.bones[n + '_l_' + q]['at'] for q in 'abc']; a = a + V(.16, 0, .04); knee = b + V(-.02, 0, .05); f = V(e[0], e[1], 0); an = f + V(0, 0, .30); names = [n + '_l_' + q for q in 'abc']
        way = np.array([a, a * .62 + knee * .38 + V(0, 0, .06), a * .22 + knee * .78 + V(0, 0, .05), knee, knee * .74 + an * .26 + V(-.02, 0, 0), knee * .38 + an * .62, an, f + V(0, 0, .17)]); rad = [.21, .185, .165, .185, .160, .125, .145, .15]; ways.append(np.array([[np.interp(i, np.linspace(0, 24, 8), way[:, j]) for j in range(3)] for i in range(25)]))
        limbs.append((bough_(way, np.array(rad) * .88, 7), names, 'core')); T = np.gradient(way, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
        for s in range(6):                                                                    # thick strands that wind around each other
            w0 = (.106, .078, .116, .084, .108, .076)[s]; u, q = unit(np.cross(T[0], V(.1, .2, 1))), []
            for i in range(8): u = unit(u - T[i] * (u @ T[i])); g = s * 1.047 + i * (.46 if s % 2 else .24); q.append(way[i] + (u * math.cos(g) + np.cross(T[i], u) * math.sin(g)) * (rad[i] * .80 + r_.uniform(-.008, .012)))
            limbs.append((bough_(q, [w0 * x for x in (.9, .95, .88, 1.12, .92, .80, .95, .8)], 5, s), names, 'strand'))
        out = math.degrees(math.atan2(-(e[0] - a[0]), e[1] - a[1]))
        for ang, l, w in ((-40, .46, 1.0), (4, .54, 1.18), (50, .46, 1.05), (178, .36, .95)):       # roots that grip the ground: a knuckle and a long point
            d = rot('z', out * .55 + ang) @ V(0, 1, 0); limbs.append((bough_([an + V(0, 0, .07) - d * .04, an + d * l * .22 + V(0, 0, .02), an + d * l * .50 - V(0, 0, .06), f + d * l * .80 + V(0, 0, .11), f + d * l * 1.05 + V(0, 0, .006)], [.095 * w, .122 * w, .108 * w, .074 * w, .006], 6, .5), names[1:], 'toe'))
        for p, d, L in ((way[2], V(-.3, -.8 * sy, .1), .26), (way[4], V(-.5, .7 * sy, -.5), .24), (way[1], V(0, .5 * sy, -.9), .30)): d = unit(d); limbs.append((bough_([p, p + d * L * .5, p + d * L + V(0, 0, -.05)], [.070, .042, .005], 5), names[:2], 'strand'))      # side roots
    def grainy(v):
        """Place on the bark: along the legs and around them, so that its grooves follow the strands."""
        p = c._fold(v); D = np.stack([np.linalg.norm(p[:, None] - w[None], axis=2) for w in ways], 1); i = D.reshape(len(p), -1).argmin(1); leg, at = i // 25, i % 25; W = np.array(ways); q = p - W[leg, at]; T = np.gradient(W, axis=1); T /= np.linalg.norm(T, axis=2)[:, :, None]; t = T[leg, at]
        a = np.cross(t, V(0, 1, .1)); a /= np.linalg.norm(a, axis=1)[:, None]; b = np.cross(t, a); g = np.arctan2(np.sum(q * b, 1), np.sum(q * a, 1)); foot = at >= 24; along_ = np.where(foot, .95 + np.maximum(np.linalg.norm(q, axis=1) - .12, 0), at / 25.)
        trunk_like = D.min((1, 2)) > .30; g = np.where(trunk_like, np.arctan2(p[:, 0], p[:, 2] - 1.12), g); along_ = np.where(trunk_like, p[:, 1], along_)
        return np.stack([along_ * .9 + leg, .5 + .5 * np.cos(g + .4), np.ones(len(p)), np.full(len(p), .3)], 1)
    body = heal(c.mesh(3600, 0)); body.q = grainy(body.v)
    def bark(v, n):
        a = mix(mix(ROOTD, ROOT, smooth(-.9, .1, n[:, 2] + .3 * np.abs(n[:, 0]))), ROOT2, smooth(.0, 1.0, n[:, 2] + .35 * np.abs(n[:, 0]) + .15 * n[:, 1]))
        return mix(mix(a, '#c98f86', .35 * smooth(.35, .05, v[:, 2])), ROOTD, smooth(.06, -.03, core_near(v)) * smooth(.70, .85, v[:, 2]))
    def core_near(v): return np.min([f_(c._fold(v)) for f_, _, _, _, _, _ in core.items], axis=0)
    k.add(body, bark, 'bough', ['body', 'neck1', 'head', 'tail1', 'tail2'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], fit=True, smooth=True, power=5); skin_of(k, trunk_)
    for m, names, tag in limbs:
        tone = r_.uniform(.86, 1.12)
        def wood(v, n): return mix(mix(mix(ROOTD, ROOT, smooth(-.75, .05, n[:, 2] + .35 * np.abs(n[:, 0]))), ROOT2, smooth(.05, .95, n[:, 2] + .30 * np.abs(n[:, 0]))), '#b87a68', .45 * smooth(.30, .02, v[:, 2])) * (tone if tag != 'core' else .55)
        k.add(m, wood, 'bough', names, smooth=22, mirror=True, power=6)

    # Leaves: thick, dark and glossy, in rows that lie over each other ------------------------------------
    def leaf_(at, w, up_, L, W, bone, low=False, tone=0.0, droop=.26, mirror=False, group=None, cols=4):
        m = plume(at, w, up_, L, W, (.20, .74, 1.0, .98, .76, .40, .0), .04, droop, 6, cols, .018, .20, back=True); e = np.abs(m.q[:, 1] * 2 - 1); a, b = (OLIVE, OLIVE2) if low else (LEAF, LEAF2)
        k.add(m, mix(mix(a, b, np.clip(-.35 + tone + .95 * m.t + .22 * e, 0, 1)), '#8cc8ac' if not low else '#93a468', .65 * np.maximum(smooth(.85, 1, e), .7 * smooth(.12, 0, e))), 'leaf2', bone, smooth=30, mirror=mirror, group=group)
    for i, (y, z, cnt, L, W, lf) in enumerate(((-1.00, 1.16, 4, .86, .46, .34), (-.70, 1.13, 5, .92, .50, .42), (-.36, 1.13, 5, .94, .52, .50), (-.02, 1.14, 5, .92, .52, .58), (.32, 1.17, 6, .84, .48, .66))):
        for j in range(cnt):                                                                  # five rows of shingles, their ends stand off
            a = math.radians(-118 + 236 * (j + .5) / cnt + (8 if i % 2 else -8)); d = V(math.sin(a), 0, math.cos(a)); p, n = k.on_body(V(0, y, z) + d * 3, -d, .02); hi = max(d[2], 0)
            w = V(0, -1, -.10) + n * (lf + .30) + V(d[0] * .85, 0, 0); mid_ = -.95 < y and d[2] > (.30 if y < -.5 else -.12)
            leaf_(p, w, n + V(0, .2, .1), L * r.uniform(.95, 1.12) * (.80 + .2 * hi), W * r.uniform(.95, 1.08), ['body', 'neck1', 'tail1'], False, r.uniform(-.40, .10), .40, group='bare' if mid_ else None)
            if mid_: leaf_(p, w - n * (lf + .34), n, L * .8, W * .9, 'body', False, -.1, .20, cols=2)       # lies flat below the saddle
    for x, y, z, w, L, W in ((0, -1.12, 1.34, (0, -1, .30), .78, .46), (-.20, -1.06, 1.28, (-.55, -1, .12), .80, .44), (-.24, -1.04, 1.14, (-.70, -1, -.16), .74, .40)): leaf_((x, y, z), w, (x * 1.2, 0, 1), L, W, ['tail1', 'tail2'], False, r.uniform(0, .15), .42, x != 0)
    for x, y, z, w, L, W in ((-.34, .40, 1.06, (-.55, .1, -.9), .50, .34), (-.36, .14, 1.02, (-.6, -.2, -.85), .52, .34), (-.34, -.16, .98, (-.55, -.2, -.9), .50, .33), (-.33, -.48, .98, (-.55, -.35, -.9), .52, .33), (-.14, .46, .98, (-.15, .25, -1), .46, .32), (-.13, -.05, .86, (-.2, -.1, -1), .40, .28)): leaf_((x, y, z), w, (-1, 0, .3), L, W, 'body', True, r.uniform(0, .15), .30, True)
    def thorn(b, w, L, rad, bone, mirror=True, lit=0, group=None):
        """Closed bud: pink below, pale or glowing at its tip."""
        m = cone(b, V(b) + unit(w) * L, rad, (0, 0, L * .10), 7, 6, power=.70); k.add(m, along(b, V(b) + unit(w) * L, (0, '#7c3a62'), (.45, '#c45c86'), (1, '#f6b0b8' if not lit else '#ffd873')), 'petal2', bone, smooth=50, mirror=mirror, glow=smooth(.3, 1, m.t) * lit, group=group)
    for b, w, L, rad in (((-.24, -.98, 1.60), (-.3, -.8, .9), .40, .076), ((-.52, -1.02, 1.34), (-.9, -.8, .35), .36, .066), ((-.60, -.62, 1.44), (-1, -.5, .7), .36, .066), ((-.12, -.88, 1.66), (-.1, -.3, 1), .36, .066)): thorn(b, w, L, rad, 'body', group='bare' if b[1] > -1 else None)
    thorn((0, -1.04, 1.36), (0, -.75, .85), .74, .098, 'tail1', False, .45)
    for n, sy in (('leg1', 1), ('leg2', -1)):
        a, b, e = [k.bones[n + '_l_' + q]['at'] for q in 'abc']
        for q, w, L, bn in ((b + V(-.10, -.06 * sy, .12), (-.7, -.7 * sy, .45), .27, '_l_b'), ((b + e) / 2 + V(-.11, 0, .10), (-1, -.4 * sy, .10), .20, '_l_b'), (a * .5 + b * .5 + V(0, 0, -.13), (-.15, 0, -1), .20, '_l_a')): thorn(q, w, L, .048, n + bn)
    for x, y, z, L in ((0, -.05, .80, .30), (-.12, .22, .85, .26), (.10, -.42, .80, .36), (-.10, -.70, .84, .30)): k.add(tube([(x, y, z + .08), (x * 1.3, y + .03, z - L * .4), (x * 1.2 + .03, y - .05, z - L)], [.055, .042, .004], 7, 7), grad('z', (z - L, '#b9776c'), (z - L * .3, ROOTD)), 'root', 'body', smooth=40)

    # The maw: a round bulb of thick petals with a glowing throat --------------------------------------
    R_ = .47; prof = [(-.42, .16), (-.36, .32), (-.24, .445), (-.08, .505), (.06, .520), (.16, .510), (.215, .485), (.210, .450), (.14, .435), (.00, .425), (-.14, .370), (-.27, .240), (-.33, .05)]
    sd = 30; v, f, t = [], [], []
    for i, (q, rad) in enumerate(prof):
        for s in range(sd): a = 2 * math.pi * s / sd; v.append(B + mv * q + (up * math.cos(a) + X * math.sin(a)) * rad * (1 + (.030 * math.cos(3.5 * a) ** 2 if i in (4, 5, 6) else 0))); t.append(i)
    for i in range(len(prof) - 1):
        for s in range(sd): a, b = i * sd + s, i * sd + (s + 1) % sd; f.append((a, a + sd, b + sd, b))
    f += [tuple(range(sd)), tuple(range((len(prof) - 1) * sd, len(prof) * sd))[::-1]]; t = np.array(t)
    def lip(v):   # the upper lip hangs over, the lower one draws back
        h = (v - B) @ up; q = (v - B) @ mv; return v + mv * ((.13 * smooth(0, .4, h) - .06 * smooth(0, .4, -h)) * smooth(-.2, .35, q))[:, None]
    m = M(v, f).bend(lip)
    if np.cross(m.v[sd] - m.v[0], m.v[1] - m.v[0]) @ (m.v[0] - B) <= 0: m.f = [q[::-1] for q in m.f]
    cols = np.array([rgb(q) for q in (PETAL, PETAL, BULB, BULB, '#d86a74', '#f59a98', '#f8aaa2', '#c25a4c', '#7a3426', '#8a4418', '#b86818', '#e08c22', '#f0a030')])[t]
    def soften():
        q = k.parts[-1]; p = q['mesh'].v; w = smooth(.0, .22, -((p - B) @ up)) * smooth(-.30, .10, (p - B) @ mv); q['weights'] = {'head': 1 - w, 'jaw': w}
    k.add(m, cols, 'smooth', 'head', smooth=50, glow=np.interp(t, [7, 8, 10, 12], [0, .10, .45, .9])); soften()
    def sk(q, a, lift=0.): rad = np.interp(q, [p[0] for p in prof[:7]], [p[1] for p in prof[:7]]); return lip((B + mv * q + (up * math.cos(a) + X * math.sin(a)) * (rad + lift))[None])[0]
    CUP = 8
    for i in range(CUP):                                                                     # broad petals closed around it
        a0 = 2 * math.pi * (i + .5) / CUP; v, f, al, ac = [], [], [], []; over_ = .012 + .016 * (i % 2)
        for j, (q, wd) in enumerate(((-.40, 16), (-.30, 24), (-.16, 29), (-.02, 30), (.09, 28), (.17, 23), (.225, 14), (.262, 1))):
            for x in (-1, -.97, -.55, 0, .55, .97, 1): v.append(sk(min(q, .215), a0 + math.radians(wd) * x, over_ + .022 * (1 - x * x) - (.022 if abs(x) == 1 else 0)) + mv * max(q - .215, 0) + mv * (.022 * smooth(.2, .27, np.array([q]))[0])); al.append(j / 7); ac.append(x)
        for j in range(7):
            for s in range(6): a = j * 7 + s; f.append((a, a + 1, a + 8, a + 7))
        n_ = len(v); v += [q - (unit((q - B) - mv * ((q - B) @ mv))) * .035 - mv * .01 for q in v[-7:]]; al += [1] * 7; ac += [-1, -.97, -.55, 0, .55, .97, 1]; f += [(49 + s, 50 + s, n_ + s + 1, n_ + s) for s in range(6)]
        m = M(v, f); n0 = np.cross(m.v[8] - m.v[7], m.v[14] - m.v[7])
        if n0 @ (m.v[7] - B) < 0: m.f = [q[::-1] for q in m.f]
        sculpt._place(m, al, ac); e = np.abs(m.q[:, 1] * 2 - 1); hi = (m.v - B) @ up
        k.add(m, mix(mix(mix(PETAL, BULB, smooth(.0, .35, m.t)), BULB2, smooth(.25, .85, m.t + .5 * hi + r.uniform(-.1, .1))), '#ffb8ae', .6 * smooth(.86, 1, np.maximum(m.t, e * .97))), 'petal2', 'head', smooth=50); soften()
    k.add(ball(B - mv * .14 - up * .14, .145, 2), lambda v, n: mix('#f08a14', '#ffd65c', smooth(.0, 1.0, n @ (mv + up * .5))), 'glow', 'head', glow=.50)
    for i in range(7):                                                                       # folds of the throat
        a = 2 * math.pi * (i + .3) / 7; d = up * math.cos(a) + X * math.sin(a); m = plume(B + mv * .08 + d * .400, -mv * .9 - d * .70, -d, .40, .22, 'petal', .10, -.10, 5, 3, .05); k.add(m, mix('#8a3e1c', '#eda03a', m.t), 'petal2', 'head', glow=.15 + .5 * m.t, smooth=30)
    for i in range(9):                                                                       # nine large teeth on the rim that reach over the opening
        a = 2 * math.pi * i / 9 + .10; d = up * math.cos(a) + X * math.sin(a); g = (1.0, .84, .95, .80)[i % 4] * (1.12 if math.cos(a) > .3 else .95); b = sk(.200, a, -.030)
        m = tube([b - mv * .06, b + mv * .10 * g + d * .012, b + mv * .19 * g - d * .04 * g, b + mv * .22 * g - d * .12 * g, b + mv * .19 * g - d * .21 * g], [.064, .064, .052, .030, .001], 6, 8)
        k.add(m, mix(mix(TOOTH, '#f0cbb2', smooth(.10, .38, m.t)), TOOTH2, smooth(.35, .85, m.t)), 'horn2', 'jaw' if math.cos(a) < -.2 else 'head', smooth=35)

    # Petals: two rings of eight broad ones that lie over each other and open forward like a cup ------------
    for i in range(8):
        a = 2 * math.pi * i / 8 + .20; nm = 'petal%d' % (i + 1)
        for ring in (0, 1):
            a_ = a + ring * math.pi / 8; d = up * math.cos(a_) + X * math.sin(a_); big = i % 2 == 0; low = math.cos(a_) < -.5
            L = ((1.00 if big else .90) if not ring else .56) * (.82 if low else 1); W = .98 if not ring else .60; b = B - mv * ((.26 + .03 * (i % 2)) if not ring else .17) + d * .28; way = unit(d + mv * (.10 if not ring else .14))
            if not ring: k.bone(nm, b, 'head', b + way * L)
            m = plume(b, way, mv, L, W, (.46, .82, 1.0, .96, .74, .38, .0), -.09, .05 if not ring else .04, 7, 4, .022, -.05, twist=5, back=True); e = np.abs(m.q[:, 1] * 2 - 1)
            k.add(m, mix(mix(PETAL, PETAL2, np.clip(.38 + .75 * m.t + .22 * e + r.uniform(-.10, .10), 0, 1)), PETAL3, .65 * smooth(.80, 1, np.maximum(m.t, e))), 'leaf2', nm, smooth=24)

    # Stalks with glowing drops
    def stalk(pts, names, drop=.098, mirror=True):
        k.add(tube(pts, [.050, .040, .034, .028, .020], 7, 16), along(pts[0], pts[2], (0, ROOTD), (1, '#a86f70')), 'root', names, smooth=True, mirror=mirror); e = V(pts[-1]); n = names[-1]
        k.add(orb(e - V(0, 0, drop * .80), (drop, drop, drop * 1.08), 14, 10), lambda v, q: mix('#f7a01c', '#ffe27a', smooth(-.5, .9, q[:, 2])), 'glow', n, glow=.30, smooth=True, mirror=mirror)
        for a in range(4): w = V(math.cos(a * 1.571), math.sin(a * 1.571), -.75); m = plume(e + V(0, 0, .022), w, (w[0], w[1], .6), .125, .085, 'leaf', .1, .3, 3, 2, 0, back=True); k.add(m, mix('#a8487e', '#f0a0b4', m.t), 'petal2', n, smooth=True, mirror=mirror)
        q = V(pts[2]) + (V(pts[3]) - V(pts[2])) * .25; m = cone(q - V(0, 0, .01), q + unit(V(pts[3]) - V(pts[2]) + V(0, 0, .5)) * -.02 + V(0, 0, .17), .042, sides=6); k.add(m, along(q, q + V(0, 0, .16), (0, '#a8487e'), (1, '#ffb9a8')), 'petal2', names[1], smooth=True, mirror=mirror, glow=m.t * .25)
    p = [(-.24, .32, 1.40), (-.30, .28, 2.02), (-.38, .22, 2.46), (-.58, .06, 2.60), (-.74, -.06, 2.42)]; k.chain(['ant_l_1', 'ant_l_2', 'ant_l_3'], [p[0], p[1], p[2], p[4]], 'body'); stalk(p, ['ant_l_1', 'ant_l_2', 'ant_l_3'])
    p = [(0, -1.10, 1.30), (0, -1.30, 1.78), (0, -1.54, 1.98), (0, -1.78, 1.96), (0, -1.90, 1.78)]; k.chain(['crest1', 'crest2', 'crest3'], [p[0], p[1], p[2], p[4]], 'body'); stalk(p, ['crest1', 'crest2', 'crest3'], mirror=False)

    # Saddle -----------------------------------------------------------------------
    trunk(k, inflate(trunk_, .075))
    top = V(0, -.30, 1.86)
    k.sockets(top, top + V(-.16, .42, .22), (-.50, -.10, 1.45), 'body', B + mv * .62 - up * .1, 'head', (0, 1.05, 2.45))
    k.layer = 'saddle'
    k.seat(top, .60, .48, .40, SEAT, HULL, VINE, 'root', SEAT, emblem='leaves', caps=None)
    k.add(hull([(x * a, y, z) for x in (-1, 1) for a, y, z in ((.20, -.60, 1.80), (.21, .0, 1.80), (.15, .16, 1.70), (.32, -.62, 1.48), (.34, .0, 1.48), (.24, .20, 1.44))], .02), HULL, 'leather', 'body', smooth=30)
    def twist(pts, rad, turns, strands=2, color=(VINE, VINE2), bone='seat', rings=13, sides=5):
        """Vines wound around each other."""
        c = curve(pts, rings); T = np.gradient(c, axis=0); u = unit(np.cross(T[0], V(.1, .2, 1)))
        for s in range(strands):
            q = []; u_ = u
            for i in range(rings): w = unit(T[i]); u_ = unit(u_ - w * (u_ @ w)); a = 2 * math.pi * (turns * i / rings + s / strands); q.append(c[i] + (u_ * math.cos(a) + np.cross(w, u_) * math.sin(a)) * rad * .9)
            k.add(tube(q, rad if s == 0 else rad * .72, sides, rings), color[s % len(color)], 'root', bone, smooth=True)
    for sx in (-1, 1):   # root frame around the seat and down to the body
        twist([top + V(0, -.42, -.02), top + V(sx * .24, -.36, -.09), top + V(sx * .32, -.05, -.16), top + V(sx * .25, .32, -.13), top + V(0, .44, -.09)], .036, 3)
        q = k.on_body((sx * 3, -.62, 1.34), (-sx, 0, 0), .02)[0]; twist([top + V(sx * .24, -.34, -.09), top + V(sx * .36, -.33, -.24), q + V(0, 0, .06), q - V(0, .02, .10)], .030, 1.5, rings=9)
        q = k.on_body((sx * 3, .12, 1.36), (-sx, 0, 0), .02)[0]; twist([top + V(sx * .25, .30, -.12), top + V(sx * .33, .34, -.26), q + V(0, .05, .04), q - V(0, -.06, .12)], .028, 1.5, rings=9)
    twist([top + V(-.17, .40, -.10), top + V(-.18, .43, .10), top + V(-.12, .45, .21), top + V(.12, .45, .21), top + V(.18, .43, .10), top + V(.17, .40, -.10)], .021, 3, rings=14)
    k.girth((0, -.52, 1.14), (0, 1, 0), 0, 360, .10, .014, 28, buckles=(205, 335), color='#6e4638')
    k.girth((0, .04, 1.14), (0, 1, 0), 0, 360, .10, .014, 28, buckles=(205, 335), color='#6e4638')
    for sx in (-1, 1): f = wide_stirrup(k, (sx * .50, -.12, 1.68), .09, sx, .092); 
    k.add(box((-.44, -.12, 1.67), (.10, .035, .012), .004, segments=1), BROWN, 'leather', 'body'); k.add(box((.44, -.12, 1.67), (.10, .035, .012), .004, segments=1), BROWN, 'leather', 'body')
    k.bones['foot_l']['at'] = V(-abs(f[0]), f[1], f[2]); k.bones['foot_r']['at'] = V(abs(f[0]), f[1], f[2])

    k.layer = 'reinforced'   # glass shields with a golden rim
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, .10, 1.36), (-sx, 0, 0), .22); fr = frame(p + V(0, .02, -.03), unit(V(sx, .12, .30)), (0, 0, 1)); o = [(-.20, .17), (.0, .21), (.20, .17), (.23, .0), (.17, -.16), (.0, -.23), (-.17, -.16), (-.23, .0)]
        k.add(slab([(x * .95, y * .95) for x, y in o], .020, .004).at(fr), '#cfe0dc', 'glow', 'body'); pts = [(fr @ np.append(V(x, y, .012), 1))[:3] for x, y in o]
        k.add(tube(pts + pts[:2], .021, 6, 20), GOLD, 'metal', 'body', smooth=True)
        c = (fr @ np.append(V(0, -.05, .024), 1))[:3]
        for x, y, a, l in ((0, .0, 0, .24), (-.01, -.03, 40, .16), (.01, -.03, -40, .16), (-.01, .05, 34, .13), (.01, .05, -34, .13)): m = plume((x, y, .024), rot('z', a) @ V(0, 1, 0), (0, 0, 1), l, .07, 'leaf', .1, 0, 4, 2, 0).at(fr); k.add(m, mix('#5c8f4a', '#8fbf6c', m.t), 'leaf2', 'body')
        for x, y in o[::2]: k.add(ball((fr @ np.append(V(x, y, .02), 1))[:3], .026, 1), '#e2bf6a', 'metal', 'body', smooth=True)
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .345, -.08, -.13), (sx, 0, .1), (0, 0, 1), .055, AMBER, 'seat'); k.gem(top + V(sx * .23, .36, -.05), (sx * .5, 1, .2), (0, 0, 1), .042, AMBER, 'seat')
    k.gem(top + V(0, -.375, .44), (0, .9, .2), (0, 0, 1), .05, AMBER, 'seat')
    for x, y, z in ((-.30, .10, -.10), (.30, .06, -.10), (-.28, -.28, -.05), (.29, -.26, -.05)): k.add(ball(top + V(x, y, z), .032, 2), '#ffe08a', 'glow', 'seat', glow=.9)
    k.layer = 'armor'
    for sx, s in ((-1, 'l'), (1, 'r')):
        for n, q in (('leg1', V(-.86, .74, 1.05)), ('leg2', V(-.80, -1.12, .96))): q = (k.bones[n + '_l_b']['at'] + V(.10, 0, .26)) * V(-sx, 1, 1); shield(k, q, (sx * .7, .4 if n == 'leg1' else -.4, .9), (sx * .5, 0, -1), (.12, .15), '#7d6a58', bone='%s_%s_b' % (n, s))
        p, n = k.on_body((sx * 3, .46, 1.24), (-sx, 0, 0), .06); shield(k, p, unit(n * V(1, 0, .5) + V(sx * .5, 0, .1)), (0, 0, -1), (.12, .17), '#7d6a58', bone='body')
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, -.74, 1.42), (-sx, 0, 0), .05); k.bag(p + V(sx * .02, 0, 0), (sx, -.1, .15), (0, 0, 1), (.32, .26, .18), '#5f3d40', 'body')
    k.roll(top + V(-.25, -.50, -.06), top + V(.25, -.50, -.06), .08, '#6f8246', 'seat')
    k.layer = 'decor'   # canopy of leaves on two root posts
    for sx in (-1, 1): twist([top + V(sx * .24, -.42, -.05), top + V(sx * .30, -.56, .40), top + V(sx * .22, -.62, .90), top + V(sx * .10, -.50, 1.14), top + V(0, -.28, 1.22)], .028, 3, rings=11)
    c = top + V(0, -.34, 1.21)
    for a, l, w, z in ((0, 1.02, .50, .08), (40, .90, .46, .04), (-40, .90, .46, .04), (86, .72, .42, -.02), (-86, .72, .42, -.02), (180, .55, .38, -.05), (20, .74, .38, .13), (-22, .70, .38, .13), (135, .55, .36, -.04), (-135, .55, .36, -.04)):
        m = plume(c + V(0, 0, z * .5), rot('z', a) @ V(0, 1, .24), (0, 0, 1), l, w, (.16, .66, .96, 1.0, .82, .48, .02), .06, .30, 5, 2, .03, .14, back=True); e_ = np.abs(m.q[:, 1] * 2 - 1); k.add(m, mix(mix(GREEN1, GREEN2, np.clip(.1 + .6 * m.t + .3 * e_, 0, 1)), '#c4dc94', .4 * smooth(.8, 1, e_)), 'leaf2', 'seat', smooth=60)
    for sx in (-1, 1):
        e = top + V(sx * .50, -.66, .92); k.add(tube([top + V(sx * .24, -.60, .80), top + V(sx * .36, -.65, .90), e + V(0, 0, .02), e + V(sx * .05, 0, -.05)], [.026, .020, .015, .005], 6, 8), VINE, 'root', 'seat', smooth=True)
        k.lantern(e, .066, '#ffc648', 'seat', hook=.10); k.banner((k.on_body((sx * 3, -.34, 1.30), (-sx, 0, 0), .05)[0]) + V(sx * .02, 0, -.02), (sx, 0, .1), (0, 0, 1), (.16, .32), '#7d3f63', bone='body')
