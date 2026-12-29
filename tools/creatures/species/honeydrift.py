from kit import *
from petalfin import trunk, drape, trim, around, inflate, lock, plates, orb, hug

CREAM_, CREAM2, GOLDF, GOLDF2, TANF, PURPLE, PURPLE2, PINK, HOOF, VINE = '#cfae92', '#efd8c0', '#b97d35', '#e0a955', '#c4925f', '#6f4f7c', '#a77fae', '#c58ba0', '#54404f', '#6d4642'
LEATHER, EDGE, BEAM = '#5f3f3c', '#8f5f4a', '#96603f'

def broad_leaf(k, at, way, up, L, W, bone='body', c=(PURPLE, PURPLE2), droop=.25, mirror=False, thick=.014, fold=-.12, on=None):
    m = leaf(at, way, up, L, W, droop, fold, thick, 6, (.10, .60, .95, 1.0, .82, .46, .03)); x = np.abs(np.tile([-1, 0, 1, -1, 0, 1], len(m.v) // 6))
    if on is not None: m = hug(k, m, at, on, .050)
    k.add(m, mix(mix(c[0], c[1], np.clip(.15 + m.t * .8, 0, 1)), '#d5a3c4', .55 * (x == 0) + .30 * (x == 1) * m.t), 'leaf', bone, mirror=mirror, smooth=45)

def lie(way, n, stand):
    """The direction `way` turned along the surface with normal n, then lifted off it a little."""
    way = V(way); t = way - n * (way @ n); return unit(t if np.linalg.norm(t) > .05 else V(0, -1, 0)) + n * stand

def comb(k, at, out, up, size, bone):
    """Honeycomb emblem of three golden cells."""
    fr = frame(at, out, up)
    for x, y in ((0, .55), (-.50, -.32), (.50, -.32)):
        q = (fr @ np.array([x * size, y * size, .006, 1]))[:3]; a = [(math.cos(math.pi * i / 3 + math.pi / 6) * size * .46, math.sin(math.pi * i / 3 + math.pi / 6) * size * .46, .0) for i in range(7)]
        for s, e in zip(a, a[1:]): k.add(box((0, 0, 0), (size * .27, size * .075, .006), 0).turn('z', math.degrees(math.atan2(e[1] - s[1], e[0] - s[0]))).move((V(s) + V(e)) / 2 + V(x * size, y * size, .006)).at(fr), GOLD, 'metal', bone)

def build(k):
    k.zoom = 1.0
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, 1.12), 'root', (0, .40, 1.18))
    k.bone('neck1', (0, .66, 1.28), 'body'); k.bone('head', (0, .98, 1.58), 'neck1', (0, 1.45, 1.70)); k.bone('eye_l', (-.26, 1.2, 1.7), 'head')
    k.bone('ear_l', (-.17, .98, 1.86), 'head', (-.36, .62, 2.12))
    k.chain(['tail1', 'tail2', 'tail3'], [(0, -.92, 1.10), (0, -1.12, 1.00), (0, -1.32, 1.00), (0, -1.56, 1.14)], 'body')
    LEGS = (('leg1', .56), ('leg2', -.10), ('leg3', -.74))
    for n, y in LEGS:
        b = -.10 if n == 'leg3' else .03
        k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [(-.34, y, .92), (-.41, y + b, .50), (-.41, y + .02, .13), (-.41, y + .18, .06)], 'body')

    # Body, shoulders, legs in one skin -----------------------------------------
    legs = []
    for sx in (-1, 1):
        for n, y in LEGS:
            b = -.09 if n == 'leg3' else .02
            legs += [ball((sx * .36, y, .97), (.24, .265 if n != 'leg3' else .22, .30), 4), tube([(sx * .36, y, .95), (sx * .405, y + b, .62), (sx * .41, y + b * .8, .42), (sx * .41, y + .02, .10)], [.20, .155, .135, .150], 12, 10)]
    core = [ball((0, .32, 1.12), (.45, .50, .46), 4), ball((0, -.42, 1.13), (.46, .58, .44), 4), tube([(0, .50, 1.18), (0, .74, 1.36), (0, .98, 1.58)], [.38, .31, .25], 14, 10),
            tube([(0, -.80, 1.12), (0, -1.05, 1.02), (0, -1.28, 1.00), (0, -1.46, 1.08)], [.26, .15, .10, .05], 10, 10)]
    body = blend(core + legs, .035, 5, 3500)
    def coat(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
        gold = mix(GOLDF, GOLDF2, smooth(.8, 1.4, z + .15 * n[:, 2])); wob = .05 * np.sin(y * 19) + .04 * np.sin(x * 23 + z * 17)
        cream = np.maximum.reduce([smooth(.40, .52, y + wob), smooth(.80, .68, z + wob * .6), smooth(-.86, -.96, y + wob)])
        c = mix(gold, mix(CREAM_, CREAM2, smooth(.6, 1.3, z)), cream)
        return mix(c, TANF, smooth(.66, .52, z) * .85)
    BB = ['body', 'neck1', 'head', 'tail1', 'tail2', 'tail3'] + [f'{n}_{s}_{p}' for n, _ in LEGS for s in 'lr' for p in 'abc']
    k.add(body, coat, 'feather', BB, fit=True, smooth=True)
    r = np.random.default_rng(6)

    # Fur coat: hundreds of small flat tufts ---------------------------------------
    ms, cs = [], []
    for j, y in enumerate(np.arange(.42, -.98, -.105)):
        for i in range(17):
            a = -28 + (i + .5 * (j % 2)) * 236 / 16.5 + r.uniform(-4, 4); s, d = around(y + r.uniform(-.03, .03), 1.10)(a)
            p, n = k.on_body(s, d, .003); w = unit(lie((0, -.85, -.55), n, .20))
            m = leaf(p, w, n, r.uniform(.15, .21), .095, .12, -.18, .008, 2, (.5, 1.0, .05), thin=True)
            c = coat(p[None], n[None])[0]; ms.append(m); cs.append(np.outer(r.uniform(.84, 1.02) + .22 * m.t, c))
    k.add(join(ms), np.vstack(cs), 'feather', BB, smooth=40)
    for n, y in LEGS:                                                                       # shoulders and trouser hems
        L = ['body', n + '_l_a', n + '_l_b', n + '_l_c']; ms, cs = [], []
        for j, z in enumerate((1.04, .93, .82, .71, .60)):
            for i in range(8):
                a = math.pi * (.5 + (i + .5 * (j % 2)) / 7.5); o = V(math.cos(a), math.sin(a), 0); cy = y + (0 if z > .7 else (-.08 if n == 'leg3' else .02))
                p, q = k.on_body(V(-.38, cy, z) + o * .7, -o, .003); m = leaf(p, lie((0, -.25, -1), q, .20), q, r.uniform(.15, .20), .105, .12, -.18, .008, 2, (.5, 1.0, .05), thin=True)
                ms.append(m); cs.append(np.outer(r.uniform(.86, 1.02) + .2 * m.t, coat(p[None], q[None])[0]))
        k.add(join(ms), np.vstack(cs), 'feather', L, mirror=True, smooth=40)
        for i in range(7):
            a = 2 * math.pi * (i + r.uniform(-.2, .2)) / 7; o = V(math.cos(a), math.sin(a), 0)
            lock(k, V(-.41, y + .02, .235) + o * .138, V(0, 0, -1) + o * .22, o, .125 * r.uniform(.85, 1.15), .145, (TANF, CREAM_), L[2:], thick=.016, rows=2, mirror=True, shape=(.8, 1, .1))
        for x in (-.058, .058):                                                             # cloven hoof
            k.add(tube([(-.41 + x, y + .035, .165), (-.41 + x * 1.1, y + .055, .09), (-.41 + x * 1.15, y + .065, .0)], [.078, .092, .100], 8, 5, 1.0, (0, 1, 0)).bend(lambda v: v * V(1, 1, 1) + V(0, 1, 0) * ((v[:, 1] - y - .05) * .28 * (v[:, 1] > y + .05))[:, None]),
                  grad('z', (0, '#6d5566'), (.15, HOOF)), 'claw', n + '_l_c', mirror=True, smooth=50)

    # Ruff: long cream locks around the neck and down the chest ---------------------------
    c0, c1 = V(0, .52, 1.20), V(0, .93, 1.53); d = unit(c1 - c0); e = V(0, -d[2], d[1])
    for j, (t, count, L, wd, out) in enumerate(((.98, 11, .25, .17, .30), (.78, 12, .29, .19, .30), (.56, 13, .32, .21, .28), (.32, 13, .37, .25, .26), (.06, 13, .40, .27, .24))):
        c = c0 + (c1 - c0) * t
        for i in range(count):
            a = 2 * math.pi * (i + .5 * (j % 2)) / count + r.uniform(-.05, .05); o = V(math.sin(a), 0, 0) - e * math.cos(a)          # 0 = throat
            if a > 2.25 and a < 4.03 and j > 2: continue
            try: p, n = k.on_body(c + o * .9, -o, .004)
            except AssertionError: continue
            w = lie(-d * .75 + V(0, 0, -.65 * (.4 + .6 * (math.cos(a) + 1) / 2)), n, out * (1 if math.cos(a) > -.4 else .5))
            lock(k, p, w, n, L * r.uniform(.9, 1.12), wd, (CREAM_, CREAM2), ['body', 'neck1', 'head'], jitter=r.uniform(-.25, .15), twist=r.uniform(-8, 8), thick=.022, rows=3)
    for z, count, half, L in ((.74, 4, .17, .27), (.88, 5, .24, .32), (1.02, 6, .30, .34), (1.16, 6, .32, .34)):
        for i in range(count):
            x = half * (2 * i / (count - 1) - 1) + r.uniform(-.02, .02); p, n = k.on_body((x, 3, z), (0, -1, 0), .006)
            lock(k, p, lie((x * .5, .10, -1), n, .20), n + V(0, .4, 0), L * r.uniform(.9, 1.12), .19, (CREAM_, CREAM2), ['body', 'neck1'], jitter=r.uniform(-.25, .15), twist=r.uniform(-8, 8), thick=.022, rows=3)

    # Head ------------------------------------------------------------------------------
    skull = blend([ball((0, 1.06, 1.67), (.285, .30, .275), 4), ball((0, 1.24, 1.64), (.245, .26, .205), 4), ball((0, 1.37, 1.68), (.195, .19, .165), 4)], .025, 5, 1650)
    def face(v, n):
        y, z = v[:, 1], v[:, 2]; edge = y + .35 * (z - 1.66) + .012 * np.sin(np.arctan2(v[:, 0], z - 1.6) * 7)
        patch = smooth(1.335, 1.350, edge) * smooth(1.565, 1.585, z + .25 * (1.45 - y) * 0)
        c = mix(mix(CREAM_, CREAM2, smooth(1.45, 1.75, z)), GOLDF2, .5 * smooth(1.05, .85, y) * smooth(1.7, 1.9, z))
        return mix(c, mix('#7f5b8e', '#ad8abb', smooth(1.6, 1.82, z)), patch)
    k.add(skull, face, 'leaf', ['head', 'neck1'], smooth=True)
    hold = k._fit(); k._bvh = BVHTree.FromPolygons([tuple(p) for p in skull.v], skull.f)
    p, n = k.on_body((-1.5, 1.19, 1.705), (1, 0, 0), -.012); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    k.eye(p, unit(n + V(-.05, .35, .04)), .068, ring_color='#a98a78', bulge=.72)
    smile = [k.on_body((x, 3, z), (0, -1, 0), .001)[0] for x, z in ((-.165, 1.600), (-.145, 1.575), (-.10, 1.562), (-.05, 1.572), (0, 1.580), (.05, 1.572), (.10, 1.562), (.145, 1.575), (.165, 1.600))]
    k.add(tube(smile, .0075, 5, 26), '#583c62', 'skin', 'head')
    p, n = k.on_body((-.060, 3, 1.735), (0, -1, 0), .000); k.add(orb((0, 0, 0), (.014, .026, .010), 7, 5).at(frame(p, n, (.5, 0, 1))), '#583c62', 'skin', 'head', mirror=True)
    k._bvh = hold
    # ears, and a purple leaf under each
    b, way, up = V(-.15, .97, 1.875), V(-.62, -.72, .62), unit(V(-.75, .62, .10))
    m = leaf(b, way, up, .52, .25, -.10, .20, .026, 7, (.36, .74, .98, 1.0, .74, .40, .04)); k.add(m, along(b, b + unit(way) * .5, (0, CREAM2), (.35, GOLDF2), (1, '#d99a48')), 'feather', ['head', 'ear_l'], mirror=True, smooth=40)
    m = leaf(b + unit(way) * .045 + up * .012, way, up, .42, .165, -.10, .16, .008, 6, (.36, .74, .98, 1.0, .70, .05)); k.add(m, along(b, b + unit(way) * .5, (0, '#a8697f'), (1, '#d79aa8')), 'leaf', ['head', 'ear_l'], mirror=True, smooth=40)
    broad_leaf(k, (-.20, .86, 1.72), V(-.60, -.85, -.42), V(-.8, .2, .75), .42, .27, ['head', 'neck1'], droop=.18, mirror=True)
    for x in (-.09, .0, .09): p, n = V(x, .98, 1.925), V(0, 0, 1); lock(k, p, (x * 3, -1, -.05), n, .24, .13, (CREAM2, GOLDF2), ['head', 'neck1'], curl=.35, rows=3, thick=.016)

    # Tail -----------------------------------------------------------------------------------
    for j, (y, z, rad, count, L) in enumerate(((-.88, 1.08, .225, 7, .27), (-1.02, 1.03, .165, 6, .24), (-1.16, 1.005, .130, 6, .22), (-1.29, 1.005, .10, 5, .20))):
        for i in range(count):
            a = 2 * math.pi * (i + .5 * (j % 2)) / count; o = V(math.cos(a), 0, math.sin(a))
            lock(k, V(0, y, z) + o * rad * .9, V(0, -1, -.25 + .20 * j) + o * .10, o, L, rad * 1.25, (CREAM_, CREAM2), ['tail1', 'tail2', 'tail3'], thick=.018, rows=3, jitter=r.uniform(-.2, .2))
    k.add(tube([(0, -1.36, 1.02), (0, -1.48, 1.08), (0, -1.62, 1.17)], [.075, .055, .006], 8, 8), grad('y', (-1.6, '#d99a48'), (-1.38, CREAM2)), 'feather', 'tail3', smooth=True)
    for w, L in (((0, -.30, 1), .36), ((-.45, .45, .9), .27), ((.45, .35, .9), .27), ((-.1, -1, .75), .29)): broad_leaf(k, (0, -1.43, 1.07), w, (-1, .15, .2), L, L * .50, 'tail3', droop=.10, fold=.12)

    # Garden: leaves over the flanks, vine, flowers, honey ---------------------------------------
    def side(a, y, lift=.0): return k.on_body(*around(y, 1.12)(180 - a), lift)
    for a, y, wy, L, W in ((66, .30, .35, .30, .19), (58, .10, .05, .42, .28), (52, -.12, -.35, .50, .32), (58, -.36, -.55, .44, .28), (64, -.62, -.8, .40, .24), (70, -.84, -1.0, .34, .19), (56, -.92, -.9, .30, .16)):
        p, n = side(a, y); t_ = unit(V(0, wy, -1) - n * (V(0, wy, -1) @ n)); broad_leaf(k, p, t_, n, L, W, droop=0, fold=.05, mirror=True, on=n)
    for y in (.36, .12, -.12, -.36):                                                       # brown leaf litter along the spine
        for x in (-.10, .10): p, n = k.on_body((x, y, 3), (0, 0, -1), .006); lock(k, p, V(x * 6, -.8, .0), n, .24, .17, ('#5f3f3c', '#8c5f55'), 'body', 'leaf', thick=.014, rows=3, curl=.15)
    def honey(at, s, seed, detail=3):
        at = V(at)
        def col(v, n):
            h = (v[:, 2] - at[2]) / s; tilt = h + .12 * (v[:, 0] - at[0]) / s
            c = mix('#c9671c', '#f3a42c', smooth(-.9, .1, tilt)); c = mix(c, '#ffd06a', np.exp(-((tilt - .30) / .10) ** 2)); return mix(c, '#e9a987', smooth(.36, .52, tilt))
        m = ball((0, 0, 0), (s, s, s * .96), detail) if 0 else orb((0, 0, 0), (s, s, s * .96), 20 if s > .3 else 13, 14 if s > .3 else 10); m = m.bend(lambda v: v * (1 + .012 * np.sign(np.sin(v[:, :1] / s * 5 + seed) * np.sin(v[:, 1:2] / s * 5) * np.sin(v[:, 2:] / s * 5)))).move(at)
        k.add(m, col, 'crystal', 'body', smooth=True, glow=lambda v, n: .16 + .34 * smooth(.40, -.1, (v[:, 2] - at[2]) / s) * smooth(-1.1, -.3, (v[:, 2] - at[2]) / s))
        for q, z in ((unit(V(-.55, .35, .72)), .13), (unit(V(.6, .3, .70)), .09)): k.add(orb((0, 0, 0), (s * z, s * z * .62, s * .012), 8, 4).at(frame(at + q * s * V(1, 1, .96) * .995, q, (0, 0, 1))), '#fff1d8', 'eye', 'body', glow=.4)
    honey((0, -.70, 1.80), .345, 1, 4); honey((-.27, -1.00, 1.545), .215, 2); honey((.27, -.98, 1.56), .195, 3); honey((-.16, -1.17, 1.335), .125, 4); honey((.14, -1.15, 1.35), .135, 5); honey((-.36, -.62, 1.56), .115, 6); honey((.36, -.60, 1.56), .12, 7)
    for sx in (-1, 1):
        k.add(tube([(sx * .14, .36, 1.545), (sx * .24, .10, 1.50), (sx * .30, -.14, 1.475), (sx * .33, -.36, 1.60), (sx * .375, -.58, 1.72), (sx * .36, -.80, 1.76), (sx * .20, -.99, 1.80), (sx * .02, -1.08, 1.70), (sx * -.05, -1.10, 1.54)], [.028, .036, .038, .040, .040, .036, .032, .024, .010], 6, 22), grad('z', (1.5, '#54363a'), (1.8, '#855a50')), 'bark', 'body', smooth=True)
        k.add(tube([(sx * .30, -.40, 1.50), (sx * .42, -.72, 1.42), (sx * .40, -1.02, 1.32), (sx * .22, -1.22, 1.20), (0, -1.28, 1.16)], [.034, .036, .032, .024, .010], 6, 13), grad('z', (1.1, '#54363a'), (1.5, '#855a50')), 'bark', ['body', 'tail1'], smooth=True)
    for x, y, z, s, stem, up in ((-.33, -.30, 1.63, .100, .06, (-.7, .35, .8)), (.33, -.32, 1.63, .100, .06, (.7, .35, .8)), (-.12, .42, 1.60, .080, .17, (-.3, .3, 1)), (.24, .33, 1.55, .075, .06, (.6, .3, .8)), (-.05, -1.09, 1.70, .070, .06, (-.3, -.8, .7)), (.36, -.86, 1.76, .065, .05, (.8, -.2, .7))):
        k.flower((x, y, z), up, s, '#f3e6da', '#f2b23c', stem)
        q = V(x, y, z); lock(k, q, V(up) * .4 + V(.5, -.4, 0), up, .16, .08, ('#5f8a48', '#a3c46a'), 'body', 'leaf', thick=.008, rows=3)

    # Saddle --------------------------------------------------------------------------------------
    gear = inflate(blend(core[:3] + [ball((sx * .36, y, .97), (.24, .265, .30), 4) for sx in (-1, 1) for y in (.56, -.10)], .05, 5, 1600), .045); trunk(k, gear)
    zt = k.on_body((0, .06, 3), (0, 0, -1))[0][2]; top = V(0, .06, zt + .105)
    k.sockets(top, top + V(-.17, .42, .24), (-.555, .18, top[2] - .40), 'body', (0, 1.68, 1.60), 'head', (0, 1.0, 2.15))
    ray = around(0, 1.12)
    def pad(u, v):
        half = np.interp(v, [0, .12, .35, .6, .85, 1], [48, 60, 62, 60, 54, 46]); return ray(90 + (u * 2 - 1) * half, .46 - .78 * v)
    k.layer = 'saddle'
    m, B, O, on = drape(k, pad, 12, 11, .018, .028, 2); k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B, O, .017, EDGE, 'leather')
    k.seat(top, .58, .44, .40, shell=LEATHER, rim=BEAM, panel=LEATHER, emblem='', caps=None, lean=14, sag=.04)
    e = rot('x', 14) @ V(0, .030, .24) + top + V(0, -.284, .02); comb(k, e, rot('x', 14) @ V(0, 1, 0), (0, 0, 1), .085, 'seat')
    zg = k.on_body((0, .46, 3), (0, 0, -1))[0][2] + .03
    q = [on(.5 + sx * .33, .10) for sx in (-1, 1)]
    a, b = q[0][0], q[1][0]; a, b = (a, b) if a[0] < b[0] else (b, a)
    k.handle(a + V(.02, 0, .01), b + V(-.02, 0, .01), top[2] + .25 - a[2], (0, .02, 1), .028, grip=LEATHER, wood=BEAM, bone='body')
    k.girth((0, .245, 1.10), (0, 1, 0), 135, 405, .095, .012, 34, buckles=(172, 8), color=LEATHER, edge=EDGE)
    C, X = (0, .54, 1.12), (0, .86, .51)
    P5, O5 = k.loop(C, X, 132, 408, 36, .030, taut=False); k.strap(P5, O5, .095, color=LEATHER, edge=EDGE)
    for i in (6, 29): k.buckle(P5[i] + O5[i] * .014, O5[i], np.cross(O5[i], unit(X)), .068)
    for sx in (-1, 1):
        q = V(sx * .555, .18, top[2] - .27); ps = [k.on_body(*ray(90 - sx * a, .18), .052) for a in (30, 40, 48)]
        k.strap([a for a, _ in ps] + [q + V(0, 0, .02), q - V(0, 0, .02)], [b for _, b in ps] + [V(sx, 0, .3), V(sx, 0, 0)], .055, bone='body', color=LEATHER, edge=EDGE); k.stirrup(q, .02, 'body', side=sx)
    k.layer = 'reinforced'
    trim(k, B, O, .020)
    for sx in (-1, 1):
        k.add(tube([top + rot('x', 14) @ V(sx * x, 0, z) + V(0, -.284, .02) for x, z in ((.205, .10), (.205, .22), (.14, .36), (.05, .41))], .036, 7, 10, 1.1), GOLD, 'metal', 'seat', smooth=True)
        a, b = on(.5 + sx * .37, .42); k.buckle(a, b, (0, 0, 1), .060)
    k.layer = 'advanced'
    P, W3 = k.loop(C, X, 268, 272, 3, .048, taut=False); k.gem(P[1], W3[1], (0, .5, 1), .075, '#ffb83a')
    for sx in (-1, 1): a, b = on(.5 + sx * .44, .13); k.gem(a, b, (0, 0, 1), .040, '#ffb83a')
    k.gem(top + rot('x', 14) @ V(0, .02, .41) + V(0, -.284, .04), (0, 1, .2), (0, 0, 1), .034, '#ffb83a', 'seat')
    k.layer = 'armor'
    cells = [lambda u, v, a0=a0, a1=a1, z0=z0, z1=z1: (V(1.8 * math.sin(math.radians(a0 + (a1 - a0) * u)), .45 + 1.8 * math.cos(math.radians(a0 + (a1 - a0) * u)), z0 + (z1 - z0) * v + .05 * abs(u * 2 - 1)), -V(math.sin(math.radians(a0 + (a1 - a0) * u)), math.cos(math.radians(a0 + (a1 - a0) * u)), 0))
             for a0, a1, z0, z1 in ((50, 92, .86, 1.12), (-50, -92, .86, 1.12))]
    plates(k, cells, '#9a8a78', lift=.030, bone=['body', 'leg1_l_a', 'leg1_r_a'])
    k.layer = 'bags'
    for sx in (-1, 1):
        o = unit(V(sx, -.06, .06)); p, n = k.on_body((sx * 3, -.10, 1.20), (-sx, 0, 0), .012); p = V(p[0], -.12, 1.20)
        k.bag(p, o, (0, 0, 1), (.40, .34, .20), LEATHER, 'body', buckle=False); k.buckle(p + o * .218 + V(0, 0, -.01), o, (0, 0, 1), .042, bone='body'); comb(k, p + o * .204 + V(0, 0, -.115), o, (0, 0, 1), .055, 'body')
        for y in (-.22, -.02): a, b = k.on_body(*ray(90 - sx * 48, y), .05); k.strap([a, (a + p + V(0, y + .12, .15)) / 2 + V(sx * .04, 0, .03), p + V(sx * .09, y + .12, .172)], [b, V(sx, 0, .7), V(sx * .3, 0, 1)], .055, bone='body', color=LEATHER, edge=EDGE)
    k.layer = 'decor'
    for sx in (-1, 1):
        k.lantern((sx * .30, .43, zg + .10), .045, '#ffb84a', 'body', hook=.04)
        P, O = k.loop((0, .245, 1.10), (0, 1, 0), 150 if sx < 0 else 30, 151 if sx < 0 else 31, 3, .03); k.banner(P[1] + V(0, .10, 0), O[1], (0, 0, 1), (.13, .26), '#7a568a', bone='body')
        k.rein([a_ := V(sx * .22, .43, top[2] + .17), V(sx * .38, .64, 1.62), V(sx * .36, .98, 1.47), V(sx * .195, 1.375, 1.60)], .010, LEATHER, ['body', 'neck1', 'head'])
