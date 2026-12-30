"""Facet, the Splitting Light: prisms that float around a core. data/facet.json says where each prism is while it has the shape of a
guardian; the other shapes are made in the game by moving the bones. Light runs through it from violet on its left to gold on its right."""
import json, colorsys
from colossus import *

RAINBOW = [(-3.2, '#5a35c8'), (-2.2, '#3a5cf0'), (-1.1, '#22b4f0'), (0, '#3fe8c8'), (1.1, '#b8e060'), (2.2, '#ffb040'), (3.2, '#ff5a6a')]


def hue(x, light=1.0):
    c = np.array([np.interp(x, [s[0] for s in RAINBOW], [rgb(s[1])[i] for s in RAINBOW]) for i in range(3)]); return c * light


def prism(a, b, r, sides=3, seed=0, turn=0.0, sharp=.9):
    """Cut glass: a straight three-sided bar whose ends are ground to slanting points. .t from foot to tip."""
    q = np.random.default_rng(seed); a, b = V(a), V(b); L = np.linalg.norm(b - a); fr = frame(a, b - a, (0, 1, .02) if abs(unit(b - a)[1]) < .9 else (0, 0, 1)); v = []; e = min(.27 * L, r * 1.5) * sharp
    s0, s1 = q.uniform(-.55, .55, 2), q.uniform(-.55, .55, 2)
    for z, R, sl in ((0, .10, s0), (e, 1.0, s0), (L - e * 1.35, .84, s1), (L, .05, s1)):
        for i in range(sides):
            w = math.radians(turn) + 2 * math.pi * i / sides
            for d in (-.11, .11): c, s = math.cos(w + d), math.sin(w + d); v.append((c * r * R, s * r * R, z + (sl[0] * c + sl[1] * s) * r * (.6 if 0 < z < L else .1)))
    m = hull(v, r * .022); m.t = np.clip(m.v[:, 2] / L, 0, 1); n = m.at(fr); n.t = m.t; return n, fr, L


def turn_(p): return 90 if p['name'][:4] != 'face' else (30 if p['a'][0] < 0 else 150)


def build(k):
    big(k, 2.0); k.zoom = 1.0; k.view = 'right'; data = json.load(open(os.path.join(ROOT, 'data', 'facet.json')))
    KINDS['glass'] = dict(cell=1.1, crease=0, jitter=.10, tilt=.02, noise=1.6, grain=.40, edge=.95, width=.022, rough=.12, ao=.2)
    KINDS['dark'] = dict(cell=.8, crease=0, jitter=.10, tilt=.02, noise=4, grain=.3, edge=.9, width=.03, rough=.28, metal=.55)
    core = V(data['core']); k.bone('root', (0, 0, 0)); k.bone('body', core, 'root', core + V(0, 0, .5))
    for i, p in enumerate(data['prisms']):
        a, b, r = V(p['a']), V(p['b']), p['r']; n = p['name']; k.bones[n] = dict(at=a, parent='root', tail=b, radius=0.0); q = np.random.default_rng(40 + i); mid = (a + b) / 2; way = unit(b - a)
        a, b = a - way * r * .35, b + way * r * .45; r *= .90; m, fr, L = prism(a, b, r, p['sides'], 7 + i, turn=turn_(p))
        x = m.v[:, 0]; t = m.t if q.random() < .7 else 1 - m.t; ice = rgb('#cfe6ff'); base = np.array([hue(w) for w in x]); deep = np.array([hue(w - .8, .10) for w in x]) + rgb('#141238') * .8
        k.add(m, mix(deep, mix(base, ice, .12 + .42 * smooth(.65, 1, t)), smooth(.0, .62, t)), 'glass', n, smooth=False, glow=.05 + .20 * smooth(.35, 1, t))
        w = math.radians(turn_(p) + 60 + 120 * (i % 3)); o = V(math.cos(w), math.sin(w), 0) * r * .52; z0 = L * q.uniform(.30, .42)                # a second crystal grown into its side
        tw, _, _ = prism((fr @ np.append(o + V(0, 0, z0), 1))[:3], (fr @ np.append(o * 1.25 + V(0, 0, z0 + L * q.uniform(.48, .62)), 1))[:3], r * .50, 3, 60 + i, turn=q.uniform(0, 120), sharp=1.3)
        k.add(tw, mix(np.array([hue(v_ + .5) for v_ in tw.v[:, 0]]) * .55, np.array([hue(v_ + .5) for v_ in tw.v[:, 0]]) * .55 + ice * .45, tw.t), 'glass', n, smooth=False, glow=.08 + .3 * tw.t)
        # two collars of dark metal with a golden lip, and light along the edges between them
        s = p['sides']; ang = math.radians(turn_(p)); zs = [L * q.uniform(.27, .32), L * q.uniform(.60, .66)]
        for zc, hh in zip(zs, (r * .15, r * .10)):
            for R, h_, c_, kind in ((1.07, hh, None, 'dark'), (1.11, hh * .34, '#e2b866', 'metal')):
                o = [(math.cos(ang + 2 * math.pi * e / s + d) * r * R, math.sin(ang + 2 * math.pi * e / s + d) * r * R) for e in range(s) for d in (-.2, .2)]
                k.add(hull([(x_, y_, zc + z) for x_, y_ in o for z in (-h_, h_)], r * .03).at(fr), c_ or lit('#1c1734', '#5d5590', -.6, .9), kind, n, smooth=False)
        for e in range(s):
            w = ang + 2 * math.pi * e / s; o = V(math.cos(w), math.sin(w), 0) * r * .985; k.add(tube([o + V(0, 0, z) for z in np.linspace(zs[0], zs[1], 3)], [r * .055, r * .055, r * .055], 4, 3).at(fr), lambda v, nn, c=hue(mid[0]) * .35 + .62: np.tile(c, (len(v), 1)), 'glow', n, glow=1.0)
        # splinters that float beside it
        for j in range(2):
            w = q.uniform(0, 6.28); z = L * (.15 + .5 * j) + q.uniform(0, .15) * L; o = V(math.cos(w), math.sin(w), 0); c = (fr @ np.append(o * r * q.uniform(1.35, 1.7) + V(0, 0, z), 1))[:3]; h = r * q.uniform(.5, .95); d = unit(way + q.normal(0, .14, 3))
            s_, _, _ = prism(c - d * h, c + d * h, r * q.uniform(.12, .20), 3, 90 + i * 5 + j, sharp=1.6); k.add(s_, lambda v, nn: np.array([hue(w_, .8) for w_ in v[:, 0]]) * .55 + rgb('#cfe6ff') * .45, 'glass', n, smooth=False, glow=.30)
    # the face: a slit of light down the middle, two eyes
    for sx, s in ((-1, 'l'), (1, 'r')):
        e = V(sx * .26, .90, 6.72); k.add(almond(e, (sx * .35, 1, 0), (sx * .55, 0, 1), .74, .065, .07), '#ffffff', 'glow', 'face_' + s, glow=1.0); k.add(almond(e - V(0, .02, 0), (sx * .35, 1, 0), (sx * .55, 0, 1), .92, .14, .05), '#1a1236', 'dark', 'face_' + s, smooth=False)
    # The core: a star of light in a cage of six shells ---------------------------------------------------
    star = [(0, 0, 1), (0, 0, -1)] + [(math.cos(a), math.sin(a), 0) for a in np.linspace(0, 2 * math.pi, 6, endpoint=False)]; k.add(hull([V(p) * .58 for p in star] + [V(p) * .47 for p in ((.7, .4, .7), (-.7, .4, .7), (0, -.8, .7), (.7, -.4, -.7), (-.7, -.4, -.7), (0, .8, -.7))], .012).move(*core), '#fff0c8', 'glow', 'body', smooth=False, glow=1.0, layer='weak')
    for i in range(10):
        q = np.random.default_rng(i); d = q.normal(size=3); d = unit(d); k.add(cone(core + d * .40, core + d * q.uniform(.66, .80), .07, sides=4, rings=2), '#ffffff', 'glow', 'body', smooth=False, glow=1.0, layer='weak')
    for i in range(6):                                                                # lunes from the front pole (+Y) to the back
        n = 'shell%d' % (i + 1); a0 = 60 * i; mid = math.radians(a0); k.bones[n] = dict(at=core, parent='body', tail=core + V(math.cos(mid), 0, math.sin(mid)), radius=0.0)
        def at(u, th, R): w = math.radians(a0 + u); return core + V(math.sin(th) * math.cos(w), math.cos(th), math.sin(th) * math.sin(w)) * R
        out = []; T = np.radians([9, 38, 72, 108, 142, 171]); W = [6, 20, 27, 27, 20, 6]
        for j in range(5):                                                             # five facets each, with gaps through which it shines
            t0, t1 = T[j] + .035, T[j + 1] - .035; pts = [at(u, t, R) for t, w in ((t0, W[j]), (t1, W[j + 1])) for u in (-w, w) for R in (.86, .98)] + [at(0, (t0 + t1) / 2, 1.10)]
            k.add(hull(pts, .018), lit('#2a2148', '#8478b4', -.6, .9), 'dark', n, smooth=False)
            k.add(hull([at(u * f, t0 + (t1 - t0) * g, 1.075 + .03 * (f == 0)) for u, f, g in ((W[2], .42, .5), (-W[2], .42, .5), (0, 0, .16), (0, 0, .84))] + [at(0, (t0 + t1) / 2, 1.13)], .006), lit('#8a6a34', '#ffdf94'), 'metal', n, smooth=False)
            k.add(tube([at(-W[j] * .9, t0 - .01, .93), at(0, t0 - .012, .97), at(W[j] * .9, t0 - .01, .93)], .018, 4, 4), lambda v, nn, c=hue(math.cos(mid) * 3) * .5 + .5: np.tile(c, (len(v), 1)), 'glow', n, glow=1.0)
        k.add(hull([at(u, th, R) for u, th, R in ((-9, .62, 1.0), (9, .62, 1.0), (0, .20, 1.02), (0, 1.0, 1.05), (-5, .62, 1.30), (5, .62, 1.30), (0, .1, 1.75))], .012), lambda v, nn, c=hue(math.cos(mid) * 3): np.tile(c * .5 + .3, (len(v), 1)), 'glass', n, smooth=False, glow=.4)       # a tooth at the front of each shell
    k.bone('mouth', core + V(0, 1.2, 0), 'body'); k.bone('top', (0, -.6, 8.7), 'body')
