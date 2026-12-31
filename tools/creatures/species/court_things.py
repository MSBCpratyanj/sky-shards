"""Things that belong to the fights of the Mycel Matron, Tidecrown and Facet: each is a mesh of its own in one file, with one texture."""
from colossus import *
from mycel_matron import CAP

FLESH = '#f3dfc2'


def build(k):
    k.texture = 1024; k.bone('root', (0, 0, 0)); k.bone('body', (0, 0, .5), 'root')
    KINDS['glass'] = dict(cell=.6, crease=0, jitter=.10, tilt=.02, noise=2.5, grain=.40, edge=.95, width=.014, rough=.12, ao=.2); KINDS['dark'] = dict(cell=.5, crease=0, jitter=.10, tilt=.02, noise=5, grain=.3, edge=.9, width=.014, rough=.28, metal=.55)

    k.layer = 'sporeling'                                                               # walks to the Matron and gives her its strength
    k.add(blend([ball((0, 0, .36), (.23, .21, .27), 4), ball((0, .02, .20), (.26, .24, .16), 4)], .025, 4, 700), lambda v, n: mix('#b98f86', FLESH, smooth(.1, .5, v[:, 2])), 'flesh', 'body')
    top, c = [], [(1.0, .52, '#f7dcb8'), (1.05, .58, '#f7cfa6'), (1.0, .68, '#ea9f78'), (.90, .80, '#d97f80'), (.78, .89, '#b0608e'), (.60, .98, '#7a4a8a'), (.42, 1.05, '#4b4078'), (.20, 1.09, '#35607a'), (.02, 1.10, '#2c5c66')]
    n = 18; v, col = [], []
    for R, z, h in [(.35, .56, '#ffb45a'), (.80, .53, '#ffc27a')] + c:
        for i in range(n): a = 2 * math.pi * i / n; q = .46 * R * (1 + .05 * math.sin(a * 5) * smooth(.5, 1, R)); v.append((q * math.cos(a), q * math.sin(a), z + .025 * math.sin(a * 5 + 1) * smooth(.5, 1, R))); col.append(rgb(h))
    k.add(kit_bm(M(v, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(10) for i in range(n)])).turn('x', 6), np.array(col), 'leaf', 'body', smooth=True, glow=np.repeat([.8, .5] + [0] * 9, n))
    for sx in (-1, 1):
        k.add(almond((sx * .095, .215, .40), (sx * .25, 1, .05), (sx * .5, 0, 1), .15, .085, .03), '#ffd36a', 'glow', 'body', glow=1.0); k.add(almond((sx * .095, .222, .395), (sx * .25, 1, .05), (0, 0, 1), .07, .026, .034), '#3a1c30', 'eye', 'body')
        k.add(tube([(sx * .11, 0, .16), (sx * .18, .03, .06), (sx * .19, .12, .015)], [.10, .085, .06], 7, 6), '#7d5a5c', 'bark', 'body'); k.add(tube([(sx * .20, .02, .36), (sx * .33, .08, .30), (sx * .38, .18, .36)], [.045, .035, .01], 6, 6), FLESH, 'bark', 'body')
        for j in range(3): k.add(cone((sx * .19 + (j - 1) * .05, .12, .03), (sx * .20 + (j - 1) * .09, .22, .0), .022, sides=4), '#e8cdb4', 'claw', 'body')
    k.add(tube([(-.05, .245, .28), (0, .255, .265), (.05, .245, .28)], [.004, .014, .004], 5, 5), '#6d2f40', 'skin', 'body')
    for i in range(5): a = i * 2.4; k.add(ball((.27 * math.cos(a), .27 * math.sin(a), .86 - .05 * (i % 2)), (.035, .035, .022), 1), '#9affd8', 'glow', 'body', glow=.9)

    k.layer = 'cap'                                                                     # one that throws up whoever jumps on it; radius 1.5, 1.15 high
    k.add(tube([(0, 0, -.2), (0, .02, .25), (.03, 0, .7)], [.62, .40, .46], 12, 7), lambda v, n: mix('#a87a74', FLESH, smooth(0, .6, v[:, 2])), 'flesh', 'root', smooth=True)
    n = 45; prof = [(.30, .80, '#ffb45a'), (.85, .72, '#ffb870'), (1.30, .62, '#ffe0b0'), (1.48, .60, '#f7dcb8'), (1.52, .68, '#f7cfa6'), (1.46, .78, '#f4bb90'), (1.36, .87, '#ea9f78'), (1.26, .93, '#d97f80'), (1.16, .97, '#b0608e'), (1.02, 1.01, '#7a4a8a'), (.90, 1.03, '#4b4078'), (.78, 1.03, '#35607a'), (.66, 1.00, '#3c9490'), (.50, .96, '#8fffe0'), (.30, .92, '#c8fff0'), (.02, .90, '#eafff8')]; v, col, g = [], [], []
    for R, z, h in prof:
        for i in range(n): a = 2 * math.pi * i / n; w = smooth(.6, 1.4, R); v.append((R * math.cos(a) * (1 + w * (.045 * math.sin(a * 5 + .4) + .035 * math.sin(a * 9 + 1))), R * math.sin(a) * (1 + w * (.045 * math.sin(a * 5 + .4) + .035 * math.sin(a * 9 + 1))), z + w * (.05 * math.sin(a * 5 + 1) + .035 * math.sin(a * 9 + 2)))); col.append(rgb(h)); g.append(.75 if R < .6 and z > .85 else .55 if z < .75 and R < 1.2 else 0)
    k.add(kit_bm(M(v, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(prof) - 1) for i in range(n)])), np.array(col), 'leaf', 'root', smooth=True, glow=np.array(g))
    ms = [M([polar(a, R, z - d) for R, z in ((.38, .79), (.85, .71), (1.36, .61)) for d in (0, .16 * (1.45 - R))], [(0, 2, 3, 1), (2, 4, 5, 3)]) for a in range(0, 360, 12)]; k.add(join(ms), '#ffc27a', 'glow', 'root', smooth=True, glow=.6)
    for i in range(7): d = polar(i * 51 + 8, 1); k.add(tube([d * .45 + V(0, 0, .12), d * .85 + V(0, 0, .05), d * 1.25 - V(0, 0, .12)], [.14, .10, .02], 5, 6), '#8d6468', 'bark', 'root')

    k.layer = 'root'                                                                    # bursts out of the ground; 3.4 high
    r = np.random.default_rng(6)
    for i in range(5):
        a = 72 * i + r.uniform(-14, 14); H = (3.5, 2.5, 3.0, 2.1, 2.7)[i]; o, s = polar(a), polar(a + 80); pts = [o * .55 - V(0, 0, .5), o * .62 + V(0, 0, H * .25), o * .38 + s * .25 + V(0, 0, H * .55), o * .10 + s * .30 + V(0, 0, H * .82), o * -.12 + s * .10 + V(0, 0, H)]
        m = roots(pts, [.30, .25, .19, .11, .01], 3, .8, 5, 13, i, .12); k.add(m, mix(mix('#3a2636', '#8d6466', smooth(0, .7, m.t)), '#ffe2b8', smooth(.72, 1, m.t)), 'bark', 'root', smooth=60)
        for j in range(4): q = curve(pts, 20)[5 + j * 3]; d = unit(o * r.uniform(.4, 1) + s * r.uniform(-1, 1) + V(0, 0, .5)); k.add(cone(q, q + d * r.uniform(.25, .5), .06, sides=5), along(q, q + d * .4, (0, '#6b4a52'), (1, '#ffe2b8')), 'claw', 'root')
    for i in range(8): p = polar(i * 45, .75 + .2 * (i % 2)); k.add(rock(p, r.uniform(.14, .26), i, 12), '#5a4a54', 'stone', 'root')
    for i in range(6): p = polar(i * 60 + 20, .5, .3 + .25 * (i % 3)); k.add(ball(p, .06, 1), '#ffae4a', 'glow', 'root', glow=1.0)

    ICE, NAVY = rgb('#d6ecff'), rgb('#1a1a48')
    def bar(a, b, r_, seed, c0, c1, glow=.12, sides=3, turn=0):
        a, b = V(a), V(b); q = np.random.default_rng(seed); L = np.linalg.norm(b - a); fr = frame(a, b - a, (0, 1, .02)); v = []; e = min(L * .3, r_ * 1.9)
        for z, R in ((0, .12), (e, 1.0), (L - e, .86), (L, .04)):
            sl = q.uniform(-.4, .4, 2)
            for i in range(sides):
                for d in (-.12, .12): w = math.radians(turn) + 2 * math.pi * i / sides + d; v.append((math.cos(w) * r_ * R, math.sin(w) * r_ * R, z + (sl[0] * math.cos(w) + sl[1] * math.sin(w)) * r_ * (.5 if 0 < z < L else 0)))
        m = hull(v, r_ * .03); t = np.clip(m.v[:, 2] / L, 0, 1); k.add(m.at(fr), mix(c0, c1, smooth(0, .8, t)), 'glass', 'root', smooth=False, glow=glow + .25 * t)

    k.layer = 'mirror'                                                                  # a pane that stands in the court of Facet; 3.4 high, 2 wide, looks along +Y
    o = [(-.62, .30), (.62, .30), (.95, 1.35), (.72, 2.75), (0, 3.40), (-.72, 2.75), (-.95, 1.35)]; F = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], float)
    k.add(slab([(x * 1.0, z) for x, z in o], .10, .02).at(F).move(0, -.05, 0), lambda v, n: mix('#7fb4ff', '#e8fbff', smooth(.3, 3.2, v[:, 2] + v[:, 0] * .6)), 'glass', 'root', smooth=False, glow=.30)
    for (x0, z0), (x1, z1) in zip(o, o[1:] + o[:1]):
        a, b = V(x0, 0, z0), V(x1, 0, z1); mid = V(0, 0, 1.7); w = unit(b - a); u = np.cross(w, V(0, 1, 0)); u = u if u @ ((a + b) / 2 - mid) > 0 else -u; k.add(hull([p + u * s + V(0, y, 0) for p in (a - w * .03, b + w * .03) for s, y in ((-.06, -.11), (-.06, .11), (.09, -.13), (.09, .13), (.17, 0))], .015), lit('#1c1734', '#6d64a4', -.6, .9), 'dark', 'root', smooth=False)
        k.add(tube([a + V(0, .125, 0) + u * .03, b + V(0, .125, 0) + u * .03], .022, 4, 2), '#e8c070', 'metal', 'root'); k.add(tube([a - V(0, .125, 0) + u * .03, b - V(0, .125, 0) + u * .03], .022, 4, 2), '#e8c070', 'metal', 'root')
    for i, (x, y, h, w) in enumerate(((-.55, .1, 1.1, .26), (.6, -.05, 1.35, .28), (-.15, .35, .7, .22), (.25, -.38, .8, .22), (-.9, -.2, .7, .2), (.95, .25, .6, .18), (0, 0, .75, .36))): bar((x * .8, y * .8, -.25), (x * 1.25, y * 1.5, h), w, i, NAVY, ICE * (.35 + .1 * (i % 3)) + rgb(('#3a6cf0', '#8a5af0', '#30c8d8')[i % 3]) * .5)

    k.layer = 'spike'                                                                   # crystal rain: the point looks down, 1.9 long
    bar((0, 0, 1.9), (0, 0, 0), .24, 3, rgb('#4a5af0') * .6, ICE, .35); bar((.12, .05, 1.65), (.10, .03, .55), .12, 4, rgb('#d060f0') * .6, ICE, .35); bar((-.10, -.08, 1.45), (-.09, -.05, .45), .10, 5, rgb('#30d8d0') * .6, ICE, .35)
    k.layer = None
