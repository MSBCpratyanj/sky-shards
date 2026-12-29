from kit import *

TEAL, DEEP, SAND, LILAC, TOE, SPOT = '#57a79c', '#2f8080', '#ecd6b8', '#a994cf', '#f0d6b8', '#b7d3d2'
PLUM, FLAP = '#5e3c49', '#7b5563'

def build(k):
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.25, .60), 'root', (0, .15, .62)); k.bone('chest', (0, .22, .64), 'body', (0, .45, .70))
    k.bone('neck1', (0, .56, .76), 'chest'); k.bone('head', (0, .76, .92), 'neck1', (0, 1.25, 1.02)); k.bone('jaw', (0, .86, .90), 'head', (0, 1.35, .88))
    k.bone('eye_l', (-.34, 1.02, 1.24), 'head')
    TAIL = [V(0, -.72, .60), V(0, -1.08, .52), V(0, -1.42, .53), V(0, -1.71, .70), V(0, -1.85, .98), V(0, -1.86, 1.24)]
    k.chain(['tail%d' % i for i in range(1, 6)], TAIL, 'body')
    L1 = [V(-.22, .44, .66), V(-.56, .36, .60), V(-.62, .54, .12)]; L2 = [V(-.20, -.57, .62), V(-.54, -.46, .60), V(-.62, -.70, .12)]
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], L1 + [V(-.66, .76, .05)], 'chest'); k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], L2 + [V(-.68, -.50, .05)], 'body')

    # Skin ----------------------------------------------------------------
    parts = [tube([(0, -.74, .60), (0, -.52, .59), (0, -.10, .575), (0, .28, .62), (0, .54, .74), (0, .80, .92)], [.215, .275, .305, .315, .285, .27], 16, 24, [1, 1, .98, 1, 1, 1]),
        tube([(0, -.55, .60)] + TAIL, [.23, .20, .165, .135, .108, .085, .062], 12, 26),
        ball((0, .98, 1.03), (.375, .36, .25), 4), ball((0, 1.18, 1.01), (.335, .28, .195), 4), ball((0, 1.32, 1.02), (.245, .16, .145), 3), ball((0, 1.02, .92), (.32, .36, .17), 3),
        ball((-.245, .99, 1.185), (.205, .22, .215), 3), ball((.245, .99, 1.185), (.205, .22, .215), 3)]
    for sx in (-1, 1):
        for a, b, c in (L1, L2):
            f = V(-sx, 1, 1); parts += [tube([a * f, (a + b) / 2 * f + V(0, 0, .035), b * f, (b + c) / 2 * f + V(sx * .01, 0, 0), c * f, (c + V(-.01, .02, -.07)) * f], [.155, .150, .118, .084, .074, .085], 12, 18)]
            parts.append(ball((c + V(-.02, .06, -.065)) * f, (.115, .125, .050), 3))
    skin = blend(parts, .028, 4, 6600)
    def hide(v, n):
        x, y, z = v.T; foot = smooth(.34, .10, z) * (np.abs(x) > .40)
        mid = np.interp(y, [-1.9, -1.45, -1.0, -.6, 0, .35, .55, .8, .95, 1.1, 1.5], [.7, .47, .45, .45, .44, .50, .60, .80, .93, .915, .935])
        belly = np.where((np.abs(x) < .36) | (y > .75), smooth(mid + .07, mid - .03, z + .05 * n[:, 2]), 0) * (y > -1.72)
        back = smooth(.55, 1.0, n[:, 2]) * (y < 1.0); purple = smooth(.62, .8, y) * smooth(1.05, .85, y) * smooth(.2, .8, n[:, 2]) * (np.abs(x) < .3)
        c = mix(mix(TEAL, DEEP, back * .85 + .5 * smooth(-.9, -1.8, y)), rgb(LILAC), .55 * purple)
        c = mix(c, rgb('#7fc4b0'), .55 * smooth(1.05, 1.4, y) * smooth(.3, .9, n[:, 2]))
        return mix(mix(c, rgb(SAND), belly), rgb(TOE), foot)
    tails = ['tail%d' % i for i in range(1, 6)]
    k.add(skin, hide, 'scales', ['body', 'chest', 'neck1', 'head'] + tails + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], fit=True, smooth=True)

    # Face
    o = unit(V(-.80, .57, .16)); p = V(-.245, .99, 1.185) + o * .137; fr = frame(p, o, (0, 0, 1)); q = .150; k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    for s, z, kz, c, kind, g in ((1.15, -.020, .66, '#2c5a5c', 'skin', 0), (1.0, 0, .66, '#ee9f62', 'eye', .06), (.70, .030, .60, '#0c0b10', 'eye', 0)):
        k.add(ball((0, 0, z), (q * s, q * s, q * kz), 3).at(fr), (lambda v, n, c=c, p=p: mix(c, '#fbd9ae', smooth(-.02, .12, v[:, 2] - p[2]))) if g else c, kind, 'eye_l', glow=g, mirror=True)
    for x, y, w in ((.26, .32, .20), (-.24, -.26, .09)): k.add(ball((q * x, q * y, q * .50 + .022), (q * w, q * w, q * .10), 2).at(fr), '#ffffff', 'eye', 'eye_l', glow=.35, mirror=True)
    lid = [p + rot(o, a) @ (fr[:3, 0] * q * 1.17) + o * .012 for a in np.linspace(-20, 200, 9)]
    k.add(tube(lid, [.008, .014, .018, .021, .022, .021, .018, .014, .008], 7, 18), lighter(DEEP, 1.25), 'scales', 'head', mirror=True, smooth=True)
    mouth = []
    for a in np.linspace(-118, 118, 27):
        d = V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0); z = .955 - .045 * math.sin(math.radians(min(abs(a) * 1.7, 180))) + .085 * smooth(80, 118, abs(a))
        mouth.append(k.on_body(V(0, 1.06, z) + d * 2, -d, .0)[0])
    k.add(tube(mouth, [.006] + [.0105] * 25 + [.006], 5, 50), '#2f5552', 'skin', 'head')
    p, n = k.on_body((-.085, 3, 1.062), (0, -1, 0), -.004); k.add(ball((0, 0, 0), (.020, .012, .010), 2).at(frame(p, n, (0, 0, 1))), '#1f4a4a', 'skin', 'head', mirror=True)

    # Toes with round pads
    for bone, c, turn in (('leg1_l_c', L1[2], 14), ('leg2_l_c', L2[2], 20)):
        for i, a in enumerate((-62, -26, 8, 42, 88)):
            w = rot('z', a + turn) @ V(0, 1, 0); s = c + V(-.02, .06, -.07); L = (.24, .27, .28, .26, .20)[i]; e = s + w * L; e[2] = .036
            k.add(tube([s + w * .06, s + w * L * .55 + V(0, 0, .012), e], [.046, .032, .030], 7, 6), '#ecd0b1', 'skin', bone, mirror=True)
            k.add(ball(e, (.060, .066, .036), 2, rot('z', a + turn)), TOE, 'skin', bone, mirror=True)

    # Pale spots and the lilac crest
    r = np.random.default_rng(5); soft = ['body', 'chest', 'neck1'] + tails
    for y, z, s in ((.40, .86, .062), (.22, .80, .078), (.10, .93, .060), (-.04, .74, .070), (-.20, .84, .080), (-.36, .74, .058), (-.44, .88, .066), (-.66, .78, .060), (-.84, .70, .058), (-1.02, .66, .050), (-1.22, .62, .045)):
        mid = np.interp(y, [-1.4, -1.0, -.6, 0, .4], [.53, .54, .60, .58, .67]); up = math.asin(min(.95, (z - .02 - mid) / np.interp(y, [-1.3, -.7, 0], [.13, .22, .31]))); d = V(-math.cos(up), 0, math.sin(up))
        p, n = k.on_body(V(0, y, mid) + d * 2, -d); k.add(plate(p - n * .004, n, (0, -1, -.2), (s, s * .78), .016, int(r.integers(999)), 7, .004, .2), SPOT if y > -.6 else '#a9a5d3', 'scales', soft, mirror=True, smooth=30)
    for i, (x, y) in enumerate(((-.15, 1.02), (-.10, 1.16), (-.16, .84))):
        p, n = k.on_body((x, y, 3), (0, 0, -1)); k.add(plate(p - n * .005, n, (0, -1, 0), (.045, .05), .014, i, 6, .004, .2), '#8f9fc6', 'scales', 'head', mirror=True, smooth=30)
    ys = list(np.linspace(.72, .18, 5)) + list(np.linspace(.06, -.56, 6)) + list(np.linspace(-.68, -1.50, 10))
    for i, y in enumerate(ys):
        p, n = k.on_body((0, y, 3), (0, 0, -1)); low = -.56 < y < .12
        h = .045 if low else float(np.interp(y, [-1.5, -.7, .2, .45, .74], [.08, .15, .16, .27, .14])); w = .15 if low else .11 + h * .45
        fin = hull([(x * th, yy * w, zz * h) for x, yy, zz in ((-1, .55, -.35), (1, .55, -.35), (-1, -.62, -.35), (1, -.62, -.35), (-.55, -.25, .62), (.55, -.25, .62), (0, -.62, 1.0), (-.7, .25, .30), (.7, .25, .30)) for th in (.045,)], .006)
        k.add(fin.at(frame(p, n, (0, 1, 0))), lambda v, n_, p=p, n=n, h=h: mix('#8d78b8', '#cdb4ea', np.clip(((v - p) @ n) / h, 0, 1)), 'scales', soft, smooth=False)
    for i, (y, z) in enumerate(((-1.80, .86), (-1.885, 1.02), (-1.90, 1.16))):   # up the end of the tail
        p, n = k.on_body((0, y + 1.2, z), (0, -1, 0)); k.add(plate(p, n, (0, 0, -1), (.040, .055), .03, i, 6, .006, .5), '#a48fcb', 'scales', tails, smooth=False)

    # The prism: broad glowing blades that fan out from the end of the tail
    end = TAIL[-1] + V(0, .0, -.06)
    k.add(blend([ball(end + V(0, 0, .03), (.075, .08, .09), 3), ball(end + V(0, .03, .09), (.045, .045, .08), 2), ball(end + V(0, -.04, .08), (.045, .045, .08), 2)], .016, 3, 300), '#31696f', 'scales', 'tail5')
    for a, s, L, W in ((30, 0, 1.20, .50), (-12, 0, 1.05, .42), (68, 0, .90, .36), (-52, 0, .86, .36), (98, 0, .56, .23), (12, 40, .84, .32), (12, -40, .84, .32), (-34, 32, .62, .25), (-34, -32, .62, .25)):
        w = rot('y', s) @ V(0, math.sin(math.radians(a)), math.cos(math.radians(a))); side = unit(np.cross(w, V(math.cos(math.radians(s)), .0, 0)) if s == 0 else np.cross(w, V(.6, .8, 0)))
        m = _shard(end + w * .03, w, side, L, W * .5, W * .20)
        col = mix(mix('#f7b9ea', '#b46fd8', smooth(0, .42, m.t)), rgb('#8a58c4'), smooth(.40, .75, m.t)); col = mix(col, rgb('#c99aea'), smooth(.80, 1, m.t))
        k.add(m, col, 'crystal', 'tail5', glow=.10 + .42 * (1 - smooth(0, .55, m.t)))
        for q in (1, -1): # light veins along the ridges
            k.add(tube([end + w * .05, end + w * L * .68 + np.cross(side, w) * q * W * .212, end + w * L * .995], [.007, .006, .002], 4, 5), '#ffe2fb', 'glow', 'tail5', glow=.45)

    # Climbing saddle ------------------------------------------------------
    seat = V(0, -.20, 1.03)
    k.sockets(seat, seat + V(-.17, .43, .22), (-.42, -.04, .47), 'body', (0, 1.66, .95), 'head', (0, 1.0, 1.52))
    k.layer = 'saddle'
    k.seat(seat, .56, .44, .32, color=PLUM, shell='#46292f', rim=GOLD, rim_kind='metal', panel=PLUM, emblem='leaves', caps=None, sag=.07)
    k.add(hull([seat + V(x, y, z) for x, y, z in ((-.17, .27, -.12), (.17, .27, -.12), (-.17, -.27, -.12), (.17, -.27, -.12), (-.14, .24, -.22), (.14, .24, -.22), (-.14, -.25, -.22), (.14, -.25, -.22))], .02), '#46292f', 'leather', 'body')
    k.handle(seat + V(-.16, .37, -.08), seat + V(.16, .37, -.08), .27, (0, .12, 1), .026, grip='#8a5a3e')
    for sx in (-1, 1): _flap(k, (0, -.17, .60), sx, 26, 72, .20, FLAP)
    k.girth((0, .16, .61), (0, 1, 0), 60, 480, .080, .008, 32, buckles=(168, 12))
    k.girth((0, -.30, .60), (0, 1, 0), 60, 480, .075, .008, 32)
    k.stirrup((-.335, -.04, .70), .16, 'body', size=.062); k.stirrup((.335, -.04, .70), .16, 'body', side=1, size=.062)
    for sx in (-1, 1):  # breast collar
        P, O = _lay(k, [(sx * .15, .14, .98), (sx * .24, .36, 1.02), (sx * .30, .60, .94), (sx * .23, .78, .84), (sx * .05, .86, .74)], 16); k.strap(P, O, .078)
        k.buckle(P[4] + O[4] * .014, O[4], P[5] - P[3], .046)
    P, O = _lay(k, [(0, .86, .76), (0, .74, .54), (0, .45, .33), (0, .14, .28)], 9); k.strap(P, O, .075)

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([seat + V(sx * .16, .37, -.08), seat + V(sx * .245, .33, -.12), seat + V(sx * .25, .16, -.10), seat + V(sx * .262, -.05, -.11), seat + V(sx * .24, -.27, -.05)], .018, 5, 14), GOLD, 'metal', 'seat', smooth=True)
        for i in range(3): k.add(ring((sx * .345, -.04, .655 - i * .026), (0, 0, 1), .026, .010, 8, 4), GOLD, 'metal', 'body', smooth=True)
        P, O = _lay(k, [(sx * .36, -.18, .80), (sx * .36, -.18, .74), (sx * .36, -.18, .70)], 3, .024); k.leaves(P[1], O[1], (0, 0, 1), .11, 'skin', '#a7d9bd')
    P, O = _lay(k, [(-.05, .87, .75), (0, .88, .75), (.05, .87, .75)], 3, .016); n = O[1]
    k.add(slab([(x * .095, y * .125) for x, y in ((0, 1), (.8, .55), (.8, -.55), (0, -1), (-.8, -.55), (-.8, .55))], .016, .005).at(frame(P[1], n, (0, 0, 1))), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    k.gem(P[1] + n * .016, n, (0, 0, 1), .058, '#b488f5')
    for sx in (-1, 1): k.gem(seat + V(sx * .20, .36, .0), (sx, .3, 0), (0, 0, 1), .034, '#b488f5', 'seat')
    k.crystals(seat + V(-.155, -.335, .13), (-.5, -.3, 1), .13, '#b06be0', 2, 'seat', .5); k.crystals(seat + V(.155, -.335, .13), (.5, -.3, 1), .13, '#b06be0', 2, 'seat', .5)
    k.layer = 'armor'
    for y in (.36, .48, .60, .72):
        for x in (-.16, 0, .16):
            p, n = k.on_body((x, y, 3), (0, 0, -1))
            if x: k.add(plate(p + n * .022, n + V(x, .1, .15), (x, -1, -.3), (.095, .092), .024, int(y * 100), 6, 0, .5), '#7f8a9a', 'metal', ['chest', 'neck1'])
    for sx in (-1, 1):
        for i, (y, z) in enumerate(((-.62, .92), (-.76, .86), (-.90, .80))):
            h = k._fit().find_nearest(Vector((sx * .22, y, z))); p, n = V(tuple(h[0])), V(tuple(h[1])); k.add(plate(p + n * .008, n, (0, -1, -.3), (.082, .095), .022, i, 6, 0, .5), '#7f8a9a', 'metal', ['body', 'tail1', 'tail2'])
    k.layer = 'bags'
    k.roll(seat + V(-.26, -.43, -.115), seat + V(.26, -.43, -.115), .062, '#8a9a6c', 'body')
    for sx in (-1, 1):
        h = k._fit().find_nearest(Vector((sx * .42, -.60, .92))); p, n = V(tuple(h[0])), unit(V(tuple(h[1])) * V(1, .3, 1)); k.bag(p - n * .004, n, (0, .1, 1), (.22, .19, .11), bone='body', buckle=False)
        k.buckle(p + n * .118 - V(0, 0, .01), n, (0, 0, 1), .024, GOLD, 'body')
    k.layer = 'decor'
    P, O = _lay(k, [(math.cos(math.radians(a)) * .5, .74 - .10 * math.sin(math.radians(a)), .84 + .5 * math.sin(math.radians(a))) for a in np.linspace(-120, 240, 25)[:-1]], 26, .008); k.strap(P, O, .040, .010, bone=['neck1', 'head'])
    for sx in (-1, 1):
        k.rein([seat + V(sx * .13, .40, .10), (sx * .26, .46, 1.12), (sx * .29, .66, 1.06)], .009, bone=['seat', 'chest', 'neck1'])
    k.lantern(seat + V(-.20, .40, .08), .045, '#e6c1ff', 'seat', hook=.05)

def _lay(k, points, n, lift=.010):
    """Path on the body near the given points: (points, normals), softly evened out."""
    q = [k._fit().find_nearest(Vector(tuple(p))) for p in curve([V(p) for p in points], n)]; O = np.array([tuple(h[1]) for h in q]); P = np.array([tuple(h[0]) for h in q])
    for _ in range(3): O[1:-1] = (O[:-2] + O[1:-1] * 2 + O[2:]) / 4
    P[1:-1] = (P[:-2] + P[1:-1] * 2 + P[2:]) / 4
    O /= np.linalg.norm(O, axis=1)[:, None]; return P + O * lift, O

def _flap(k, center, sx, a, b, half, color):
    """Leather flap with a gold edge, lying on the flank, narrower below."""
    P, O = k.loop(center, (0, 1, 0), 90 - sx * a, 90 - sx * b, 6, .014); cols = np.linspace(-1, 1, 7); w = lambda i: half * (1, 1, .97, .85, .60, .28)[i]
    v = [p + V(0, y * w(i), 0) + o * .014 for i, (p, o) in enumerate(zip(P, O)) for y in cols] + [p + V(0, y * w(i), 0) - o * .008 for i, (p, o) in enumerate(zip(P, O)) for y in cols]
    f = [(i * 7 + j, i * 7 + j + 1, i * 7 + j + 8, i * 7 + j + 7) for i in range(5) for j in range(6)]; f += [tuple(q + 42 for q in g[::-1]) for g in f]
    k.add(M(v, f if sx < 0 else [q[::-1] for q in f]), color, 'leather', 'skin', smooth=True)
    k.add(tube([v[i * 7] for i in range(6)] + [v[35 + j] for j in range(1, 7)] + [v[i * 7 + 6] for i in range(4, -1, -1)], .013, 5, 22), GOLD, 'metal', 'skin', smooth=True)

def _shard(base, way, side, length, wide, thick):
    """Broad faceted blade with a ridge on both faces. M.t 0..1 along it."""
    w = unit(way); s = unit(side - w * (side @ w)); n = np.cross(s, w); v, t = [], []
    for z, r in ((0, .22), (.62, 1.0)):
        for x, y in ((1, 0), (.42, 1), (-.42, 1), (-1, 0), (-.42, -1), (.42, -1)): v.append(V(base) + w * z * length + s * x * r * wide + n * y * r * thick); t.append(z)
    v.append(V(base) + w * length + s * wide * .1); t.append(1.0)
    f = [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)] + [(6 + i, 6 + (i + 1) % 6, 12) for i in range(6)] + [tuple(range(6))[::-1]]
    if np.linalg.det(np.stack([s, n, w])) < 0: f = [q[::-1] for q in f]
    m = M(v, f); m.t = np.array(t); return m
