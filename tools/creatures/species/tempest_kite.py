"""Tempest Kite, a fierce eagle in plum: layered feathers with yellow tips on wings and tail, coral crest, cream face."""
from sculpt import *
from hollowjaw import grip, rivets, wide_stirrup

NIGHT, PLUM, DUSK, SLATE, SLATE2 = '#3a2b50', '#513b6c', '#735a90', '#625a80', '#9490ac'
ROSE, ROSE2, SAND, SAND2 = '#7d5b72', '#a07f8f', '#a58e90', '#cdb5ac'
FACE, FACE2, YELLOW, YELLOW2 = '#d9c0b8', '#fbeae0', '#e99a34', '#f9cd58'
CORAL, CORAL2, SKIN, SKIN2, CLAW = '#cf4d5e', '#f7888a', '#b9732f', '#eaaa58', '#2f2540'
EYE, GEM, SEAT = '#ffd21c', '#c84df0', '#83404b'
LEATHER, EDGE = '#5d3a3c', '#93604a'

# helpers for the saddle -------------------------------------------------------------------------
def wrap(k, stations, start, end, count=28, lift=.02, thick=.016, color=BROWN, kind='leather', piping=GOLD, pipe=.011, bone='skin', pipe_kind='metal'):
    """Blanket or cuirass around the body: stations = (center, axis) from one edge to the other."""
    L = [k.loop(c, a, start, end, count, lift) for c, a in stations]; n = len(L); v = []
    for P, O in L: v += list(P + O * thick)
    for P, O in L: v += list(P - O * .01)
    N = n * count; f = []
    for i in range(n - 1):
        for j in range(count - 1): a, b = i * count + j, (i + 1) * count + j; f += [(a, a + 1, b + 1, b), (N + a, N + b, N + b + 1, N + a + 1)]
    rim = [j for j in range(count)] + [i * count + count - 1 for i in range(1, n)] + [(n - 1) * count + j for j in range(count - 2, -1, -1)] + [i * count for i in range(n - 2, 0, -1)]
    for i in range(len(rim)): a, b = rim[i], rim[(i + 1) % len(rim)]; f.append((b, a, a + N, b + N))
    m = M(v, f); q = m.f[0]
    if np.cross(m.v[q[1]] - m.v[q[0]], m.v[q[3]] - m.v[q[0]]) @ (m.v[q[0]] - V(stations[n // 2][0])) < 0: M_flip(m)
    k.add(m, color, kind, bone, smooth=50)
    if piping: e = m.v[rim + [rim[0]]]; k.add(tube(e, pipe, 5, len(e)), piping, pipe_kind, bone, smooth=True)

def shield(k, at, out, down, size, color='#6d6677', trim_=GOLD, bone='skin', thick=.022):
    w, h = size; o = [(-.8, -1), (0, -1.12), (.8, -1), (1, -.55), (.92, .25), (0, 1.165), (-.92, .25), (-1, -.55)]; fr = frame(at, out, down)
    k.add(slab([(x * w, y * h) for x, y in o], thick, .005).at(fr), trim_, 'metal', bone)
    k.add(hull([(x * w * .84, y * h * .84, thick) for x, y in o] + [(x * w * .5, y * h * .5, thick + w * .21) for x, y in o], .004).at(fr), color, 'metal', bone, smooth=False)

def lay(k, pts, lift=.03, count=16):
    """Path over the body near the given points, for straps that run across."""
    P = np.array([k.nearest(p, lift)[0] for p in curve(pts, count)])
    for _ in range(2): P[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4
    N = np.array([k.nearest(p)[1] for p in P]); T = np.gradient(P, axis=0)
    return P, np.array([unit(n - unit(t) * (n @ unit(t))) for n, t in zip(N, T)])

SHARP = (.34, .78, 1.0, .98, .80, .46, .03); BLADE = (.30, .62, .86, 1.0, .98, .80, .50, .03); CLOSE = (.62, .95, 1.0, .84, .48, .03)

def build(k):
    k.view = 'right'; k.texture = 2048; k.warm = True
    k.guide = dict(size=(720, 598), turn=28, high=7, at=(0, -.50, 1.50), wide=4.95, lens=120)
    k.guide_pose = {'body': (-4, 0, 0), 'wing_r_a': (24, -46, 12), 'wing_r_b': (0, -8, -12), 'wing_r_c': (0, -4, -46), 'wing_l_a': (0, 20, -24), 'wing_l_b': (0, 6, 10), 'wing_l_c': (0, 4, 62),
                    'leg1_r_a': (-14, 0, 0), 'leg1_r_b': (10, 0, 0), 'leg1_l_a': (34, 0, 0), 'leg1_l_b': (-12, 0, 0), 'leg1_l_c': (-8, 0, 0), 'tail1': (2, 0, 0), 'neck1': (-4, 0, -4), 'head': (-4, 0, -8)}
    # Bones -------------------------------------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.08, 1.2), 'root', (0, .3, 1.4))
    k.bone('neck1', (0, .52, 1.45), 'body'); k.bone('neck2', (0, .90, 1.51), 'neck1'); k.bone('head', (0, 1.16, 1.53), 'neck2', (0, 1.55, 1.53))
    k.bone('jaw', (0, 1.34, 1.43), 'head', (0, 1.65, 1.18)); k.bone('eye_l', (-.17, 1.42, 1.61), 'head'); k.bone('crest1', (0, 1.20, 1.74), 'head', (0, .8, 1.95))
    k.chain(['tail1', 'tail2'], [(0, -.74, .97), (0, -1.06, .92), (0, -1.74, .86)], 'body')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.23, .0, 1.02), (-.27, -.10, .52), (-.29, .04, .12), (-.29, .26, .05)], 'body')
    S, E, W, H = V(-.26, .06, 1.44), V(-.82, -.10, 1.72), V(-1.42, .20, 1.93), V(-2.02, .12, 2.01)
    k.chain(['wing_l_a', 'wing_l_b', 'wing_l_c'], [S, E, W, H], 'body')
    r = np.random.default_rng(4); TR = ['body', 'neck1', 'neck2', 'head', 'tail1']

    # Clay under the feathers ----------------------------------------------------------------------------
    c = Clay(.022)
    c.ball((0, -.10, 1.19), (.33, .58, .34), .1, ('x', 22)); c.ball((0, .26, 1.32), (.35, .42, .36), .14); c.ball((0, -.52, 1.04), (.22, .40, .22), .14)
    c.limb([(0, .30, 1.38), (0, .74, 1.50), (0, 1.12, 1.55)], [.32, .245, .19], .14); c.limb([(-.22, .02, 1.08), (-.25, -.04, .84), (-.27, -.09, .62)], [.18, .150, .085], .10, 'thigh')
    c.limb([(-.18, .05, 1.42), (-.42, .02, 1.53)], [.19, .13], .12)
    trunk_ = Clay(.03); trunk_.items = [i for i in c.items if i[4] != 'thigh']; trunk_ = trunk_.mesh(2000)                     # straps go around the body, not around the thighs
    core = c.mesh(3600); k.add(core, tone_of(NIGHT, PLUM), 'velvet', TR + ['leg1_l_a', 'leg1_r_a'], fit=True, smooth=True); skin_of(k, core)

    def feather(at, w, up, L, wd, cols, bone, shape=SHARP, kind='quill', puff=.05, ridge=.10, curl=.06, rows=5, cols_=4, tip=0, mirror=False, group=None, weights=None, lip=.045, chance=.0):
        m = plume(at, w, up, L, wd, shape, puff, curl, rows, cols_, .018 if tip else lip, ridge); j = r.uniform(-.10, .10); t = np.clip(m.t + j * .6, 0, 1); a, q = m.q[:, 0], np.abs(m.q[:, 1] * 2 - 1)
        col = mix(mix(cols[0], cols[1], smooth(.05, .95, t)), kit._lighter(cols[1], 1.22), .45 * smooth(.55, 1, q) * smooth(.1, .5, t)) * (1 + r.uniform(-.08, .08)); o = None; g = 0
        if tip:
            e = 1 - tip; f = a - e + .16 * q - .10 * (1 - q)
            o = (lambda v, n: mix(YELLOW, YELLOW2, smooth(e - .1, .98, a)), lambda v, n: f, .012); g = .10 * smooth(-.02, .10, f)
        n0 = len(k.parts); k.add(m, col, kind, bone, smooth=28, mirror=mirror, group=group, over=o, glow=g)
        if weights:
            for i, p in enumerate(k.parts[n0:]): p['weights'] = {(swap(b) if i else b): np.full(len(m.v), x) for b, x in weights.items() if x > .004}

    # Plumage of the trunk, laid like tiles from the tail to the neck -------------------------------------------
    ax = unit(V(0, .92, .36)); w_ = unit(V(0, 0, 1) - ax * ax[2]); u_ = np.cross(ax, w_)
    for i, (y, z, n, L, wd) in enumerate(((-.62, 1.00, 8, .48, .28), (-.44, 1.05, 9, .52, .32), (-.25, 1.12, 10, .54, .35), (-.05, 1.20, 10, .54, .36), (.15, 1.28, 10, .54, .36), (.35, 1.36, 10, .52, .34), (.54, 1.42, 10, .48, .30), (.72, 1.47, 9, .44, .28), (.88, 1.50, 9, .38, .25))):
        for j in range(n):
            a = 2 * math.pi * (j + .5 * (i % 2)) / n + r.uniform(-.05, .05); d = u_ * math.cos(a) + w_ * math.sin(a); p, nn = k.on_body(V(0, y, z) + d * 1.6, -d, -.004)
            fl = V(0, -1, -.42 - .25 * abs(d[0])); fl = unit(fl - nn * (fl @ nn)); bare = d[2] > .80 and -.4 < y < .45
            cols = (NIGHT, (PLUM, DUSK, '#634d80')[int(r.integers(3))]) if d[2] > -.55 else (NIGHT, PLUM)
            low = .72 if d[2] < -.35 else 1; feather(p, fl + nn * (.10 if low == 1 else .03), nn, L * low * r.uniform(.92, 1.10), wd * r.uniform(.94, 1.08), cols, TR[:3] + ['tail1'], CLOSE, rows=4, cols_=2, puff=.06, ridge=.10, group='bare' if bare else None)
    for x, z, a, L in ((-.12, 1.17, 8, .52), (-.19, 1.08, 14, .50), (-.21, .98, 20, .44)):                      # cream feathers beside the tail
        feather((x, -.56, z), rot('z', -a) @ V(0, -1, -.05), (-.8, 0, .8), L, .19, ('#b7979c', '#ecd3c8'), 'tail1', mirror=True)

    # Thighs
    hip, heel, foot = [k.bones['leg1_l_' + x]['at'] for x in 'abc']; leg = lambda t: hip + (heel - hip) * t
    for j, (t, n, L, wd, rad_) in enumerate(((.70, 6, .24, .17, .3), (.46, 7, .32, .21, .3), (.22, 8, .42, .23, .3), (-.06, 7, .44, .25, .3))):
        for i in range(n):
            a = 2 * math.pi * (i + j * .5) / n; d = V(math.cos(a), math.sin(a), 0)
            if d[0] > .55 and j > 1: continue
            p, nn = k.on_body(leg(t) + d * .6, -d, -.004)
            if abs(p[0] - leg(t)[0]) > .30: continue
            feather(p, V(d[0] * .04, -.42 + .12 * d[1], -1) + nn * .12, nn, L * r.uniform(.92, 1.08), wd, (NIGHT, PLUM if (i + j) % 3 else DUSK), 'leg1_l_a', CLOSE, rows=4, cols_=2, mirror=True)

    # Head ---------------------------------------------------------------------------------------------------
    h = Clay(.013); h.ball((0, 1.27, 1.555), (.190, .29, .185)); h.ball((0, 1.46, 1.575), (.135, .17, .130), .08); h.limb([(0, .98, 1.51), (0, 1.22, 1.54)], [.19, .19], .1)
    h.ball((-.09, 1.43, 1.665), (.075, .17, .045), .05, ('x', -14)); h.ball((-.175, 1.475, 1.595), (.05, .09, .042), .04, ('x', -18), cut=True); skull = h.mesh(2600)
    k.add(skull, tone_of(FACE, FACE2), 'velvet', ['head', 'neck2'], smooth=True); hold = skin_of(k, skull)
    # the ragged collar: long pointed feathers that lie back over the plum ones
    for i, (y, n, L, wd, out) in enumerate(((1.10, 11, .58, .21, .36), (1.21, 11, .48, .18, .27), (1.32, 10, .34, .15, .15))):
        for j in range(n):
            a = 2 * math.pi * (j + .5 * (i % 2)) / n; d = V(math.cos(a), 0, math.sin(a)); p, nn = k.on_body(V(0, y, 1.55) + d * .8, -d, .0)
            if d[2] > .86: continue
            fl = V(0, -1, -.14 - .10 * abs(d[0])); fl = unit(fl - nn * (fl @ nn)); feather(p, fl + nn * out, nn, L * r.uniform(.88, 1.12), wd, (FACE if d[2] > -.4 else '#b39aa0', FACE2 if d[2] > -.4 else '#d9c3bf'), ['head', 'neck2'], (.45, .85, 1.0, .80, .44, .02), 'plume', rows=4, cols_=2, ridge=.14)
    for y, z, w, L, wd in ((1.50, 1.700, (-.30, -1, .14), .40, .14), (1.44, 1.655, (-.42, -1, .02), .36, .13), (1.36, 1.52, (-.30, -1, -.16), .34, .13), (1.38, 1.46, (-.22, -1, -.36), .30, .12)):
        p, nn = k.on_body((-.9, y, z), (1, 0, -.05), .004); feather(p, V(*w) + nn * .06, nn, L, wd, ('#ecd8cf', FACE2), 'head', (.30, .80, 1.0, .82, .46, .02), 'plume', rows=5, cols_=2, ridge=.16, mirror=True)
    # fierce eye in a dark mask, under a heavy brow
    p, nn = k.on_body((-.9, 1.465, 1.598), (1, -.12, 0), .0); o = unit(nn + V(-.25, .30, .02)); fr = frame(p, o, (0, 0, 1)); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    fl = lambda q, z: [(x, y, zz) for x, y in q for zz in z]                                                    # local x: to the front for the left side is -x
    sgn = 1 if fr[:3, 0][1] > 0 else -1
    k.add(hug(k, hull(fl([(sgn * x, y) for x, y in ((-.215, .040), (-.08, .070), (.05, .050), (.130, -.030), (.055, -.072), (-.07, -.064))], (-.004, .006)), .002).at(fr), p, o, .006, .12), '#33264a', 'velvet', 'head', smooth=40, mirror=True)
    k.add(orb((0, 0, .006), (.050, .044, .026), 16, 9).at(fr), EYE, 'eye', 'eye_l', glow=.45, mirror=True); k.add(orb((sgn * .006, .0, .026), (.018, .021, .010), 12, 7).at(fr), '#1c1024', 'eye', 'eye_l', mirror=True)
    k.add(orb((sgn * .014, .016, .034), (.009, .009, .005), 7, 5).at(fr), '#ffffff', 'eye', 'eye_l', glow=.5, mirror=True)
    k.add(hull(fl([(sgn * x, y) for x, y in ((-.16, .060), (-.05, .080), (.08, .056), (.135, .006), (.05, .026), (-.06, .036))], (-.02, .040)), .006).at(fr), '#40305a', 'velvet', 'head', smooth=False, mirror=True)
    k.add(hull(fl([(sgn * x, y) for x, y in ((-.18, .105), (-.05, .118), (.10, .085), (.165, .012), (.06, .056), (-.07, .074))], (-.03, .062)), .008).at(fr), '#f4e2d8', 'velvet', 'head', smooth=False, mirror=True)

    # Beak: strong, hooked, wide open; a dark red throat
    m = tube([(0, 1.50, 1.605), (0, 1.60, 1.612), (0, 1.72, 1.585), (0, 1.805, 1.510), (0, 1.825, 1.410), (0, 1.805, 1.335)], [.118, .112, .090, .062, .030, .004], 12, 15, [1.0, 1.0, 1.05, 1.1, 1.1, 1.0], up=(0, .3, 1))
    k.add(m, lambda v, n: mix(mix('#c04a3c', '#f28a68', smooth(-.7, .6, n[:, 2])), '#c93f42', .6 * smooth(1.44, 1.34, v[:, 2])), 'horn2', 'head', smooth=50)
    k.add(orb((-.092, 1.615, 1.640), (.010, .024, .012), 7, 5), '#7a2b36', 'hide', 'head', mirror=True, smooth=True)
    m = tube([(0, 1.36, 1.460), (0, 1.47, 1.385), (0, 1.565, 1.285), (0, 1.62, 1.165)], [.112, .092, .062, .004], 12, 10, .46, up=(0, .7, 1)); k.add(m, tone_of('#b8433c', '#ee7d62'), 'horn2', 'jaw', smooth=50)
    k.add(orb((0, 1.45, 1.485), (.098, .15, .080), 12, 8), '#7c1f33', 'hide', 'head', smooth=True)
    k.add(tube([(0, 1.40, 1.455), (0, 1.49, 1.400), (0, 1.565, 1.310)], [.050, .048, .008], 8, 7, .4, up=(0, .6, 1)), '#c9415a', 'smooth', 'jaw', smooth=True)

    # Coral crest: tall pointed shards, laid back
    for x, y, z, w, L, wd in ((-.05, 1.00, 1.70, (-.24, -1, .06), .60, .18), (-.085, 1.14, 1.72, (-.20, -1, .16), .68, .19), (-.075, 1.27, 1.735, (-.16, -1, .26), .60, .17), (-.055, 1.39, 1.735, (-.12, -1, .36), .44, .14), (-.035, 1.48, 1.715, (-.08, -1, .40), .24, .09)):
        feather((x, y, z), w, (-.75, .25, 1), L, wd, (CORAL, CORAL2), ['head', 'crest1'], (.40, .86, 1.0, .82, .46, .02), 'plume', puff=.08, ridge=.20, curl=-.06, rows=5, cols_=2, mirror=True)
    for y, z, w, L, wd in ((.98, 1.73, .14, .68, .19), (1.12, 1.755, .26, .76, .20), (1.26, 1.765, .40, .66, .18), (1.39, 1.750, .50, .46, .14)):
        for s in (-1, 1): feather((s * .004, y, z), (0, -1, w), (s * 1, .1, .25), L, wd, (CORAL, '#fa9490'), ['head', 'crest1'], (.40, .86, 1.0, .82, .46, .02), 'plume', puff=.05, ridge=.10, curl=-.04, rows=5, cols_=2)

    # Feet: bare shanks, knuckled toes, great talons ------------------------------------------------------------
    m = tube([heel + V(0, .0, .14), heel, (heel + foot) / 2, foot + V(0, 0, .03), foot - V(0, 0, .05)], [.062, .070, .054, .066, .07], 10, 15); g = np.repeat(np.arange(15) % 3 == 0, 10)
    k.add(m, mix(tone_of('#8f5428', SKIN)(m.v, m.v * 0), SKIN2, .0) * np.where(g, .72, 1.12)[:, None], 'hide', ['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], mirror=True, smooth=True)
    for t in (.25, .48, .72): k.add(ring(heel + (foot - heel) * t, foot - heel, .057, .013, 10, 5), '#dc9a4c', 'hide', 'leg1_l_b', smooth=True, mirror=True)
    f0 = V(foot[0], foot[1] + .01, 0); fc = Clay(.014); fc.ball(f0 + V(0, .01, .115), (.095, .12, .075), .04)
    toes = [(rot('z', a) @ V(0, 1, 0), L) for a, L in ((30, .29), (-3, .34), (-36, .29), (178, .21))]
    for d, L in toes:
        fc.limb([f0 + V(0, 0, .11), f0 + d * L * .45 + V(0, 0, .125), f0 + d * L + V(0, 0, .072)], [.060, .054, .054], .03)
        for t, q in ((.50, .066), (.98, .064)): fc.ball(f0 + d * L * t + V(0, 0, .118 if t < .9 else .078), (q, q, q * .95), .025)
    fc.floor(.004)
    ft = left_half(fc.mesh(3000)); k.add(ft, tone_of('#b8752f', '#f0b362'), 'hide', 'leg1_l_c', mirror=True, smooth=True)
    for d, L in toes:
        m = tube([f0 + d * L * .92 + V(0, 0, .080), f0 + d * (L + .06) + V(0, 0, .112), f0 + d * (L + .145) + V(0, 0, .082), f0 + d * (L + .19) + V(0, 0, .004)], [.044, .050, .034, .003], 9, 9)
        k.add(m, tone_of('#231a30', '#574669'), 'horn2', 'leg1_l_c', smooth=True, mirror=True)

    # Wings: secondaries in slate, great primaries with yellow ends, coverts above and below --------------------------
    line_ = curve([S + V(.06, 0, 0), E, W, H], 121); arm = lambda u: line_[int(round(np.clip(u, 0, 1) * 120))]; ue, uw = [np.argmin(np.linalg.norm(line_ - q, axis=1)) / 120 for q in (E, W)]
    def hold_(u):
        b = smooth(ue - .07, ue + .07, u); c_ = smooth(uw - .06, uw + .06, u); return {'wing_l_a': float(1 - b), 'wing_l_b': float(b - c_), 'wing_l_c': float(c_)}
    m = tube([S + V(.12, .0, -.03), S, E, W, H, H + V(-.14, -.05, .01)], [.17, .165, .115, .100, .055, .012], 10, 22, [1, .9, .8, .8, .7, .7]); k.add(m, tone_of(NIGHT, DUSK), 'velvet', ['wing_l_a', 'wing_l_b', 'wing_l_c'], smooth=True, mirror=True, power=6)
    k.add(orb(W + V(.01, .02, .0), (.125, .115, .095), 10, 7), tone_of(PLUM, '#79639a'), 'velvet', ['wing_l_b', 'wing_l_c'], smooth=30, mirror=True)
    def fan(us, angles, lengths, widths, up, off, tint, tip=lambda i, u: 0, back=.0, roll=2, curl=.03, shape=BLADE, rows=6):
        n = len(us)
        for i, u in enumerate(us):
            x = i / (n - 1); b = arm(u); a = math.radians(np.interp(u, [0, ue, uw, 1], angles)); L = np.interp(u, [0, ue, uw, 1], lengths) * r.uniform(.95, 1.05); wd = np.interp(u, [0, 1], widths)
            w = unit(V(-math.sin(a), -math.cos(a), .16 * math.sin(a) + .02 + .012 * (i % 2))); nn = rot(tuple(w), roll) @ V(.12, 0, up)
            feather(b + V(0, -back, off), w, nn, L, wd, tint(i, u), 'wing_l_b', shape, curl=curl, puff=.015, ridge=.045, lip=.012, rows=rows, tip=tip(i, u), mirror=True, weights=hold_(u))
    q = lambda a, b, n: list(np.linspace(a, b, n))
    fan(q(.10, .60, 7), (-8, 4, 18, 40), (.86, 1.06, 1.24, 1.2), (.40, .42), 1, .0, lambda i, u: (SLATE, SLATE2) if i < 5 else ('#5a4d7c', '#80739c'), lambda i, u: (.0, .0, .0, .0, 0, .24, .34)[i])
    fan(q(.68, 1.0, 6), (0, 6, 30, 88), (.9, 1.0, 1.42, 1.14), (.44, .40), 1, .014, lambda i, u: (NIGHT, DUSK), lambda i, u: .42)
    fan(q(.10, .97, 9), (-4, 10, 34, 84), (.54, .66, .88, .74), (.35, .33), 1, .055, lambda i, u: (NIGHT, (PLUM, DUSK, '#5f4980')[i % 3]))
    fan(q(.05, .92, 8), (0, 14, 40, 82), (.32, .40, .50, .44), (.33, .29), 1, .095, lambda i, u: (NIGHT, ('#624c84', PLUM)[i % 2]), back=-.03, rows=4, shape=CLOSE)
    fan(q(.10, .94, 8), (-6, 8, 32, 80), (.52, .62, .84, .64), (.34, .33), -1, -.045, lambda i, u: ((SAND, SAND2) if i < 3 else (ROSE, ROSE2)) if i < 5 else (NIGHT, DUSK), roll=-2)
    fan(q(.06, .92, 8), (0, 12, 40, 78), (.28, .34, .46, .38), (.32, .28), -1, -.090, lambda i, u: (ROSE, '#93728a') if i in (1, 3) else (NIGHT, PLUM), back=-.03, roll=-2, rows=4, shape=CLOSE)
    for i, u in enumerate(q(.02, .90, 8)):                                                        # plates along the front of the arm
        b, d = arm(u), unit(arm(min(u + .04, 1)) - arm(max(u - .04, 0)))
        for nn, dz in ((V(0, .75, .8), .03), (V(0, .8, -.75), -.03)): n_ = unit(nn - d * (nn @ d)); feather(b + n_ * float(np.interp(u, [0, .3, .75, 1], [.135, .085, .078, .03])), d + V(0, -.16, 0) + n_ * .06, n_, .46 - .10 * u, .30 - .08 * u, (NIGHT, (DUSK, '#624c84')[i % 2]), 'wing_l_b', CLOSE, rows=4, cols_=2, puff=.12, mirror=True, weights=hold_(u + .06))

    # Tail: a fan of long feathers, yellow at their ends ----------------------------------------------------------------
    T = ['tail1', 'tail2']
    for i, (a, L) in enumerate(((0, 1.40), (11, 1.36), (23, 1.22), (36, 1.00))):
        for sx in ((1,) if a == 0 else (1, -1)):
            d = rot('z', a * sx) @ V(0, -1, .02); feather(V(.024 * i * sx, -.80, .97 - .026 * i), d + V(0, 0, .09 - .125 * i), (.75 * sx * (i > 0), 0, 1), L, .37, (NIGHT, DUSK), T, (.30, .60, .85, 1.0, .92, .66, .32, .01), rows=7, tip=.42, curl=.04)
    for a in (-30, -14, 0, 14, 30):
        d = rot('z', a) @ V(0, -1, .02); feather(V(a * -.003, -.66, 1.05 - .0012 * abs(a)), d, (a * .01, 0, 1), .74, .25, (NIGHT, DUSK if abs(a) == 14 else PLUM), ['tail1'], BLADE, rows=5)
        d = rot('z', a) @ V(0, -1, -.10); feather(V(a * -.003, -.66, .90), d, (0, 0, -1), .66, .24, (ROSE, ROSE2), ['tail1'], BLADE, rows=4)
    k._bvh = None; gear = inflate(trunk_, .080); trunk(k, gear)

    # Saddle -----------------------------------------------------------------------------------------------------------
    top = V(0, -.02, 1.83); red = LEATHER
    k.sockets(top, top + V(-.15, .40, .20), (-.46, .30, 1.30), 'body', (0, 1.80, 1.36), 'head', (0, 1.25, 1.98))
    k.layer = 'saddle'
    k.seat(top, .60, .44, .27, SEAT, red, GOLD, 'metal', SEAT, tilt=3, emblem=None, caps=None)
    k.add(hull([(x * a, y, z) for x in (-1, 1) for a, y, z in ((.20, -.30, 1.78), (.20, .28, 1.80), (.17, .42, 1.74), (.25, -.26, 1.50), (.27, .30, 1.58), (.16, .42, 1.62))], .02), red, 'leather', 'seat', smooth=30)
    grip(k, top + V(-.145, .36, -.05), top + V(.145, .36, -.05), .24, (0, .10, 1)); grip(k, top + V(-.13, -.34, .10), top + V(.13, -.34, .10), .30, (0, -.30, 1))
    axf, axb = V(0, .94, .34), V(0, .97, .25)
    wrap(k, [((0, .24, 1.32), axf), ((0, .34, 1.355), axf), ((0, .44, 1.39), axf)], -90, 270, 33, .014, .016, red, piping=EDGE, pipe=.012, pipe_kind='leather')
    k.girth((0, -.22, 1.16), axb, 0, 360, .085, .014, 34, buckles=(215, 325), color=LEATHER, edge=EDGE)
    chest, cout = k.on_body((0, 1.5, .98), (0, -1, .12), .035); chest = V(0, chest[1], chest[2]); cout = unit(V(0, 1, -.30))
    for sx in (-1, 1):   # from the seat over the shoulder to the chest
        P, O = lay(k, [(sx * .27, .16, 1.72), (sx * .42, .38, 1.45), (sx * .30, .56, 1.24), chest + V(sx * .07, 0, 0)], .046, 20); k.strap(P, O, .085, .016, color=LEATHER, edge=EDGE); k.buckle(P[9] + O[9] * .016, O[9], P[10] - P[9], .062)
    fs = [k.on_body((sx * 2, .26, 1.40), (-sx, 0, 0), .03) for sx in (-1, 1)]
    for sx, (p, n) in zip((-1, 1), fs): f = wide_stirrup(k, V(sx * max(abs(p[0]), .50), .26, 1.42), .12, sx, .08)
    k.bones['foot_l']['at'] = V(-abs(f[0]) - .02, f[1], f[2]); k.bones['foot_r']['at'] = V(abs(f[0]) + .02, f[1], f[2])
    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .13, .43, -.03), top + V(sx * .24, .32, -.07), top + V(sx * .255, .05, -.14), top + V(sx * .245, -.25, -.06), top + V(sx * .13, -.36, .02)], .022, 7, 18), GOLD, 'metal', 'seat', smooth=True)
        P, O = k.loop((0, .34, 1.355), axf, 90 + sx * -35, 90 + sx * -125, 7, .036); rivets(k, P + O * .008, O, .017)
        Q, W2 = k.loop((0, -.22, 1.16), axb, 90 - sx * 50, 90 - sx * 88, 2, .03); wide_stirrup(k, Q[1] + W2[1] * .01, .13, sx, .065, width=.04)
    k.add(slab([(-.12, .10), (-.12, -.06), (0, -.15), (.12, -.06), (.12, .10), (0, .14)], .03, .008).at(frame(chest, cout, (0, .3, 1))), red, 'leather', 'skin')
    k.add(ring(chest + cout * .032, cout, .085, .012, 4, 5, up=(0, .3, 1)), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    k.gem(chest + cout * .03, cout, (0, .3, 1), .072, GEM)
    for sx in (-1, 1):
        k.gem(top + V(sx * .262, .10, -.12), (sx, 0, .1), (0, 0, 1), .040, GEM, 'seat'); P, O = k.loop((0, .34, 1.355), axf, 90 - sx * 62, 90 - sx * 64, 2, .03); k.gem(P[0], O[0], (0, .3, 1), .036, GEM)
    k.layer = 'armor'
    for i, (y, z, w) in enumerate(((.60, 1.44, .13), (.78, 1.48, .12))):
        for a in ((62, 118, 20, 160), (40, 140, 90))[i]: P, O = k.loop((0, y, z), (0, .9, .35), a - 1, a + 1, 3, .03); shield(k, P[1], unit(O[1] + V(0, .12, 0)), (0, -1, -.3), (.095 - i * .012, w), '#6b5f86')
    k.layer = 'bags'
    for sx in (-1, 1): p, n = k.on_body((sx * 2, -.36, 1.28), (-sx, 0, 0), .02); k.bag(p, unit(n * V(1, .2, .4)), (0, .2, 1), (.24, .19, .13), LEATHER, bone='body')
    k.roll(top + V(-.23, -.44, -.17), top + V(.23, -.44, -.17), .07, '#6b5a86', 'seat')
    k.layer = 'decor'
    for sx in (-1, 1):
        q_, m_ = k.on_body((sx * 2, .50, 1.40), (-sx, 0, 0), .035); k.banner(q_, unit(V(sx, .1, -.1)), (0, .1, 1), (.13, .26), '#6e3a78')
        k.rein([top + V(sx * .13, .37, .16), top + V(sx * .24, .55, -.04), V(sx * .26, 1.0, 1.62)], .010, LEATHER, ['seat', 'neck1', 'neck2'])

def tone_of(lo, hi): return lambda v, n: mix(lo, hi, smooth(-.7, .9, n[:, 2]))
