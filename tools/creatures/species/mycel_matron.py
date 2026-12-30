"""The Mycel Matron, a walking queen of fungus: a gown of banded bracket caps over a net of white threads and a lattice of light."""
from colossus import *

FLESH, FLESH2, BARK, BARK2, AMBER, MINT, CREAM_ = '#e6d3bd', '#b98f86', '#4d3444', '#7d5a5c', '#ffae4a', '#9affd8', '#fff0d2'
CAP = [(0, '#1d2c44'), (.26, '#1f3d54'), (.40, '#15233c'), (.46, '#3c9490'), (.52, '#2a6a74'), (.58, '#1b2c48'), (.65, '#8a4a70'), (.70, '#4c2a4e'), (.76, '#33244a'), (.82, '#d4785a'), (.88, '#b05a58'), (.93, '#f6c492'), (1, '#fff2da')]


def build(k):
    big(k); k.zoom = .98; r = np.random.default_rng(4)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, 0, 3.0), 'root', (0, 0, 3.8))
    k.chain(['neck1', 'neck2', 'head'], [(0, 0, 4.55), (0, .02, 5.65), (0, .08, 6.12), (0, .1, 6.9)], 'body')
    k.bone('eye_l', (-.125, .43, 6.22), 'head')
    k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], [(-.56, .0, 5.36), (-1.28, .10, 4.62), (-1.46, 1.02, 4.22), (-1.40, 1.85, 4.02)], 'neck1')
    N1, N2 = 8, 7
    for i in range(N1): a = 22.5 + 45 * i; k.bone('petal%d' % (i + 1), polar(a, .62, 4.02), 'body', polar(a, 2.9, 2.75))
    for i in range(N2): a = 360 / N2 * i; k.bone('lap%d' % (i + 1), polar(a, .50, 4.62), 'body', polar(a, 1.9, 3.75))
    for i in range(8): a = 45 * i; k.chain(['tent%d_1' % (i + 1), 'tent%d_2' % (i + 1)], [polar(a, 1.55, 2.95), polar(a, 1.85, 1.9), polar(a, 2.0, .7)], 'body')
    legs = []
    for i, a in enumerate((32, 88, 146)):
        p = [polar(-a, .42, 2.55), polar(-a, 1.55, 2.30), polar(-a, 1.98, .30), polar(-a, 2.55, .06)]; legs.append((a, p))
        k.chain(['leg%d_l_%s' % (i + 1, q) for q in 'abc'], p, 'body')

    # Stem: a swollen foot, a waist, a bust ------------------------------------------------
    trunk = blend([ball((0, 0, 2.62), (.80, .80, .55), 4), tube([(0, 0, 2.3), (0, 0, 3.0), (0, 0, 3.8), (0, 0, 4.5), (0, 0, 5.0)], [.62, .60, .46, .30, .30], 14, 12), ball((0, .02, 5.22), (.52, .34, .42), 4),
                   ball((-.40, 0, 5.36), (.22, .20, .20), 3), ball((.40, 0, 5.36), (.22, .20, .20), 3), tube([(0, 0, 5.4), (0, .03, 5.7), (0, .07, 6.1)], [.24, .14, .15], 10, 6)], .05, 5, 2600)
    k.add(trunk, lambda v, n: mix(mix(BARK, FLESH2, smooth(2.2, 3.3, v[:, 2])), FLESH, smooth(4.2, 5.3, v[:, 2])), 'flesh', ['body', 'neck1', 'neck2', 'head'], fit=True)
    for i in range(16):                                                             # folds that run up the stem
        a = i * 22.5 + r.uniform(-6, 6); q = [polar(a + 10 * math.sin(z * 1.7 + i), R, z) for z, R in ((2.1, .74), (2.7, .80), (3.3, .60), (4.0, .44), (4.6, .31), (5.0, .37))]
        k.add(tube(q, [.10, .10, .075, .06, .045, .01], 5, 14), lambda v, n: mix('#5d4050', '#f4e2c8', smooth(2.3, 5.2, v[:, 2])), 'bark', ['body', 'neck1'])
    # the lattice of light under the gown
    H = V(0, 0, 3.12)
    k.bone('heart', H, 'body'); k.add(ball(H, (.74, .74, .62), 3), '#ff9b35', 'glow', 'heart', glow=.95, layer='weak')
    for s in (-1, 1):
        for i in range(9):
            q = [H + polar(i * 40 + s * t * 62, .80 * math.cos(math.radians(t * 74)), .80 * math.sin(math.radians(t * 74))) for t in np.linspace(-1, 1, 7)]
            k.add(tube(q, [.13, .085, .075, .07, .075, .085, .13], 4, 10), '#e9c39b', 'skin', 'body', glow=.10)

    # The gown -----------------------------------------------------------------------------
    def fan(angle, spread, a, b, bone, seed, gill=13, depth=.17, **kw):
        top, under, gills, at = shelf(angle, spread, a, b, seed=seed, **{q: w for q, w in kw.items() if q != "warts"})
        k.add(top, bands(top.t, CAP, seed, .05, top.v), 'leaf', bone, smooth=True, glow=smooth(.93, 1, top.t) * .10)
        k.add(under, mix('#ffb45a', '#d98a72', smooth(.2, 1, under.t)), 'skin', bone, smooth=True, glow=.30 * (1 - under.t))
        g = gills(gill, depth); k.add(g, mix('#ffc268', '#f7a08a', g.t), 'glow', bone, smooth=True, glow=.75 - .45 * g.t, layer='weak' if a[0] > .3 else None)
        q = np.random.default_rng(seed)
        for i in range(kw.get('warts', 0) or 7):                                    # pale knobs scattered on it, like dew
            u, t = q.uniform(-.8, .8), q.uniform(.25, .82); s = q.uniform(.035, .085) * (b[0] / 3) ** .5
            k.add(ball(at(u, t) + V(0, 0, s * .15), (s, s, s * .62), 1), '#f6e3c0' if i % 3 else MINT, 'glow' if i % 3 == 0 else 'skin', bone, glow=.0 if i % 3 else .8)
        return at
    ats = []
    for i in range(N1):
        up = .10 * (i % 2); ats.append(fan(22.5 + 45 * i, 62, (.42, 4.08 + up), (3.16 + .16 * math.sin(i * 2.1), 2.62 + up * 1.5), 'petal%d' % (i + 1), 10 + i, sag=.42, ruffle=.13, waves=2.5, thick=.15, rows=20, cols=15, curl=.12, bow=.12))
    for i in range(N2):
        up = .09 * (i % 2); fan(360 / N2 * i, 68, (.32, 4.72 + up), (2.16 + .12 * math.sin(i * 1.7), 3.62 + up), 'lap%d' % (i + 1), 30 + i, 9, .11, sag=.40, ruffle=.09, waves=2.5, thick=.11, rows=18, cols=13, curl=.09, bow=.08)
    for i in range(6): fan(30 + 60 * i, 76, (.24, 5.06 + .05 * (i % 2)), (1.30 + .08 * math.sin(i * 2.6), 4.42 + .06 * (i % 2)), 'neck1', 50 + i, 7, .07, sag=.38, ruffle=.06, waves=2.5, thick=.08, rows=15, cols=11, curl=.06)
    # lights on threads along the rim
    for i in range(N1):
        for u in (-.62, -.12, .38, .72):
            p = ats[i](u, .97, .05); L = r.uniform(.35, 1.0); e = p - V(0, 0, L); b = 'petal%d' % (i + 1)
            k.add(tube([p, (p + e) / 2 + polar(r.uniform(0, 360), .03), e], .011, 4, 5), CREAM_, 'skin', b, glow=.25)
            s = r.uniform(.045, .075); k.add(tube([e + V(0, 0, s * 1.6), e, e - V(0, 0, s * 1.1)], [.008, s, .006], 7, 6), AMBER if r.random() < .7 else MINT, 'glow', b, glow=1.0)

    # The veil: a net of threads that hangs down between the roots ------------------------------
    bones = ['tent%d_%d' % (i + 1, j) for i in range(8) for j in (1, 2)]; nu, nr = 44, 9; rr = np.random.default_rng(9); hem = 1 + rr.uniform(-.5, .5, nu)
    def net(i, j):
        t = j / nr; low = .52 + .30 * math.sin(i * 2 * math.pi / nu * 4 + .6) + .10 * hem[i % nu]
        return polar(360 * (i + .5 * (j % 2)) / nu, 1.42 + .62 * t ** .7 + .07 * math.sin(i * 2 * math.pi / nu * 8) * t, 3.05 + (low - 3.05) * t)
    v, f = [], []
    def ribbon(a, b, w):
        d = unit(b - a); o = unit((a + b) * V(1, 1, 0)); s = np.cross(d, o) * w; n = len(v); v.extend([a - s, a + s, b + s, b - s]); f.append((n, n + 1, n + 2, n + 3))
    for j in range(nr):
        for i in range(nu):
            a = net(i, j)
            for di in (0, 1): ribbon(a, net(i + di - (0 if j % 2 else 1), j + 1), .030 - .012 * j / nr)
    for i in range(nu): ribbon(net(i, nr), net(i + 1, nr), .034)
    m = M(v, f); k.add(m, lambda v, n: mix('#fff6e2', '#d7b9b0', smooth(2.9, .4, v[:, 2]) * 0 + smooth(1.2, .3, v[:, 2])), 'skin', bones, smooth=True, glow=.16, power=5)

    # Legs of wound roots ---------------------------------------------------------------------
    for i, (a, p) in enumerate(legs):
        for sx, s in ((-1, 'l'), (1, 'r')):
            q = [w * V(1 if s == 'l' else -1, 1, 1) for w in p]; n = ['leg%d_%s_%s' % (i + 1, s, c) for c in 'abc']; out = unit(q[3] * V(1, 1, 0)); sd = np.cross(out, V(0, 0, 1))
            m = roots([q[0], q[0] * .45 + q[1] * .55 + V(0, 0, .22), q[1], q[1] * .45 + q[2] * .55 + out * .12, q[2]], [.27, .25, .24, .20, .22], 4, 1.1, 5, 16, i * 7 + sx, .14)
            k.add(m, mix('#8d6466', '#4a3142', m.t) * r.uniform(.9, 1.1), 'bark', n[:2], smooth=60, power=8)
            kn = q[1]; k.add(shard(kn + V(0, 0, .16) - out * .22, out - V(0, 0, .35), (0, 0, 1), .75, .46, .10, i + 60, .02), lit(BARK, '#a5786c'), 'bark', n[1], smooth=50)
            for h, sc in ((.35, .22), (.62, .16)):                                      # small brackets on the shins
                c = q[1] * (1 - h) + q[2] * h + out * .16; t, u, g, _ = shelf(0, 150, (.0, .05), (sc, 0), rows=6, cols=8, thick=.03, ruffle=.02, seed=i * 3 + int(h * 9), curl=.02)
                R = rot('z', -math.degrees(math.atan2(out[0], out[1]))); k.add(M(t.v @ R.T + c, t.f), bands(t.t, CAP), 'leaf', n[1], smooth=True); k.add(M(u.v @ R.T + c, u.f), '#ffb070', 'skin', n[1], glow=.3)
            for j, (da, L) in enumerate(((-62, .55), (-28, .85), (0, 1.0), (30, .80), (66, .55), (150, .5), (205, .45))):       # toes that feel their way
                d = out * math.cos(math.radians(da)) + sd * math.sin(math.radians(da)); L *= .80
                k.add(tube([q[2] + V(0, 0, .05), q[2] + d * L * .35 + V(0, 0, .04), q[2] + d * L * .7 - V(0, 0, .16), q[2] + d * L - V(0, 0, .26)], [.15, .105, .06, .008], 5, 8), along(q[2], q[2] + d * L, (0, '#4a3340'), (1, '#b98f86')), 'bark', n[2])

    # Arms and hands ------------------------------------------------------------------------------
    for sx, s in ((-1, 'l'), (1, 'r')):
        A, B, C = (k.bones['arm_%s_%s' % (s, c)]['at'] for c in 'abc'); n = ['arm_%s_%s' % (s, c) for c in 'abc']
        m = roots([A + V(-sx * .12, 0, 0), A * .5 + B * .5 + V(sx * .05, -.03, .06), B, B * .5 + C * .5 + V(0, 0, -.04), C], [.15, .125, .105, .085, .075], 3, 1.6, 5, 16, 5 + sx, .10)
        k.add(m, mix(FLESH, '#6d4854', smooth(.2, 1, m.t)), 'bark', n[:2], smooth=60, power=8)
        for j in range(3):                                                              # sleeves of small caps
            for w in range(5):
                a_ = w * 72 + j * 30; t, u, g, _ = shelf(a_, 92, (.07, .10), (.44 - .07 * j, -.12 - .03 * j), rows=7, cols=8, thick=.04, ruffle=.03, seed=j * 9 + w, curl=.03)
                R = rot('y', -sx * 32); c = A + V(sx * (.02 + .16 * j), 0, .10 - .17 * j); k.add(M(t.v @ R.T + c, t.f), bands(t.t, CAP), 'leaf', n[0], smooth=True); k.add(M(u.v @ R.T + c, u.f), '#ffb36a', 'skin', n[0], glow=.25)
        d = unit(C - B); palm = C + d * .10; k.add(ball(palm, (.10, .15, .07), 3), '#7a5560', 'bark', n[2])
        for j, (x, z, L) in enumerate(((-.12, .03, .66), (-.045, .05, .84), (.035, .045, .82), (.11, .02, .68), (-.13 * sx * -1, -.05, .42))):
            b0 = palm + V(x * .8, .10, z * .5); q = [b0, b0 + V(x * .9, L * .38, .07 + z), b0 + V(x * 1.5, L * .74, -.02), b0 + V(x * 1.7, L, -.20)]
            k.add(tube(q, [.046, .038, .030, .004], 5, 10), along(q[0], q[3], (0, '#7a5560'), (.8, '#e8cdb4'), (1, '#fff3da')), 'bark', n[2])
            k.add(ball(q[1] + V(0, 0, .015), .046, 2), '#8d6468', 'bark', n[2])

    # Head: a pale mask below a wide hat --------------------------------------------------------------
    face = blend([ball((0, .15, 6.25), (.245, .26, .34), 4), ball((0, .25, 5.99), (.14, .16, .20), 3), ball((0, .33, 6.42), (.20, .13, .13), 3)], .025, 3, 1600)
    k.add(face, lambda v, n: mix(FLESH2, '#fff2dd', smooth(-.1, .5, n[:, 1])), 'bone', 'head', smooth=True, fit=True)
    k.add(cone((0, .385, 6.33), (0, .475, 6.12), .040, (0, .02, 0), 6, 6), '#fdebd2', 'bone', 'head', smooth=True)
    for sx in (-1, 1):
        k.add(tube([(sx * .03, .40, 6.35), (sx * .12, .415, 6.375), (sx * .215, .345, 6.33)], [.012, .030, .006], 6, 8), '#a8757a', 'bone', 'head', smooth=True)
        for j in range(3): k.add(tube([(sx * (.10 + .05 * j), .385 - .03 * j, 6.14 - .02 * j), (sx * (.09 + .045 * j), .36 - .02 * j, 6.00), (sx * (.05 + .03 * j), .33 - .01 * j, 5.86)], [.004, .013, .003], 4, 6), MINT, 'glow', 'head', glow=.9)
    k.add(tube([(-.055, .375, 5.985), (0, .400, 5.975), (.055, .375, 5.985)], [.004, .016, .004], 5, 6), '#8d4a58', 'skin', 'head')
    e = V(-.122, .392, 6.262); k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    k.add(almond(e - V(0, .015, 0), (-.30, 1, 0), (1, 0, -.22), .19, .085, .02), '#3b2436', 'skin', 'head', mirror=True)
    k.add(almond(e, (-.30, 1, 0), (1, 0, -.22), .150, .050, .024), '#c9fff0', 'glow', 'eye_l', glow=1.0, mirror=True)
    # roots of the chin and threads of hair
    for i in range(7): x = (i - 3) * .045; k.add(cone((x, .30, 5.90), (x * 1.9, .33 - abs(x), 5.55 + abs(x) * 1.3), .024, (0, .05, 0), 5, 6), '#e9cfb4', 'bark', 'head')
    for i in range(26):
        a = 70 + 220 * i / 25; L = r.uniform(.9, 1.7); q = [polar(a, .20, 6.45), polar(a, .34, 6.1), polar(a, .44 + .1 * r.random(), 5.7), polar(a, .50 + .2 * r.random(), 6.3 - L)]
        k.add(tube(q, [.022, .026, .020, .004], 4, 8), lambda v, n: mix('#fff3dc', '#c7a2a0', smooth(6.3, 4.8, v[:, 2])), 'skin', ['head', 'neck2', 'neck1'], glow=.12)
    # the hat: a tilted cap with a tall bent point
    tilt_ = rot('x', 13); hat = lambda m: M((m.v - V(0, 0, 6.5)) @ tilt_.T + V(0, .0, 6.60), m.f)
    n = 36; prof = [(.10, .06), (.60, -.02), (1.05, -.15), (1.42, -.32), (1.50, -.28), (1.46, -.20), (1.34, -.10), (1.22, -.02), (1.10, .05), (.92, .13), (.74, .19), (.56, .24), (.40, .30), (.36, .36), (.58, .34), (.80, .30), (.84, .35), (.80, .42), (.68, .52), (.52, .62), (.32, .71), (.14, .76), (.01, .77)]
    v, c = [], []; cc = [(0, '#ffb45a'), (.60, '#f2a274'), (1.38, '#ffe8c6'), (1.45, '#fff2dc')]; outc = [(.36, '#1f3d54'), (.56, '#15233c'), (.74, '#3c9490'), (.92, '#1b2c48'), (1.10, '#8a4a70'), (1.22, '#33244a'), (1.34, '#d4785a'), (1.46, '#f8cf9c'), (1.5, '#fff2dc')]; topc = [(0, '#3c9490'), (.32, '#1b2c48'), (.52, '#8a4a70'), (.68, '#33244a'), (.80, '#f0a878'), (.84, '#fff2dc')]
    for j, (R, z) in enumerate(prof):
        bend = V(0, -.10, 0) * max(z - .3, 0)
        for i in range(n):
            a = 360 * i / n; w = smooth(.7, 1.4, R) if j < 13 else .35 * smooth(.4, .8, R); lob = 1 + w * (.05 * math.sin(math.radians(a * 5 + 40)) + .03 * math.sin(math.radians(a * 9))); zz = z + w * (.07 * math.sin(math.radians(a * 5 + 10)) + .03 * math.sin(math.radians(a * 11)))
            v.append(polar(a, R * lob, 6.5 + zz) + bend); s = cc if j < 4 or j in (14, 15) else outc if j < 13 else topc; c.append([np.interp(R, [q[0] for q in s], [rgb(q[1])[h] for q in s]) for h in range(3)])
    f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(prof) - 1) for i in range(n)]
    m = kit_bm(hat(M(v, f))); k.add(m, np.array(c), 'leaf', 'head', smooth=True, glow=np.repeat([.35, .25, .12] + [.03] * 10 + [.3, .3, .2] + [.03] * 7, n))
    ms = []
    for i in range(48):
        a = 7.5 * i; q = [(.16, .05), (.6, -.03), (1.05, -.16), (1.34, -.29)]; vv = [polar(a, R, 6.5 + z - d) for R, z in q for d in (0, .10 * (1 - (R - .16) / 1.4))]; ms.append(M(vv, [(h * 2, h * 2 + 2, h * 2 + 3, h * 2 + 1) for h in range(3)]))
    g = hat(join(ms)); k.add(g, '#ffbf72', 'glow', 'head', smooth=True, glow=.55)
    for i in range(16):                                                               # beads of light along the brim
        a = 22.5 * i + 6; p = hat(M([polar(a, 1.40, 6.22 + .07 * math.sin(math.radians(a * 5 + 10)))], [])).v[0]; L = r.uniform(.12, .34); e = p - V(0, 0, L)
        k.add(tube([p, e], .008, 4, 2), CREAM_, 'skin', 'head', glow=.3); k.add(tube([e + V(0, 0, .06), e, e - V(0, 0, .05)], [.006, .040, .004], 6, 5), AMBER if i % 3 else MINT, 'glow', 'head', glow=1.0)
    # crown of coral fungus
    def coral(p, d, L, w, depth, seed):
        q = np.random.default_rng(seed); e = p + d * L; mid = (p + e) / 2 + q.normal(0, L * .07, 3)
        t0 = {3: 0, 2: .35, 1: .65, 0: 1}[depth]; k.add(tube([p, mid, e], [w, w * .82, w * .72 if depth else .006], 5 if depth else 4, 4 if depth else 3), along(p, e, (0, lighter('#b9516a', 1 + t0 * .6)), (1, lighter('#e07f72', 1 + t0 * .35) if depth else '#fff0c8')), 'skin', 'head', smooth=True, glow=.06 + .22 * t0)
        if depth:
            for s in (-1, 1) if depth < 3 else (-1, 0, 1):
                ax = unit(np.cross(d, q.normal(size=3))); nd = unit(rot(ax, s * q.uniform(20, 34)) @ d + V(0, 0, .22)); coral(e - d * w * .3, nd, L * q.uniform(.62, .82), w * .70, depth - 1, seed * 3 + s + 2)
    for i, (a, L, dd, out) in enumerate(((-62, .60, 3, .75), (62, .60, 3, .75), (-118, .42, 3, .6), (118, .42, 3, .6), (-20, .26, 2, .4), (22, .30, 2, .4), (180, .40, 2, .5))):
        p = hat(M([polar(a, .80, 6.66)], [])).v[0]; coral(p, unit(polar(a, out, 1)), L, .085 if dd == 3 else .06, dd, 100 + i * 7)
    # little mushrooms that live on her
    def shroom(at, up, h, w, bone, seed):
        q = np.random.default_rng(seed); u = unit(up); e = V(at) + u * h; k.add(tube([V(at) - u * .04, V(at) + u * h * .5 + q.normal(0, h * .06, 3), e], [w * .26, w * .20, w * .20], 6, 5), '#f3dfc2', 'skin', bone)
        fr = frame(e, u); kk = 12; pr = [(.06, -.02), (.8, -.10), (1.0, -.14), (.96, .0), (.70, .30), (.34, .50), (.02, .56)]; v = [(R * w * math.cos(2 * math.pi * i / kk), R * w * math.sin(2 * math.pi * i / kk), z * w) for R, z in pr for i in range(kk)]
        fc = [(j * kk + i, j * kk + (i + 1) % kk, (j + 1) * kk + (i + 1) % kk, (j + 1) * kk + i) for j in range(6) for i in range(kk)]; c = np.vstack([np.tile(rgb(x), (kk, 1)) for x in ('#ffb45a', '#ffc27a', '#fff0d4', '#e79a72', '#b1535e', '#7e3a5a', '#6a3052')])
        k.add(kit_bm(M(v, fc)).at(fr), c, 'leaf', bone, smooth=True, glow=np.repeat([.8, .6, .1, 0, 0, 0, 0], kk))
    for i, (b, u, t, h, w) in enumerate(((0, .3, .55, .34, .20), (0, .1, .62, .22, .13), (2, -.4, .6, .30, .18), (3, .2, .5, .40, .23), (3, .42, .58, .24, .14), (5, .1, .6, .34, .20), (5, -.2, .68, .20, .12), (6, .3, .5, .30, .17), (7, -.35, .6, .36, .21), (7, -.1, .7, .2, .12))):
        shroom(ats[b](u, t) - V(0, 0, .02), polar(22.5 + 45 * b + u * 30, .25, 1), h, w, 'petal%d' % (b + 1), i)
    k.bone('mouth', (0, .5, 5.98), 'head'); k.bone('top', (0, 0, 7.5), 'head')
