"""What the Mycel Matron, Tidecrown and Facet leave, on a stand for a home: about 1.7 m high. Each is a mesh of its own in one file, with one texture."""
from colossus import *

MARBLE, MARBLE2 = '#efe4d0', '#a9a0ac'


def stand(k, body, body2, inlay):
    """Eight sided foot: two steps of stone and a band of metal with a light in front."""
    def step(R, z0, z1, a, b, kind): k.add(hull([polar(45 * i + 22.5, R * q, z) for i in range(8) for q, z in ((1, z0), (1, z1 - .03), (.94, z1))], .012), lit(a, b, -.4, .9), kind, 'root', smooth=False)
    step(.62, 0, .14, body2, body, 'stone'); step(.52, .13, .34, body2, body, 'stone'); step(.47, .33, .41, '#6b4a22', '#f0cf86', 'metal'); step(.43, .40, .47, body2, body, 'stone')
    for i in range(8):
        d = polar(45 * i); k.add(hull([d * .490 + V(0, 0, z) + unit(np.cross(d, V(0, 0, 1))) * x for x, z in ((-.09, .235), (.09, .235), (0, .30), (0, .17))] + [d * .515 + V(0, 0, .235)], .004), inlay, 'glow', 'root', smooth=False, glow=.8)


def build(k):
    k.texture = 1024; k.bone('root', (0, 0, 0)); k.bone('body', (0, 0, .8), 'root')
    KINDS['glass'] = dict(cell=.4, crease=0, jitter=.10, tilt=.02, noise=4, grain=.35, edge=.95, width=.008, rough=.12, ao=.2); KINDS['dark'] = dict(cell=.3, crease=0, jitter=.10, tilt=.02, noise=7, grain=.3, edge=.9, width=.008, rough=.28, metal=.55)

    # A gill of the Matron: shelves of fungus on a twisted stem, with light under them -------------------------------
    k.layer = 'trophy_mycel_matron'; stand(k, '#7d6a78', '#3f3346', '#ffb45a')
    stem = [(0, 0, .38), (.05, .02, .66), (-.04, -.02, .95), (.0, 0, 1.36)]; m = roots(stem, [.24, .15, .12, .10], 5, 1.1, 6, 16, 2, .10); k.add(m, mix('#6d4a5c', '#f3dfc2', smooth(.1, .8, m.t)), 'bark', 'root', smooth=60)
    for i in range(9): d = polar(i * 40 + 9); k.add(tube([d * .12 + V(0, 0, .56), d * .27 + V(0, 0, .50), d * (.40 + .04 * (i % 2)) + V(0, 0, .455)], [.06, .05, .012], 5, 6), '#7a5666', 'bark', 'root')
    TOP = ((0, '#2c5c66'), (.20, '#35607a'), (.36, '#4b4078'), (.54, '#7a4a8a'), (.70, '#b0608e'), (.82, '#d97f80'), (.90, '#ea9f78'), (.95, '#f7cfa6'), (1, '#f7dcb8'))   # the colours of her gown
    for j, (z, R, n, turn) in enumerate(((1.02, .56, 5, 0), (1.26, .44, 4, 40), (1.46, .30, 3, 10))):
        for i in range(n):
            top, under, gills, at = shelf(turn + 360 / n * i, 360 / n * 1.22, (.05, z + .12), (R * (1 + .10 * ((i * 7) % 3 - 1)), z - .10), .35, .045, .025, 2, 9, 13, i + 10 * j, .03)
            k.add(kit_bm(top), bands(top.t, TOP, i), 'leaf', 'root', smooth=True); k.add(kit_bm(under), mix('#ffb45a', '#ffe9c8', under.t), 'glow', 'root', smooth=True, glow=.35); g = gills(9, .05, 5); k.add(g, mix('#ff9b35', '#ffd9a0', g.t), 'glow', 'root', smooth=True, glow=.85)
    k.add(kit_bm(lathe([(.13, 1.52), (.20, 1.55), (.17, 1.63), (.08, 1.70), (.005, 1.71)], 14, wob=.04)), lambda v, n: mix('#94588f', '#f0b8a4', smooth(1.56, 1.72, v[:, 2])), 'leaf', 'root', smooth=True)
    for i in range(12): a = i * 30 + 12; R = .30 + .16 * ((i * 5) % 3) / 2; z = .86 - .10 * (i % 3); k.add(tube([polar(a, R, z + .16), polar(a, R + .01, z)], [.004, .004], 4, 3), '#e9d3c0', 'skin', 'root'); k.add(ball(polar(a, R + .01, z - .02), (.022, .022, .032), 1), '#9affd8' if i % 2 else '#ffce7a', 'glow', 'root', glow=1.0)

    # The cutter of Tidecrown, upright on coral, with a pearl between its fingers -------------------------------------
    k.layer = 'trophy_tidecrown'; stand(k, MARBLE, MARBLE2, '#58f0e6')
    RED, RED2, DEEP, TIP = '#b5433c', '#e8804e', '#5a2136', '#ffe9c9'
    for i in range(7): k.add(rock(polar(i * 51, .24 + .06 * (i % 2), .50), (.13, .13, .10), i, 13, .012), '#5a5470', 'stone', 'root')
    k.add(blend([ball((0, 0, .66), (.17, .13, .20), 4), ball((0, 0, .86), (.22, .15, .20), 4)], .03, 4, 500), lambda v, n: mix(mix(DEEP, RED, smooth(-.7, .3, n[:, 1])), RED2, smooth(.2, 1, v[:, 2])), 'chitin', 'root', smooth=40)
    for s, pts, ws in ((-1, [(-.10, 0, .92), (-.30, 0, 1.14), (-.27, 0, 1.42), (-.03, 0, 1.70)], [.12, .115, .085, .005]), (1, [(.11, 0, .92), (.29, 0, 1.10), (.28, 0, 1.34), (.09, 0, 1.56)], [.10, .10, .07, .005])):
        m = blade([V(p) for p in pts], ws, [w * .72 for w in ws], (1, 0, 0), 14, .008, 5 + s, 0); k.add(m, mix(mix(RED, RED2, smooth(.1, .45, m.t)), TIP, smooth(.6, .95, m.t)), 'chitin', 'root', smooth=False)
        c = curve(pts, 40)
        for j in range(6): p = c[9 + j * 5]; q = unit(V(0, 0, 1.24) - p); a = p + q * np.interp((9 + j * 5) / 39, np.linspace(0, 1, 4), ws) * .7; k.add(cone(a, a + q * .055, .022, sides=5, rings=3), TIP, 'claw', 'root', smooth=45)
    P = V(0, 0, 1.24); k.add(ball(P, .155, 4), lambda v, n: mix(mix('#ffe9f4', '#a9f0f2', smooth(-.4, .8, n[:, 0])), '#ffc7a8', smooth(.2, 1, -n[:, 2])), 'eye', 'root', smooth=True, glow=.65)
    for i, (a, h, c1, c2) in enumerate(((20, .17, '#c2456e', '#ffc4b8'), (105, .13, '#e7a03c', '#fff0b8'), (170, .19, '#6a4fae', '#d9c8ff'), (235, .14, '#2f9a96', '#bff7e8'), (305, .16, '#e0705a', '#ffe0c0'))): branch(k, polar(a, .29, .50), polar(a, .5, 1), h, .030, 3, (c1, c2), 'root', 30 + i, .35)
    barnacles(k, [(V(x, y, z), (x * 3, y * 4, .3)) for x, y, z in ((-.15, .10, .80), (.17, .09, .74), (-.10, -.12, .88), (.12, -.12, .92), (-.28, .06, 1.10), (.27, .06, 1.08))], 'root', 5, .035)
    for i in range(9): p = polar(i * 40 + 15, .36, .50); k.add(tube([p, p * V(1.06, 1.06, 1) + V(.02 * math.sin(i), 0, .10), p * V(1.03, 1.03, 1) + V(-.03 * math.sin(i * 2), .02, .22 + .03 * (i % 3))], [.012, .014, .003], 4, 6, .35), '#3f8f62', 'leaf', 'root', smooth=True)

    # Prisms that still float around a splinter of the core --------------------------------------------------------------
    k.layer = 'trophy_facet'; stand(k, '#3a3266', '#17142c', '#cfd6ff')
    def prism(a, b, r_, c, seed, sides=3):
        a, b = V(a), V(b); L = np.linalg.norm(b - a); fr = frame(a, b - a, (0, 1, .02)); q = np.random.default_rng(seed); v = []
        for z, R in ((0, .10), (L * .16, 1), (L * .86, .92), (L, .10)):
            for i in range(sides):
                for d in (-.12, .12): w = 2 * math.pi * i / sides + d; v.append((math.cos(w) * r_ * R, math.sin(w) * r_ * R, z + q.uniform(-.2, .2) * r_ * (0 < z < L)))
        m = hull(v, r_ * .04); t = m.v[:, 2] / L; k.add(m.at(fr), mix(mix(c, '#1a1450', .25), mix(c, '#ffffff', .38), smooth(0, .9, t)), 'glass', 'root', smooth=False, glow=.12)
        n = lathe([(r_ * 1.02, -.018), (r_ * 1.16, 0), (r_ * 1.02, .018)], 3, a + (b - a) * .30, b - a); k.add(n, '#e8c070', 'metal', 'root', smooth=False)
    C = V(0, 0, 1.18)
    for i, c in enumerate(('#8a5af0', '#3a78ff', '#30c8d8', '#5ce08c', '#ffc24a', '#ff6a6e')): d = polar(i * 60 + 10); o = C + d * (.36 + .03 * (i % 2)); s = unit(np.cross(d, V(0, 0, 1))) * .10; prism(o - V(0, 0, .30 - .05 * (i % 3)) - s, o + V(0, 0, .32 + .06 * (i % 2)) + s - d * .10, .085, c, i)
    star = [(0, 0, 1), (0, 0, -1)] + [(math.cos(a), math.sin(a), 0) for a in np.linspace(0, 2 * math.pi, 6, endpoint=False)]; k.add(hull([C + V(p) * .15 for p in star] + [C + V(p) * .115 for p in ((.7, .4, .7), (-.7, .4, .7), (0, -.8, .7), (.7, -.4, -.7), (-.7, -.4, -.7), (0, .8, -.7))], .003), '#ffffff', 'glow', 'root', smooth=False, glow=1.0)
    k.add(cone(C + V(0, 0, .13), C + V(0, 0, .30), .035, sides=4, rings=2), '#ffffff', 'glow', 'root', smooth=False, glow=1.0); k.add(cone(C - V(0, 0, .13), C - V(0, 0, .30), .035, sides=4, rings=2), '#ffffff', 'glow', 'root', smooth=False, glow=1.0)
    for i in range(3): d = polar(i * 120 + 40); k.add(blade([d * .36 + V(0, 0, .44), d * .43 + V(0, 0, .60), d * .35 + V(0, 0, .74), d * .22 + V(0, 0, .80)], [.05, .045, .03, .004], [.03, .028, .02, .003], np.cross(d, V(0, 0, 1)), 9, .004, i, 0), lit('#6b4a22', '#f0cf86', -.4, .9), 'metal', 'root', smooth=False)
    k.layer = None
