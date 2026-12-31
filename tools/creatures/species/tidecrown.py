"""Tidecrown, the Reef That Walks: a giant crab in heavy plates whose shell carries a living reef and a drowned palace. The shell opens at the front, over the pearl."""
from sculpt import *
from mycel_matron import huge, camera, polar, closed, lens, lathe, ramp, turned, whole

PAINT['shell2'] = dict(cell=.34, line=.16, thin=.018, lip=.10, tone=.07, warm=.07, fade=.65, relief=.002, facet=.12, mottle=.17, big=3, stroke=.09, stretch=(1, 1, 1), fine=28, edge=.90, width=.020, rough=.58, sky=.26, bump=.001, jag=.03, wob=.02)
PAINT['marble'] = dict(cell=.22, line=.24, thin=.022, lip=.10, tone=.09, warm=.07, fade=.35, relief=.003, facet=.05, mottle=.16, big=4, stroke=.10, stretch=(1, 1, 1), fine=30, edge=1.0, width=.014, rough=.80, sky=.26, bump=.0015, jag=.06, wob=.05)
PAINT['copper'] = dict(cell=.20, line=.12, thin=.02, tone=.10, facet=.05, mottle=.22, big=5, stroke=.12, stretch=(1, 1, .4), fine=30, edge=1.0, width=.010, rough=.50, metal=.30, sky=.20, bump=.001)
PAINT['nacre'] = dict(cell=.40, tone=.04, facet=.04, mottle=.14, big=3, edge=.4, width=.016, rough=.24, sky=.10, bump=0, ao=.7)
PAINT['brain'] = dict(cell=.055, line=.45, thin=.16, lip=.16, tone=.06, relief=.010, facet=.05, mottle=.12, big=5, stretch=(1, 1, 1), edge=.2, width=.010, rough=.78, sky=.24)

RED, ORANGE, DEEP, WINE, SHELL_, TIP = '#a8433f', '#dd7a4e', '#5b2a40', '#7c3248', '#f2bf8d', '#f8dfb8'
STONE, STONE2, MARBLE, MARBLE2, COPPER, AQUA = '#5c4e68', '#8d7a8c', '#f4dfc0', '#b39bab', '#3f8f86', '#5cf2e6'
PINK_, GOLDC, VIOL, TEAL = ('#b83a5e', '#ffb3ac'), ('#cf7f34', '#ffe09a'), ('#64439a', '#c794dc'), ('#1f7480', '#7fcdbb')


def build(k):
    huge(k); k.zoom = 1.18; r = np.random.default_rng(8)
    camera(k, size=(960, 760), turn=52, high=10, at=(0, .6, 3.2), wide=12.4, lens=70)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, 0, 2.25), 'root', (0, .8, 2.25))
    k.bone('crest1', (0, -2.05, 2.75), 'body', (0, 1.8, 3.2)); k.bone('heart', (0, .75, 3.05), 'body')
    k.bone('head', (0, 1.55, 2.25), 'body', (0, 2.1, 2.1)); k.bone('jaw', (0, 1.95, 1.95), 'head', (0, 2.2, 1.4))
    k.chain(['ant_l_1', 'ant_l_2'], [(-.42, 1.95, 2.55), (-.56, 2.30, 2.95), (-.66, 2.46, 3.38)], 'head'); k.bone('eye_l', (-.66, 2.46, 3.42), 'ant_l_2')
    k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], [(-1.75, 1.35, 2.15), (-2.95, 2.35, 2.55), (-2.35, 3.45, 2.30), (-1.35, 5.2, 1.75)], 'body'); k.bone('pinch_l', (-2.05, 3.95, 2.45), 'arm_l_c', (-1.0, 5.4, 2.1))
    for i in range(6): a = (-150, -95, -45, 45, 95, 150)[i]; k.bone('fin%d' % (i + 1), polar(a, 1, 0) * V(2.75, 2.15, 1) + V(0, 0, 2.75), 'crest1', polar(a, 1, 0) * V(3.0, 2.4, 1) + V(0, 0, 1.4))
    legs = []
    for i, (y0, y1, y2, L) in enumerate(((.80, 1.25, 1.75, 1.0), (-.10, -.20, -.30, 1.06), (-1.0, -1.65, -2.25, .98))):
        p = [V(-1.85, y0, 2.0), V(-3.25 * L, y1, 3.0), V(-4.25 * L, y2, .28), V(-4.45 * L, y2 * 1.05, .02)]; legs.append(p); k.chain(['leg%d_l_%s' % (i + 1, q) for q in 'abc'], p, 'body')
    if os.environ.get('OPEN'): k.guide_pose = {'crest1': (29, 0, 0)}                    # OPEN=1: what one sees while the shell gapes
    up = V(0, 0, 1)

    def armour(at, out, down, size, thick, bone, seed, dark=RED, light=ORANGE, mirror=False, point=.0):
        """A bevelled plate, lighter towards its border."""
        m = slate(at, out, down, size, thick, seed, sides=8, point=point, bevel=.030); q = np.random.default_rng(seed + 7).uniform(.0, .35)
        k.add(m, mix(mix(mix(dark, light, q * .6), light, .75 * np.maximum(m.t, 0) ** 2), WINE, .8 * (m.t < 0)), 'shell2', bone, smooth=False, mirror=mirror)

    def wrap(pts, rad, t0, t1, out, spread, thick, bone, dark=RED, light=ORANGE, mirror=False, side=1, tip=.16, cols=6, rows=3, rise=.0):
        """A plate bent around a limb: from t0 to t1 along it, spread = degrees to each side of `out`, its far end pointed, its border thick."""
        cv = curve([np.append(V(p), q) for p, q in zip(pts, rad)], 41); way_ = np.gradient(cv[:, :3], axis=0); v, t = [], []
        def at(u, s, lift):
            s = t0 + (t1 - tip * abs(u) ** 1.5 - t0) * s; c = [np.interp(s * 40, np.arange(41), cv[:, i]) for i in range(4)]; w = unit(V([np.interp(s * 40, np.arange(41), way_[:, i]) for i in range(3)])); o = unit(V(out) - w * (V(out) @ w)); return V(c[:3]) + rot(w, u * spread) @ o * (c[3] + .05 + rise + lift)
        rings_ = [(1.0, 1.0, -.10), (1.0, 1.0, thick * .55), (.93, .95, thick), (.60, .62, thick * 1.12), (.0, .02, thick * 1.25)]; loop = [(u, 0) for u in np.linspace(-1, 1, cols + 1)] + [(1, s) for s in np.linspace(0, 1, rows + 1)[1:]] + [(u, 1) for u in np.linspace(1, -1, cols + 1)[1:]] + [(-1, s) for s in np.linspace(1, 0, rows + 1)[1:-1]]
        for a_, b_, lift in rings_:
            for u, s in loop: v.append(at(u * a_, .5 + (s - .5) * b_, lift)); t.append(a_ if lift > thick * .9 else 2)
        n = len(loop); f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(4) for i in range(n)]; m = closed(M(v, f)); t = np.array(t); m = m if side > 0 else m.mirror()
        k.add(m, np.where((t > 1.5)[:, None], rgb(WINE), mix(mix(dark, light, .25), mix(light, SHELL_, .45), smooth(.55, .95, t))), 'shell2', bone, smooth=45, mirror=mirror)

    # Under the shell: the soft body, its plates below, and the pearl in its bowl ------------------------------
    c = Clay(.045); c.ball((0, -.1, 2.05), (2.15, 1.75, .58), .2); c.ball((0, 1.15, 2.08), (1.25, .85, .50), .2)
    for y in (.80, -.10, -1.0): c.ball((-1.75, y, 2.0), (.50, .44, .46), .16)
    c.ball((-1.62, 1.25, 2.12), (.52, .46, .46), .16)
    under = whole(c.mesh(1300))
    k.add(under, lambda v, n: mix(mix('#efc39a', '#c4705c', smooth(-1, -.1, n[:, 2])), '#8a3048', smooth(.0, .8, n[:, 2])), 'shell2', 'body', smooth=True, fit=True)
    for i in range(5): y = 1.20 - i * .58; k.add(slate((0, y, 1.49 + .05 * abs(i - 2)), (0, .12 * (2 - i), -1), (0, 1, 0), (.98 - .10 * i, .36), .16, i, sides=8, bevel=.03), lambda v, n: mix('#c07a66', '#f5d5ac', smooth(.2, -.9, n[:, 2])), 'shell2', 'body', smooth=False)
    B = V(0, .72, 2.70)
    for ring_, (R, h, w) in enumerate(((1.42, .18, .34), (1.08, .24, .28), (.80, .17, .22))):      # ruffled lips of a shell
        n = 24; v, t = [], []
        for j, (q, z) in enumerate(((1.0, -.25), (1.03, .3), (1.15, .82), (1.27, 1.02), (1.17, .95), (.90, .1))):
            for i in range(n):
                a = 2 * math.pi * i / n; z_ = z * h * 1.5 + .11 * math.sin(a * 9 + ring_ * 2) * smooth(.2, 1, z); v.append(B + V(math.cos(a) * R * q * (1 + .04 * math.sin(a * 9)), math.sin(a) * R * .86 * q, z_)); t.append(j / 5)
        m = closed(M(v, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(5) for i in range(n)])); t = np.array(t); e = smooth(.35, .6, t) * (1 - smooth(.85, 1, t))
        k.add(m, mix(('#702a50', '#9c3a5e', '#cf6478')[ring_], '#ffd6bc', e), 'nacre', 'body', smooth=True, glow=.18 * e)
    k.add(ball(B + V(0, 0, .02), (1.02, .88, .20), 3), '#8a2f58', 'nacre', 'body')
    P = B + V(0, 0, .46); k.bones['heart']['at'] = P
    k.add(orb(P, .56, 22, 13), lambda v, n: mix(mix('#ffe9f4', '#a9f0f2', smooth(-.4, .8, n[:, 0])), '#ffc7a8', smooth(.2, 1, -n[:, 2])), 'nacre', 'heart', smooth=True, glow=.55, group='weak')
    k.add(lens(P + V(0, .50, .06), (0, 1, .12), up, .62, .22, .10, detail=2), '#2b1440', 'eye', 'heart'); k.add(lens(P + V(0, .555, .06), (0, 1, .12), up, .44, .085, .08, detail=2), AQUA, 'ember', 'heart', glow=1, group='weak')

    # The shell: a thick dome with a rolled, lobed rim, mother of pearl inside -------------------------------------
    def rim_(a, q=1.0): ca, sa = math.cos(a), math.sin(a); return 3.0 * np.sign(ca) * abs(ca) ** .82 * q, 2.3 * np.sign(sa) * abs(sa) ** .82 * q - .05
    def dome(x, y): return 2.72 + 1.25 * max(0, 1 - (abs(x) / 3.05) ** 2.4 - (abs(y + .05) / 2.35) ** 2.4) ** .62
    n = 50; prof = [(q, None) for q in (.001, .22, .42, .60, .75, .87, .95, 1.0)] + [(1.05, 2.66), (1.075, 2.52), (1.05, 2.36), (.98, 2.28), (.91, 2.40), (.84, 2.72)] + [(q, 'in') for q in (.70, .50, .28, .001)]; v, c_ = [], []
    for j, (q, z) in enumerate(prof):
        for i in range(n):
            a = 2 * math.pi * (i + .5) / n; lob = abs(math.sin(a * 5 + .3)) ** .6; w = smooth(.70, 1.0, q) if j < 13 else 0
            x, y = rim_(a, q * (1 + w * .055 * (lob - .6))); base = dome(x / (1 + .05 * w), y / (1 + .05 * w)); zz = base + .06 * lob * w if z is None else (dome(x, y) - .16 if z == 'in' else z + .05 * (lob - .6)); v.append((x, y, zz + r.uniform(-.016, .016) * (j > 0)))
            if j < 8: c_.append(mix(mix(RED, WINE, .75 * smooth(.90, .55, q)), ORANGE, .85 * smooth(.80, 1.0, q)))
            elif j < 11: c_.append(mix(ORANGE, SHELL_, (.35, .6, .3)[j - 8]))
            elif j < 13: c_.append(rgb('#b8606a'))
            else: s = .5 + .5 * math.sin(x * 2.1 + y * 1.3); c_.append(mix(mix('#d98a9c', '#8fc9c4', s), '#f7dcc4', .5 + .5 * math.sin(y * 3.1 - x)))
    m = closed(M(v, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(prof) - 1) for i in range(n)])); cut = 13 * n
    shell_, inner = split(m, lambda q: min(q) >= cut)
    k.add(shell_, np.array(c_), 'shell2', 'crest1', smooth=60, fit=True); k.add(inner, np.array(c_), 'nacre', 'crest1', smooth=True, glow=.10)
    skin_of(k, shell_); on = lambda x, y, lift=0.0: k.on_body((x, y, 12), (0, 0, -1), lift)
    for i in range(18):                                                    # thorns on the rim, thick at their foot
        a = 2 * math.pi * (i + .5) / 18; x, y = rim_(a, 1.045); q = V(x, y, 2.56); o = unit(q * V(1, 1.4, 0)); front = math.sin(a) > .5; L = r.uniform(.46, .66) * (1.35 if front else 1)
        k.add(tube([q - o * .20, q + o * L * .35 + V(0, 0, .02), q + o * L * .75 + V(0, 0, L * .20), q + o * L + V(0, 0, L * .46)], [.25, .19, .10, .008], 6, 6, .85), along(q, q + o * L, (0, ORANGE), (.5, SHELL_), (1, TIP)), 'horn2', 'crest1', smooth=50)
    for j, (cnt, a0, qx, qy, s) in enumerate(((12, 126, 2.48, 1.86, .62), (7, 96, 1.90, 1.40, .60))):      # overlapping scutes, front and sides
        for i in range(cnt):
            a = -a0 + 2 * a0 * i / (cnt - 1); p, nn = on(math.sin(math.radians(a)) * qx, math.cos(math.radians(a)) * qy - .05); dn = unit(polar(a) * V(1.2, 1, 1) - V(0, 0, .45)); big = 1 + .12 * math.sin(i * 2.3)
            armour(p + nn * (.05 + .05 * j + .03 * (i % 2)), unit(nn + dn * .22 + V(0, 0, .25)), dn, (s * big * .92, s * big), .20, 'crest1', i + 40 * j, WINE if j else RED, RED if j else ORANGE)
    for x, y in ((-2.0, -1.55), (0, -1.95), (2.05, -1.5)): p, nn = on(x, y); armour(p + nn * .05, unit(nn + V(0, -.2, .2)), unit(V(x, y, -.8)), (.50, .46), .20, 'crest1', int(x * 5 + 90))

    # The reef: dark rocks on the shell -----------------------------------------------------------------------------
    rocks = [((0, -.35, 3.95), (1.75, 1.25, .62)), ((-1.35, -.2, 3.75), (.85, .9, .6)), ((1.45, -.3, 3.72), (.85, .95, .62)), ((.5, -1.25, 3.7), (1.2, .7, .6)), ((-.7, -1.2, 3.8), (1.0, .7, .7)), ((.95, .65, 3.75), (.7, .55, .42)), ((-.95, .7, 3.72), (.75, .5, .42)), ((-2.05, -.7, 3.45), (.55, .6, .5)), ((2.1, -.6, 3.45), (.6, .6, .5))]
    for i, (p, s) in enumerate(rocks):
        m = rock(p, s, 200 + i, 22, .05); m.v[:, 2] = np.maximum(m.v[:, 2], [dome(x, y) - .09 for x, y, _ in m.v])                    # nothing of them hangs into the open shell
        k.add(m, lambda v, n: mix(mix(STONE, STONE2, smooth(-.2, .9, n[:, 2])), '#4f8f80', smooth(.7, 1, n[:, 2]) * .6), 'slate', 'crest1', smooth=False, fit=True)

    # The drowned palace ---------------------------------------------------------------------------------------------
    aged = lambda v, n: mix(mix(MARBLE2, MARBLE, smooth(-.6, .5, n[:, 2] + .4)), '#5f9a88', .65 * smooth(5.1, 4.1, v[:, 2] + .25 * np.sin(v[:, 0] * 7) * np.sin(v[:, 1] * 6)))
    stone = lambda m, c=None, **kw: k.add(m, c or aged, 'marble', 'crest1', smooth=kw.pop('smooth', 30), **kw)
    GOLD_ = '#d9a94e'
    def window(at, out, w, h):
        fr = frame(at, out, up); o = [(-w, -h), (w, -h), (w, h * .3), (w * .7, h * .75), (0, h), (-w * .7, h * .75), (-w, h * .3)]
        stone(slab([(x * 1.45, y * 1.18) for x, y in o], .085, .015).at(fr), MARBLE); k.add(slab(o, .098, 0).at(fr), AQUA, 'ember', 'crest1', glow=.80, smooth=False); k.add(box((0, 0, .10), (w * .10, h * .9, .012), 0, segments=1).at(fr), GOLD_, 'copper', 'crest1', smooth=False)
    def tower(at, R, H, sides=8, lean=(0, 0, 1), broken=0.0, floors=2, seed=0, wins=(0,)):
        q = np.random.default_rng(seed); at = V(at); fr = frame(at, lean, (0, 1, 0)); prof = [(R * 1.30, -.3), (R * 1.28, .10), (R * 1.08, .20), (R * 1.0, .26)]
        for f_ in range(floors): z = H * (f_ + 1) / floors; prof += [(R * (.98 - .06 * f_), z - .20), (R * (1.18 - .06 * f_), z - .10), (R * (1.18 - .06 * f_), z), (R * (.98 - .06 * f_), z + .05)]
        if broken: prof = prof[:-3] + [(R * .92, H * .97), (R * .70, H * .96), (R * .68, H * .6)]
        m = lathe(prof, sides, start=.5)
        if broken:
            n_ = len(prof); h = q.uniform(-1, .1, sides) * broken * H
            for row_ in (n_ - 3, n_ - 2): m.v[row_ * sides:(row_ + 1) * sides, 2] += h
        stone(m.at(fr))
        if not broken:                                                       # corner pillars
            for e in range(sides): a = 2 * math.pi * (e + .5) / sides; o = V(math.cos(a), math.sin(a), 0) * R; stone(tube([o * 1.0 + V(0, 0, .2), o * .95 + V(0, 0, H - .12)], R * .09, 5, 2, cap=False).at(fr), MARBLE)
        for f_ in range(floors):
            for w in wins:
                a = math.radians(w + (45 * f_ if len(wins) < 3 else 0)); o = V(math.sin(a), math.cos(a), 0); cc = o * R * (.985 - .06 * f_) * math.cos(math.pi / sides) + V(0, 0, H * (f_ + .50) / floors); window((fr @ np.append(cc, 1))[:3], fr[:3, :3] @ o, R * .20, H / floors * .25)
        return fr
    def cupola(fr, R, H, whole=1.0, seed=0):
        """Copper dome with ribs; whole < 1 leaves a hole through which the light shines."""
        n_ = 12; T = np.linspace(0, 1, 6); v = [(R * (1 + .10 * math.sin(math.pi * t)) * math.cos(t * math.pi / 2 * .97) ** .8 * math.cos(2 * math.pi * i / n_), R * (1 + .10 * math.sin(math.pi * t)) * math.cos(t * math.pi / 2 * .97) ** .8 * math.sin(2 * math.pi * i / n_), H * math.sin(t * math.pi / 2)) for t in T for i in range(n_)]
        gone = lambda i, j: whole < 1 and j > 0 and (i + .5) / n_ + .12 * (j % 2) > whole
        m = M(v, [(j * n_ + i, j * n_ + (i + 1) % n_, (j + 1) * n_ + (i + 1) % n_, (j + 1) * n_ + i) for j in range(5) for i in range(n_) if not gone(i, j)]); k.add(m.at(fr), lambda v, n: mix('#2b6a6e', '#8ad6b8', smooth(-.3, .9, n[:, 2])), 'copper', 'crest1', smooth=32)
        for i in range(0, n_, 2): k.add(tube([v[j * n_ + i] for j in range(6)], .040 * (R / .5) ** .5, 4, 7).at(fr), GOLD_, 'copper', 'crest1', smooth=True)
        k.add(lathe([(R * 1.10, -.07), (R * 1.18, .02), (R * 1.12, .09), (R * .98, .11)], 12).at(fr), GOLD_, 'copper', 'crest1', smooth=40)
        if whole < 1: k.add(ball((0, 0, H * .35), R * .42, 2).at(fr), AQUA, 'ember', 'crest1', glow=.9)
        else: k.add(lathe([(.05, H * .92), (.10, H * 1.05), (.05, H * 1.18), (.035, H * 1.3), (.003, H * 1.85)], 7).at(fr), GOLD_, 'copper', 'crest1', smooth=40)
    lift_ = lambda fr, z: fr @ np.array([[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, z], [0, 0, 0, 1]], float)
    f1 = tower((.15, -.55, 4.35), .62, 1.95, 8, (.03, .02, 1), floors=2, seed=1, wins=(0, 90, 180, 270)); cupola(lift_(f1, 1.98) @ np.array(Matrix.Rotation(math.radians(150), 4, 'Z')), .60, .68, .70, 3)
    f2 = tower((-1.15, -.75, 4.15), .40, 1.35, 6, (-.10, .02, 1), floors=2, seed=2, wins=(0, 180)); cupola(lift_(f2, 1.38), .39, .50, 1, 4)
    tower((1.35, -.85, 4.10), .44, 1.70, 7, (.12, -.04, 1), broken=.42, floors=2, seed=3, wins=(20, 200)); tower((-.25, -1.55, 4.0), .34, .95, 6, (-.05, -.12, 1), broken=.5, floors=1, seed=5, wins=(180,))
    stone(tube([(1.75, .05, 4.18), (2.35, .55, 3.98), (2.62, .80, 3.76)], [.27, .25, .22], 7, 4)); stone(lathe([(.31, 0), (.33, .12), (.27, .15)], 7, (1.95, .22, 4.12), (.7, .6, -.35)))
    terrace = [polar(a, 1.55, 0) * V(1, .85, 1) + V(.1, -.35, 4.04) for a in np.linspace(-62, 62, 7)]
    stone(tube([p - V(0, 0, .06) for p in terrace], .19, 6, 14, .7))
    for i, p in enumerate(terrace): h = .80 if i != 5 else .42; stone(lathe([(.15, 0), (.15, .08), (.10, .13), (.085, h - .14), (.14, h - .05), (.14, h)], 6, p))
    for i in range(4): a, b = terrace[i] + V(0, 0, .80), terrace[i + 1] + V(0, 0, .80); stone(tube([a, a * .75 + b * .25 + V(0, 0, .20), (a + b) / 2 + V(0, 0, .28), a * .25 + b * .75 + V(0, 0, .20), b], .088, 5, 9, 1.5), MARBLE)
    for i in range(5): t = i / 4; stone(box((0, 1.05 + t * .42, 4.06 - t * .20), (.54 + .07 * i, .13, .11), .02, segments=1), MARBLE)
    stone(box((.75, .95, 4.05), (.10, .28, .09), .02, ('z', 35), 1)); stone(lathe([(.12, 0), (.10, .5), (.14, .56)], 7, (-1.35, .55, 3.95), (.5, .8, .35)))
    pool = [polar(a, r.uniform(.92, 1.08)) * V(.80, .50, 1) + V(.05, .52, 4.18) for a in range(0, 360, 30)]; k.add(M(pool, [tuple(range(12))[::-1]]), '#4fe8e0', 'ember', 'crest1', glow=.55); k.add(tube(pool + [pool[0]], .10, 5, 25), STONE2, 'slate', 'crest1', smooth=False)

    # What grows there: round, thick and painted ------------------------------------------------------------------------
    def coral(p, d, L, w, depth, cs, bone, seed, top):
        q = np.random.default_rng(seed); e = p + d * L; t0, t1 = 1 - (depth + 1) / (top + 1), 1 - depth / (top + 1); m = tube([p - d * w * .3, (p + e) / 2 + q.normal(0, L * .06, 3), e], [w, w * .86, w * .80], 5, 3) if depth else tube([p - d * w * .3, p + d * L * .6, e, e + d * w * .55], [w, w * .84, w * .80, w * .30], 5, 4)
        s_ = t0 + (t1 - t0) * m.t; k.add(m, ramp(s_, (0, lighter(cs[0], .8)), (.55, cs[0]), (1, cs[1])), 'coral2', bone, smooth=True, glow=.14 * s_ ** 2)
        if depth:
            for s in (-1, 1) if depth < top or top < 3 else (-1, 0, 1): ax = unit(np.cross(d, q.normal(size=3))); coral(e - d * w * .35, unit(rot(ax, s * q.uniform(20, 36)) @ d + V(0, 0, .22)), L * q.uniform(.62, .84), w * .74, depth - 1, cs, bone, seed * 3 + s + 2, top)
    for i, (x, y, L, dep, col) in enumerate(((-2.25, .35, .46, 2, PINK_), (2.35, -.15, .44, 2, VIOL), (-1.75, -1.45, .56, 2, GOLDC), (1.75, -1.5, .54, 2, PINK_), (-.45, 1.45, .26, 2, GOLDC), (1.25, 1.35, .32, 2, TEAL), (-1.55, 1.25, .34, 2, VIOL), (.6, -1.85, .40, 2, TEAL))):
        p, nn = on(x, y, .08); coral(p, unit(nn + V(0, 0, 1.2) + V(x, y, 0) * .12), L, L * .21, dep, col, 'crest1', 300 + i * 5, dep)
    for i, (x, y, R, h, col) in enumerate(((2.05, .85, .60, .46, VIOL), (-2.35, -.75, .58, .54, TEAL), (-1.95, 1.0, .42, .36, GOLDC), (.95, -1.95, .56, .58, GOLDC), (2.55, -.9, .44, .42, PINK_))):   # tables with thick rims
        p, nn = on(x, y); u = unit(nn + V(0, 0, 1.6)); m = lathe([(.20, -.1), (.13, h * .45), (R * .45, h * .78), (R * .95, h * .90), (R * 1.06, h), (R * 1.03, h + .10), (R * .88, h + .13), (R * .40, h + .08), (.02, h + .05)], 11, p, u, .07, i)
        k.add(m, ramp(m.t, (0, lighter(col[0], .7)), (.36, col[0]), (.5, col[1]), (.75, col[1]), (1, lighter(col[1], .80))), 'coral2', 'crest1', smooth=45, glow=.08 * smooth(.5, .7, m.t))
    for i, (x, y, s, col) in enumerate(((-.05, 1.75, .32, '#dc9340'), (1.75, .35, .32, '#3f978c'), (-2.6, .0, .30, '#cf6480'), (-1.0, -1.95, .42, '#7d5ab0'), (.65, 1.1, .22, '#cf6480'), (2.35, .3, .24, '#dfb558'))): p, nn = on(x, y); k.add(orb(p + nn * s * .25, (s, s, s * .80), 9, 7), lambda v, n, col=col: mix(lighter(col, .75), lighter(col, 1.2), smooth(-.2, .9, n[:, 2])), 'brain', 'crest1', smooth=True)
    for i, (x, y) in enumerate(((-.95, 1.35), (1.95, -1.05), (-2.1, .75), (0.1, -2.05))):          # tube sponges
        p, nn = on(x, y); col = (TEAL, GOLDC, PINK_, VIOL)[i]
        for j in range(3):
            h = r.uniform(.34, .66); w = r.uniform(.09, .13); u = unit(nn * .6 + up + r.normal(0, .22, 3)); m = lathe([(w * .8, -.05), (w * .92, h * .5), (w * 1.18, h * .95), (w * 1.12, h + .04), (w * .78, h + .02), (w * .5, h * .55)], 8, p + r.normal(0, .12, 3) * V(1, 1, 0), u, .05, j); k.add(m, ramp(m.t, (0, lighter(col[0], .8)), (.5, col[0]), (.62, col[1]), (.8, col[1]), (1, lighter(col[0], .5))), 'coral2', 'crest1', smooth=True, glow=np.where(m.t > .9, .45, .03))
    for i, (x, y) in enumerate(((.45, 1.62), (-2.45, .55), (-1.5, -1.8))):             # anemones
        p, nn = on(x, y); u = unit(nn + V(0, 0, .8)); s = r.uniform(1.0, 1.3); k.add(lathe([(.17 * s, -.05), (.13 * s, .10), (.17 * s, .18), (.05, .20)], 9, p, u), '#a8486e', 'coral2', 'crest1', smooth=True)
        for j in range(10):
            o = rot(u, j * 137.5) @ unit(np.cross(u, (1, .2, .1))); q0 = p + o * .09 * s + u * .15; e = p + (o * .26 * (.4 + (j % 3) * .35) + u * .42) * s; m = tube([q0, (q0 + e) / 2 + u * .05, e], [.032 * s, .028 * s, .038 * s], 5, 4); k.add(m, ramp(m.t, (0, '#b84a72'), (.6, '#f5a89a'), (1, '#d6ffe8')), 'coral2', 'crest1', smooth=True, glow=.5 * smooth(.7, 1, m.t))
    for i in range(6):                                                         # sea fans: ribbed leaves with a round border
        x, y, a = ((-1.9, -.2, 80), (1.35, .95, 30), (2.2, -1.2, 120), (-1.2, -1.5, 160), (.25, -1.9, 185), (-.75, 1.7, 5))[i]; p, nn = on(x, y); col = (VIOL, PINK_, GOLDC, PINK_, VIOL, TEAL)[i]; S = r.uniform(.55, .78); fr = frame(p - up * .05, polar(a), up); v, t, f = [], [], []; cs_ = 16
        for jj, q in enumerate((.10, .5, .92, 1.0)):
            for ii in range(cs_ + 1): b = math.radians(-62 + 124 * ii / cs_); R_ = S * q * (1 + .05 * math.cos(ii * math.pi)) * (1 - .18 * abs(b)); v.append((math.sin(b) * R_, math.cos(b) * R_, .035 * math.cos(ii * math.pi) * q + .06 * q * q)); t.append(q)
        f = [(jj * (cs_ + 1) + ii, jj * (cs_ + 1) + ii + 1, (jj + 1) * (cs_ + 1) + ii + 1, (jj + 1) * (cs_ + 1) + ii) for jj in range(3) for ii in range(cs_)]; k.add(M(v, f).at(fr), ramp(np.array(t), (0, lighter(col[0], .8)), (.6, col[0]), (.9, mix_hex(col[0], col[1], .6)), (1, col[1])), 'coral2', 'crest1', smooth=False)
    for i in range(6):                                                         # kelp that hangs over the rim
        b = k.bones['fin%d' % (i + 1)]['at']; o = unit(b * V(1, 1, 0)); sd = np.cross(o, up)
        for j in range(5):
            q = b * V(1.06, 1.06, 1) + sd * (j - 2) * .28 + o * .12 + V(0, 0, -.02); L = r.uniform(.9, 1.7); m = plume(q, V(0, 0, -1) + o * .10 + sd * r.uniform(-.12, .12), o, L, r.uniform(.24, .34), (.30, .62, .90, 1, .92, .60,   .04), .10, r.uniform(-.06, .10), 6, 2, 0, ridge=.10); m.v += np.outer(np.sin(m.t * 9 + j) * .05, o)
            k.add(m, ramp(m.t, (0, '#2c6250'), (.5, '#4f9a5e'), (1, '#b9cf6a')), 'leaf2', 'fin%d' % (i + 1), smooth=60)
    for i, (x, y, w) in enumerate(((-1.5, .35, .34), (1.55, .5, .30), (2.0, -1.55, .34))): moss(k, (x, y, 9), (0, 0, -1), w, ('#1f6b60', '#3f9a7c', '#b4dc9a'), 'crest1', 24, .7, i, .24, thick=.06, jump=.4)
    def barnacles(spots, bone, seed=0, size=.12):
        q = np.random.default_rng(seed)
        for p, n_ in spots: s = size * q.uniform(.7, 1.5); m = lathe([(1.05 * s, -.1 * s), (.86 * s, .45 * s), (.60 * s, .95 * s), (.42 * s, .95 * s), (.30 * s, .35 * s)], 7, p, unit(V(n_) + q.normal(0, .12, 3)), .08, int(q.integers(9999))); k.add(m, ramp(m.t, (0, '#c9a08e'), (.6, '#f4e0c2'), (.75, '#f4e0c2'), (1, '#6a4656')), 'shell2', bone, smooth=False)
    barnacles([on(math.sin(a) * 2.5 * q, math.cos(a) * 1.95 * q, .05) for a, q in zip(r.uniform(0, 6.28, 12), r.uniform(.90, 1.10, 12))], 'crest1', 5, .13)
    for i, (x, y) in enumerate(((2.35, 1.0), (-1.0, 1.95))):       # starfish
        p, nn = on(x, y, .06); fr = frame(p, nn); m = join([tube([(0, 0, .02), rot('z', 72 * j + i * 20) @ V(0, .17, .02), rot('z', 72 * j + i * 20) @ V(.02, .36, -.02)], [.10, .085, .035], 6, 5, .7) for j in range(5)]); k.add(m.at(fr), lambda v, n, p=p, c=('#e87a44', '#f2bd55', '#d9566e')[i]: mix(lighter(c, 1.15), lighter(c, .8), smooth(.1, .35, np.linalg.norm(v - p, axis=1))), 'brain', 'crest1', smooth=True)
    p = V(-3.12, -.75, 2.80); rust = lambda v, n: mix('#54333a', '#a8684a', smooth(-.4, .8, n[:, 2] + .4 * np.sin(v[:, 2] * 9)))      # an anchor that caught on the shell long ago
    for i in range(7): k.add(ring(p + V(-.03 * i, 0, -.17 * i), (1, 0, 0) if i % 2 else (0, 1, 0), .090, .034, 7, 4, 1.35, up), rust, 'copper', 'fin2' if i > 1 else 'crest1', smooth=True)
    q = p + V(-.2, 0, -1.22); k.add(tube([q, q - V(0, 0, 1.05)], .075, 6, 2), rust, 'copper', 'fin2'); k.add(tube([q - V(0, .30, .10), q - V(0, -.30, .10)], .055, 6, 2), rust, 'copper', 'fin2')
    k.add(tube([q + V(0, -.54, -.60), q + V(0, -.38, -.95), q - V(0, 0, 1.12), q + V(0, .38, -.95), q + V(0, .54, -.60)], [.02, .08, .10, .08, .02], 7, 11), rust, 'copper', 'fin2', smooth=50)

    # Face: a scowling brow, eyes under heavy lids, a mouth behind two doors ------------------------------------------------
    h = Clay(.03); h.ball((0, 1.55, 2.28), (1.20, .60, .46), .1); h.ball((-.60, 1.92, 2.12), (.46, .42, .36), .12); h.ball((0, 2.05, 2.32), (.42, .38, .30), .12)
    h.limb([(0, 2.36, 2.44), (-.38, 2.26, 2.56), (-.80, 2.02, 2.66), (-1.15, 1.70, 2.62)], [.12, .17, .17, .10], .07, 'brow'); h.limb([(0, 2.25, 2.40), (0, 2.62, 2.50), (0, 2.98, 2.72)], [.20, .13, .02], .08, 'brow')
    h.ball((0, 2.40, 1.95), (.58, .36, .24), .06, cut=True); h.limb([(-.28, 2.30, 1.70), (-.68, 2.12, 1.80), (-1.05, 1.75, 2.0)], [.10, .13, .10], .07); head = whole(h.mesh(1900))
    k.add(head, lambda v, n: mix(mix(mix(WINE, RED, smooth(1.7, 2.4, v[:, 2])), ORANGE, smooth(.06, -.03, h.near('brow', v))), '#3c1730', smooth(.18, .05, np.linalg.norm((v - V(0, 2.22, 1.95)) * V(.45, .9, 1), axis=1) - .10)), 'shell2', 'head', smooth=True, over=(SHELL_, lambda v, n: np.minimum(v[:, 1] - 2.80, 1), .10))
    for sx in (-1, 1):
        for j in range(4): x = sx * (.14 + .19 * j); k.add(tube([(x, 2.26 - .05 * j, 2.12), (x * 1.04, 2.40 - .06 * j, 1.92), (x * .94, 2.38 - .06 * j, 1.60 + .06 * j)], [.10, .085, .008], 6, 6), along((x, 2.2, 2.12), (x, 2.3, 1.62), (0, '#c98a70'), (.5, TIP)), 'horn2', 'jaw' if j < 2 else 'head', smooth=50)
        d = V(sx * .34, 2.36, 1.72); armour(d, (sx * .35, 1, -.10), (sx * .1, 0, -1), (.27, .34), .16, 'jaw', 60 + sx, RED, ORANGE); armour(V(sx * .74, 2.12, 1.78), (sx * .8, 1, -.1), (0, 0, -1), (.24, .32), .16, 'head', 63 + sx, WINE, RED)
        for j in range(4): q = V(sx * (.16 + .12 * j), 2.42 - .03 * j, 1.47); k.add(cone(q + V(0, 0, .06), q + V(sx * -.02, .02, -.17), .045, sides=5, rings=3), TIP, 'horn2', 'jaw', smooth=50)
        for j, (L, a) in enumerate(((1.7, 26), (1.2, 54))):
            q = V(sx * .34, 2.32, 2.50); d = V(sx * math.sin(math.radians(a)), math.cos(math.radians(a)), .55); m = tube([q, q + d * L * .4, q + d * L * .75 + V(0, 0, .05), q + d * L - V(0, 0, .22)], [.075, .050, .030, .005], 5, 9); k.add(m, ramp(m.t, (0, RED), (.5, '#ee9c6c'), (1, TIP)), 'horn2', 'head', smooth=True)
        a1, a2 = (k.bones['ant_%s_%d' % ('l' if sx < 0 else 'r', i)]['at'] for i in (1, 2)); e = k.bones['eye_l']['at'] * V(-sx, 1, 1); nm = ['ant_%s_%d' % ('l' if sx < 0 else 'r', i) for i in (1, 2)]
        m = tube([a1 - V(0, .15, .12), a1, a2, e - V(0, .02, .02)], [.23, .20, .155, .17], 9, 9); k.add(m, ramp(m.t, (0, WINE), (.6, RED), (1, ORANGE)), 'shell2', nm, smooth=True)
        E = e + V(0, .02, .08); lid = part_of(ball((0, 0, 0), .285, 3), lambda p, n: p[2] > .085); lid.v = lid.v * V(1, 1, 1.05); R_ = rot('z', sx * -10) @ rot('x', -3) @ rot('y', sx * 20); k.add(turned(lid, R_, E), lambda v, n: mix(WINE, RED, smooth(.2, .9, n[:, 2])), 'shell2', nm[1], smooth=True)
        brow = [E + R_ @ (V(math.cos(a), math.sin(a), 0) * .285 + V(0, 0, .085)) for a in np.linspace(0, 2 * math.pi, 15)]; k.add(tube(brow, .038, 5, 17, cap=False), ORANGE, 'shell2', nm[1], smooth=True)
    E = k.bones['eye_l']['at'] + V(0, .02, .08); o = unit(V(-.16, 1, -.02)); k.add(orb(E, .255, 12, 9), lambda v, n: mix('#ffb23c', '#ffe27a', smooth(.4, -.6, n[:, 2])), 'eye', 'eye_l', glow=.45, mirror=True)
    k.add(lens(E + o * .235, o, up, .34, .13, .045, detail=2), '#25101c', 'eye', 'eye_l', mirror=True); k.add(ball(E + o * .262 + V(-.07, 0, .06), (.035, .014, .035), 1), '#fffbe8', 'eye', 'eye_l', glow=.6, mirror=True)

    # Legs: swelling segments of one clay each, plates on top, points of horn -------------------------------------------------
    def tone(v, a, b, stops, belly=.45):
        s = np.clip((v - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1); return ramp(s, *stops)
    def segment(pts, rad, bone, a, b, stops, tris, extra=(), mirror=True, side=1, flat=None):
        q = Clay(.034); q.limb(pts, rad, .08, flat=flat)
        for e in extra: q.limb(*e)
        m = whole(left_half(q.mesh(tris * 2))); m = m if side > 0 else m.mirror(); f_ = V(side, 1, 1)
        k.add(m, lambda v, n: mix(tone(v * f_, a, b, stops), '#e0a078', .55 * smooth(-.35, -.95, n[:, 2])), 'shell2', bone, smooth=True, mirror=mirror)
    for i, p in enumerate(legs):
        n_ = 'leg%d_l_' % (i + 1); a, b, c0, d = p; w = (1.0, 1.08, .95)[i]; o = unit(b - a)
        segment([a, a * .55 + b * .45 + up * .12, b + V(.05, 0, -.02)], [.36 * w, .44 * w, .31 * w], n_ + 'a', a, b, ((0, DEEP), (.5, WINE), (1, RED)), 280, [([a * .7 + b * .3 + up * .40, b + up * .16 + V(.08, 0, 0)], [.12, .15], .10)])
        nn = unit(np.cross(np.cross(o, up), o)); wrap([a, a * .55 + b * .45 + up * .12, b + V(.05, 0, -.02)], [.36 * w, .44 * w, .31 * w], .22, .98, nn, 88, .09, n_ + 'a', RED, ORANGE, True)
        k.add(ball(b, (.34 * w, .33 * w, .33 * w), 2), lambda v, n: mix('#c9785a', '#f3cda0', smooth(-.1, .9, n[:, 2])), 'shell2', n_ + 'b', smooth=True, mirror=True)
        g = unit(c0 - b); L = np.linalg.norm(c0 - b); q2 = unit(np.cross(np.cross(g, V(-1, 0, .2)), g))
        segment([b + g * .05, b + g * .8 + V(-.12, 0, .05), b + g * 1.75 + V(-.06, 0, 0), c0 - g * .05], [.28 * w, .37 * w, .27 * w, .17 * w], n_ + 'b', b, c0, ((0, RED), (.35, WINE), (.70, '#a65a50'), (1, SHELL_)), 300, [([b + g * .3 + q2 * .30 * w, b + g * L * .75 + q2 * .20 * w], [.13, .06], .10)])
        for t0, t1, sp in ((.32, .66, 74), (.07, .42, 86)): wrap([b + g * .05, b + g * .8 + V(-.12, 0, .05), b + g * 1.75 + V(-.06, 0, 0), c0 - g * .05], [.28 * w, .37 * w, .27 * w, .17 * w], t0, t1, q2, sp, .09, n_ + 'b', WINE if t0 > .2 else RED, RED if t0 > .2 else ORANGE, True, tip=.12, rise=.0 if t0 > .2 else .04)
        k.add(tube([c0 + V(.02, 0, .34), c0 + V(-.05, 0, .10), d - V(0, 0, .03)], [.19 * w, .15 * w, .015], 7, 6), lambda v, n: mix(TIP, '#b87a58', smooth(.30, .02, v[:, 2])), 'horn2', n_ + 'c', smooth=50, mirror=True)
        for y in (-.20, .20): k.add(tube([c0 + V(.05, y * .4, .12), c0 + V(.16, y * 1.2, -.05), c0 + V(.22, y * 1.7, -.29)], [.10, .075, .008], 6, 5), lambda v, n: mix(TIP, '#b87a58', smooth(.25, .0, v[:, 2])), 'horn2', n_ + 'c', smooth=50, mirror=True)
    barnacles([(V(-2.8 - .2 * j, 1.05 + .1 * j, 3.22), (-.3, .2, 1)) for j in range(3)], 'leg1_l_a', 3, .10)

    # Claws: a crusher on its right, a long cutter on its left; both are modelled on the left and turned over --------------------
    for side, s in ((1, 'l'), (-1, 'r')):
        A, B_, C = (k.bones['arm_l_%s' % q]['at'] for q in 'abc'); great = side < 0; g = 1.25 if great else 1.0; nn = ['arm_%s_%s' % (s, q) for q in 'abc']; F = V(side, 1, 1); put = lambda m: m if side > 0 else m.mirror()
        segment([A + V(.3, -.2, 0), (A + B_) / 2 + V(0, 0, .1), B_], [.44 * g, .52 * g, .40 * g], nn[0], A, B_, ((0, DEEP), (.6, WINE), (1, RED)), 380, mirror=False, side=side)
        segment([B_, (B_ + C) / 2 + V(-.14, 0, .05), C], [.42 * g, .56 * g, .40 * g], nn[1], B_, C, ((0, RED), (.6, WINE), (1, RED)), 380, mirror=False, side=side)
        wrap([A + V(.3, -.2, 0), (A + B_) / 2 + V(0, 0, .1), B_], [.44 * g, .52 * g, .40 * g], .30, .98, V(-.15, .15, 1), 88, .11, nn[0], side=side, rise=.03)
        [wrap([B_, (B_ + C) / 2 + V(-.14, 0, .05), C], [.42 * g, .56 * g, .40 * g], t0, t1, V(-.45, 0, 1), sp, .11, nn[1], c0_, c1_, side=side, tip=.14, rise=.02 if t0 > .3 else .09) for t0, t1, sp, c0_, c1_ in ((.40, .98, 84, WINE, RED), (.10, .62, 92, RED, ORANGE))]
        for j in range(3): q = (B_ * (1 - j * .35) + C * j * .35 + V(-.42 * g, 0, .06)); k.add(put(tube([q, q + V(-.24, .06, .10), q + V(-.44, .14, .34)], [.17, .12, .008], 7, 5)), along(q * F, (q + V(-.44, .14, .34)) * F, (0, ORANGE), (.5, SHELL_), (1, TIP)), 'horn2', nn[1], smooth=50)
        k.add(put(ball(C, .40 * g, 2)), lambda v, n: mix('#c9785a', '#f3cda0', smooth(-.1, .9, n[:, 2])), 'shell2', nn[2], smooth=True)
        way = unit(V(.42, 1, -.16)); sd = unit(np.cross(way, up)); u = np.cross(sd, way); at = lambda x, y, z: C + sd * x + way * y + u * z; W = .90 if great else .52; L = 2.55 if great else 2.95
        low = [(0, .30 * L, -.55 * W), (0, .62 * L, -.84 * W), (0, .88 * L, -.62 * W), (0, 1.07 * L, -.12 * W)]; top = [(0, .24 * L, .50 * W), (0, .52 * L, .92 * W), (0, .84 * L, .72 * W), (0, 1.09 * L, .08 * W)]
        rl, rt = ([.50, .42, .27, .04], [.44, .40, .27, .04]) if great else ([.56, .42, .26, .04], [.52, .42, .26, .04])
        q = Clay(.034); q.ball(at(0, .25 * L, -.10 * W), (.72 * W, .29 * L, .92 * W), .1, np.stack([sd, way, u], 1)); q.ball(at(-.30 * W, .22 * L, .35 * W), .52 * W, .12); q.ball(at(0, .12 * L, -.1 * W), .62 * W, .12); q.limb([at(*p) for p in low], [x * W for x in rl], .10, flat=(sd, .82))
        q.limb([at(-.62 * W, .16 * L, .30 * W), at(-.72 * W, .30 * L, .05 * W), at(-.50 * W, .46 * L, -.25 * W)], .13 * W, .08)
        palm = whole(left_half(q.mesh(2300 if great else 1900))); f = put(palm)
        far = lambda v: np.clip(((v * F - C) @ way) / L, 0, 1.1)
        k.add(f, lambda v, n: mix(ramp(far(v), (.05, WINE), (.35, RED), (.62, ORANGE), (.85, SHELL_), (1.05, TIP)), '#ecb48a', .6 * smooth(-.2, -.95, n[:, 2])), 'shell2', nn[2], smooth=True)
        q = Clay(.030); q.limb([at(*p) for p in top], [x * W for x in rt], .06, flat=(sd, .78)); q.ball(at(0, .27 * L, .55 * W), .50 * W, .1); q.limb([at(0, .34 * L, .98 * W), at(0, .60 * L, 1.22 * W), at(0, .84 * L, .92 * W)], [.12 * W, .16 * W, .06 * W], .08)
        k.add(put(whole(left_half(q.mesh(1050)))), lambda v, n: ramp(far(v), (.15, WINE), (.40, RED), (.64, ORANGE), (.86, SHELL_), (1.05, TIP)), 'shell2', 'pinch_' + s, smooth=True)
        for pts, rad, bone, flip in ((low, rl, nn[2], 1), (top, rt, 'pinch_' + s, -1)):          # teeth: blunt in the crusher, sharp in the cutter
            cv = curve([V(p) for p in pts], 40); cnt = 5 if great else 9
            for j in range(cnt):
                t = .34 + .52 * j / (cnt - 1); p = cv[int(t * 39)]; ww = np.interp(t, np.linspace(0, 1, 4), rad) * W; p = p + V(0, 0, flip * ww * .86); hh = (.24 if great else .17) * (1.1 - .5 * t); w_ = .15 * (1.2 - .5 * t) if great else .062
                if great: m = lathe([(w_ * 1.05, -.06), (w_, hh * .4), (w_ * .72, hh * .85), (.02, hh)], 7, at(*p), u * flip, .06, j)
                else: m = cone(at(*p), at(p[0], p[1] - .04, p[2] + flip * hh), w_, sides=5, rings=3)
                k.add(put(m), TIP, 'horn2', bone, smooth=50)
        wrap([at(0, .0, -.05 * W), at(-.05 * W, .20 * L, .0), at(0, .44 * L, .05 * W)], [.62 * W, .90 * W, .72 * W], .12, .92, u - sd * .55, 62, .10, nn[2], side=side, rise=.10)
        for x, y, z in ((-.92, .16, .30), (-.98, .30, .02), (-.84, .42, -.30)): q = at(x * W * .80, y * L, z * W); k.add(put(tube([q, q - sd * .16 * g + u * .03, q - sd * .30 * g + u * .14], [.15 * g, .10 * g, .008], 7, 5)), along(q * F, (q - sd * .3 * g + u * .14) * F, (0, ORANGE), (.5, SHELL_), (1, TIP)), 'horn2', nn[2], smooth=50)
        barnacles([(at(x * W * .72, y * L, z * W) * F, (sd * x + u * z * .4) * F) for x, y, z in ((1, .20, .15), (1, .30, -.2), (.95, .36, .1), (.95, .24, -.5))], nn[2], 6 + int(great), .13)
        if great: coral(at(-.2, L * .20, W * 1.0) * F, unit(V(.3, -.2, 1)), .26, .065, 2, PINK_, nn[2], 71, 2); k.add(ball(at(.40, L * .20, W * .78) * F, (.24, .24, .19), 2), '#dc9340', 'brain', nn[2], smooth=True)
    k.bone('mouth', (0, 2.45, 2.1), 'head'); k.bone('top', (.15, -.55, 7.2), 'crest1')


def split(m, test):
    """Two meshes with the same points: faces for which test() is false, and those for which it is true."""
    return M(m.v, [q for q in m.f if not test(q)]), M(m.v, [q for q in m.f if test(q)])


def part_of(m, test):
    """The faces whose middle passes the test, points in the plane z = .055 for a clean border."""
    n = m.v; m = M(m.v, [q for q in m.f if test(np.mean([m.v[i] for i in q], 0), None)]); used = sorted({i for q in m.f for i in q}); new = {o: i for i, o in enumerate(used)}; v = m.v[used]; v[:, 2] = np.maximum(v[:, 2], .085)
    return M(v, [[new[i] for i in q] for q in m.f])


def mix_hex(a, b, t):
    c = mix(a, b, t); return tuple(np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055))
