from sculpt import *
import sculpt

# Colours of the field guide
CREAM_, CREAM2, GOLDF, GOLDF2, TANF, TANF2 = '#cfa286', '#f3c6aa', '#c98548', '#f8b06c', '#cc9672', '#f3bc94'
PURPLE, PURPLE2, MUZZLE, PINK, HOOF, VINE = '#62435a', '#946a80', '#a47aac', '#c87f7c', '#5a4350', '#744640'
LEATHER, EDGE, BEAM = '#5f3f3c', '#8f5f4a', '#96603f'
def _paint(name, base, **kw): PAINT[name] = dict(PAINT[base], **kw); kit.PAINTED[name] = sculpt._painted(name)
_paint('fur2', 'coat', cell=.085, line=.07, thin=.035, lip=.09, fade=.35, tone=.03, jag=.035, mottle=.05, stroke=.20, stretch=(1, .85, .30), fine=60, bump=.003, wob=.065, ao=.8, sky=.14)       # short strokes of a brush
_paint('skin2', 'velvet', mottle=.05, stroke=.07, fine=80, bump=.0006, ao=.8, sky=.14)
_paint('tuft2', 'plume', vein=0, grain=.06, rim=.40, stroke=.06, stretch=(1, .75, .34), fine=78, ao=.62, lay=.5, sky=.10, mottle=.06, bump=.002)
_paint('blade', 'leaf2', vein=.70, veins=4, slope=1.5, tint=(.56, .50, .58), rim=.62, ao=.75, mottle=.12, big=4)         # large leaves: dark ribs, pale border
_paint('shell', 'honey', cell=.5, line=0, tone=0, facet=0, mottle=.04, rough=.05, ao=0)
_paint('amber', 'honey', cell=.30, line=-.80, thin=.024, tone=.26, facet=.16, mottle=.10, rough=.08, ao=.10, spec=.7)

BROAD = (.10, .42, .72, .90, .99, 1.0, .97, .88, .70, .42, .0)
def feather(points, face, width, shape=BROAD, rows=9, cols=4, puff=.09, ridge=.03, thick=.045, back=True):
    """Large leaf (or ear) that follows a curve of three points; thick at its border and pointed."""
    a, b, c = (V(p) for p in points); v, f, A, C = [], [], [], []; X = np.linspace(-1, 1, cols + 1)
    for t in np.linspace(0, 1, rows + 1):
        p = a * (1 - t) ** 2 + 2 * b * t * (1 - t) + c * t * t; w = unit((b - a) * (1 - t) + (c - b) * t); n = V(face); n = unit(n - w * (n @ w)); s = np.cross(w, n)
        half = max(np.interp(t, np.linspace(0, 1, len(shape)), shape), .02) * width / 2; th = thick * min(1, 4.5 * (1 - t) + .15); hump = min(1, 2.2 * half / width)
        for x in X: v.append(p + s * half * x + n * width * hump * (puff * (1 - abs(x) ** 2) + ridge * (1 - abs(x)))); A.append(t); C.append(x)
        for x in X: v.append(p + s * half * x * .93 + n * width * hump * (puff * (1 - abs(x) ** 2) - th / max(hump, .1) * (.55 + .45 * (1 - abs(x))))); A.append(t); C.append(x)
    N = cols + 1
    for i in range(rows):
        o, q = i * 2 * N, (i + 1) * 2 * N
        for j in range(cols): f += [(o + j, q + j, q + j + 1, o + j + 1)] + ([(o + N + j, o + N + j + 1, q + N + j + 1, q + N + j)] if back else [])
        f += [(o, o + N, q + N, q), (o + cols, q + cols, q + N + cols, o + N + cols)]
    m = M(v, f); q = m.v[list(m.f[(rows // 2) * ((2 if back else 1) * cols + 2)])]
    if np.cross(q[1] - q[0], q[2] - q[0]) @ V(face) < 0: M_flip(m)
    return sculpt._place(m, A, C)

def comb(k, at, out, up, size, bone):
    """Honeycomb emblem of three golden cells."""
    fr = frame(at, out, up)
    for x, y in ((0, .55), (-.50, -.32), (.50, -.32)):
        a = [(math.cos(math.pi * i / 3 + math.pi / 6) * size * .46, math.sin(math.pi * i / 3 + math.pi / 6) * size * .46, .0) for i in range(7)]
        for s, e in zip(a, a[1:]): k.add(box((0, 0, 0), (size * .27, size * .075, .006), 0).turn('z', math.degrees(math.atan2(e[1] - s[1], e[0] - s[0]))).move((V(s) + V(e)) / 2 + V(x * size, y * size, .006)).at(fr), GOLD, 'metal', bone)

def build(k):
    k.zoom = 1.0; k.texture = 2048; k.warm = True; k.light = 1.2
    k.guide = dict(size=(720, 660), turn=30, high=9, at=(0, -.13, .86), wide=3.50, lens=130)
    k.guide_pose = {'leg1_l_a': (7, 0, 0), 'leg1_l_c': (-7, 0, 0), 'leg1_r_a': (7, 0, 0), 'leg1_r_c': (-7, 0, 0), 'leg2_l_a': (-3, 0, 0), 'leg2_l_c': (3, 0, 0), 'leg2_r_a': (-4, 0, 0), 'leg2_r_c': (4, 0, 0)}
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, 1.0), 'root', (0, .40, 1.06), radius=.1)
    k.bone('neck1', (0, .66, 1.20), 'body'); k.bone('head', (0, .96, 1.55), 'neck1', (0, 1.44, 1.66), radius=.1); k.bone('eye_l', (-.26, 1.24, 1.69), 'head')
    k.bone('ear_l', (-.20, .93, 1.76), 'head', (-.445, .465, 2.045))
    k.chain(['tail1', 'tail2', 'tail3'], [(0, -.98, .98), (0, -1.24, .81), (0, -1.48, .77), (0, -1.80, .91)], 'body')
    LEGS = (('leg1', .60, 0), ('leg2', -.20, 0), ('leg3', -.80, -.06))
    for n, y, b in LEGS:
        k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [(-.36, y, .80), (-.42, y + b, .44), (-.425, y + .02, .13), (-.425, y + .18, .06)], 'body')

    # Body: big round shoulders and haunches on slim straight legs, one piece of clay ---------------------
    c, FIT = Clay(.02), Clay(.03)
    for q in (c, FIT):
        q.ball((0, .28, .98), (.44, .56, .46)); q.ball((0, -.46, .98), (.44, .60, .45), .14); q.ball((0, .79, 1.03), (.34, .35, .37), .16)
        q.limb([(0, .52, 1.08), (0, .72, 1.24), (0, .88, 1.42), (0, .99, 1.56)], [.40, .345, .270, .21], .14, 'neck')
        q.ball((-.365, .66, .815), (.245, .275, .265), .03, tag='front'); q.ball((-.405, -.20, .865), (.260, .325, .345), .03, tag='haunch')
        if q is c:
            q.ball((-.35, -.80, .84), (.225, .245, .30), .05, tag='rear')
            q.limb([(0, -.92, .98), (0, -1.16, .84), (0, -1.40, .76), (0, -1.62, .79), (0, -1.80, .91)], [.26, .165, .115, .072, .034], .12, 'tail')
            for n, y, b in LEGS: q.limb([(-.375, y + .02, .70), (-.41, y + b, .50), (-.425, y + b * .7 + .005, .30), (-.425, y + .015, .155)], [.170, .142, .134, .150], .03, 'leg', count=9)
    body = c.mesh(6400); fit = FIT.mesh(2600)
    def gold(v, n): return mix(mix(GOLDF, GOLDF2, smooth(-.5, .75, n[:, 2] + .5 * (v[:, 2] - .95) - .2 * n[:, 1])), '#ffc384', .5 * smooth(.3, .9, n[:, 2]))
    def pale(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; front = mix(CREAM_, CREAM2, smooth(-.6, .6, n[:, 2] + .35 * n[:, 1] + .3 * (z - .9))); tan = mix(TANF, TANF2, smooth(-.5, .5, n[:, 1] + .25 * n[:, 2] + .1))
        return mix(mix(tan, '#a87560', smooth(.30, .10, x) * smooth(.9, .6, z)), front, smooth(.30, .46, y) * smooth(.46, .62, z))
    def where(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; h = c.near('haunch', v); hip = np.where(h < .012, z - .57, -1)
        g = np.minimum(np.minimum(.42 - y, z - .72), y + .62); g = np.where((y < -.40) & (z > 1.00 - .45 * (y + .40) * -1), np.maximum(g, .06), g); g = np.minimum(g, c.near('front', v) - .015); return -np.maximum(g, np.minimum(hip, y + .55))
    SKIN = ['body', 'neck1', 'head', 'tail1', 'tail2', 'tail3'] + [f'{n}_{s}_{p}' for n, _, _ in LEGS for s in 'lr' for p in 'abc']
    k.add(body, gold, 'fur2', SKIN, fit=True, smooth=True, over=(pale, where, .005)); skin_of(k, body)
    r = np.random.default_rng(6)
    for n, y, b in LEGS:                                                                    # cloven hooves, folds in the skin
        L = [n + '_l_b', n + '_l_c']
        for x in (-.072, .072):
            m = tube([(-.425 + x * .85, y + .020, .20), (-.425 + x * .98, y + .030, .115), (-.425 + x * 1.05, y + .036, .0)], [.070, .078, .086], 12, 5, 1.0, (0, 1, 0)).bend(lambda v: v + V(0, 1, 0) * ((v[:, 1] - y - .03) * .60 * (v[:, 1] > y + .03))[:, None])
            k.add(m, grad('z', (0, '#4c3843'), (.06, HOOF), (.15, '#8a6f78')), 'horn2', n + '_l_c', mirror=True, smooth=50)
        for i, (z, a0, a1) in enumerate(((.42, -150, 10), (.29, -70, 90))):
            c_ = V(-.42, y + b * .8, z); P = [k.on_body(c_ + V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0) * .5 + V(0, 0, .030 * math.cos(math.radians(a - (a0 + a1) / 2) * 1.6)), -V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0)) for a in np.linspace(a0, a1, 9)]
            k.add(tube([a + b_ * .0004 for a, b_ in P], [.0005, .002, .003, .003, .003, .003, .003, .002, .0005], 4, 12), '#c08a68', 'hide', L, mirror=True, smooth=True)

        for i in range(11):                                                                 # soft fur edge over the hoof
            a = 2 * math.pi * i / 11 + r.uniform(-.1, .1); o = V(math.sin(a), math.cos(a), 0); p, n_ = k.on_body(V(-.425, y + .015, .185) + o * .5, -o, -.005); m = plume(p, V(0, 0, -1) + o * .02, o, .070 * r.uniform(.85, 1.2), .10, (.8, 1, .75, .04), .04, .35, 3, 2, 0)
            k.add(m, mix('#f0b890', '#ffd0ae', m.t), 'skin2', L, mirror=True, smooth=True)

    # Ruff: broad soft tufts from the cheeks down between the forelegs ---------------------------
    TUFT = (.55, .82, .98, 1.0, .90, .68, .38, .03)
    def tuft(p, w, n, L, W, light=0, group=None):
        m = plume(p, w, n, L * r.uniform(.92, 1.10), W * r.uniform(.95, 1.06), TUFT, .08, .16, 5, 4, .05, .02, twist=r.uniform(-8, 8))
        k.add(m, mix(CREAM_, '#ffd2b4', np.clip(m.t * 1.0 + .18 + light + r.uniform(-.10, .10), 0, 1)), 'tuft2', ['body', 'neck1', 'head'], smooth=70, group=group)
    c0, c1 = V(0, .50, 1.08), V(0, .93, 1.48); d = unit(c1 - c0); e = V(0, -d[2], d[1])
    for j, (t, count, L, wd, out) in enumerate(((.98, 9, .24, .22, .12), (.74, 10, .31, .26, .17), (.50, 11, .35, .28, .20), (.26, 11, .36, .28, .20))):
        q0 = c0 + (c1 - c0) * t
        for i in range(count):
            a = 2 * math.pi * (i + .5 * (j % 2)) / count + r.uniform(-.06, .06); o = V(math.sin(a), 0, 0) - e * math.cos(a)          # 0 = throat
            try: p, n = k.on_body(q0 + o * .9, -o, -.004)
            except AssertionError: continue
            if math.cos(a) < -.85 and t < .6 or t < .4 and math.cos(a) < -.2 or abs(p[0]) > .33 and p[2] < 1.02: continue
            w = -d * .50 + V(0, 0, -.95 * (.35 + .65 * (math.cos(a) + 1) / 2)); w = unit(w - n * (w @ n)) + n * out * (1 if math.cos(a) > -.3 else .5)
            tuft(p, w, n, L, wd, 0, 'bare' if math.cos(a) < -.55 and t < .4 else None)
    for z, count, half, L in ((.80, 3, .13, .29), (.92, 4, .22, .35), (1.05, 5, .28, .38), (1.18, 5, .30, .37)):
        for i in range(count):
            x = half * (2 * i / (count - 1) - 1) + r.uniform(-.02, .02); p, n = k.on_body((x, 3, z), (0, -1, 0), .0); w = V(x * .5, .10, -1); w = unit(w - n * (w @ n)) + n * .15; tuft(p, w + n * .10, n + V(0, .4, 0), L, .27)
    for a, y, L in ((22, .46, .24), (36, .43, .27), (50, .42, .28), (64, .43, .27), (78, .45, .26)):          # its border lies over the golden coat
        for sx in (-1, 1): p, n = k.on_body(*around(y, 1.0)(90 + sx * (90 - a)), -.004); w = V(0, -.75, -.8); w = unit(w - n * (w @ n)) + n * .05; tuft(p + V(0, .10, .06), w, n, L, .22, 0, 'bare' if a > 60 else None)

    # Head: a long soft wedge, held slightly up -------------------------------------------------
    h = Clay(.015); h.ball((0, 1.05, 1.600), (.285, .310, .255)); h.ball((0, 1.20, 1.520), (.225, .240, .165), .12); h.ball((0, 1.345, 1.665), (.205, .235, .135), .14); h.ball((0, 1.31, 1.745), (.170, .200, .100), .08); h.ball((-.258, 1.235, 1.690), (.04, .065, .06), .05, cut=True); skull = h.mesh(2700)
    k.add(skull, lambda v, n: mix(mix('#cb9878', '#f0bda5', smooth(-.7, .55, n[:, 2] + .3 * n[:, 1])), GOLDF2, .30 * smooth(1.02, .85, v[:, 1]) * smooth(1.6, 1.8, v[:, 2])), 'skin2', ['head', 'neck1'], smooth=True,
          over=(lambda v, n: mix('#76566c', '#a47793', smooth(-.5, .8, n[:, 2] + .25 * n[:, 1])), lambda v, n: np.minimum(v[:, 1] + .22 * (v[:, 2] - 1.70) - 1.335 + .25 * np.maximum(np.abs(v[:, 0]) - .10, 0), v[:, 2] - 1.590 - .22 * np.maximum(1.50 - v[:, 1], 0)), .022))
    skin_of(k, skull)
    p, n = k.on_body((-1.5, 1.235, 1.692), (1, 0, 0), -.016); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    eye2(k, p, unit(V(-1, .45, .06)), .057, '#c09078')
    way = lambda a: V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0)
    line(k, [(V(0, 1.34, 1.588 + .22 * max(.160 - .215 * math.cos(math.radians(a)), 0) + .022 * smooth(74, 88, abs(a))) + way(a) * 1.5, -way(a)) for a in np.linspace(-88, 88, 31)], .0095, '#4a3142', rings=42, ends=.45)
    p, n = k.on_body((-.075, 3, 1.745), (0, -1, 0), .0); k.add(orb((0, 0, 0), (.009, .019, .007), 8, 5).at(frame(p, n, (.5, 0, 1))), '#6a4766', 'hide', 'head', mirror=True, smooth=True)
    def big_leaf(points, face, W, bone, tone=0.0, group=None, mirror=False, col=(PURPLE, PURPLE2), rows=8, puff=.05, shape=BROAD):
        m = feather(points, face, W, shape, rows, 4, puff, .05, .05); q = np.abs(m.q[:, 1] * 2 - 1)
        k.add(m, mix(mix(col[0], col[1], np.clip(.30 + tone + .45 * m.t + .2 * q, 0, 1)), '#c596ae', .25 * smooth(.8, 1, np.maximum(q, m.t))), 'blade', bone, smooth=60, group=group, mirror=mirror)
    # ears: long thick leaves, golden peach outside, rosy inside; below them a violet leaf
    EAR = (.44, .68, .88, .99, 1.0, .90, .73, .51, .27, .0)
    b, t_ = V(-.175, .955, 1.760), V(-.445, .455, 2.055); face = V(-.55, .62, -.20); mid = (b + t_) / 2 + V(-.045, .02, .045)
    m = feather((b, mid, t_), -face, .235, EAR, 10, 5, .13, 0, .20); k.add(m, along(b, t_, (0, '#f6c39c'), (.35, '#f2b47c'), (1, '#eda868')), 'skin2', ['head', 'ear_l'], mirror=True, smooth=70)
    off = unit(face) * .034 + V(0, 0, -.046); m = feather((b + off + (t_ - b) * .05, mid + off, t_ + off * 1.0 - (t_ - b) * .11), face, .150, EAR, 8, 4, -.10, 0, .02, False); x_ = np.abs(m.q[:, 1] * 2 - 1)
    k.add(m, mix(mix('#a8625f', '#cb8781', np.clip(m.t * 1.1 + .1, 0, 1)), '#e3a878', smooth(.72, .98, x_)), 'petal2', ['head', 'ear_l'], mirror=True, smooth=True)
    big_leaf(((-.235, .99, 1.665), (-.44, .84, 1.63), (-.42, .50, 1.53)), (-1, .30, .35), .285, ['head', 'neck1'], .1, mirror=True)
    for x in (-.10, .0, .10): p, n = k.on_body((x, .97, 3), (0, 0, -1), -.004); m = plume(p, (x * 3, -1, -.30), n, .28, .20, TUFT, .08, .2, 5, 4, .05); k.add(m, mix('#f0c2a2', '#eab487', m.t), 'tuft2', ['head', 'neck1'], smooth=60)
    skin_of(k, body)

    # Tail: broad scales, a long tip, a tuft of three violet leaves -----------------------------------
    TAILS = [(-1.02, .925, .230), (-1.19, .825, .180), (-1.35, .770, .142), (-1.49, .765, .108), (-1.61, .800, .078)]
    for j, (y, z, rad) in enumerate(TAILS):
        for i in range(5):
            a = 2 * math.pi * (i + .5 * (j % 2)) / 5 + .3; o = V(math.cos(a), 0, math.sin(a)); m = plume(V(0, y, z) + o * rad * .86, V(0, -1, -.40 + .13 * j) + o * .30, o, .25 - .012 * j, rad * 1.85, (.70, .92, 1.0, .98, .85, .60, .22), .16, .22, 4, 4, .06)
            top_ = float(smooth(-.15, .55, o[2])); k.add(m, mix(mix(mix('#c98d6c', '#8d6277', top_), mix('#efb48e', '#bb8d97', top_), np.clip(m.t * 1.3 + r.uniform(-.15, .15), 0, 1)), '#f0bb98', smooth(.80, 1, m.t) * .45), 'tuft2', ['tail1', 'tail2', 'tail3'], smooth=70)
    k.add(tube([(0, -1.58, .785), (0, -1.72, .850), (0, -1.88, .940), (0, -1.97, .985)], [.064, .052, .030, .004], 10, 8), grad('y', (-1.9, '#e2a45e'), (-1.62, '#d9a57e')), 'fur2', 'tail3', smooth=True)
    q = V(0, -1.74, .895)
    for t_, f_, W in (((.0, -1.86, 1.43), (-1, .3, .2), .28), ((-.12, -1.50, 1.25), (-1, .5, .3), .21), ((.05, -2.13, 1.14), (-1, .1, .7), .24)): big_leaf((q, (q + V(t_)) / 2 + V(0, .03, .03), t_), f_, W, 'tail3', .15, rows=7)
    for x, y, z, tx, ty, tz in ((-.10, -1.02, 1.12, -.24, -1.10, .95), (-.08, -1.13, 1.05, -.21, -1.24, .84), (.10, -1.02, 1.12, .24, -1.10, .95), (.08, -1.13, 1.05, .21, -1.24, .84), (0, -1.22, .99, -.04, -1.47, .93)):
        big_leaf(((x, y, z), ((x + tx) / 2 * 1.4, (y + ty) / 2, z + .02), (tx, ty, tz)), (x * 9, -.3, .8), .16, ['body', 'tail1', 'tail2'], .05, rows=5)

    # Garden: brown litter, twining vines, honey, big violet leaves over the flanks, flowers ------------------
    side = lambda a, y, lift=0.0: k.on_body(*around(y, 1.0)(180 - a), lift)
    B1, B2 = ('#7c4b40', '#b87458'), ('#5f3b3c', '#8c5a52')
    for i, y in enumerate((.46, .32, .17, .02, -.13)):                                           # leaf litter along the spine: heaped up before the honey
        for x in (-.24, -.09, .09, .24):
            h_ = .02 + .16 * smooth(.45, -.05, y) * (1 - 2.2 * abs(x)); p, n = k.on_body((x, y + r.uniform(-.04, .04), 3), (0, 0, -1), h_); t_ = p + V(x * .6 + r.uniform(-.06, .06), -.27, .02 + .12 * smooth(.3, 0, y) - .45 * abs(x) ** 1.3)
            big_leaf((p - n * .03, (p + t_) / 2 + V(0, 0, .05), t_), n + V(0, .5, 0), .19, 'body', r.uniform(-.2, .3), 'bare', False, B1 if (i + (x > 0)) % 2 else B2, 6, .10)
    for sx in (-1, 1):
        for x, y, z, tx, ty, tz, W, tone, g in ((-.10, .12, 1.56, -.05, -.20, 1.82, .26, .25, 'bare'), (-.16, .02, 1.52, -.20, -.30, 1.74, .24, .05, 'bare'), (-.22, .22, 1.46, -.32, -.10, 1.55, .22, .0, 'bare'), (-.24, -.34, 1.38, -.40, -.62, 1.33, .22, -.1, None), (-.24, -.62, 1.36, -.36, -.90, 1.22, .22, .1, None)):
            big_leaf(((sx * -x, y, z), (sx * -(x + tx) / 2, (y + ty) / 2, max(z, tz) + .02), (sx * -tx, ty, tz)), (sx * .7, .5, .8), W, 'body', tone, g, False, B1, 6, .10)
    for q, W, tone, g in ((((-.27, .22, 1.45), (-.44, .31, 1.45), (-.475, .35, 1.25)), .22, -.1, 'bare'), (((-.27, .40, 1.43), (-.38, .53, 1.46), (-.44, .66, 1.36)), .20, -.2, 'bare'), (((-.22, -.10, 1.46), (-.47, -.34, 1.50), (-.56, -.60, 1.17)), .33, .10, None),
                          (((-.26, .02, 1.46), (-.56, .05, 1.47), (-.625, .04, .99)), .40, .05, 'bare'), (((-.24, -.98, 1.16), (-.36, -1.05, 1.10), (-.35, -1.12, .92)), .17, -.05, None)):
        big_leaf(q, (-1, .10, .55), W, 'body', tone, g, True, rows=9)
    GRN = ('#4f7a3c', '#a3b85a')
    for q in (((-.33, .06, 1.52), (-.44, -.04, 1.56), (-.47, -.20, 1.46)), ((-.33, .22, 1.52), (-.38, .34, 1.55), (-.36, .48, 1.50)), ((-.36, .14, 1.50), (-.45, .13, 1.50), (-.50, .11, 1.41))): big_leaf(q, (-.8, .1, .9), .105, 'body', .1, 'bare', True, GRN, 6)
    def honey(at, s):
        """A drop of clear honey: a deep orange rim, gold that glows from within, a pale shine above its level."""
        at = V(at)
        def col(v, n):
            q = (v - at) / s; z = q[:, 2] + .10 * q[:, 0] + .05 * np.sin(4 * q[:, 1]); mid = np.maximum(np.abs(q[:, 0] + .10 * q[:, 2]), np.abs(q[:, 1]))
            c = mix('#c4612a', '#ec9032', smooth(.45, .80, mid)); c = mix(c, '#ffc648', np.exp(-((z + .34) / .34) ** 2) * smooth(.35, .75, mid)); c = mix(c, '#ffd872', .7 * np.exp(-((z - .10) / .10) ** 2) * smooth(.3, .1, np.abs(q[:, 1] - .30)))
            c = mix(c, '#d97c38', .45 * np.exp(-((z - .34) / .14) ** 2)); c = mix(c, '#ffdf9a', .85 * np.exp(-((z - .565) / .035) ** 2)); return mix(c, mix('#e08a44', '#eba77c', smooth(.60, .98, z)), smooth(.57, .62, z))
        n_ = (28, 20) if s > .3 else (22, 15) if s > .2 else (15, 10)
        k.add(orb((0, 0, 0), (s, s, s * .97), *n_).move(at), lambda v, n: mix('#ec8a34', '#f2ab7c', smooth(.1, .9, (v[:, 2] - at[2]) / s)), 'shell', 'body', smooth=True, group='membrane_clear', glow=.03)
        g_ = np.random.default_rng(int(s * 1000)).normal(size=(44 if s > .2 else 24, 3)); g_ = g_ / np.linalg.norm(g_, axis=1)[:, None] * s * .955; g_[:, 2] = np.minimum(g_[:, 2], s * .74)
        k.add(hull(g_ + at, s * .03), col, 'amber', 'body', smooth=25, glow=lambda v, n: .08 + .34 * np.exp(-(((v[:, 2] - at[2]) / s + .35) / .42) ** 2))
        for q, a, b, g in ((V(-.72, .42, .50), .115, .070, .45), (V(-.50, .66, .52), .045, .040, .4), (V(-.70, -.45, .50), .060, .032, .3), (V(-.80, .05, -.52), .16, .030, .22), (V(.72, .42, .50), .115, .070, .45), (V(.80, .05, -.52), .16, .030, .22)):
            q = unit(q); k.add(orb((0, 0, 0), (s * a, s * b, s * .012), 9, 4).at(frame(at + q * s * V(1, 1, .97) * .994, q, (0, 0, 1))), '#fff0d2', 'eye', 'body', glow=g)
    honey((0, -.61, 1.630), .335); honey((-.33, -.74, 1.310), .265); honey((-.22, -1.16, 1.110), .145); honey((.30, -.84, 1.35), .180)
    bark = lambda v, n: mix('#4f2f30', '#8f5a4c', smooth(-.5, .8, n[:, 2]))
    def vine(points, radii, count, group=None, sides=8, bone='body'):
        m = tube(points, radii, sides, count); g = np.repeat(np.arange(count), sides); mid = np.repeat(np.array([m.v[i * sides:i * sides + sides].mean(0) for i in range(count)]), sides, 0); m.v = mid + (m.v - mid) * (1 + .10 * np.sin(g * 1.9) + .05 * np.sin(g * 4.3))[:, None]; k.add(m, bark, 'timber', bone, smooth=True, group=group)
    for sx in (-1, 1):
        vine([(sx * .12, .60, 1.44), (sx * .27, .42, 1.48), (sx * .30, .18, 1.53), (sx * .33, -.05, 1.55), (sx * .345, -.18, 1.55)], [.014, .032, .038, .042, .044], 14, 'bare')
        vine([(sx * .345, -.16, 1.55), (sx * .385, -.38, 1.57), (sx * .320, -.66, 1.68), (sx * .205, -.87, 1.68), (sx * .11, -1.01, 1.56), (sx * .065, -1.045, 1.38), (sx * .05, -1.01, 1.18)], [.044, .046, .046, .044, .040, .034, .026], 22)
        vine([(sx * .20, .52, 1.45), (sx * .20, .30, 1.50), (sx * .36, .10, 1.45), (sx * .38, -.16, 1.40)], [.012, .026, .030, .028], 12, 'bare', 6)
        vine([(sx * .38, -.14, 1.40), (sx * .42, -.46, 1.36), (sx * .43, -.78, 1.20), (sx * .32, -1.05, 1.07), (sx * .15, -1.24, .99), (sx * .03, -1.34, .96)], [.028, .036, .042, .040, .034, .012], 18, None, 8, ['body', 'tail1'])
    WHITE_ = '#f6e4d2'
    for at, w, stem, size, face, g in (((-.36, .17, 1.55), (-.70, .20, .55), .055, .108, (-.80, .45, .50), 'bare'), ((.40, .17, 1.48), (.70, .20, .55), .055, .108, (.80, .45, .50), 'bare'), ((-.14, .20, 1.60), (-.05, -.35, 1), .27, .095, (-.3, .35, .9), 'bare'),
                                       ((-.16, -.99, 1.60), (-.5, -.5, .6), .05, .085, (-.7, -.1, .7), None), ((.30, -.84, 1.67), (.5, -.2, .8), .05, .075, (.6, 0, .7), None)):
        bloom(k, at, w, stem, size, WHITE_, 'body', '#f2a83c', seed=int(size * 1000 + at[0] * 50), face=face, leaves=1, green=('#5c7a43', '#a9b968'), group=g)

    # Saddle --------------------------------------------------------------------------------------
    gear = inflate(fit, .055); trunk(k, gear)
    zt = k.on_body((0, .12, 3), (0, 0, -1))[0][2]; top = V(0, .12, zt + .105)
    k.sockets(top, top + V(-.17, .42, .24), (-.585, .22, top[2] - .40), 'body', (0, 1.66, 1.60), 'head', (0, 1.05, 2.05))
    ray = around(0, 1.02)
    def pad(u, v):
        half = np.interp(v, [0, .12, .35, .6, .85, 1], [48, 60, 62, 60, 54, 46]); return ray(90 + (u * 2 - 1) * half, .50 - .76 * v)
    k.layer = 'saddle'
    m, B, O, on = drape(k, pad, 12, 11, .018, .028, 2); k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B, O, .017, EDGE, 'leather')
    k.seat(top, .58, .44, .40, shell=LEATHER, rim=BEAM, panel=LEATHER, emblem='', caps=None, lean=14, sag=.04)
    e = rot('x', 14) @ V(0, .030, .24) + top + V(0, -.284, .02); comb(k, e, rot('x', 14) @ V(0, 1, 0), (0, 0, 1), .085, 'seat')
    zg = k.on_body((0, .46, 3), (0, 0, -1))[0][2] + .03
    q = [on(.5 + sx * .33, .10) for sx in (-1, 1)]
    a, b = q[0][0], q[1][0]; a, b = (a, b) if a[0] < b[0] else (b, a)
    k.handle(a + V(.02, 0, .01), b + V(-.02, 0, .01), top[2] + .25 - a[2], (0, .02, 1), .028, grip=LEATHER, wood=BEAM, bone='body')
    k.girth((0, .235, 1.00), (0, 1, 0), 135, 405, .095, .012, 34, buckles=(172, 8), color=LEATHER, edge=EDGE)
    C, X = (0, .54, 1.02), (0, .30, .95)
    P5, O5 = k.loop(C, X, 132, 408, 36, .045, taut=False); k.strap(P5, O5, .095, color=LEATHER, edge=EDGE)
    for i in (6, 29): k.buckle(P5[i] + O5[i] * .014, O5[i], np.cross(O5[i], unit(X)), .068)
    for sx in (-1, 1):
        q = V(sx * .585, .22, top[2] - .27); ps = [k.on_body(*ray(90 - sx * a, .22), .052) for a in (30, 40, 48)]
        k.strap([a for a, _ in ps] + [q + V(0, 0, .02), q - V(0, 0, .02)], [b for _, b in ps] + [V(sx, 0, .3), V(sx, 0, 0)], .055, bone='body', color=LEATHER, edge=EDGE); k.stirrup(q, .02, 'body', side=sx)
    k.layer = 'reinforced'
    trim(k, B, O, .020)
    for sx in (-1, 1):
        k.add(tube([top + rot('x', 14) @ V(sx * x, 0, z) + V(0, -.284, .02) for x, z in ((.205, .10), (.205, .22), (.14, .36), (.05, .41))], .036, 7, 10, 1.1), GOLD, 'metal', 'seat', smooth=True)
        a, b = on(.5 + sx * .37, .42); k.buckle(a, b, (0, 0, 1), .060)
    k.layer = 'advanced'
    P, W3 = k.loop(C, X, 268, 272, 3, .062, taut=False); k.gem(P[1], W3[1], (0, .5, 1), .075, '#ffb83a')
    for sx in (-1, 1): a, b = on(.5 + sx * .44, .13); k.gem(a, b, (0, 0, 1), .040, '#ffb83a')
    k.gem(top + rot('x', 14) @ V(0, .02, .41) + V(0, -.284, .04), (0, 1, .2), (0, 0, 1), .034, '#ffb83a', 'seat')
    k.layer = 'armor'
    cells = [lambda u, v, a0=a0, a1=a1, z0=z0, z1=z1: (V(1.8 * math.sin(math.radians(a0 + (a1 - a0) * u)), .45 + 1.8 * math.cos(math.radians(a0 + (a1 - a0) * u)), z0 + (z1 - z0) * v + .05 * abs(u * 2 - 1)), -V(math.sin(math.radians(a0 + (a1 - a0) * u)), math.cos(math.radians(a0 + (a1 - a0) * u)), 0))
             for a0, a1, z0, z1 in ((50, 92, .86, 1.12), (-50, -92, .86, 1.12))]
    plates(k, cells, '#9a8a78', lift=.030, bone=['body', 'leg1_l_a', 'leg1_r_a'])
    k.layer = 'bags'
    for sx in (-1, 1):
        o = unit(V(sx, -.06, .06)); p, n = k.on_body((sx * 3, -.12, 1.08), (-sx, 0, 0), .012); p = V(p[0], -.12, 1.08)
        k.bag(p, o, (0, 0, 1), (.40, .34, .20), LEATHER, 'body', buckle=False); k.buckle(p + o * .218 + V(0, 0, -.01), o, (0, 0, 1), .042, bone='body'); comb(k, p + o * .204 + V(0, 0, -.115), o, (0, 0, 1), .055, 'body')
        for y in (-.22, -.02): a, b = k.on_body(*ray(90 - sx * 48, y), .05); k.strap([a, (a + p + V(0, y + .12, .15)) / 2 + V(sx * .04, 0, .03), p + V(sx * .09, y + .12, .172)], [b, V(sx, 0, .7), V(sx * .3, 0, 1)], .055, bone='body', color=LEATHER, edge=EDGE)
    k.layer = 'decor'
    for sx in (-1, 1):
        k.lantern((sx * .30, .43, zg + .10), .045, '#ffb84a', 'body', hook=.04)
        P, O = k.loop((0, .235, 1.00), (0, 1, 0), 150 if sx < 0 else 30, 151 if sx < 0 else 31, 3, .03); k.banner(P[1] + V(0, .10, 0), O[1], (0, 0, 1), (.13, .26), '#7a568a', bone='body')
        k.rein([a_ := V(sx * .22, .43, top[2] + .17), V(sx * .40, .66, 1.52), V(sx * .37, .98, 1.44), V(sx * .235, 1.32, 1.60)], .010, LEATHER, ['body', 'neck1', 'head'])
