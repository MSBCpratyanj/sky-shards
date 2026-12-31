"""Dewbell, a gentle glass jellyfish. The bell and the skirt inside it go into the mesh 'membrane': the game draws every mesh whose
name begins so with creature_membrane.gdshader, 70 % solid, and up to 96 % where the texture says that it glows."""
from sculpt import *
import sculpt

WHITE, WHITE2, ROPE = '#f3e2d6', '#fffaf0', '#8a5f45'
WINE = '#7a3f49'
TOP_, BLUE, TEAL, MINT, PALE = '#7b84c0', '#7796c8', '#82b2cb', '#8fe0bf', '#bfeadf'
PAINT['jelly'] = dict(cell=.34, tone=.055, facet=.030, mottle=.13, big=2.4, warm=.05, stroke=.05, stretch=(1, 1, 1), fine=9, edge=.10, rough=.24, sky=.06, bump=.0008, ao=.10, spec=.5)
PAINT['arm'] = dict(cell=.20, tone=.05, facet=.030, line=.05, thin=.012, fade=.4, mottle=.13, big=3, warm=.06, stroke=.08, stretch=(1, 1, 1), fine=20, edge=.15, rough=.36, sky=.16, bump=.0006, ao=.5, spec=.5)
def _glass(name): # clear in the pictures, too
    m = sculpt._painted('jelly')(name); m.node_tree.nodes['OUT_BSDF'].inputs['Alpha'].default_value = .80; return m
sculpt.kit.PAINTED['jelly'] = _glass; sculpt.kit.PAINTED['arm'] = sculpt._painted('arm')

MID = [(0, 3.38), (.40, 3.345), (.80, 3.175), (1.06, 2.89), (1.135, 2.62), (1.165, 2.44), (1.27, 2.29), (1.43, 2.235)]   # section through the middle of a lobe
CUT = [(0, 3.38), (.39, 3.335), (.78, 3.16), (1.025, 2.88), (1.08, 2.68), (1.09, 2.58), (1.095, 2.52), (1.10, 2.475)] # section between two lobes
_mid, _cut = curve(MID, 101), curve(CUT, 101)

def way(a): return np.stack([np.sin(a), np.cos(a), np.zeros_like(a)], -1)      # 0 = front, + = to the right

def bell(a, v, lift=0.0):
    """Point of the bell: a = angle from the front, v = 0 at the top .. 1 at the rim."""
    a, v = np.atleast_1d(np.asarray(a, float)), np.atleast_1d(np.asarray(v, float)); a, v = np.broadcast_arrays(a, v)
    g = np.linspace(0, 1, 101); q = np.abs(np.cos(4 * a)) ** .62
    r = np.interp(v, g, _mid[:, 0]) * q + np.interp(v, g, _cut[:, 0]) * (1 - q); z = np.interp(v, g, _mid[:, 1]) * q + np.interp(v, g, _cut[:, 1]) * (1 - q)
    p = way(a) * r[:, None]; p[:, 2] = z
    if lift:
        e = 1e-2; r2, z2 = np.interp(np.minimum(v + e, 1), g, _mid[:, 0]), np.interp(np.minimum(v + e, 1), g, _mid[:, 1]); r1, z1 = np.interp(np.maximum(v - e, 0), g, _mid[:, 0]), np.interp(np.maximum(v - e, 0), g, _mid[:, 1])
        d = np.hypot(r2 - r1, z2 - z1); n = way(a) * ((z1 - z2) / d)[:, None]; n[:, 2] = (r2 - r1) / d; p = p + n * lift
    return p

def grid(point, na, nv, closed=True):
    m = na if closed else na + 1; v = [point(i / na, j / nv) for j in range(nv + 1) for i in range(m)]
    f = [(j * m + i, (j + 1) * m + i, (j + 1) * m + (i + 1) % m, j * m + (i + 1) % m) for j in range(nv) for i in range(na)]
    q = M(np.array(v), f); q.t = np.repeat(np.linspace(0, 1, nv + 1), m); return q

def build(k):
    k.texture = 2048; k.warm = True
    k.guide = dict(size=(720, 598), turn=70, high=9, at=(0, 0, 1.66), wide=5.0, lens=120)
    k.guide_pose = {'body': (0, -4, 0)}
    # Bones: the whole bell with the face belongs to 'head', the arms and the cradle hang on 'body' ------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, 0, 2.70), 'root', (0, 0, 2.5)); k.bone('head', (0, 0, 2.72), 'body', (0, .4, 2.8))
    for i in range(8):
        a = np.array([i * math.pi / 4]); k.bone('petal%d' % (i + 1), bell(a, .60)[0], 'head', bell(a, 1.0)[0])
    ARMS = []
    for i, a in enumerate((-140, -48, 48, 140)):
        d = way(np.radians(a)); s = V(d[1], -d[0], 0) * (1 if i in (0, 2) else -1); low = (.02, .22, .06, .16)[i]
        line = [d * .42 + V(0, 0, 2.50), d * .45 + s * .02 + V(0, 0, 2.16), d * .62 + s * .10 + V(0, 0, 1.86 - low * .3), d * .98 + s * .20 + V(0, 0, 1.60 - low * .7), d * 1.22 + s * .20 + V(0, 0, 1.28 - low)]
        h = unit(d + s * (-.9, .9, .9, -.9)[i] * 1.0); c = line[-1] - h * .16 + V(0, 0, -.08)                                   # the curl turns up and inward, like a fern
        line += [c + (h * math.cos(b) + V(0, 0, 1) * math.sin(b)) * r for b, r in ((-.75, .185), (-1.7, .190), (-2.7, .172), (-3.8, .138), (-5.0, .098), (-6.2, .064), (-7.4, .036))]
        ARMS.append(line); k.chain(['tent%d_%d' % (i + 1, j) for j in range(1, 5)], [line[0], line[2], line[4], line[6], line[9]], 'body')

    def petals(m, a, v, start=.50):
        """Weights: the bell is stiff above, below each lobe follows its own bone."""
        w = smooth(start, .88, v); out = {'head': 1 - w}
        for i in range(8):
            d = np.abs((a - i * math.pi / 4 + math.pi) % (2 * math.pi) - math.pi); out['petal%d' % (i + 1)] = w * np.maximum(0, 1 - d / (math.pi / 4)) ** 1.0
        t = sum(out.values()); return {b: x / t for b, x in out.items()}
    def add(m, a, v, *rest, **kw): k.add(m, *rest, bone='head', **kw); k.parts[-1]['weights'] = petals(m, a, v)

    # Outer bell -----------------------------------------------------------
    na, nv = 112, 20; m = grid(lambda u, t: bell(u * 2 * math.pi, .02 + .98 * t)[0], na, nv); A = np.tile(np.arange(na) / na * 2 * math.pi, nv + 1); W = .02 + .98 * m.t; turn_ = (A + math.pi) % (2 * math.pi) - math.pi
    face = np.exp(-((np.abs(turn_) / .50) ** 2.4 + ((W - .62) / .22) ** 2)); spark = np.exp(-((np.abs(turn_) / .22) ** 2 + ((W - .74) / .10) ** 2)); lobe = np.abs(np.cos(4 * A))
    c = mix(mix(TOP_, BLUE, smooth(.10, .52, W)), TEAL, smooth(.50, .80, W)); c = mix(c, PALE, .80 * smooth(.80, 1.0, W)); c = mix(c, '#8a8ccc', .55 * smooth(.55, .0, lobe) * smooth(.3, .6, W))      # lilac along the seams
    c = mix(c, MINT, face * .92); c = mix(c, '#d9f3cb', spark * .55)
    add(m, A, W, c, 'jelly', group='membrane', glow=.02 + .16 * face + .07 * spark + .05 * smooth(.8, 1, W), smooth=True)
    a = np.linspace(0, 2 * math.pi, 161); edge = bell(a, 1.0); n = 6; vs, fs = [], []       # the rolled rim
    for i in range(160):
        t = unit(edge[(i + 1) % 160] - edge[i - 1]); o = way(a[i]); o = unit(o - t * (o @ t)); u = np.cross(t, o)
        vs += [edge[i] + (o * math.cos(q) + u * math.sin(q)) * (.017 + .008 * abs(math.cos(4 * a[i]))) for q in np.linspace(0, 2 * math.pi, n, endpoint=False)]; fs += [(i * n + j, (i + 1) % 160 * n + j, (i + 1) % 160 * n + (j + 1) % n, i * n + (j + 1) % n) for j in range(n)]
    add(M(vs, fs), np.repeat(a[:160], n), np.ones(160 * n), '#c4ece0', 'arm', glow=.10, smooth=True)
    for i in range(8):                                                                         # seams between the lobes
        q = (i + .5) * math.pi / 4; v = np.linspace(.26, 1, 9); s = tube(bell(q, v, .001), [.002, .004, .006, .008, .010, .012, .014, .016, .018], 5, 16); add(s, np.full(len(s.v), q), .26 + .74 * s.t, mix('#8fa9d2', '#c4ece0', s.t), 'arm', glow=.05, smooth=True)
    for i in range(8):                                                                         # white petals around the crown
        q = i * 2 * math.pi / 8; L = .25 if i % 2 else .33; wide_ = .48 if i % 2 else .54
        def leafy(u, t): b = .5 * math.sin(math.pi * min(1, max(0, t)) ** 1.12) ** .62; return bell(q + (u - .5) * 2 * b * wide_ * .55 / (.62 + t * .9), .150 + L * t, .020 - .015 * abs(2 * u - 1) ** 3)[0]
        m = grid(leafy, 6, 9, False); m.f = [f[::-1] for f in m.f]; k.add(m, mix(WHITE, WHITE2, m.t), 'petal2', 'head', glow=.05, smooth=True)
    m = grid(lambda u, t: bell(u * 2 * math.pi, .004 + .095 * t * (1 + .16 * math.cos(8 * u * 2 * math.pi)), .020 - .015 * t ** 3)[0], 32, 4); k.add(m, WHITE2, 'petal2', 'head', glow=.05, smooth=True)
    r = np.random.default_rng(8)
    for i in range(9):                                                                        # dew drops
        q, v = r.uniform(.45, 2 * math.pi - .45), r.uniform(.42, .82); k.add(orb(bell(q, v, .003)[0], r.uniform(.009, .018), 6, 5), '#eafffa', 'glow', 'head', glow=.4, smooth=True)

    # Inside: a glowing body and a skirt of round lobes ------------------------
    c = Clay(.04); c.ball((0, 0, 2.80), (.78, .78, .42)); c.ball((0, .16, 2.70), (.62, .70, .32), .12); c.ball((0, 0, 2.52), (.58, .58, .16), .12); core = c.mesh(1700)
    def inner(v, n): return mix(mix('#8487cc', '#74cdb8', smooth(-.2, .6, v[:, 1])), rgb('#b8f8d2'), np.exp(-((v[:, 0] / .46) ** 2 + ((v[:, 2] - 2.68) / .24) ** 2)) * (v[:, 1] > .2))
    k.add(core, inner, 'arm', 'head', glow=lambda v, n: .06 + .34 * np.exp(-((v[:, 0] / .45) ** 2 + ((v[:, 2] - 2.68) / .24) ** 2)) * (v[:, 1] > .2), smooth=True, fit=True)
    def skirt(R, z0, z1, count, phase, wave, na_):
        def p(u, t):
            q = u * 2 * math.pi; l = abs(math.cos(count / 2 * q + phase)) ** .7; rr = R * (.60 + .40 * math.sin(math.pi * .5 * min(1, t * 1.35))) * (1 + wave * l * t) - .16 * R * max(t - .45, 0) ** 2 * 2; d = way(q) * rr; d[2] = z0 + (z1 - z0) * t * (.74 + .26 * l); return d
        return grid(p, na_, 9)
    for R, z0, z1, n_, ph, wv, c0, c1, na_ in ((1.02, 2.62, 1.93, 9, .3, .09, '#7f8fcb', '#b3b0dd', 90), (.64, 2.54, 2.02, 7, 1.0, .12, '#a18fce', '#edc4d6', 56)):
        m = skirt(R, z0, z1, n_, ph, wv, na_); k.add(m, mix(c0, c1, smooth(.25, 1, m.t)), 'jelly', 'head', group='membrane', glow=.10 + .06 * m.t, smooth=True)
        e = m.v[-na_:]; k.add(tube(np.vstack([e, e[:1]]), .014, 5, na_ + 1, cap=False), mix(c1, '#ffffff', .25), 'arm', 'head', glow=.08, smooth=True)

    # Face: two small dark eyes on the bell itself, so that nothing dims them
    p = bell(-.262, .585, -.004)[0]; o = unit(way(-.262) + V(0, 0, .42)); k.bone('eye_l', p, 'head'); fr = frame(p, o, (0, 0, 1))
    k.add(orb((0, 0, 0), (.066, .100, .044), 16, 11).at(fr), lambda v, n: mix('#0f1822', '#2f4657', smooth(.02, -.09, v[:, 2] - p[2])), 'eye', 'eye_l', mirror=True)
    k.add(orb((.020, .044, .036), (.013, .018, .009), 8, 5).at(fr), '#ffffff', 'eye', 'eye_l', glow=.35, mirror=True); k.add(orb((-.016, -.042, .033), (.012, .013, .006), 7, 5).at(fr), '#86aabc', 'eye', 'eye_l', glow=.15, mirror=True)

    # Pearls under the rim and the curled arms
    for i in range(8):
        a = (i + .5) * math.pi / 4 + (.14 if i % 2 else -.14); d = way(a); L = (.17, .26, .20, .28, .16, .25, .20, .28)[i]
        s = bell(a, .97)[0] - d * .03; e = s + d * .03 - V(0, 0, L); q = 'petal%d' % (int(round(a / (math.pi / 4))) % 8 + 1); size = .106 + .014 * (i % 3)
        k.add(tube([s + V(0, 0, .03), (s + e) / 2 - d * .015, e], [.030, .020, .040], 7, 6), mix('#4f8f86', '#7db8a6', .4), 'leaf2', q, smooth=True)
        k.add(orb(e - V(0, 0, size * .80), (size, size, size * 1.02), 16, 11), lambda v, n, e=e, z=size: mix(mix('#f0a65c', '#ffd98e', smooth(-1.9 * z, -.7 * z, v[:, 2] - e[2])), '#fff3c4', smooth(-1.5 * z, -.2 * z, v[:, 2] - e[2] - .5 * z * (1 - n[:, 1]))), 'glow', q, glow=.42, smooth=True)
    for i, line in enumerate(ARMS):
        rad = [.140, .120, .106, .097, .090, .084, .078, .070, .060, .049, .038, .027]
        m = tube(line, rad, 12, 56); names = ['tent%d_%d' % (i + 1, j) for j in range(1, 5)]; low_ = smooth(.4, -.8, curve(line, 56)[:, 2].repeat(12) * 0 + (m.v - np.repeat(curve(line, 56), 12, 0))[:, 2] / .08)
        k.add(m, mix(mix(mix('#7584b6', '#8d96c3', smooth(0, .5, m.t)), rgb('#b993c6'), smooth(.55, 1, m.t)), '#c9a6d6', .45 * low_), 'arm', names, glow=.03, smooth=True)
        c = curve(line, 60); outer = np.gradient(c, axis=0)
        for j in range(8, 40, 5):                                                                # pale spots
            t = unit(outer[j]); d = unit(np.cross(t, V(way(np.radians((-140, -48, 48, 140)[i]))))); q = np.interp(j / 59, np.linspace(0, 1, 12), rad)
            for s in (-1, 1): k.add(orb((0, 0, 0), (.022, .032, .007), 6, 5).at(frame(c[j] + d * s * q * .97, d * s, t)), '#b9c0ee', 'arm', names, glow=.12, smooth=True)

    # Cradle ----------------------------------------------------------------
    seat = V(0, -.10, 1.35)
    k.sockets(seat, seat + V(-.19, .43, .21), (-.17, .40, .87), 'body', bell(0, .69, .10)[0], 'head', (0, 0, 3.38))
    def crescent(out, inn, y0=0): # side plate from horn to horn, in (y, z)
        up = [(y, 1.70 - out * math.cos(t)) for t, y in ((t, .66 * math.sin(t)) for t in np.linspace(-1.42, 1.42, 17))]; back = [(y, 1.72 - inn * math.cos(t)) for t, y in ((t, .60 * math.sin(t)) for t in np.linspace(1.42, -1.42, 17))]
        return up + back
    def side_plate(shape, x, thick): # concave outline: a strip of quads, not one polygon
        n = len(shape) // 2; a, b = shape[:n], shape[n:][::-1]; v = [(x + s * thick / 2, p[0], p[1]) for s in (-1, 1) for row in (a, b) for p in row]
        f = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)] + [(2 * n + i, 3 * n + i, 3 * n + i + 1, 2 * n + i + 1) for i in range(n - 1)]
        f += [(i, 2 * n + i, 2 * n + i + 1, i + 1) for i in range(n - 1)] + [(n + i, n + i + 1, 3 * n + i + 1, 3 * n + i) for i in range(n - 1)] + [(0, n, 3 * n, 2 * n), (n - 1, 3 * n - 1, 4 * n - 1, 2 * n - 1)]
        return M(v, f)
    k.layer = 'saddle'
    k.seat(seat, .66, .50, .42, color=WINE, shell='#3d2a33', rim='#6b4338', rim_kind='wood', panel=WINE, emblem=None, caps=None, sag=.06)
    k.add(hull([(x, y, z) for x in (-.33, .33) for y, z in ((.24, 1.28), (.20, 1.12), (.02, 1.05), (-.24, 1.05), (-.46, 1.16), (-.52, 1.30))], .03), '#4a3440', 'leather', 'seat')
    plate_ = crescent(.68, .42)
    for sx in (-1, 1):
        k.add(side_plate(plate_, sx * .365, .045), GOLD, 'metal', 'seat', smooth=35)
        for y in (-.655, .655): k.add(ball((sx * .365, y, 1.615), (.052, .052, .052), 2), GOLD, 'metal', 'seat', smooth=True)
        a = np.array([V(sx * .365, .655, 1.61), V(sx * .365, -.655, 1.61)])
        for h, joints in ((a[0], (22.5, 67.5)), (a[1], (157.5, 112.5))):                         # ropes from the belt to the horns
            for q in joints:
                q = math.radians(q * sx); s = bell(q, .865, .022)[0]; rim = bell(q, 1.0, .030)[0] + way(q) * .01 - V(0, 0, .03); e = h + V(0, 0, .04)
                m = tube([s, rim, rim * .55 + e * .45 + V(0, 0, -.03), e], .021, 6, 16, twist=9); w = 1 - smooth(.05, .95, m.t); k.add(m, ROPE, 'rope', 'seat', smooth=True); k.parts[-1]['weights'] = {'head': w, 'seat': 1 - w}
    k.add(tube([(-.365, -.30, 1.075), (.365, -.30, 1.075)], .022, 7, 3) + tube([(-.365, .30, 1.095), (.365, .30, 1.095)], .022, 7, 3), GOLD, 'metal', 'seat', smooth=True)
    k.handle((-.345, .37, 1.33), (.345, .37, 1.33), .235, (0, .10, 1), .026)
    a = np.linspace(0, 2 * math.pi, 65)[:-1]; P = bell(a, .715, .010); T = np.roll(P, -1, 0) - np.roll(P, 1, 0); O = np.array([unit(np.cross(t, V(0, 0, 1))) for t in T]); O = np.array([o if o @ p > 0 else -o for o, p in zip(O, P)])
    for i in range(8):                                                                          # the belt, tight over the hollows
        for j in range(8):
            u = j / 8; b0, b1 = bell(i * math.pi / 4, .715, .012)[0], bell((i + 1) * math.pi / 4, .715, .012)[0]; q = i * 8 + j; mid = bell((i + .5) * math.pi / 4, .715, .012)[0]; P[q] = P[q] * .5 + unit(P[q] * V(1, 1, 0)) * np.linalg.norm((b0 + (b1 - b0) * u)[:2]) * 1.02 * .5 + V(0, 0, b0[2]) * .5
        P[:, 2] = P[:, 2].mean()
    k.strap(P, O, .062, .018, '#6b4338', bone='head', closed=True)
    for i in range(8):
        q = (i + .5) * math.pi / 4; p = P[i * 8 + 4] + way(q) * .016; k.add(slab([(x * .088, y * .125) for x, y in ((0, 1), (.85, .5), (.85, -.5), (0, -1), (-.85, -.5), (-.85, .5))], .022, .007).at(frame(p, way(q), (0, 0, 1))), GOLD, 'metal', 'head')
    for sx in (-1, 1):                                                                          # foot rests
        k.strap([(sx * .24, .24, 1.12), (sx * .23, .36, 1.00), (sx * .23, .40, .90)], V(sx, 0, 0), .035, .010, bone='seat'); k.strap([(sx * .10, .24, 1.12), (sx * .11, .36, 1.00), (sx * .11, .40, .90)], V(-sx, 0, 0), .035, .010, bone='seat')
        k.add(box((sx * .17, .40, .855), (.085, .085, .014), .006), GOLD, 'metal', 'seat'); k.add(box((sx * .17, .40, .872), (.070, .070, .008), .004, segments=1), DARK, 'leather', 'seat')
    k.layer = 'reinforced'
    for sx in (-1, 1):
        n = len(plate_) // 2
        for row in (plate_[:n], plate_[n:]): k.add(tube([(sx * .392, y, z) for y, z in row[::2]], .015, 5, 22), '#e0bd63', 'metal', 'seat', smooth=True)
        for y in (-.655, .655): k.add(ring((sx * .365, y, 1.665), (0, 0, 1), .030, .013, 9, 5), '#e0bd63', 'metal', 'seat', smooth=True)
        k.buckle((sx * .392, -.36, 1.22), (sx, 0, 0), (0, .5, 1), .035, '#e0bd63', 'seat')
        B = rot('x', 18); k.add(tube([seat + B @ V(sx * .25, 0, .06) + V(0, -.33, .02), seat + B @ V(sx * .235, 0, .28) + V(0, -.33, .02), seat + B @ V(sx * .10, 0, .43) + V(0, -.33, .02), seat + B @ V(0, 0, .455) + V(0, -.33, .02)], .018, 5, 12), GOLD, 'metal', 'seat', smooth=True)
    k.layer = 'advanced'
    for i in range(8):
        q = (i + .5) * math.pi / 4; k.gem(P[i * 8 + 4] + way(q) * .042, way(q), (0, 0, 1), .060, '#8fb4f2', 'head')
    for sx in (-1, 1):
        k.gem((sx * .395, 0, 1.155), (sx, 0, 0), (0, 0, 1), .085, '#9db6f4', 'seat')
        for sy in (-1, 1):                                                                      # engraved twig
            for j in range(4):
                t = .34 + .22 * j; y = sy * .63 * math.sin(t); z = 1.71 - .55 * math.cos(t); w = V(0, sy * math.cos(t), math.sin(t))
                for q in (-1, 1): k.add(leaf((sx * .389, y, z), unit(w + q * .8 * np.cross(w, V(1, 0, 0))), (sx, 0, 0), .085, .032, 0, .1, .006, 2), '#f0d384', 'metal', 'seat')
    k.layer = 'armor'
    for i in range(1, 7):                                                                       # ribs of gold over the bell; the face stays free
        q = (i + .5) * math.pi / 4; v = np.linspace(.765, .42, 8); c = bell(q, v, .012); o = unit(way(q) + V(0, 0, .9)); k.strap(c, o, .10, .016, '#c9a24a', '#ecd088', 'head', 'metal', wide=[.16, .19, .17, .14, .11, .08, .05, .012])
        k.add(ball(bell(q, .64, .034)[0], (.022, .022, .022), 1), '#f0d384', 'metal', 'head', smooth=True)
    k.layer = 'bags'
    for sx in (-1, 1): k.bag((sx * .395, -.40, 1.30), (sx, 0, 0), (0, 0, 1), (.22, .20, .12), bone='seat', buckle=False)
    k.roll((-.25, -.60, 1.36), (.25, -.60, 1.36), .070, '#8fa58a', 'seat')
    k.add(tube([(-.18, -.44, 1.27), (-.18, -.60, 1.28)], .018, 5, 3) + tube([(.18, -.44, 1.27), (.18, -.60, 1.28)], .018, 5, 3), GOLD, 'metal', 'seat', smooth=True)
    k.layer = 'decor'
    for sx in (-1, 1):
        k.lantern((sx * .365, .70, 1.60), .050, '#ffe08a', 'seat', hook=.07); k.add(tube([(sx * .365, .64, 1.615), (sx * .365, .70, 1.60)], .012, 5, 2), GOLD, 'metal', 'seat')
        k.banner((sx * .415, .235, 1.225), (sx, 0, 0), (0, 0, 1), (.13, .26), '#6d6fb0', bone='seat')
