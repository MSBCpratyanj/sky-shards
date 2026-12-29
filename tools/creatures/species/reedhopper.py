from kit import *

GREEN, DEEP, SAND, TOE, CORAL, SPOT = '#62a88f', '#2b7369', '#ecd9c2', '#e8b69e', '#ee7a72', '#9af7dc'
WINE, FLAP = '#6e3c4c', '#5c4450'

def build(k):
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.25, .76), 'root', (0, .15, .80)); k.bone('chest', (0, .22, .82), 'body', (0, .45, .90))
    k.bone('head', (0, .52, .98), 'chest', (0, 1.0, 1.10)); k.bone('jaw', (0, .62, .94), 'head', (0, 1.10, .96)); k.bone('eye_l', (-.34, .80, 1.36), 'head')
    L1 = [V(-.29, .44, .72), V(-.54, .24, .50), V(-.53, .52, .13)]; L2 = [V(-.26, -.60, .82), V(-.55, -.20, .56), V(-.62, -.64, .17)]
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], L1 + [V(-.56, .80, .05)], 'chest'); k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], L2 + [V(-.66, -.30, .05)], 'body')

    # Skin ----------------------------------------------------------------
    parts = [tube([(0, -.90, .70), (0, -.72, .73), (0, -.42, .75), (0, 0, .78), (0, .36, .87), (0, .64, .97)], [.10, .23, .325, .36, .40, .40], 16, 22),
        ball((0, .72, 1.11), (.45, .42, .27), 4), ball((0, .98, 1.12), (.365, .26, .19), 4), ball((0, 1.10, 1.125), (.25, .15, .14), 3), ball((0, .66, .86), (.40, .42, .30), 4), ball((0, .92, .98), (.33, .27, .20), 3),
        ball((-.275, .74, 1.335), (.185, .20, .185), 3), ball((.275, .74, 1.335), (.185, .20, .185), 3)]
    for sx in (-1, 1):
        f = V(-sx, 1, 1)
        parts += [tube([L1[0] * f, (L1[0] + L1[1]) / 2 * f + V(sx * .02, 0, .03), L1[1] * f, (L1[1] + L1[2]) / 2 * f, L1[2] * f, (L1[2] + V(-.01, .05, -.07)) * f], [.165, .145, .125, .090, .072, .080], 12, 18),
            ball((sx * .54, .58, .062), (.095, .125, .048), 3),
            tube([(sx * .24, -.66, .84), (sx * .42, -.52, .80), (sx * .53, -.32, .67), (sx * .56, -.20, .56)], [.22, .275, .225, .135], 14, 14, 1.15),
            tube([(sx * .56, -.20, .55), (sx * .59, -.42, .47), (sx * .61, -.68, .40)], [.135, .125, .078], 12, 10),
            tube([(sx * .61, -.69, .41), (sx * .62, -.66, .26), (sx * .63, -.60, .10)], [.080, .066, .072], 12, 8), ball((sx * .635, -.50, .060), (.095, .150, .046), 3)]
    skin = blend(parts, .028, 4, 6600)
    def hide(v, n):
        x, y, z = v.T; foot = smooth(.34, .10, z) * (np.abs(x) > .36); trunk = (np.abs(x) < .40) | (y > .52)
        mid = np.interp(y, [-.9, -.4, 0, .3, .5, .7, .9, 1.2], [.66, .60, .60, .68, .86, 1.00, 1.055, 1.075])
        belly = np.where(trunk, smooth(mid + .06, mid - .02, z + .04 * n[:, 2]), 0) * (y > -.80)
        inner = smooth(.1, -.7, n[:, 2]) * .25
        c = mix(mix(mix(GREEN, DEEP, .8 * smooth(.45, .1, y) * smooth(-.1, .75, n[:, 2]) * (np.abs(x) < .42)), rgb('#8cc9a8'), .55 * smooth(.75, 1.2, y) * smooth(.2, .9, n[:, 2])), rgb(DEEP), inner)
        return mix(mix(c, rgb(SAND), belly), rgb(TOE), foot)
    k.add(skin, hide, 'scales', ['body', 'chest', 'head'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], fit=True, smooth=True)

    # Face
    o = unit(V(-.80, .58, .14)); p = V(-.275, .74, 1.335) + o * .118; fr = frame(p, o, (0, 0, 1)); q = .142; k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    for s, z, kz, c, kind, g in ((1.15, -.020, .66, '#a8505a', 'skin', 0), (1.0, 0, .66, '#f4c39c', 'eye', .05), (.72, .030, .60, '#0c0b10', 'eye', 0)): k.add(ball((0, 0, z), (q * s, q * s, q * kz), 3).at(fr), c, kind, 'eye_l', glow=g, mirror=True)
    for x, y, w in ((.26, .32, .20), (-.24, -.26, .09)): k.add(ball((q * x, q * y, q * .50 + .024), (q * w, q * w, q * .10), 2).at(fr), '#ffffff', 'eye', 'eye_l', glow=.35, mirror=True)
    lid = [p + rot(o, a) @ (fr[:3, 0] * q * 1.16) + o * .010 for a in np.linspace(-20, 200, 9)]; k.add(tube(lid, [.008, .015, .020, .024, .026, .024, .020, .015, .008], 7, 18), lighter(GREEN, .82), 'scales', 'head', mirror=True, smooth=True)
    mouth = []
    for a in np.linspace(-112, 112, 27):
        d = V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0); z = 1.075 - .040 * math.sin(math.radians(min(abs(a) * 1.7, 180))) + .045 * smooth(85, 112, abs(a)); mouth.append(k.on_body(V(0, .74, z) + d * 2, -d, .0)[0])
    k.add(tube(mouth, [.006] + [.0105] * 25 + [.006], 5, 50), '#3c5a50', 'skin', 'head')
    n0 = k.on_body((-.085, 3, 1.205), (0, -1, 0), -.004); k.add(ball((0, 0, 0), (.020, .012, .010), 2).at(frame(n0[0], n0[1], (0, 0, 1))), '#234f49', 'skin', 'head', mirror=True)
    cp, cn = k.on_body((-2, .60, 1.035), (1, 0, 0)); cn = unit(cn + V(0, .25, .05))                                                     # coral cheek pouches
    pouch = ball((0, 0, -.015), (.185, .150, .105), 4).at(frame(cp, cn, (0, 0, 1))); k.add(pouch, lambda v, n: mix('#d9595e', '#f59a8a', smooth(-.5, .8, n[:, 2])), 'scales', 'head', mirror=True, smooth=True)

    for bone, c, turn, angles in (('leg1_l_c', V(-.54, .58, .062), 14, ((-46, .25), (-8, .29), (30, .27), (74, .20))), ('leg2_l_c', V(-.635, -.52, .060), 12, ((-42, .30), (-6, .37), (28, .34), (66, .24)))):   # long toes with pads
        for a, L in angles:
            w = rot('z', a + turn) @ V(0, 1, 0); e = c + w * L; e[2] = .044
            k.add(tube([c + w * .05, c + w * L * .55 + V(0, 0, .014), e], [.056, .040, .038], 7, 6), '#e4b49c', 'skin', bone, mirror=True); k.add(ball(e, (.066, .076, .044), 2, rot('z', a + turn)), TOE, 'skin', bone, mirror=True)

    # Glowing spots
    r = np.random.default_rng(5)
    for y, up, s in ((.26, 52, .060), (.10, 38, .050), (.02, 62, .046), (-.12, 34, .062), (-.24, 52, .054), (-.40, 40, .046), (-.42, 62, .050), (-.56, 50, .036), (.18, 24, .034), (-.02, 18, .036), (.34, 36, .034), (-.66, 66, .032), (-.30, 72, .030)):
        up = math.radians(up); d = V(-math.cos(up), 0, math.sin(up)); p, n = k.on_body(V(0, y, .76) + d * 2, -d); a = r.uniform(.72, 1.0)
        k.add(ball((0, 0, 0), (s, s * a, .012), 2).at(frame(p, n, (.3, -1, 0))), SPOT, 'glow', ['body', 'chest'], glow=.28, mirror=True, smooth=True)

    # Reed leaves: they grow behind the place of the saddle and bow backwards
    leaves = ((V(0, -.50, 1.02), V(0, -.55, .95), 1.24, .36, .40), (V(-.10, -.54, 1.00), V(-.34, -.86, .62), 1.16, .34, .42), (V(.10, -.54, 1.00), V(.34, -.86, .62), 1.16, .34, .42),
        (V(-.15, -.60, .93), V(-.58, -.88, .36), .95, .30, .42), (V(.15, -.60, .93), V(.58, -.88, .36), .95, .30, .42))
    reed = (.22, .55, .85, 1.0, .95, .72, .40, .03)
    def blade(b, w, L, W, droop, bone, dark=0.0):
        w = unit(w); up = unit(V(0, .45, 1) - w * (V(0, .45, 1) @ w)); m = leaf(b, w, up, L, W, droop, .32, .026, 10, reed)
        c = mix(mix('#2f7a52', '#6fae5e', smooth(.05, .5, m.t)), rgb('#f0c767'), smooth(.45, .92, m.t) * (1 - dark)); k.add(m, c * (1 - .35 * dark), 'leaf', bone, smooth=50)
        k.add(tube([b + w * L * a - up * droop * L * a * a + up * .010 for a in np.linspace(.02, .96, 7)], [.017, .015, .013, .011, .009, .006, .002], 5, 14), mix('#9ccb78', '#f7dd92', .5 * (1 - dark)) * np.ones((70, 1)), 'leaf', bone, smooth=True)
        return b + w * L * .97 - up * droop * L * .94
    for i, (b, w, L, W, droop) in enumerate(leaves):
        name = 'crest%d' % (i + 1); k.bone(name, b, 'body', b + unit(w) * L * .8); blade(b, w, L, W, droop, name)
    blade(V(-.05, -.52, 1.02), V(-.20, -.50, 1.0), .56, .17, .30, 'crest1', .8); blade(V(.05, -.52, 1.02), V(.20, -.50, 1.0), .56, .17, .30, 'crest1', .8)
    blade(V(-.13, -.57, .98), V(-.50, -.80, .55), .62, .17, .35, 'crest2', .8); blade(V(.13, -.57, .98), V(.50, -.80, .55), .62, .17, .35, 'crest3', .8)
    for i in range(9): # small foot leaves that hide where they grow
        a = -2.6 + i * .65; d = V(math.sin(a) * .8, -math.cos(a) * .6 - .3, .75); p, n = k.on_body((math.sin(a) * .15, -.56 - .07 * math.cos(a), 3), (0, 0, -1)); m = leaf(p - n * .02, unit(d), n, .20, .085, .3, .2, .012, 3); k.add(m, mix('#2c6e4c', '#5fa35c', m.t), 'leaf', 'body')

    # Saddle on springs ------------------------------------------------------
    seat = V(0, -.08, 1.35)
    k.sockets(seat, seat + V(-.17, .42, .27), (-.45, .05, .82), 'body', (0, 1.38, 1.04), 'head', (0, .74, 1.62))
    k.layer = 'saddle'
    k.seat(seat, .56, .44, .34, color=WINE, shell='#46292f', rim=GOLD, rim_kind='metal', panel=WINE, emblem=None, caps=GOLD, sag=.07)
    ys, angles = np.linspace(.22, -.40, 6), np.linspace(140, 40, 9); at = np.linspace(0, 354, 60); rows = [k.loop((0, y, .78), (0, 1, 0), 0, 354, 60, .016)[0] for y in ys]     # leather pad on the back
    pad = [np.array([np.interp(a, at, P[:, c]) for c in range(3)]) for P in rows for a in angles]; n = len(angles); v = pad + [p + V(0, 0, .022) for p in pad]
    f = [(i * n + j, i * n + n + j, i * n + n + j + 1, i * n + j + 1) for i in range(5) for j in range(n - 1)]; f = f + [tuple(a + 6 * n for a in q[::-1]) for q in f]
    rim = [i * n for i in range(6)] + [5 * n + j for j in range(1, n)] + [i * n + n - 1 for i in range(4, -1, -1)] + [j for j in range(n - 2, 0, -1)]
    k.add(M(v, f), '#4a2f36', 'leather', 'skin', smooth=True); k.add(tube([v[i] + V(0, 0, .012) for i in rim + [0]], .016, 5, 44), GOLD, 'metal', 'skin', smooth=True)
    for sx in (-1, 1):
        for y in (.13, -.30):                                                      # coil springs
            p, nn = k.on_body((sx * .19, y, 3), (0, 0, -1), .03); z1 = seat[2] - .085; turns = 3
            k.add(tube([(sx * .19 + .047 * math.cos(a), y + .047 * math.sin(a), p[2] + (z1 - p[2]) * a / (turns * 2 * math.pi)) for a in np.linspace(0, turns * 2 * math.pi, 25)], .0115, 4, 28), '#d9b45c', 'metal', 'seat', smooth=True)
            k.add(tube([(sx * .19, y, p[2] - .02), (sx * .19, y, z1)], .020, 6, 2), IRON, 'metal', 'seat', smooth=True); k.add(tube([(sx * .19, y, p[2] - .03), (sx * .19, y, p[2] + .012)], .066, 9, 2), GOLD, 'metal', 'body')
        _flap(k, (0, -.08, .78), sx, 48, 88, .17, FLAP)
        k.strap([(sx * .20, .30, 1.235), (sx * .27, .335, 1.18), (sx * .33, .345, 1.11)], V(sx, 0, .4), .05, .012, bone='body')
    k.handle(seat + V(-.165, .33, -.09), seat + V(.165, .33, -.09), .43, (0, .14, 1), .028, grip='#7d4f3c')
    k.girth((0, .07, .78), (0, 1, 0), 60, 480, .080, .008, 32)
    k.stirrup((-.395, .05, .97), .13, 'body', size=.064); k.stirrup((.395, .05, .97), .13, 'body', side=1, size=.064)
    for sx in (-1, 1):
        P, O = _lay(k, [(sx * .24, .16, 1.16), (sx * .40, .30, 1.08), (sx * .46, .46, .92), (sx * .36, .80, .78), (sx * .16, .98, .74), (0, 1.00, .73)], 14); k.strap(P, O, .080)
        k.buckle(P[5] + O[5] * .014, O[5], P[6] - P[4], .056)
        P, O = _lay(k, [(sx * .44, .40, .94), (sx * .46, .24, .84), (sx * .42, .10, .74)], 7); k.strap(P, O, .060)
        P, O = _lay(k, [(sx * .20, -.38, 1.10), (sx * .40, -.62, 1.08), (sx * .34, -.86, .90), (0, -1.05, .74)], 10, .012); k.strap(P, O, .070)     # around the rump
    P, O = _lay(k, [(0, .98, .75), (0, .80, .52), (0, .45, .38), (0, .06, .36)], 10); k.strap(P, O, .070)

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([seat + V(sx * .165, .33, -.09), seat + V(sx * .235, .29, -.12), seat + V(sx * .252, .05, -.11), seat + V(sx * .235, -.26, -.05)], .019, 5, 14), GOLD, 'metal', 'seat', smooth=True)
        for i in range(4): k.add(ring((sx * .402, .05, .945 - i * .024), (0, 0, 1), .028, .010, 8, 4), GOLD, 'metal', 'body', smooth=True)
        P, O = _lay(k, [(sx * .4, -.08, 1.0), (sx * .4, -.08, .95), (sx * .4, -.08, .90)], 3, .026); k.leaves(P[1], O[1], (0, 0, 1), .105, 'skin', '#a7d9a8')
        for z in (.16, .30): k.add(ring(seat + V(sx * .160, .33 + z * .14, z - .09 + .02), (0, .14, 1), .040, .012, 9, 5), GOLD, 'metal', 'seat', smooth=True)
    P, O = _lay(k, [(-.05, 1.0, .74), (0, 1.0, .74), (.05, 1.0, .74)], 3, .018); g, gn = P[1], O[1]
    k.add(slab([(x * .085, y * .115) for x, y in ((0, 1), (.75, .6), (.85, 0), (.75, -.6), (0, -1), (-.75, -.6), (-.85, 0), (-.75, .6))], .018, .006).at(frame(g, gn, (0, 0, 1))), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    k.gem(g + gn * .018, gn, (0, 0, 1), .058, '#5feee0')
    for sx in (-1, 1): k.gem(seat + V(sx * .20, .33, -.02), (sx, .4, 0), (0, 0, 1), .034, '#5feee0', 'seat')
    k.gem(seat + V(0, -.345, .372), (0, .95, .31), (0, 0, 1), .034, '#5feee0', 'seat')
    k.layer = 'armor'
    for sx in (-1, 1):                                                              # plates over the thighs
        for i, (x, y, z) in enumerate(((.54, -.70, 1.02), (.64, -.56, 1.00), (.72, -.42, .92))):
            p, n_ = _lay(k, [(sx * x, y - .01, z), (sx * x, y, z), (sx * x, y + .01, z)], 3, .004 + .010 * i); k.add(plate(p[1], n_[1] + V(0, -.12, .1), (0, 1, -.55), (.125, .125), .028, i, 6, 0, .5), '#6f8a86', 'metal', ['leg2_%s_a' % ('l' if sx < 0 else 'r')]); k.add(ball(p[1] + n_[1] * .030, .016, 1), GOLD, 'metal', ['leg2_%s_a' % ('l' if sx < 0 else 'r')])
    for x in (-.13, .13):
        p, n_ = k.on_body((x, .40, 3), (0, 0, -1)); k.add(plate(p + n_ * .014, n_ + V(x, -.1, .2), (x, -1, 0), (.125, .11), .028, 9, 6, 0, .5), '#6f8a86', 'metal', ['chest', 'head'])
    k.layer = 'bags'
    k.roll(seat + V(-.24, -.42, -.195), seat + V(.24, -.42, -.195), .058, '#a5895c', 'body')
    for sx in (-1, 1):
        k.bag(seat + V(sx * .245, -.17, -.12), (sx, 0, .15), (0, 0, 1), (.20, .17, .10), bone='body', buckle=False)
    k.layer = 'decor'
    for sx in (-1, 1): k.rein([seat + V(sx * .165, .37, .16), (sx * .40, .42, 1.34), (sx * .47, .60, 1.17), (sx * .40, .92, 1.06)], .009, bone=['seat', 'chest', 'head'])
    k.lantern(seat + V(-.225, .36, .06), .046, '#c8ffe8', 'seat', hook=.05)
    for sx in (-1, 1):
        for a in (-.5, 0, .5): m = leaf(seat + V(sx * .20, -.30, .20), unit(V(sx * .7, -.4, .5 + a)), (0, 0, 1), .17, .045, .3, .2, .008, 3); k.add(m, mix('#5fa35c', '#f0c767', m.t), 'leaf', 'seat')

def _lay(k, points, n, lift=.010):
    """Path on the body near the given points: (points, normals), softly evened out."""
    q = [k._fit().find_nearest(Vector(tuple(p))) for p in curve([V(p) for p in points], n)]; O = np.array([tuple(h[1]) for h in q]); P = np.array([tuple(h[0]) for h in q])
    for _ in range(3): O[1:-1] = (O[:-2] + O[1:-1] * 2 + O[2:]) / 4
    P[1:-1] = (P[:-2] + P[1:-1] * 2 + P[2:]) / 4
    O /= np.linalg.norm(O, axis=1)[:, None]; return P + O * lift, O

def _flap(k, center, sx, a, b, half, color):
    """Leather flap with a gold edge, lying on the flank, narrower below."""
    P, O = k.loop(center, (0, 1, 0), 90 - sx * a, 90 - sx * b, 6, .016); cols = np.linspace(-1, 1, 7); w = lambda i: half * (1, 1, .97, .85, .60, .28)[i]
    v = [p + V(0, y * w(i), 0) + o * .014 for i, (p, o) in enumerate(zip(P, O)) for y in cols] + [p + V(0, y * w(i), 0) - o * .010 for i, (p, o) in enumerate(zip(P, O)) for y in cols]
    f = [(i * 7 + j, i * 7 + j + 1, i * 7 + j + 8, i * 7 + j + 7) for i in range(5) for j in range(6)]; f += [tuple(q + 42 for q in g[::-1]) for g in f]
    k.add(M(v, f if sx < 0 else [q[::-1] for q in f]), color, 'leather', 'skin', smooth=True)
    k.add(tube([v[i * 7] for i in range(6)] + [v[35 + j] for j in range(1, 7)] + [v[i * 7 + 6] for i in range(4, -1, -1)], .013, 5, 22), GOLD, 'metal', 'skin', smooth=True)
