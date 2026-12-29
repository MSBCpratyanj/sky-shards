from kit import *

WOOL, SHADE, CREAM_, DUSK, HORN, HOOF = '#c9a6d6', '#9c7fb8', '#e6d8cb', '#b9a49c', '#2f7d7e', '#43353c'
WINE, HIDE_ = '#7d4152', '#5e3c33'

def build(k):
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.30, 1.30), 'root', (0, .20, 1.38)); k.bone('chest', (0, .40, 1.42), 'body', (0, .80, 1.45))
    k.bone('neck1', (0, .84, 1.44), 'chest'); k.bone('head', (0, 1.08, 1.46), 'neck1', (0, 1.60, 1.36)); k.bone('jaw', (0, 1.38, 1.20), 'head', (0, 1.80, 1.14)); k.bone('eye_l', (-.32, 1.52, 1.50), 'head')
    k.bone('ear_l', (-.36, 1.24, 1.42), 'head', (-.78, 1.12, 1.30))
    TAIL = [V(0, -1.32, 1.42), V(0, -1.55, 1.22), V(0, -1.64, .98), V(0, -1.68, .74)]
    k.chain(['tail1', 'tail2', 'tail3'], TAIL, 'body')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.38, .56, 1.02), (-.42, .63, .58), (-.42, .56, .16), (-.42, .80, .06)], 'chest')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.36, -.80, 1.02), (-.42, -.68, .60), (-.43, -.86, .16), (-.43, -.62, .06)], 'body')

    # Skin: hindquarters, legs and face ------------------------------------
    parts = [ball((0, -.72, 1.24), (.58, .62, .60), 4), ball((0, .10, 1.32), (.60, .85, .58), 4), tube([(0, .6, 1.40), (0, 1.1, 1.44)], [.46, .34], 12, 6)]
    for x in (-1, 1):
        parts += [tube([(x * .36, .54, 1.05), (x * .41, .60, .72), (x * .42, .61, .50), (x * .42, .57, .30), (x * .42, .56, .12)], [.30, .245, .205, .195, .225], 14, 14),
            tube([(x * .32, -.78, 1.10), (x * .40, -.72, .80), (x * .43, -.70, .56), (x * .43, -.82, .34), (x * .43, -.86, .12)], [.38, .30, .205, .185, .215], 14, 14)]
    body = blend(parts, .045, 5, 3000)
    face = blend([ball((0, 1.30, 1.46), (.355, .36, .335), 4), ball((0, 1.56, 1.30), (.295, .27, .235), 4), ball((0, 1.68, 1.22), (.225, .20, .165), 3), ball((-.17, 1.42, 1.27), (.19, .24, .17), 3), ball((.17, 1.42, 1.27), (.19, .24, .17), 3)], .032, 5, 1900)
    legs = [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']
    def hide(v, n): return mix(mix(DUSK, CREAM_, smooth(-.9, .5, n[:, 2] + .5 * n[:, 1])), rgb('#d8bfae'), .35 * smooth(1.0, .3, v[:, 2]))
    k.add(body, hide, 'feather', ['body', 'chest', 'neck1'] + legs, fit=True, smooth=True)
    k.add(face, lambda v, n: mix(mix('#d3bfb0', CREAM_, smooth(-.7, .4, n[:, 2] + .4 * n[:, 1])), rgb('#f0e4d6'), .6 * smooth(1.45, 1.75, v[:, 1])), 'feather', ['head'], smooth=True)

    # Wool: heaps of lumps melted together ----------------------------------
    r = np.random.default_rng(12)
    def wool(lumps, tris, bones, voxel=.040, fit=True, cream=None):
        C = np.array([l[0] for l in lumps]); R = np.array([l[1] for l in lumps]); T = r.uniform(.88, 1.14, len(lumps))
        m = blend([ball(c, V(1, 1, .92) * q, 3) for c, q in lumps], voxel, 1, tris, symmetric=False)
        D = np.linalg.norm(m.v[:, None] - C[None], axis=2) - R[None]; near = np.argsort(D, 1)[:, :2]; gap = np.take_along_axis(D, near, 1); t = T[near[:, 0]]
        def col(v, n):
            seam = smooth(.055, .0, gap[:, 1] - gap[:, 0]); c = mix(mix(SHADE, WOOL, smooth(-.75, .55, n[:, 2] + .25 * n[:, 1])), rgb('#dcbbe0'), .55 * smooth(.4, 1, n[:, 2])) * t[:, None]
            c = mix(c, c * np.array([.62, .55, .72]), .65 * seam)
            return c if cream is None else mix(c, rgb(CREAM_) * t[:, None], cream(v))
        k.add(m, col, 'cloth', bones, smooth=True, fit=fit)
    def shell(center, half, count, size, keep, twist=0):
        out = []
        for i in range(count):
            z = 1 - 2 * (i + .5) / count; a = i * 2.39996 + twist; d = V(math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z); p = V(center) + d * V(half)
            if keep(p, d): out.append((p + r.normal(0, .015, 3), r.uniform(*size)))
        return out
    mane = shell((0, .42, 1.42), (.62, .64, .54), 42, (.225, .275), lambda p, d: d[1] < .93 and not (p[2] < 1.02 and p[1] < .50) and p[2] > .84)
    mane += shell((0, .92, 1.34), (.40, .27, .46), 19, (.165, .205), lambda p, d: d[1] > -.2)                       # breast
    mane += [(V(x, y, z), q) for x, y, z, q in ((-.24, .62, 1.96, .21), (.24, .62, 1.96, .21), (0, .74, 1.96, .20), (0, .45, 1.99, .20))]
    ridge = [(V(x, y, z), q) for y, z, w, q in ((-.10, 1.74, .42, .235), (-.40, 1.73, .42, .235), (-.70, 1.66, .38, .235), (-.99, 1.54, .28, .22)) for x in (-w, 0, w)]
    ridge += [(V(sx * x, y, z), q) for sx in (-1, 1) for x, y, z, q in ((.60, -.14, 1.50, .22), (.585, -.44, 1.50, .19), (.575, -.06, 1.20, .215), (.58, .24, 1.04, .21), (.54, .58, .95, .20), (.56, .40, .82, .155), (.55, .02, .96, .15))]
    rear = [(V(x, y, z), q) for x, y, z, q in ((-.16, -1.22, 1.50, .19), (.16, -1.22, 1.50, .19), (0, -1.36, 1.56, .18), (0, -1.42, 1.36, .18), (-.15, -1.34, 1.36, .15), (.15, -1.34, 1.36, .15), (0, -1.20, 1.36, .20))]
    low = lambda v: smooth(1.10, .93, v[:, 2]) * (np.abs(v[:, 0]) > .30)
    wool(mane + ridge, 4800, ['body', 'chest', 'neck1'], cream=low); wool(rear, 900, ['body', 'tail1'], .036)
    crown = shell((0, 1.17, 1.66), (.34, .32, .27), 19, (.165, .200), lambda p, d: d[2] > -.15 and not (p[1] > 1.32 and p[2] < 1.66))
    crown += [(V(x, y, z), q) for x, y, z, q in ((-.10, 1.49, 1.72, .135), (.12, 1.48, 1.73, .13), (0, 1.555, 1.60, .105), (-.21, 1.43, 1.66, .10), (.21, 1.43, 1.66, .10), (-.33, 1.02, 1.50, .16), (.33, 1.02, 1.50, .16), (-.30, 1.00, 1.28, .16), (.30, 1.00, 1.28, .16))]
    wool(crown, 2200, ['head'], .032, fit=False)
    ball_ = [(TAIL[3] + d * .125, .130) for d in (V(math.sqrt(1 - z * z) * math.cos(i * 2.4), math.sqrt(1 - z * z) * math.sin(i * 2.4), z) for i, z in enumerate(np.linspace(.9, -.9, 11)))]
    wool(ball_, 800, ['tail3'], .030, fit=False)
    k.add(tube([V(0, -1.40, 1.36), V(0, -1.55, 1.20), TAIL[2], TAIL[3]], [.060, .050, .042, .050], 7, 9), '#a992bd', 'feather', ['tail1', 'tail2', 'tail3'], smooth=True)

    # Horns, ears, face ------------------------------------------------------
    line = curve([V(-.22, 1.28, 1.64), V(-.50, 1.36, 1.56), V(-.76, 1.36, 1.66), V(-.87, 1.30, 1.90), V(-.80, 1.24, 2.14), V(-.68, 1.21, 2.27)], 31); t = np.linspace(0, 1, 31)
    rad = np.interp(t, [0, .3, .6, .85, 1], [.155, .158, .125, .058, .006]) * (1 + np.where(t < .85, .060 * (np.arange(31) % 4 == 0), 0))
    horn = tube(line, list(rad), 10, 40); k.add(horn, mix(mix('#1f5f66', HORN, smooth(0, .3, horn.t)), rgb('#5fa69c'), .7 * smooth(.45, 1, horn.t)) * (1 - .22 * (np.sin(horn.t * 30 * math.pi / 2 + 1.57) > .75))[:, None], 'claw', 'head', mirror=True, smooth=True)
    b, w, up = V(-.30, 1.26, 1.43), unit(V(-.92, -.10, -.26)), unit(V(-.10, .80, .45)); prof = (.42, .85, 1.0, .88, .55, .05)
    e = leaf(b, w, up, .54, .27, .10, .35, .05, 7, prof); k.add(e, CREAM_, 'feather', 'ear_l', mirror=True, smooth=50)
    e = leaf(b + w * .07 + up * .010, w, up, .42, .18, .10, .35, .010, 7, prof); k.add(e, mix('#c9757a', '#eda598', e.t), 'skin', 'ear_l', mirror=True, smooth=50)
    hit = lambda s, d, m=face: _hit(m, s, d)
    p, n = hit((-1, 1.545, 1.475), (1, 0, 0)); p = p - n * .022; k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1); o = unit(n + V(-.15, .45, .05)); fr = frame(p, o, (0, 0, 1)); q = .076
    k.add(ball((0, 0, -.006), (q * 1.28, q * 1.16, q * .60), 2).at(fr), '#a8938c', 'skin', 'eye_l', mirror=True)
    k.add(ball((0, 0, 0), (q, q * .95, q * .68), 3).at(fr), '#17151c', 'eye', 'eye_l', mirror=True)
    for x, y, s in ((.28, .36, .24), (-.28, -.30, .10)): k.add(ball((q * x, q * y, q * .60), (q * s, q * s, q * .10), 2).at(fr), '#ffffff', 'eye', 'eye_l', glow=.35, mirror=True)
    k.add(tube([p + fr[:3, :3] @ V(q * 1.25 * math.cos(a), q * 1.12 * math.sin(a), q * .30) for a in np.linspace(.15, 3.0, 7)], [.006, .016, .020, .022, .020, .016, .006], 6, 14), '#cdb9ac', 'feather', 'head', mirror=True, smooth=True)
    p, n = hit((0, 3, 1.335), (0, -1, 0)); nose = blend([ball(p + V(0, -.018, .012), (.105, .048, .050), 3), ball(p + V(0, -.006, -.030), (.050, .040, .040), 3)], .014, 3, 420)
    k.add(nose, '#5b3b3f', 'skin', 'head'); k.add(ball(p + V(-.052, .022, .006), (.020, .012, .013), 1), '#2f1e24', 'skin', 'head', mirror=True)
    lip = [hit((x, 3, 1.150 - 1.1 * x * x), (0, -1, 0))[0] for x in np.linspace(-.15, .15, 11)]
    k.add(tube(lip, .0085, 5, 22), '#7a5a55', 'skin', 'head'); k.add(tube([hit((0, 3, z), (0, -1, 0))[0] for z in (1.295, 1.22, 1.15)], .0075, 5, 5), '#7a5a55', 'skin', 'head')

    # Shaggy locks above the cloven hooves ------------------------------------
    for leg, x, y in (('leg1', -.42, .56), ('leg2', -.43, -.86)):
        for row, (z, L, R, N) in enumerate(((.60, .26, .190, 7), (.47, .27, .185, 8), (.35, .25, .200, 9))):
            for i in range(N):
                a = (i + .5 * row + r.uniform(-.2, .2)) * 2 * math.pi / N; d = V(math.cos(a), math.sin(a), 0); c = V(x, y + ((.03 if row else .06) if leg == 'leg1' else (.05, .12, .16)[2 - row]), z + r.uniform(-.03, .03))
                m = leaf(c + d * R, unit(V(0, 0, -1) + d * (.10 + .10 * row) + V(r.uniform(-.2, .2), 0, 0)), d, L * r.uniform(.8, 1.2), .15, .02, -.35, .022, 2, (.7, 1, .95, .6, .05)); k.add(m, mix('#d6c5b7', '#eee2d5', m.t) * r.uniform(.96, 1.03), 'feather', [leg + '_l_b', leg + '_l_c'], mirror=True)
        for sx in (-1, 1):
            pts = [(sx * .012 + sx * a, b, c) for a, b, c in ((0, -.20, 0), (.19, -.16, 0), (.225, .06, 0), (.15, .30, 0), (.02, .27, 0), (0, -.17, .20), (.165, -.13, .20), (.175, .05, .21), (.11, .19, .19), (.01, .17, .19))]
            k.add(hull(pts, .018).move((x, y + .01, .004)), HOOF, 'claw', leg + '_l_c', mirror=True, smooth=30)

    for sx in (-1, 1):                                                              # long hair on the hindquarters
        side = 'l' if sx < 0 else 'r'
        for i in range(26):
            a = r.uniform(-.75, 1.45); z = r.uniform(.72, 1.42); d = V(math.cos(a), -math.sin(a), 0); h = _hit(body, V(sx * .10, -.74, z) + d * V(sx, 1, 1) * 2, -d * V(sx, 1, 1)); p, n = h
            m = leaf(p - n * .012, unit(V(0, 0, -1) + n * .16), n, r.uniform(.24, .34), r.uniform(.15, .21), .03, -.25, .022, 2, (.55, .95, 1, .7, .05)); k.add(m, mix('#d3c1b4', '#efe3d6', m.t) * r.uniform(.95, 1.04), 'feather', ['body', f'leg2_{side}_a', f'leg2_{side}_b'])

    # A little rock with crystals grows on the left flank ------------------------
    p, n = k.on_body((-3, .30, 1.60), (1, 0, 0), .02)
    for i, (y, z, s) in enumerate(((0, 0, .15), (.17, -.02, .10), (-.17, .02, .11), (.08, -.11, .10), (-.08, -.12, .11), (.10, .10, .09), (-.10, .11, .09))): k.add(rock(p + V(.02, y, z), (s * .95, s * 1.1, s * .95), i, 12, .012), ['#6f6070', '#85727f', '#5f5262'][i % 3], 'stone', ['body', 'chest'])
    for y, z, w, L, q in ((.0, .04, (-.55, -.10, 1), .46, .075), (.11, .03, (-.6, .45, .9), .27, .055), (-.12, .02, (-.6, -.75, .7), .29, .055), (-.03, -.03, (-1, -.15, .5), .19, .045)):
        m = crystal(p + V(-.05, y, z), w, L, q); k.add(m, mix('#3fb7bd', '#a6f7ee', m.t), 'crystal', ['body', 'chest'], glow=.15 + .35 * m.t)

    # The whole head a little larger, about the nape
    c, s = V(0, 1.02, 1.46), 1.15; own = {'head', 'jaw', 'ear_l', 'ear_r', 'eye_l', 'eye_r'}
    for part in k.parts:
        if set(part['weights']) <= own: part['mesh'].v = c + (part['mesh'].v - c) * s
    for b in own:
        if b != 'head': k.bones[b]['at'] = c + (k.bones[b]['at'] - c) * s
        if k.bones[b]['tail'] is not None: k.bones[b]['tail'] = c + (k.bones[b]['tail'] - c) * s

    # Heavy cargo saddle ----------------------------------------------------------
    seat = V(0, -.34, 2.15); axis = (0, 1, 0)
    k.sockets(seat, seat + V(-.18, .46, .24), (-.52, -.12, 1.78), 'body', (0, 2.12, 1.10), 'head', (0, 1.25, 2.30))
    k.layer = 'saddle'
    k.seat(seat, .70, .56, .44, color=WINE, shell='#4a2c30', rim=GOLD, rim_kind='metal', panel=WINE, emblem=None, caps=GOLD, sag=.07)
    k.add(hull([seat + V(x, y, z) for x, y, z in ((-.22, .34, -.12), (.22, .34, -.12), (-.22, -.34, -.12), (.22, -.34, -.12), (-.30, .32, -.32), (.30, .32, -.32), (-.30, -.34, -.32), (.30, -.34, -.32))], .03), '#4a2c30', 'leather', 'body')
    k.handle(seat + V(-.20, .42, -.12), seat + V(.20, .42, -.12), .32, (0, .10, 1), .034)
    ys, angles = np.linspace(.10, -.74, 6), np.linspace(168, 12, 15); rows = [k.loop((0, y, 1.45), axis, 0, 354, 60, .035) for y in ys]       # leather blanket
    grid = np.array([[np.array([np.interp(a, np.linspace(0, 354, 60), P[:, c]) for c in range(3)]) for a in angles] for P, O in rows]); n = len(angles)
    v = np.concatenate([grid.reshape(-1, 3), (V(0, 0, 1.45) + (grid.reshape(-1, 3) - V(0, 0, 1.45)) * V(.975, 1, .975))])
    f = [(i * n + j, i * n + j + 1, i * n + n + j + 1, i * n + n + j) for i in range(5) for j in range(n - 1)]; f = [q[::-1] for q in f] + [tuple(a + 6 * n for a in q) for q in f]
    k.add(M(v, f), HIDE_, 'leather', 'skin', smooth=True)
    edge = [grid[i][0] for i in range(6)] + [grid[5][j] for j in range(1, n)] + [grid[i][n - 1] for i in range(4, -1, -1)] + [grid[0][j] for j in range(n - 2, -1, -1)]
    k.add(tube(edge, .020, 5, 70), '#8a5c48', 'leather', 'skin', smooth=True)
    k.girth((0, -.20, 1.35), axis, 150, 390, .13, .040, 34)
    P, O = k.loop((0, .42, 1.42), (0, .74, .67), 0, 354, 60, .035); k.strap(P, O, .125, .020, closed=True)                                    # breast collar, one band around the shoulders
    for a in (208, 332):
        Q, W = k.loop((0, .42, 1.42), (0, .74, .67), a - 3, a + 3, 3, .055); k.buckle(Q[1], W[1], Q[2] - Q[0], .105, GOLD)
    for sx in (-1, 1):                                                                                                                       # steps for the feet
        k.strap([(sx * .30, -.12, 2.03), (sx * .45, -.12, 1.98), (sx * .56, -.12, 1.84), (sx * .58, -.12, 1.76)], [(sx * .3, 0, 1), (sx * .6, 0, .8), (sx, 0, .3), (sx, 0, 0)], .07, .014, bone='body')
        k.add(box((sx * .57, -.12, 1.745), (.085, .105, .014), .006), GOLD, 'metal', 'body'); k.add(box((sx * .57, -.12, 1.764), (.070, .090, .008), .004, segments=1), DARK, 'leather', 'body')

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([seat + V(sx * .20, .42, -.12), seat + V(sx * .31, .36, -.17), seat + V(sx * .325, .10, -.15), seat + V(sx * .33, -.15, -.13), seat + V(sx * .30, -.36, -.03)], .026, 6, 16), GOLD, 'metal', 'seat', smooth=True)
        Q, W = k.loop((0, -.20, 1.35), axis, 199 if sx < 0 else -21, 201 if sx < 0 else -19, 3, .06); k.buckle(Q[1], W[1], (0, 0, 1), .105, GOLD)
        for a in (232, 252):
            a = a if sx < 0 else 540 - a; Q, W = k.loop((0, .42, 1.42), (0, .74, .67), a - 1, a + 1, 3, .045); k.add(box((0, 0, .008), (.075, .020, .016), .006, segments=1).at(frame(Q[1], W[1], Q[2] - Q[0])), GOLD, 'metal', 'skin')
        for y in (.02, -.62): Q, W = k.loop((0, y, 1.45), axis, 118 if sx < 0 else 60, 120 if sx < 0 else 62, 3, .05); k.add(ring(Q[1] + W[1] * .012, W[1], .050, .015, 12, 5), GOLD, 'metal', 'skin', smooth=True)
    Q, W = k.loop((0, .42, 1.42), (0, .74, .67), 268, 272, 3, .052); gp, gn = Q[1], W[1]
    k.add(slab([(x * .135, y * .19) for x, y in ((0, 1), (.62, .55), (1, 0), (.62, -.55), (0, -1), (-.62, -.55), (-1, 0), (-.62, .55))], .022, .007).at(frame(gp, gn, (0, 0, 1))), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    k.gem(gp + gn * .022, gn, (0, 0, 1), .098, '#62dbe8')
    for sx in (-1, 1):
        k.gem(seat + V(sx * .30, .39, -.05), (sx, .5, 0), (0, 0, 1), .045, '#62dbe8', 'seat')
    k.layer = 'armor'
    for i, y in enumerate((.36, .56, .76)):                                       # bands of metal over the hump in front of the rider
        P, O = k.loop((0, y, 1.45), axis, 38 + 5 * i, 142 - 5 * i, 13, .030); k.strap(P, O, .185, .024, '#7f7390', GOLD, ['chest', 'body', 'neck1'], 'metal')
        for j in (1, 6, 11): k.add(ball(P[j] + O[j] * .028, (.020, .020, .020), 1), GOLD, 'metal', ['chest', 'body', 'neck1'], smooth=True)
    k.layer = 'bags'
    c = V(0, -1.02, 1.955); hx, hy, hz = .36, .215, .15
    base = [k.on_body((x, c[1] + y, 4), (0, 0, -1))[0] for x in (-.2, .2) for y in (-.12, .12)]
    k.add(box(c - V(0, 0, hz + .015), (hx * 1.02, hy * 1.02, .018), .006, segments=1), WOOD, 'wood', 'body')
    for q in base: k.add(tube([q - V(0, 0, .06), V(q[0], q[1], c[2] - hz)], .030, 6, 2), WOOD, 'wood', 'body')
    for i in range(3):
        z = c[2] - hz + .055 + i * .098
        for s in (-1, 1): k.add(box((0, c[1] + s * hy, z), (hx + .02, .014, .036), .006, segments=1), WOOD, 'wood', 'body'); k.add(box((s * hx, c[1], z), (.014, hy + .02, .036), .006, segments=1), lighter(WOOD, .88), 'wood', 'body')
    for sx in (-1, 1):
        for sy in (-1, 1): k.add(box((sx * (hx - .025), c[1] + sy * (hy - .025), c[2]), (.022, .022, hz + .025), .005, segments=1), lighter(WOOD, .7), 'wood', 'body')
        for sy in (-1, 1): k.add(tube([(sx * .20, c[1] + sy * (hy + .022), c[2] + hz + .03), (sx * .205, c[1] + sy * (hy + .030), c[2]), (sx * .20, c[1] + sy * (hy + .022), c[2] - hz - .02)], .014, 5, 5), '#c49a63', 'rope', 'body', smooth=True)
    k.add(box(c + V(0, 0, .02), (hx * .95, hy * .93, .08), .02, segments=1), '#2f5a56', 'cloth', 'body')
    for x, y, w, L, q in ((0, 0, (0, .05, 1), .36, .065), (-.13, .03, (-.4, .1, 1), .25, .05), (.14, -.02, (.45, 0, 1), .27, .052), (-.23, -.04, (-.6, -.2, 1), .20, .042), (.24, .05, (.6, .2, 1), .20, .042), (.05, .10, (.1, .5, 1), .20, .042)):
        m = crystal(c + V(x, y, .07), w, L, q); k.add(m, mix('#3fb7bd', '#a6f7ee', m.t), 'crystal', 'body', glow=.15 + .35 * m.t)
    k.layer = 'decor'
    for sx in (-1, 1):
        k.lantern((sx * (hx + .055), c[1] + .10, c[2] - .02), .085, '#ffd56a', 'body', hook=.05); k.add(tube([(sx * hx, c[1] + .10, c[2] + .02), (sx * (hx + .055), c[1] + .10, c[2] - .02)], .014, 5, 3), GOLD, 'metal', 'body')
        Q, W = k.loop((0, -.42, 1.45), axis, 131 if sx < 0 else 47, 133 if sx < 0 else 49, 3, .060); Q2, W2 = k.loop((0, -.42, 1.45), axis, 171 if sx < 0 else 7, 173 if sx < 0 else 9, 3, .060)
        top, end = Q[1], Q2[1]; outw = unit(np.cross(V(0, 1, 0), end - top)); outw = outw if outw[0] * sx > 0 else -outw; top = top + outw * .035
        size = (.36, float(np.linalg.norm(end - top)) + .10); fr = frame(top, outw, top - end); w, h = size[0] / 2, size[1]
        k.add(slab([(-w, 0), (-w, -h * .74), (0, -h), (w, -h * .74), (w, 0)], .012, .004).at(fr), GOLD, 'metal', 'body')
        k.add(slab([(-w * .84, -.02), (-w * .84, -h * .69), (0, -h * .92), (w * .84, -h * .69), (w * .84, -.02)], .018, .004).at(fr), WINE, 'cloth', 'body')
        cloud = [(-.095, -.02), (-.11, .03), (-.07, .065), (-.035, .05), (-.03, .10), (.02, .125), (.06, .10), (.055, .06), (.10, .055), (.115, .01), (.08, -.02), (-.095, -.02)]
        k.add(tube([(x, y - h * .42, .021) for x, y in cloud], .010, 5, 40).at(fr), '#f3dfcf', 'cloth', 'body', smooth=True)
        k.add(tube([(.012 + .032 * math.cos(a) * (1 - a / 9), .035 + .032 * math.sin(a) * (1 - a / 9) - h * .42, .021) for a in np.linspace(0, 6, 9)], .008, 5, 16).at(fr), '#f3dfcf', 'cloth', 'body', smooth=True)

    # Everything a little shorter from nose to tail
    for part in k.parts: part['mesh'].v = part['mesh'].v * V(1, .92, 1)
    for b in k.bones.values():
        b['at'] = b['at'] * V(1, .92, 1)
        if b['tail'] is not None: b['tail'] = b['tail'] * V(1, .92, 1)

def _hit(m, start, way):
    """Where a ray meets one mesh."""
    t = getattr(m, 'tree', None)
    if t is None: t = m.tree = BVHTree.FromPolygons([tuple(p) for p in m.v], m.f)
    p, n, _, _ = t.ray_cast(Vector(tuple(V(start))), Vector(tuple(unit(way)))); n = V(tuple(n)); return V(tuple(p)), n if n @ unit(way) < 0 else -n
