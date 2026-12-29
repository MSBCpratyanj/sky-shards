from kit import *
from petalfin import drape, trim, around, lock, plates, orb

TAN, TAN2, GREEN, GREEN2, OLIVE, WOODS, NOSE, TOE = '#d3aa84', '#e6c8a4', '#4d7350', '#7fa565', '#b3a65f', ('#7d4c3e', '#935c47', '#a26a4e', '#86524a'), '#a56f80', '#96604a'
LEAF, LEAF2, BERRY, LEATHER, EDGE, BEAM = '#5f9143', '#a9c95c', '#c23a5c', '#63403a', '#8f5f4a', '#9a6440'

def board(k, at, way, up, L, W, seed, bone='body', thick=.050, tip=.28, curl=.03, color=None, fit=True, cols=6, dark=1.0):
    """Split wooden shingle: grain in grooves along it, a chipped point at the lower end."""
    r = np.random.default_rng(seed); w = unit(way); n = unit(V(up) - w * (V(up) @ w)); s = np.cross(w, n)
    c0 = rgb(color or WOODS[seed % 4]) * r.uniform(.88, 1.12) * dark; mid = r.uniform(-.35, .35); rows = 2
    v, c = [], []
    for low in (0, 1):
        for i in range(cols + 1):
            x = i / cols * 2 - 1; far = L * (1 - tip * abs(x - mid) ** 1.2 + r.uniform(-.025, .025) * (low == 0)); tone = (.80 if i % 2 else 1.08) * r.uniform(.85, 1.15)
            for j in range(rows + 1):
                a = j / rows; half = W * .5 * np.interp(a, [0, .3, .75, 1], [.86, 1, .98, .92])
                z = (-.004 if i % 2 else .003) - .05 * W * x * x - curl * L * a * a - low * thick * (.8 + .2 * a)
                v.append(V(at) + w * far * a * (.985 if low else 1) + s * half * x * (.94 if low else 1) + n * z)
                c.append(c0 * (tone if not low else .62) * (1.25 if j == rows and not low else 1))
    m = rows + 1; b = (cols + 1) * m; f = []
    for i in range(cols):
        for j in range(rows):
            q = i * m + j; f += [(q, q + 1, q + m + 1, q + m), (b + q, b + q + m, b + q + m + 1, b + q + 1)]
        f += [(i * m, i * m + m, b + i * m + m, b + i * m), (i * m + rows, b + i * m + rows, b + i * m + m + rows, i * m + m + rows)]
    for j in range(rows): q = cols * m; f += [(j, b + j, b + j + 1, j + 1), (q + j, q + j + 1, b + q + j + 1, b + q + j)]
    M_ = M(v, f); p = [M_.v[i] for i in f[0][:3]]
    if np.cross(p[1] - p[0], p[2] - p[0]) @ n < 0: M_.f = [q[::-1] for q in M_.f]
    k.add(M_, np.array(c), 'wood' if abs(w[1]) > .75 else 'feather', bone, smooth=28, fit=fit)

def big_leaf(k, at, way, up, L, W, bone='body', droop=.25, c=(LEAF, LEAF2), **kw):
    m = leaf(at, way, up, L, W, droop, .16, .012, 7, (.10, .62, .95, 1.0, .80, .45, .03))
    x = np.abs(np.tile([-1, 0, 1, -1, 0, 1], len(m.v) // 6))
    k.add(m, mix(mix(c[0], c[1], np.clip(.25 + m.t * .7 * x + .1, 0, 1)), '#d8e08e', .75 * (x == 0) * (1 - m.t * .6)), 'leaf', bone, smooth=True, **kw)

def build(k):
    k.zoom = 1.0
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.10, .80), 'root', (0, .4, .82))
    k.bone('neck1', (0, .56, .80), 'body'); k.bone('head', (0, .84, .84), 'neck1', (0, 1.32, .88)); k.bone('eye_l', (-.2, 1.1, .92), 'head')
    k.bone('ear_l', (-.20, .86, 1.02), 'head', (-.42, .68, 1.14))
    k.chain(['tail1', 'tail2', 'tail3'], [(0, -.74, .74), (0, -.96, .74), (0, -1.14, .82), (0, -1.45, .95)], 'body')
    for n, y in (('leg1', .42), ('leg2', -.56)):
        k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [(-.33, y, .66), (-.40, y + .035, .36), (-.40, y + .01, .10), (-.40, y + .20, .05)], 'body')

    # Body, neck, legs and tail in one skin ----------------------------------
    legs = [tube([(sx * .27, y, .74), (sx * .37, y + .015, .54), (sx * .395, y + .03, .30), (sx * .40, y + .02, .0)], [.25, .235, .195, .195], 14, 12) for sx in (-1, 1) for y in (.42, -.56)]
    core = [ball((0, -.08, .82), (.44, .74, .37), 4), ball((0, .45, .80), (.36, .36, .33), 4), tube([(0, .5, .80), (0, .72, .81), (0, .92, .84)], [.32, .29, .25], 12, 9),
        tube([(0, -.60, .76), (0, -.86, .73), (0, -1.05, .77), (0, -1.24, .87)], [.25, .17, .12, .06], 10, 12)]
    body = blend(core + legs, .032, 5, 3600)
    def hide(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
        green = mix(GREEN, GREEN2, smooth(.9, .35, z + .1 * np.sin(v[:, 1] * 9))); foot = smooth(.30, .20, z + .025 * np.sin(np.arctan2(v[:, 0], y) * 23))
        c = mix(green, OLIVE, foot)
        belly = smooth(.25, .55, -n[:, 2] + .55 * smooth(.45, .8, y) * smooth(.20, .06, x)) * (z > .40) * (x < .34)
        return mix(c, '#cfae80', belly)
    k.add(body, hide, 'scales', ['body', 'neck1', 'head', 'tail1', 'tail2', 'tail3'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], fit=True)

    # Leaf scales on shoulders, thighs and neck ----------------------------------
    r = np.random.default_rng(8)
    def scales(spots, bone, size, mirror):
        ms, cs = [], []
        for s, d, w in spots:
            try: p, n = k.on_body(s, d, .008)
            except AssertionError: continue
            if abs(p[0]) < .05 and mirror: continue
            q = leaf(p - unit(w) * size * .3, V(w) + n * .19, n, size * r.uniform(.9, 1.15), size * .92, .16, -.22, .012, 2, (.55, 1.0, .06), thin=True)
            c0 = mix(GREEN, GREEN2, np.clip((.75 - p[2]) * 1.5 + r.uniform(-.15, .25), 0, 1)); c0 = mix(c0, OLIVE, float(smooth(.36, .24, p[2])))
            ms.append(q); cs.append(np.outer(.78 + .42 * q.t, c0))
        k.add(join(ms), np.vstack(cs), 'leaf', bone, mirror=mirror, smooth=40)
    for n, y in (('leg1', .42), ('leg2', -.56)):
        spots = []
        for j, z in enumerate((.26, .36, .46, .56, .66, .76)):
            for i in range(11):
                a = 2 * math.pi * (i + .5 * (j % 2)) / 11; o = V(-math.cos(a), math.sin(a), 0)
                if (o[0] > .45 and z > .40) or (o[0] > -.35 and z > .60): continue
                spots.append((V(-.39, y + .02, z) + o * .6, -o, V(0, 0, -1)))
        scales(spots, ['body', n + '_l_a', n + '_l_b', n + '_l_c'], .155, True)
    for sx in (-1, 1):
        ray = around(0, .80); scales([(*ray(90 - sx * (90 - a), y), V(0, -.75, -.7)) for j, y in enumerate((.60, .69, .78)) for a in range(-22 + 9 * (j % 2), 88, 19)], ['body', 'neck1', 'head'], .17, False)

    # Toes
    for leg, y in (('leg1', .42), ('leg2', -.56)):
        for a in (-60, -20, 20, 60):
            d = rot('z', a + 5) @ V(0, 1, 0); k.add(orb(V(-.40, y + .02, .062) + d * .185, (.056, .078, .070), 9, 7, ('z', a + 5)), grad('z', (0, '#7d4c3c'), (.13, '#b87d62')), 'claw', leg + '_l_c', mirror=True)

    # Head ------------------------------------------------------------------------
    skull = blend([ball((0, .97, .85), (.265, .27, .255), 4), ball((0, 1.08, .81), (.215, .24, .185), 4), tube([(0, 1.08, .85), (0, 1.27, .875), (0, 1.425, .895)], [.19, .128, .088], 12, 8)], .024, 5, 2200)
    k.add(skull, lambda v, n: mix(mix(TAN, TAN2, smooth(.72, .98, v[:, 2])), GREEN2, .9 * smooth(.985, 1.03, v[:, 2] + .03 * np.sin(v[:, 0] * 40) - .25 * np.maximum(v[:, 1] - .98, 0))), 'leaf', ['head', 'neck1'], smooth=True, fit=True)
    old = k._fit(); k._bvh = BVHTree.FromPolygons([tuple(p) for p in skull.v], skull.f)
    k.add(tube([(0, 1.405, .89), (0, 1.435, .897), (0, 1.475, .905), (0, 1.490, .908)], [.084, .102, .098, .066], 14, 8, .88), grad('y', (1.41, '#8f5d70'), (1.49, '#bd8794')), 'leaf', 'head', smooth=True)
    k.add(ball((-.036, 1.490, .915), (.017, .010, .024), 2), '#5d3646', 'skin', 'head', mirror=True)
    p, n = k.on_body((-1.5, 1.115, .925), (1, 0, 0), -.012); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    k.eye(p, unit(n + V(-.05, .35, .05)), .062, ring_color='#a37f63', bulge=.75)
    for sx in (-1, 1):
        smile = [k.on_body((sx * 1.5, y, z), (-sx, 0, 0), .001)[0] for y, z in ((1.35, .835), (1.29, .805), (1.22, .785), (1.17, .787), (1.13, .805))]
        k.add(tube(smile, [.005, .007, .007, .007, .004], 5, 14), '#7a4a3c', 'skin', 'head')
    # fringe of green scales on the crown, sprout
    for i, (x, y) in enumerate(((0, .99), (-.10, .96), (.10, .96), (-.17, .90), (.17, .90), (0, .90), (-.08, .86), (.08, .86))):
        q, n = k.on_body((x, y, 3), (0, 0, -1), .004); lock(k, q, V(x * 2.2, .55 if y > .92 else -.7, -.2), n, .15, .13, (GREEN, GREEN2), 'head', 'leaf', thick=.012, rows=3, curl=.25)
    k.bone('crest1', (0, .93, 1.08), 'head', (0, .90, 1.35))
    for w, L in (((.05, -.15, 1), .30), ((-.75, .20, .62), .25), ((.75, .10, .66), .25), ((-.10, .75, .62), .22), ((.15, -.8, .6), .22)): big_leaf(k, (0, .93, 1.075), w, V(0, .7, .4) - V(w) * .3, L, .125, ['head', 'crest1'], droop=.30)
    # ears
    base, way = V(-.17, .85, .99), V(-.78, -.55, .62)
    m = leaf(base, way, (-.60, .75, .25), .42, .27, -.06, .16, .022, 7, (.34, .80, 1.0, .92, .62, .05)); k.add(m, along(base, base + unit(way) * .46, (0, TAN), (.6, '#bd8262'), (1, '#9c6048')), 'leaf', ['head', 'ear_l'], mirror=True, smooth=40)
    up = unit(V(-.60, .75, .25)); m = leaf(base + unit(way) * .03 + up * .008, way, up, .355, .195, -.06, .13, .006, 6, (.30, .80, 1.0, .90, .58, .05)); k.add(m, along(base, base + unit(way) * .4, (0, '#b5605a'), (.5, '#d98a7c'), (1, '#e6a48e')), 'leaf', ['head', 'ear_l'], mirror=True, smooth=40)
    k._bvh = None

    # Shell of shingles -------------------------------------------------------------
    c0, R = V(0, -.10, .90), V(.44, .74, .36)
    k.add(ball(c0, R * .97, 3), '#4f342c', 'wood', 'body', smooth=True, fit=True)
    seed = 10
    for low, count, L, W, start, lean in ((-.12, 13, .40, .30, .5, .30), (.30, 12, .46, .34, 0, .34), (.72, 9, .46, .34, .5, .30)):
        for i in range(count):
            a = 2 * math.pi * (i + start) / count + r.uniform(-.05, .05); seed += 1
            d = V(math.sin(a) * math.cos(low), math.cos(a) * math.cos(low), math.sin(low))
            if low < 0 and d[1] > .55: continue                                    # room for the neck
            out = unit(d / R); way = V(d[0] * R[0], d[1] * R[1] * 1.15, 0); way = unit(unit(way) * (.55 if low < .5 else .9) + V(0, 0, -.85 if low < .5 else -.45) + V(0, -.32 if d[1] < .3 else .12, 0))
            way = unit(way - out * (way @ out)); at = c0 + d * R * 1.02 - way * L * .42
            board(k, at + out * (.030 if low < 0 else .055 if low < .5 else .075), way + out * lean * .5, out, L * r.uniform(.9, 1.12), W * r.uniform(.88, 1.1), seed, tip=r.uniform(.12, .42))
    # tail: small shingles around it, a fan at the end
    for j, (y, z, rad, count, L) in enumerate(((-.66, .77, .215, 7, .34), (-.84, .75, .155, 6, .30), (-.98, .77, .115, 5, .26))):
        for i in range(count):
            a = 2 * math.pi * (i + .5 * (j % 2)) / count + math.pi / 2; o = V(math.cos(a), 0, math.sin(a)); seed += 1
            board(k, V(0, y, z) + o * rad * .95, V(0, -1, -.05 + .28 * j) + o * (-.10 + .06 * j), o, L, rad * 1.25, seed, ['body', 'tail1', 'tail2'] if j == 0 else ['tail1', 'tail2', 'tail3'], .028, .3, .04, fit=False, cols=4)
    for x, z, L in ((0, .55, .34), (-.42, .42, .32), (.42, .42, .32), (-.75, .14, .28), (.75, .14, .28), (0, .12, .30)):
        seed += 1; board(k, (x * .05, -1.08, .81), (x, -1, z), (-x * .5, .45, 1), L, .15, seed, 'tail3', .026, .55, .0, fit=False, cols=4)
    for w in ((-.5, .3, 1), (.5, .1, 1), (0, -.8, .8)): big_leaf(k, (0, -1.08, .90), w, (0, .8, .4), .17, .08, 'tail3', droop=.25)

    # Garden on the back: leaves and berries ---------------------------------------
    def spot(x, y, lift=.0): return k.on_body((x, y, 3), (0, 0, -1), lift)
    for i, (x, y, s) in enumerate(((0, .28, .25), (0, -.08, .25), (0, -.46, .24))):
        p, n = spot(x, y); k.cover(p, n, s, ('#4c7a45', '#8db35c'), 'body', 24, .10, 30 + i, .7)
    for x, y, wx, wy, L in ((-.20, .30, -1, .35, .32), (.20, .30, 1, .35, .32), (-.16, .16, -1, -.1, .30), (.18, .14, 1, -.1, .30), (-.22, -.55, -1, -.2, .32), (.22, -.55, 1, -.2, .32), (-.14, -.70, -.7, -.8, .30), (.14, -.70, .7, -.8, .30), (0, .42, .2, 1, .26)):
        p, n = spot(x, y, .035); big_leaf(k, p, V(wx, wy, -.08), n, L, .20, droop=.42)
    k.bone('crest2', (0, .36, 1.26), 'body', (0, .42, 1.62)); k.bone('crest3', (0, -.68, 1.12), 'body', (0, -.80, 1.36))
    p, _ = spot(0, .42)
    for w, L, W in (((-.30, .75, .75), .50, .22), ((.10, .0, 1), .50, .22)): big_leaf(k, p, w, V(-1, -.25, .3), L, W, ['body', 'crest2'], droop=.42)
    for x in (-1, 1):
        q, _ = spot(x * .22, .44)
        for w, L in (((x * .9, .5, .75), .27), ((x * -.1, .9, .8), .24)): big_leaf(k, q, w, V(-w[0] * .5, -w[1] * .5, .8), L, .12, ['body', 'crest2'], droop=.45)
        q, _ = spot(x * .16, -.72)
        for w, L in (((x * .8, -.5, .8), .30), ((x * .1, -.9, .8), .26)): big_leaf(k, q, w, V(-w[0] * .5, -w[1] * .5, .8), L, .13, ['body', 'crest3'], droop=.45)
    berries = [(-.13, .42, .058, 0), (-.05, .45, .052, .01), (-.10, .36, .055, .055), (.10, .43, .058, 0), (.16, .36, .052, 0), (.05, .47, .045, .0), (.03, .38, .055, .06),
               (-.10, -.66, .060, 0), (0, -.70, .062, 0), (.10, -.66, .060, 0), (-.05, -.76, .055, 0), (.06, -.77, .055, 0), (0, -.66, .056, .085), (-.06, -.71, .050, .085), (.07, -.72, .050, .08), (-.20, -.62, .046, 0), (.20, -.62, .046, 0)]
    for x, y, s, up_ in berries:
        q, n = spot(x, y, .030 + s * .6); q = q + V(0, 0, up_)
        k.add(orb(q, s, 11, 9), grad('z', (q[2] - s, '#9b2447'), (q[2] + s, '#d8506f')), 'claw', ['body', 'crest2' if y > 0 else 'crest3'], smooth=True)
        k.add(orb(q + unit(V(x * 2, .35 if y > 0 else -.35, .8)) * s * .96, s * .16, 4, 4), '#6d1c33', 'skin', ['body', 'crest2' if y > 0 else 'crest3'])

    # Saddle: a wooden frame ----------------------------------------------------------
    top = V(0, -.17, 1.50)
    k.sockets(top, top + V(-.17, .42, .23), (-.55, -.06, 1.07), 'body', (0, 1.66, .78), 'head', (0, .95, 1.42))
    k.layer = 'saddle'
    k.seat(top, .60, .44, .40, shell=LEATHER, rim=BEAM, panel=LEATHER, emblem='leaves', caps=GOLD, lean=17)
    zf = top[2] - .125
    for sx in (-1, 1):
        k.add(box((sx * .255, -.17, zf), (.030, .43, .032), .008, segments=1), BEAM, 'wood', 'body')
        for y in (.26, -.60): k.add(box((sx * .255, y, zf), (.040, .045, .042), .010, segments=1), GOLD if y > 0 else lighter(BEAM, 1.15), 'metal' if y > 0 else 'wood', 'body')
        for y in (.10, -.44):
            p, n = k.on_body((sx * .24, y, 3), (0, 0, -1), -.03); k.add(tube([p, V(sx * .25, y, zf)], .034, 7, 3), BEAM, 'wood', 'body')
    for y in (.18, -.50): k.add(box((0, y, zf - .005), (.25, .028, .026), .008, segments=1), BEAM, 'wood', 'body')
    k.handle((-.235, .25, zf + .03), (.235, .25, zf + .03), .27, (0, .10, 1), .028, grip=LEATHER, wood=BEAM, bone='body')
    P, O = k.loop((0, -.12, .85), (0, 1, 0), 62, 478, 44, .012)
    k.strap(P, O, .125, .016, LEATHER, EDGE)
    for a in (22, 158): Q, W_ = k.loop((0, -.12, .85), (0, 1, 0), a - 1, a + 1, 3, .03); k.buckle(Q[1], W_[1], np.cross(W_[1], V(0, 1, 0)), .075)
    for sx in (-1, 1):
        q = V(sx * .55, -.06, 1.24); g, n = k.on_body(*around(-.06, .85)(90 - sx * 38), .03)
        k.strap([g, (g + q) / 2 + V(sx * .01, 0, .02), q + V(0, 0, .01), q - V(0, 0, .02)], [n, n, V(sx, 0, .3), V(sx, 0, 0)], .05, bone='body', color=LEATHER, edge=EDGE); k.stirrup(q, .05, 'body', side=sx)

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(box((sx * .255, -.60, zf), (.044, .030, .046), .008, segments=1), GOLD, 'metal', 'body')
        for y in (.03, -.32): k.add(box((sx * .258, y, zf), (.036, .035, .038), .006, segments=1), GOLD, 'metal', 'body')
        Q, W_ = k.loop((0, -.12, .85), (0, 1, 0), 180 if sx < 0 else 0, 181 if sx < 0 else 1, 3, .03); fr = V(sx, 0, 0)
        Q, W_ = k.loop((0, -.12, .85), (0, 1, 0), 206 if sx < 0 else 334, 207 if sx < 0 else 335, 3, .026); k.buckle(Q[1], W_[1], np.cross(W_[1], V(0, 1, 0)), .072, emblem=True)
    k.add(tube([top + V(-.12, -.40, .40), top + V(0, -.41, .435), top + V(.12, -.40, .40)], .036, 7, 7), GOLD, 'metal', 'seat', smooth=True)
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem((sx * .297, .26, zf), (sx, 0, 0), (0, 0, 1), .030, '#8df06a', 'body'); k.gem((sx * .294, -.32, zf), (sx, 0, 0), (0, 0, 1), .026, '#8df06a', 'body')
    k.gem(top + V(0, -.375, .425), (0, .9, .3), (0, 0, 1), .040, '#8df06a', 'seat')

    k.layer = 'armor'
    ray = around(0, .80); cells = []
    for sx in (-1, 1):
        for a0, a1, y0, y1 in ((-6, 46, .59, .80),):
            cells.append(lambda u, v, sx=sx, a0=a0, a1=a1, y0=y0, y1=y1: ray(90 - sx * (90 - a0 - (a1 - a0) * u), y0 + (y1 - y0) * (v - .25 * abs(u * 2 - 1) * v)))
    plates(k, cells, '#8d8578', lift=.030, bone=['body', 'neck1'])

    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.52, .98), (-sx, 0, 0), .01); o = unit(V(sx, -.10, .06)); p = V(sx * max(abs(p[0]), .50), -.52, .98)
        k.bag(p, o, (0, 0, 1), (.28, .30, .15), LEATHER, 'body', buckle=False); k.buckle(p + o * .165 + V(0, 0, -.02), o, (0, 0, 1), .032, bone='body'); k.leaves(p + o * .155 + V(0, 0, -.10), o, (0, 0, 1), .06, 'body')
        k.strap([V(sx * .27, -.52, zf), V(sx * .40, -.52, zf - .06), p + o * .06 + V(0, 0, .15)], [V(0, 0, 1), V(sx * .6, 0, .8), V(sx, 0, .5)], .06, bone='body', color=LEATHER, edge=EDGE)
    # axe on the left, rope on both sides
    a, b = V(-.585, -.27, .80), V(-.560, -.31, 1.24); w = unit(b - a); o = V(-1, 0, .05)
    k.add(tube([a, (a + b) / 2 + V(-.008, 0, 0), b], [.026, .021, .023], 8, 7), BEAM, 'wood', 'body', smooth=True)
    k.add(tube([a + w * .03, a + w * .16], .029, 8, 4), LEATHER, 'leather', 'body', smooth=True); k.add(ring(a + w * .17, w, .027, .009, 9, 4), GOLD, 'metal', 'body'); k.add(ring(a + w * .02, w, .027, .009, 9, 4), GOLD, 'metal', 'body')
    blade = [(-.045, -.050, .024), (-.045, .045, .024), (.05, -.045, .022), (.05, .045, .022), (.155, -.105, .003), (.170, .0, .003), (.155, .095, .003), (.09, -.055, .014), (.09, .055, .014)]
    fr = np.eye(4); fr[:3, 0], fr[:3, 1], fr[:3, 2], fr[:3, 3] = V(0, 1, 0) - w * w[1], w, o, b - w * .045
    k.add(hull([(x, y, z * s) for x, y, z in blade for s in (-1, 1)], .003).at(fr), lambda v, n: mix('#6f7278', '#d5dbe0', smooth(-.30 + .06, -.30 + .15, v[:, 1])), 'metal', 'body', smooth=25)
    k.strap([V(-.27, -.29, zf), V(-.42, -.29, zf - .04), a + w * .27 + o * .03], [V(0, 0, 1), V(-.6, 0, .8), V(-1, 0, .3)], .045, bone='body', color=LEATHER, edge=EDGE); k.add(ring(a + w * .26, w, .032, .010, 9, 4), LEATHER, 'leather', 'body')
    for sx, y in ((-1, -.385), (1, -.30)):
        for i in range(2):
            c = V(sx * (.600 + .012 * i), y + .012 * i, .98 - .012 * i); k.add(ring(c, (sx, .10 * (i - 1), .05), .062 + .006 * i, .012, 16, 5, 1.75, (0, 0, 1)), ('#cfa468', '#bf9257', '#d8b27a')[i], 'rope', 'body', smooth=True)
        k.add(tube([V(sx * .53, y, 1.12), V(sx * .640, y, 1.10), V(sx * .645, y, 1.06), V(sx * .60, y, 1.05)], .012, 5, 8), LEATHER, 'leather', 'body')
    k.roll((-.27, -.665, zf + .10), (.27, -.665, zf + .10), .085, '#6f8257'); 
    for sx in (-1, 1): k.strap([V(sx * .20, -.57, zf + .02), V(sx * .20, -.60, zf + .03), V(sx * .20, -.655, zf + .012)], V(0, 0, 1), .045, bone='body', color=LEATHER, edge=EDGE)
    k.layer = 'decor'
    for sx in (-1, 1):
        k.lantern((sx * .30, .27, zf + .02), .042, '#ffd56a', 'body', hook=.03)
        P, O = k.loop((0, .16, .85), (0, 1, 0), 156 if sx < 0 else 24, 157 if sx < 0 else 25, 3, .03); k.banner(P[1], O[1], (0, 0, 1), (.13, .24), '#5d7f45', bone='body')
        k.rein([V(sx * .21, .29, zf + .20), V(sx * .36, .46, zf - .10), V(sx * .33, .72, 1.02), V(sx * .285, .96, .84)], .010, LEATHER, ['body', 'neck1', 'head'])
