"""Tidecrown, the Reef That Walks: a giant crab whose shell carries a living reef and a drowned palace. The shell opens at the front, over the pearl."""
from colossus import *

RED, RED2, DEEP, CREAM_, BONEC = '#b5433c', '#e8804e', '#5a2136', '#f3d9b4', '#ffe9c9'
ROCK, ROCK2, MARBLE, MARBLE2, COPPER, AQUA = '#5a5470', '#9a8c94', '#efe4d0', '#a9a0ac', '#3f8f86', '#58f0e6'


def build(k):
    big(k); KINDS['chitin'].update(crease=.03, tilt=.12, cell=.7, grain=.34); k.zoom = 1.18; r = np.random.default_rng(8)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, 0, 2.25), 'root', (0, .8, 2.25))
    k.bone('crest1', (0, -2.05, 2.75), 'body', (0, 1.8, 3.2)); k.bone('heart', (0, .75, 3.05), 'body')
    k.bone('head', (0, 1.55, 2.25), 'body', (0, 2.1, 2.1)); k.bone('jaw', (0, 1.95, 1.95), 'head', (0, 2.2, 1.4))
    k.chain(['ant_l_1', 'ant_l_2'], [(-.42, 1.95, 2.55), (-.56, 2.30, 2.95), (-.66, 2.46, 3.38)], 'head'); k.bone('eye_l', (-.66, 2.46, 3.42), 'ant_l_2')
    k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], [(-1.75, 1.35, 2.15), (-2.95, 2.35, 2.55), (-2.35, 3.45, 2.30), (-1.35, 5.2, 1.75)], 'body'); k.bone('pinch_l', (-2.05, 3.95, 2.45), 'arm_l_c', (-1.0, 5.4, 2.1))
    for i in range(6): a = (-150, -95, -45, 45, 95, 150)[i]; k.bone('fin%d' % (i + 1), polar(a, 1, 0) * V(2.75, 2.15, 1) + V(0, 0, 2.75), 'crest1', polar(a, 1, 0) * V(3.0, 2.4, 1) + V(0, 0, 1.4))
    legs = []
    for i, (y0, y1, y2, L) in enumerate(((.80, 1.25, 1.75, 1.0), (-.10, -.20, -.30, 1.06), (-1.0, -1.65, -2.25, .98))):
        p = [V(-1.85, y0, 2.0), V(-3.25 * L, y1, 3.0), V(-4.25 * L, y2, .28), V(-4.45 * L, y2 * 1.05, .02)]; legs.append(p); k.chain(['leg%d_l_%s' % (i + 1, q) for q in 'abc'], p, 'body')

    # Under the shell: the soft body with its bowl, and the pearl -----------------------------------
    under = blend([ball((0, 0, 2.05), (2.25, 1.75, .62), 4), ball((0, 1.2, 2.10), (1.15, .85, .52), 4), ball((0, -.9, 2.05), (1.7, 1.0, .6), 4)], .10, 5, 1500)
    k.add(under, lambda v, n: mix(mix('#f0cfa8', '#c98570', smooth(-1, -.2, n[:, 2])), '#8d2f44', smooth(.1, .9, n[:, 2])), 'chitin', 'body', smooth=40, fit=True)
    for i in range(6):                                                                   # plates below
        y = 1.3 - i * .55; k.add(plate((0, y, 1.50 + .05 * abs(i - 2)), (0, .1 * (2 - i), -1), (0, 1, 0), (.95 - .09 * i, .36), .16, i, 9, .03), lit('#f3dcb8', '#c98d72', -1, .3), 'chitin', 'body', smooth=40)
    B = V(0, .72, 2.70)                                                                   # mantle: ruffled lips of a shell around the pearl
    for ring_, (R, h, w) in enumerate(((1.42, .16, .34), (1.08, .22, .28), (.80, .16, .22))):
        n = 36; v, t = [], []
        for j, (q, z) in enumerate(((1.0, -.25), (1.02, .3), (1.12, .8), (1.26, 1.0), (1.10, .72), (.90, .1))):
            for i in range(n):
                a = 2 * math.pi * i / n; z_ = z * h * 1.5 + .10 * math.sin(a * 9 + ring_ * 2) * smooth(.2, 1, z); v.append(B + V(math.cos(a) * R * q * (1 + .03 * math.sin(a * 9)), math.sin(a) * R * .86 * q, z_)); t.append(j / 5)
        m = M(v, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(5) for i in range(n)]); t = np.array(t)
        k.add(kit_bm(m), mix(('#7a2b52', '#a83c62', '#d86a7e')[ring_], '#ffd2c0', smooth(.25, .6, t) * (1 - smooth(.7, 1, t))), 'flesh', 'body', smooth=True, glow=.25 * smooth(.4, .6, t) * (1 - smooth(.6, .9, t)))
    k.add(ball(B + V(0, 0, .02), (1.02, .88, .20), 3), '#8a2f58', 'flesh', 'body')
    P = B + V(0, 0, .46); k.bones['heart']['at'] = P
    k.add(ball(P, .56, 4), lambda v, n: mix(mix('#ffe9f4', '#a9f0f2', smooth(-.4, .8, n[:, 0])), '#ffc7a8', smooth(.2, 1, -n[:, 2])), 'eye', 'heart', smooth=True, glow=.55, layer='weak')
    k.add(almond(P + V(0, .50, .06), (0, 1, .12), (0, 0, 1), .62, .20, .10), '#2b1440', 'eye', 'heart', glow=0); k.add(almond(P + V(0, .555, .06), (0, 1, .12), (0, 0, 1), .44, .075, .08), AQUA, 'glow', 'heart', glow=1, layer='weak')

    # The shell ---------------------------------------------------------------------------------------
    def dome(x, y): return 2.72 + 1.25 * max(0, 1 - (abs(x) / 3.05) ** 2.4 - (abs(y + .05) / 2.35) ** 2.4) ** .62
    n = 40; prof = [(0, 0), (.25, 0), (.5, 0), (.70, 0), (.84, 0), (.94, 0), (1.0, 0), (1.03, -.16), (.97, -.30), (.88, -.10), (.70, .32)]; v, c = [], []
    for j, (q, dz) in enumerate(prof):
        for i in range(n):
            a = 2 * math.pi * (i + .5) / n; ca, sa = math.cos(a), math.sin(a); x, y = 3.0 * np.sign(ca) * abs(ca) ** .82 * max(q, .001), 2.3 * np.sign(sa) * abs(sa) ** .82 * max(q, .001) - .05
            sc = 1 + (.035 * math.cos(a * 20) if q > .9 else 0); v.append((x * sc, y * sc, (dome(x, y) if j < 7 else 2.72) + dz + r.uniform(-.03, .03) * (j < 9) + (.10 * math.cos(a * 10) if q > .9 and j < 9 else 0)))
            c.append(rgb(RED2 if q >= 1 and j < 8 else RED if j < 7 else '#d99a78' if j < 9 else '#6d2b44'))
    m = M(v, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(prof) - 1) for i in range(n)]); k.add(kit_bm(m), np.array(c), 'chitin', 'crest1', smooth=35, fit=True)
    on = lambda x, y, lift=0.0: k.on_body((x, y, 12), (0, 0, -1), lift)
    for i in range(22):                                                                 # horns along the rim
        a = 2 * math.pi * (i + .5) / 22; ca, sa = math.cos(a), math.sin(a); q = V(3.0 * np.sign(ca) * abs(ca) ** .82, 2.3 * np.sign(sa) * abs(sa) ** .82 - .05, 2.66); o = unit(q * V(1, 1.4, 0)); L = r.uniform(.38, .62) * (1.35 if sa > .6 else 1)
        k.add(cone(q - o * .18, q + o * L + V(0, 0, L * .35), .20, (0, 0, -.05), 6, 5, .75, power=.85), along(q, q + o * L, (0, RED), (.6, '#f0a070'), (1, BONEC)), 'claw', 'crest1', smooth=45)
    for i in range(13):                                                                # broad scutes on the front and the sides
        a = -100 + 200 * i / 12; p, nn = on(math.sin(math.radians(a)) * 2.35, math.cos(math.radians(a)) * 1.78 - .05); dn = unit(polar(a) * V(1.3, 1, 1) - V(0, 0, .5))
        k.add(shard(p - dn * .28 - nn * .02, dn, nn, .92, .74, .13, i, .025, blunt=.22), lit(DEEP, '#d9604a', -.3, 1), 'chitin', 'crest1', smooth=False, vary=.10)
        k.add(join([ball(p + dn * .1 + np.cross(dn, nn) * x + nn * .10, (.055, .055, .03), 1) for x in (-.16, 0, .16)]), CREAM_, 'bone', 'crest1', smooth=True)

    # The reef: rocks on the shell ------------------------------------------------------------------------
    rocks = [((0, -.35, 3.95), (1.75, 1.25, .62)), ((-1.35, -.2, 3.75), (.85, .9, .6)), ((1.45, -.3, 3.72), (.85, .95, .62)), ((.5, -1.25, 3.7), (1.2, .7, .6)), ((-.7, -1.2, 3.8), (1.0, .7, .7)), ((.95, .65, 3.75), (.7, .55, .42)), ((-.95, .7, 3.72), (.75, .5, .42)), ((-2.05, -.7, 3.45), (.55, .6, .5)), ((2.1, -.6, 3.45), (.6, .6, .5))]
    for i, (p, s) in enumerate(rocks): k.add(rock(p, s, 200 + i, 20, .05), lambda v, n: mix(mix(ROCK, ROCK2, smooth(-.2, .9, n[:, 2])), '#58917f', smooth(.75, 1, n[:, 2]) * .55), 'stone', 'crest1', smooth=False, fit=True)

    # The drowned palace ---------------------------------------------------------------------------------------
    aged = lambda v, n: mix(mix(MARBLE2, MARBLE, smooth(-.5, .6, n[:, 2])), '#6f9a86', .55 * smooth(5.2, 4.1, v[:, 2] + .25 * np.sin(v[:, 0] * 7) * np.sin(v[:, 1] * 6)))
    stone = lambda m, c=None, **kw: k.add(m, c or aged, 'stone2', 'crest1', smooth=kw.pop('smooth', 30), **kw)
    KINDS['stone2'] = dict(KINDS['stone'], cell=.5, crease=.05, jitter=.06, tilt=.05, edge=.55)
    def window(at, out, w, h):
        fr = frame(at, out, (0, 0, 1)); o = [(-w, -h), (w, -h), (w, h * .3), (w * .7, h * .75), (0, h), (-w * .7, h * .75), (-w, h * .3)]
        stone(slab([(x * 1.35, y * 1.14) for x, y in o], .07, .015).at(fr), MARBLE); k.add(slab(o, .085, .006).at(fr), AQUA, 'glow', 'crest1', glow=.85, smooth=False)
    def tower(at, R, H, sides=8, lean=(0, 0, 1), broken=0.0, floors=2, seed=0, wins=(0,)):
        q = np.random.default_rng(seed); at = V(at); fr = frame(at, lean, (0, 1, 0)); prof = [(R * 1.22, -.3), (R * 1.22, .10), (R * 1.02, .18)]
        for f_ in range(floors): z = H * (f_ + 1) / floors; prof += [(R * (1 - .06 * f_), z - .16), (R * (1.14 - .06 * f_), z - .10), (R * (1.14 - .06 * f_), z), (R * (.98 - .06 * f_), z + .04)]
        if broken: prof = prof[:-3] + [(R * .92, H * .97), (R * .74, H * .96), (R * .72, H * .6)]
        m = lathe(prof, sides, start=.5)
        if broken:                                                                       # its top has fallen
            n_ = len(prof); h = q.uniform(-1, .1, sides) * broken * H
            for row in (n_ - 3, n_ - 2): m.v[row * sides:(row + 1) * sides, 2] += h
        stone(m.at(fr))
        for f_ in range(floors):
            for w in wins:
                a = math.radians(w + (45 * f_ if len(wins) < 3 else 0)); o = V(math.sin(a), math.cos(a), 0); c = o * R * (.985 - .06 * f_) * math.cos(math.pi / sides) + V(0, 0, H * (f_ + .52) / floors); window((fr @ np.append(c, 1))[:3], fr[:3, :3] @ o, R * .19, H / floors * .24)
        return fr
    def cupola(fr, R, H, whole=1.0, seed=0):
        """Copper dome with ribs; whole < 1 leaves a hole through which the light shines."""
        n_ = 12; T = np.linspace(0, 1, 6); v = [(R * math.cos(t * math.pi / 2 * .97) ** .8 * math.cos(2 * math.pi * i / n_), R * math.cos(t * math.pi / 2 * .97) ** .8 * math.sin(2 * math.pi * i / n_), H * math.sin(t * math.pi / 2)) for t in T for i in range(n_)]
        q = np.random.default_rng(seed); gone = lambda i, j: whole < 1 and j > 0 and (i + .5) / n_ + .12 * (j % 2) > whole
        m = M(v, [(j * n_ + i, j * n_ + (i + 1) % n_, (j + 1) * n_ + (i + 1) % n_, (j + 1) * n_ + i) for j in range(5) for i in range(n_) if not gone(i, j)]); k.add(m.at(fr), lambda v, n: mix('#2f6f70', '#7fd0b4', smooth(-.2, .9, n[:, 2])), 'metal2', 'crest1', smooth=30)
        for i in range(0, n_, 2): k.add(tube([v[j * n_ + i] for j in range(6)], .035 * (R / .5) ** .5, 4, 7).at(fr), '#d8b25c', 'metal', 'crest1', smooth=True)
        k.add(lathe([(R * 1.10, -.06), (R * 1.12, .05), (R * .98, .08)], 12).at(fr), '#d8b25c', 'metal', 'crest1')
        if whole < 1: k.add(ball((0, 0, H * .35), R * .42, 2).at(fr), AQUA, 'glow', 'crest1', glow=.9)
        else: k.add(cone((0, 0, H * .95), (0, 0, H * 1.75), .07, sides=6).at(fr), '#d8b25c', 'metal', 'crest1')
    KINDS['metal2'] = dict(KINDS['metal'], metal=.35, rough=.5, grain=.4, jitter=.12, cell=.2)
    up = lambda fr, z: fr @ np.array([[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, z], [0, 0, 0, 1]], float)
    f1 = tower((.15, -.55, 4.35), .62, 1.95, 8, (.03, .02, 1), floors=2, seed=1, wins=(0, 90, 180, 270)); cupola(up(f1, 1.98) @ np.array(Matrix.Rotation(math.radians(150), 4, 'Z')), .60, .62, .70, 3)
    f2 = tower((-1.15, -.75, 4.15), .40, 1.35, 6, (-.10, .02, 1), floors=2, seed=2, wins=(0, 180)); cupola(up(f2, 1.38), .39, .46, 1, 4)
    tower((1.35, -.85, 4.10), .44, 1.70, 7, (.12, -.04, 1), broken=.42, floors=2, seed=3, wins=(20, 200))
    tower((-.25, -1.55, 4.0), .34, .95, 6, (-.05, -.12, 1), broken=.5, floors=1, seed=5, wins=(180,))
    stone(tube([(1.75, .05, 4.18), (2.35, .55, 3.92), (2.62, .80, 3.62)], [.27, .25, .22], 7, 4)); stone(lathe([(.31, 0), (.33, .12), (.27, .15)], 7, (1.95, .22, 4.10), (.7, .6, -.35)))   # a fallen turret
    terrace = [polar(a, 1.55, 0) * V(1, .85, 1) + V(.1, -.35, 4.02) for a in np.linspace(-62, 62, 7)]   # colonnade in front, with arches; one is broken
    stone(tube([p - V(0, 0, .05) for p in terrace], .16, 6, 14, .7)); steps = []
    for i, p in enumerate(terrace):
        h = .78 if i not in (5,) else .42; stone(lathe([(.13, 0), (.13, .08), (.085, .12), (.075, h - .12), (.12, h - .05), (.12, h)], 7, p))
    for i in range(6):
        if i in (4, 5): continue
        a, b = terrace[i] + V(0, 0, .78), terrace[i + 1] + V(0, 0, .78); stone(tube([a, a * .75 + b * .25 + V(0, 0, .20), (a + b) / 2 + V(0, 0, .27), a * .25 + b * .75 + V(0, 0, .20), b], .075, 5, 9, 1.4), MARBLE)
    for i in range(5):                                                                    # stairs that lead nowhere
        t = i / 4; stone(box((0, 1.05 + t * .42, 4.02 - t * .22), (.52 + .07 * i, .12, .10), .02, segments=1), MARBLE)
    stone(box((.75, .95, 4.05), (.10, .28, .09), .02, ('z', 35), 1)); stone(lathe([(.10, 0), (.09, .5), (.12, .56)], 7, (-1.35, .55, 3.95), (.5, .8, .35)))
    pool = [polar(a, r.uniform(.92, 1.08)) * V(.80, .50, 1) + V(.05, .52, 4.16) for a in range(0, 360, 30)]; k.add(M(pool, [tuple(range(12))[::-1]]), '#4fe8e0', 'glow', 'crest1', glow=.55); k.add(tube(pool + [pool[0]], .09, 5, 25), lit(ROCK, ROCK2), 'stone', 'crest1', smooth=False)

    # What grows there -------------------------------------------------------------------------------------------
    PINK_, GOLDC, VIOL, TEAL = ('#c23a68', '#ffb0b8'), ('#d98a2a', '#ffe59a'), ('#5b3a9a', '#d8a8ff'), ('#1d7f8c', '#8ff5e4')
    for i, (x, y, L, dep, col) in enumerate(((-2.25, .35, .50, 3, PINK_), (2.35, -.15, .46, 3, VIOL), (-1.75, -1.45, .55, 3, GOLDC), (1.75, -1.5, .50, 3, PINK_), (-.45, 1.45, .26, 2, GOLDC), (1.25, 1.35, .32, 2, TEAL), (-1.55, 1.25, .34, 2, VIOL), (.6, -1.85, .40, 2, TEAL))):
        p, nn = on(x, y); branch(k, p, unit(nn + V(0, 0, 1.2) + V(x, y, 0) * .12), L, L * .17, dep, col, 'crest1', 300 + i * 5, .25)
    for i, (x, y, R, h, col) in enumerate(((2.05, .85, .62, .42, VIOL), (-2.35, -.75, .58, .50, TEAL), (-1.95, 1.0, .40, .30, GOLDC), (.95, -1.95, .55, .55, GOLDC), (2.55, -.9, .42, .36, PINK_))):   # tables
        p, nn = on(x, y); u = unit(nn + V(0, 0, 1.6)); m = lathe([(.16, -.1), (.11, h * .6), (R * .6, h * .92), (R * .98, h), (R * 1.04, h + .05), (R * .96, h + .09), (R * .5, h + .05), (.02, h + .03)], 14, p, u, .06, i); k.add(m, mix(col[0], col[1], smooth(.35, .75, m.t)), 'bark', 'crest1', smooth=50, glow=.12 * smooth(.5, .7, m.t))
    for i, (x, y, s, col) in enumerate(((-.05, 1.75, .30, '#e7a03c'), (1.75, .35, .30, '#3f9d92'), (-2.6, .0, .30, '#d06a8a'), (-1.0, -1.95, .40, '#7a58b8'), (.65, 1.1, .20, '#d06a8a'), (2.35, .3, .22, '#e7c35c'))):       # brain coral
        p, nn = on(x, y); k.add(ball(p + nn * s * .2, (s, s, s * .72), 3).bend(lambda v: v + np.random.default_rng(i).normal(0, s * .03, v.shape)), col, 'coral', 'crest1', smooth=True)
    KINDS['coral'] = dict(cell=.10, crease=.55, jitter=.12, tilt=.2, noise=10, grain=.2, edge=.2, width=.01, rough=.85, fine=.006)
    for i, (x, y) in enumerate(((-.95, 1.35), (1.95, -1.05), (-2.1, .75), (0.1, -2.05))):                     # tube sponges, light at the bottom
        p, nn = on(x, y); col = (TEAL, GOLDC, PINK_, VIOL)[i]
        for j in range(4):
            h = r.uniform(.30, .62); w = r.uniform(.07, .11); u = unit(nn * .6 + V(0, 0, 1) + r.normal(0, .22, 3)); m = lathe([(w * .8, -.05), (w * .9, h * .5), (w * 1.15, h), (w * 1.0, h + .03), (w * .72, h - .02), (w * .5, h * .55)], 7, p + r.normal(0, .10, 3) * V(1, 1, 0), u, .05, j); k.add(m, mix(col[0], col[1], np.clip(m.t * 1.4, 0, 1)), 'flesh', 'crest1', smooth=True, glow=np.where(m.t > .7, .7, .05))
    for i, (x, y) in enumerate(((.45, 1.62), (-2.45, .55), (2.65, -.35), (-.2, 1.25), (-1.5, -1.8))):                       # anemones
        p, nn = on(x, y); u = unit(nn + V(0, 0, .8)); s = r.uniform(.8, 1.2)
        for j in range(12):
            a = j * 2.4; o = rot(u, math.degrees(a)) @ unit(np.cross(u, (1, .2, .1))); q0 = p + o * .07 * s; e = p + (o * .20 * (.5 + (j % 3) * .3) + u * .30) * s; k.add(tube([q0, (q0 + e) / 2 + u * .05, e], [.022 * s, .020 * s, .028 * s], 4, 4), along(q0, e, (0, '#b84a78'), (.7, '#ffb7a8'), (1, '#c8fff2')), 'skin', 'crest1', glow=lambda v, n, q0=q0, e=e: .8 * smooth(.75, 1, (v - q0) @ (e - q0) / ((e - q0) @ (e - q0))))
    for i in range(6):                                                                       # sea fans
        x, y, a = ((-1.9, -.2, 80), (1.35, .95, 30), (2.2, -1.2, 120), (-1.2, -1.5, 160), (.25, -1.9, 185), (-.75, 1.7, 5))[i]; p, nn = on(x, y); u = unit(V(0, 0, 1) + nn * .3); side = polar(a + 90); col = (VIOL, PINK_, GOLDC, PINK_, VIOL, TEAL)[i]; S = r.uniform(.55, .8)
        for q in np.linspace(-58, 58, 9):
            d = u * math.cos(math.radians(q)) + side * math.sin(math.radians(q)); L = S * (1 - .25 * abs(q) / 58); pts = [p, p + d * L * .5 + polar(a) * .04, p + d * L]; k.add(tube(pts, [.030, .020, .006], 4, 5), along(p, pts[2], (0, col[0]), (1, col[1])), 'skin', 'crest1', glow=.08)
        for q in (.45, .70, .92): k.add(tube([p + (u * math.cos(b) + side * math.sin(b)) * S * q * (1 - .25 * abs(b)) for b in np.radians(np.linspace(-56, 56, 8))], .011, 4, 12), col[1], 'skin', 'crest1', glow=.12)
    for i in range(6):                                                                       # kelp that hangs over the rim
        b = k.bones['fin%d' % (i + 1)]['at']; o = unit(b * V(1, 1, 0)); sd = np.cross(o, V(0, 0, 1))
        for j in range(5):
            q = b + sd * (j - 2) * .26 + o * .12 + V(0, 0, .12); L = r.uniform(.9, 1.7); pts = [q, q + o * .18 - V(0, 0, L * .3), q + o * .12 - V(0, 0, L * .7), q + o * .22 - V(0, 0, L)]; c_ = curve(pts, 7); W = [.05, .10, .13, .12, .10, .07, .01]; v = [c_[a_] + sd * W[a_] * s_ + o * .05 * math.sin(a_ * 2.2 + j) for a_ in range(7) for s_ in (-1, 1)]
            k.add(M(v, [(a_ * 2, a_ * 2 + 1, a_ * 2 + 3, a_ * 2 + 2) for a_ in range(6)]), grad('z', (b[2] - L, '#a8c85a'), (b[2], '#2f6a4a')), 'leaf', 'fin%d' % (i + 1), smooth=True)
    spots = [on(math.sin(a) * 2.5 * q, math.cos(a) * 1.95 * q) for a, q in zip(r.uniform(0, 6.28, 60), r.uniform(.86, 1.08, 60))]; barnacles(k, spots, 'crest1', 5, .12)
    for i, (x, y) in enumerate(((2.35, 1.0), (-1.0, 1.95), (-2.75, -.55))):                            # starfish
        p, nn = on(x, y, .03); fr = frame(p, nn); k.add(join([leaf((0, 0, 0), rot('z', 72 * j + i * 20) @ V(0, 1, 0), (0, 0, 1), .30, .15, .10, -.4, .05, 4, (.6, 1, .8, .5, .1)) for j in range(5)]).at(fr), ('#ff8a4a', '#ffd05a', '#e85a7a')[i], 'coral', 'crest1', smooth=50)
    # an anchor that caught on the shell long ago
    p = V(-3.02, -.75, 2.95); rust = lit('#5a3a36', '#a8684a')
    for i in range(7): k.add(ring(p + V(-.03 * i, 0, -.17 * i), (1, 0, 0) if i % 2 else (0, 1, 0), .085, .028, 8, 4, 1.35, (0, 0, 1)), rust, 'metal2', 'fin2' if i > 1 else 'crest1')
    q = p + V(-.2, 0, -1.25); k.add(tube([q, q - V(0, 0, 1.05)], .06, 6, 2), rust, 'metal2', 'fin2'); k.add(tube([q - V(0, .28, .10), q - V(0, -.28, .10)], .045, 6, 2), rust, 'metal2', 'fin2')
    k.add(tube([q + V(0, -.52, -.62), q + V(0, -.36, -.95), q - V(0, 0, 1.10), q + V(0, .36, -.95), q + V(0, .52, -.62)], [.02, .06, .08, .06, .02], 6, 11), rust, 'metal2', 'fin2')

    # Face ----------------------------------------------------------------------------------------------------------
    k.add(hull([(sx * x, y, z) for x, y, z in ((1.05, 1.5, 2.62), (1.15, 1.6, 2.15), (.55, 2.18, 2.45), (.62, 2.15, 2.0), (.2, 2.32, 2.3), (.9, 1.6, 1.8), (.4, 2.0, 1.72)) for sx in (-1, 1)], .05), lit(DEEP, RED2, -.3, 1), 'chitin', 'head', smooth=False)
    k.add(cone((0, 2.15, 2.42), (0, 2.85, 2.62), .16, (0, 0, .05), 6, 6), along((0, 2.1, 2.4), (0, 2.85, 2.6), (0, RED), (1, BONEC)), 'claw', 'head', smooth=45)
    for sx in (-1, 1):
        for j in range(4):                                                                     # comb of the mouth
            x = sx * (.12 + .17 * j); k.add(shard((x, 2.20 - .05 * j, 2.02), (sx * -.12, .18, -1), (0, 1, .1), .66 - .07 * j, .17, .06, j + 9, .012), lit('#e0a07a', CREAM_), 'claw', 'jaw' if j < 2 else 'head', smooth=False)
        for j, (L, a) in enumerate(((1.7, 24), (1.25, 52))):
            q = V(sx * .30, 2.20, 2.42); d = V(sx * math.sin(math.radians(a)), math.cos(math.radians(a)), .55); k.add(tube([q, q + d * L * .4, q + d * L * .75 + V(0, 0, .05), q + d * L - V(0, 0, .18)], [.045, .032, .020, .004], 5, 10), along(q, q + d * L, (0, RED), (.5, '#f5b48a'), (1, '#ffffff')), 'claw', 'head', smooth=True)
        a1, a2 = (k.bones['ant_%s_%d' % ('l' if sx < 0 else 'r', i)]['at'] for i in (1, 2)); e = k.bones['eye_l']['at'] * V(-sx, 1, 1); nm = ['ant_%s_%d' % ('l' if sx < 0 else 'r', i) for i in (1, 2)]
        k.add(limb([a1 - V(0, .15, .1), a1, a2, e], [.17, .15, .11, .10], 7, 9, .01, 3), lit(DEEP, RED2, -.6, .8), 'chitin', nm, smooth=40)
        k.add(ring(e - V(0, 0, .06), unit(e - a2), .13, .045, 10, 5), CREAM_, 'claw', nm[1], smooth=True)
    k.add(ball(k.bones['eye_l']['at'] + V(0, .02, .08), (.19, .19, .22), 3), '#1a1030', 'eye', 'eye_l', mirror=True); k.add(almond(k.bones['eye_l']['at'] + V(-.02, .19, .10), (-.12, 1, .1), (1, 0, 0), .24, .11, .05), '#ffd25a', 'glow', 'eye_l', glow=1.0, mirror=True); k.add(almond(k.bones['eye_l']['at'] + V(-.02, .225, .10), (-.12, 1, .1), (0, 0, 1), .12, .035, .035), '#2a1020', 'eye', 'eye_l', mirror=True)

    # Legs ----------------------------------------------------------------------------------------------------------------
    for i, p in enumerate(legs):
        n_ = 'leg%d_l_' % (i + 1); a, b, c_, d = p; w = (1.0, 1.08, .95)[i]; m1 = (a + b) / 2
        k.add(limb([a, a * .6 + b * .4 + V(0, 0, .12), b + V(.05, 0, 0)], [.34 * w, .36 * w, .27 * w], 7, 6, .02, i), lit(DEEP, RED, -.5, .9), 'chitin', n_ + 'a', smooth=False, mirror=True)
        o = unit(b - a); k.add(shard(a * .8 + b * .2 + V(0, 0, .22), o, unit(V(-.25, 0, 1)), 1.25, .62 * w, .16, i + 20, .025, blunt=.15), lit(RED, RED2, 0, 1), 'chitin', n_ + 'a', smooth=False, mirror=True)
        k.add(ball(b, (.27 * w, .27 * w, .25 * w), 2), CREAM_, 'claw', n_ + 'b', smooth=False, mirror=True)
        g = unit(c_ - b); k.add(limb([b, b + g * .7 + V(-.12, 0, .05), b + g * 1.65 + V(-.06, 0, 0), c_], [.24 * w, .29 * w, .19 * w, .11 * w], 7, 8, .02, i + 4), along(b, c_, (0, RED), (.45, DEEP), (1, '#3a1528')), 'chitin', n_ + 'b', smooth=False, mirror=True)
        for j in range(3): q = b + g * (.35 + .55 * j) + V(-.12, 0, .06); k.add(shard(q - g * .1, g, unit(V(-1, 0, .3)), .72 - .1 * j, (.52 - .1 * j) * w, .12, j + i * 5, .02), lit(RED, RED2, -.2, .8), 'chitin', n_ + 'b', smooth=False, mirror=True)
        k.add(cone(c_ + V(0, 0, .12), d - V(0, 0, .05), .15, (-.05, 0, 0), 6, 5), BONEC, 'claw', n_ + 'c', smooth=45, mirror=True); k.add(cone(c_ + V(.05, 0, .05), c_ + V(.25, 0, -.28), .08, sides=5), BONEC, 'claw', n_ + 'c', smooth=45, mirror=True)
    barnacles(k, [(V(s * -3.0, 1.15, 3.12), (s * -.2, 0, 1)) for s in (1,)] + [(V(-2.8 - .2 * j, 1.05 + .1 * j, 3.05), (-.3, .2, 1)) for j in range(3)], 'leg1_l_a', 3, .10)

    # Claws: a crusher on its right, a long cutter on its left ----------------------------------------------------------------
    for sx, s in ((-1, 'l'), (1, 'r')):
        A, B_, C = (k.bones['arm_%s_%s' % (s, q)]['at'] for q in 'abc'); P_ = k.bones['pinch_%s' % s]['at']; huge = sx > 0; g = 1.25 if huge else 1.0; nn = ['arm_%s_%s' % (s, q) for q in 'abc']
        k.add(limb([A - V(sx * .3, .2, 0), (A + B_) / 2 + V(0, 0, .1), B_], [.40 * g, .44 * g, .34 * g], 8, 7, .03, 1), lit(DEEP, RED, -.5, .9), 'chitin', nn[0], smooth=False)
        k.add(limb([B_, (B_ + C) / 2 + V(sx * .12, 0, .05), C], [.36 * g, .46 * g, .34 * g], 8, 7, .03, 2), lit(DEEP, RED, -.5, .9), 'chitin', nn[1], smooth=False)
        k.add(shard(A * .85 + B_ * .15 + V(0, 0, .28 * g), B_ - A, (0, .1, 1), 1.5, .85 * g, .20, 31, .03), lit(RED, RED2, 0, 1), 'chitin', nn[0], smooth=False); k.add(shard(B_ - unit(C - B_) * .25 + V(0, 0, .30 * g), C - B_, (sx * .3, 0, 1), 1.35, .85 * g, .20, 32, .03), lit(RED, RED2, 0, 1), 'chitin', nn[1], smooth=False)
        for j in range(3): q = B_ * (1 - j * .35) + C * j * .35 + V(sx * .36 * g, 0, .15); k.add(cone(q, q + V(sx * .42, .12, .30), .13, sides=5), along(q, q + V(sx * .42, .1, .3), (0, RED), (1, BONEC)), 'claw', nn[1], smooth=45)
        k.add(ball(C, .33 * g, 2), CREAM_, 'claw', nn[2], smooth=False)
        # hand: fixed finger below, moving finger (pinch) above
        way = unit(V(-sx * .42, 1, -.16)); sd = unit(np.cross(way, V(0, 0, 1))); u = np.cross(sd, way); L = 2.55 if huge else 2.85; W = .72 if huge else .50; fr = np.eye(4); fr[:3, 0], fr[:3, 1], fr[:3, 2], fr[:3, 3] = sd, way, u, C
        palm = [(x * W * g * .72, y * L, z * W * g) for x, y, z in ((-.8, .02, -.4), (.8, .02, -.4), (-.7, .02, .45), (.7, .02, .45), (-1.0, .22, -.75), (1.0, .22, -.75), (-1.05, .30, .35), (1.05, .30, .35), (0, .26, .95), (0, .30, -1.05), (-.75, .52, -.85), (.75, .52, -.85), (-.8, .50, .15), (.8, .50, .15), (0, .46, .45))]
        k.add(hull(palm, .05).at(fr), lambda v, n: mix(mix(DEEP, RED, smooth(-.7, .3, n[:, 2])), RED2, smooth(.3, 1, n[:, 2])), 'chitin', nn[2], smooth=False)
        def finger(pts, ws, ts, bone, flip):
            m = blade([V(p) * V(W * g, L, W * g) for p in pts], [w * W * g for w in ws], [w * W * g for w in ts], (0, 0, 1), 14, .012, 5 + int(huge), 0).at(fr); k.add(m, mix(mix(RED, RED2, smooth(.1, .45, m.t)), BONEC, smooth(.62, .95, m.t)), 'chitin', bone, smooth=False)
            for j in range(7 if huge else 11):                                                 # teeth
                t = (.22 + .68 * j / (6 if huge else 10)); q = curve([V(p) * V(W * g, L, W * g) for p in pts], 40)[int(t * 39)]; ww = np.interp(t, np.linspace(0, 1, len(ws)), ws) * W * g; a = q + V(0, 0, flip * ww * .7); h = (.20 if huge else .15) * (1 - .4 * t); k.add(M(cone(a, a + V(0, .02, flip * h), .10 if huge else .055, sides=5, rings=3).v, cone(a, a + V(0, .02, flip * h), .10 if huge else .055, sides=5, rings=3).f).at(fr), BONEC, 'claw', bone, smooth=45)
        finger([(0, .42, -.72), (0, .70, -.86), (0, .92, -.62), (0, 1.08, -.18)], [.40, .36, .25, .02], [.34, .30, .18, .02], nn[2], 1)
        finger([(0, .30, .52), (0, .55, .86), (0, .85, .70), (0, 1.10, .12)], [.46, .40, .26, .02], [.36, .30, .18, .02], 'pinch_' + s, -1)
        k.add(shard((fr @ V(0, .02 * L, W * g * .55, 1))[:3], way + u * .25, u, 1.15, 1.0 * W * g, .20, 41, .03), lit(RED, RED2, 0, 1), 'chitin', nn[2], smooth=False)
        k.add(ball((fr @ V(0, L * .30, W * g * .5, 1))[:3], (W * g * .62, W * g * .62, W * g * .55), 2), CREAM_, 'claw', 'pinch_' + s, smooth=False)
        barnacles(k, [((fr @ np.append(V(x * W * g * .8, y * L, z * W * g), 1))[:3], sd * x + u * z * .4) for x, y, z in ((-1, .30, .1), (-1, .38, -.3), (1, .28, .2), (1, .40, -.2), (1, .34, -.5), (-.9, .2, .3))], nn[2], 6 + int(huge), .13)
        if huge:
            q = (fr @ V(.2, L * .24, W * g * .98, 1))[:3]; branch(k, q, (sx * .3, -.2, 1), .28, .055, 2, PINK_, nn[2], 71, .25); k.add(ball((fr @ V(-.45, L * .22, W * g * .72, 1))[:3], (.2, .2, .15), 2), '#e7a03c', 'coral', nn[2], smooth=True)
    k.bone('mouth', (0, 2.45, 2.1), 'head'); k.bone('top', (.15, -.55, 7.2), 'crest1')
