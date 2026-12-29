"""Ashstalker, a six-legged hunter with embers under its stone skin."""
from kit import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm, skin, almond, crack

DEEP, MID, LIGHT, PALE = '#35283a', '#523f55', '#87687a', '#b78f92'
EMBER, FIRE = '#ff7f22', '#ffd45a'
def ember(t): return mix(mix(mix('#6b4450', '#b5605a', smooth(0, .3, t)), '#f08a50', smooth(.25, .6, t)), '#ffce62', smooth(.6, 1, t))

def build(k):
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.25, 1.26), 'root', (0, .15, 1.26)); k.bone('chest', (0, .25, 1.24), 'body', (0, .78, 1.24))
    k.chain(['neck1', 'neck2', 'head'], [(0, .86, 1.26), (0, 1.10, 1.28), (0, 1.32, 1.28), (0, 1.80, 1.02)], 'chest')
    T = [V(0, -1.12, 1.30), V(0, -1.62, 1.17), V(0, -2.12, 1.20), V(0, -2.52, 1.52), V(0, -2.54, 1.98), V(0, -2.22, 2.32), V(0, -1.72, 2.42)]
    k.chain([f'tail{i}' for i in range(1, 7)], T, 'body')
    #        hip, bend of the upper part, knee, foot, toe
    legs = {'leg1': (V(-.22, .74, 1.18), V(-.40, .82, .88), V(-.50, .55, .74), V(-.56, .92, .12), 'chest'),
            'leg2': (V(-.22, .24, 1.16), V(-.38, .26, .90), V(-.49, .00, .76), V(-.55, .36, .12), 'chest'),
            'leg3': (V(-.20, -.86, 1.26), V(-.38, -.78, .86), V(-.46, -1.24, .80), V(-.52, -1.46, .12), 'body')}
    for n, (h, m, e, f, par) in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [h, e, f, f + V(0, .22, -.07)], par)

    # Trunk with shoulders and thighs ------------------------------------------
    parts = [ball((0, .52, 1.24), (.27, .46, .30), 4), ball((0, .10, 1.25), (.225, .50, .24), 4), ball((0, -.42, 1.28), (.19, .55, .195), 4), ball((0, -.90, 1.30), (.24, .36, .24), 4),
             tube([(0, .62, 1.28), (0, 1.0, 1.29), (0, 1.36, 1.27)], [.26, .205, .17], 12, 10),
             tube([V(0, -.8, 1.30)] + T, [.22, .165, .115, .085, .070, .058, .048, .030], 9, 34)]
    for n, (h, m, e, f, par) in legs.items():
        w = 1.15 if n == 'leg3' else 1.0
        for sx in (-1, 1):
            F = V(-sx, 1, 1); parts.append(tube([(h + V(.04, 0, .08)) * F, (h * .55 + m * .45 + V(-.03, 0, .04)) * F, m * F], [.15 * w, .185 * w, .095], 10, 9, 1.0, (0, 1, 0)))
    trunk = blend(parts, .036, 3, 3300)
    bones = ['body', 'chest', 'neck1', 'neck2', 'head'] + [f'tail{i}' for i in range(1, 7)]
    def hide(v, n):
        c = mix(DEEP, mix(MID, '#6a5264', smooth(.3, 1, n[:, 2])), smooth(-.6, .6, n[:, 2]))
        return mix(c, '#7a6064', smooth(.0, -.9, n[:, 2]) * smooth(-.75, -.3, v[:, 1]) * .35)
    k.add(trunk, hide, 'stone', bones + [f'leg{i}_{s}_a' for i in (1, 2, 3) for s in 'lr'], smooth=False, fit=True, power=5)

    # Plates: shoulders, thighs, ribs --------------------------------------------
    r = np.random.default_rng(8)
    def put(c, d, way, L, w, b, th=.05, col=None, lift=.004, **kw):
        p, n = skin(k, c, d, lift); way = V(way) - n * (V(way) @ n) * .85
        k.add(shard(p, way, n, L, w, th, int(r.integers(9999)), .007, blunt=.08), col or lit(DEEP, LIGHT, -.7, 1.1), 'stone', b, smooth=False, vary=.10, **kw)
    for sx in (-1, 1):
        lr = 'l' if sx < 0 else 'r'
        put((sx * .15, .86, 1.24), (sx, .25, .35), (0, -.9, .30), .40, .24, 'chest'); put((sx * .1, .66, 1.12), (sx, .3, -.4), (0, -.7, .0), .34, .20, 'chest')
        put((sx * .1, .30, 1.08), (sx, 0, -.45), (0, -1, .15), .38, .20, 'chest'); put((sx * .1, -.12, 1.14), (sx, 0, -.35), (0, -1, .15), .36, .18, 'body')
        put((sx * .1, .02, 1.34), (sx, 0, .5), (0, -1, -.1), .36, .18, 'body'); put((sx * .1, -.62, 1.36), (sx, 0, .6), (0, -1, -.05), .40, .20, 'body')
        for n, w in (('leg1', 1), ('leg2', .9), ('leg3', 1.12)):
            h, m, e, f, par = legs[n]; F = V(-sx, 1, 1); q = (h * .5 + m * .5) * F
            put(q + V(0, .04, .10), (sx, .1, .1), (0, -.10, -1), .34 * w, .23 * w, f'{n}_{lr}_a')
    # back: a row of upright shards from the neck to the tail
    comb = [(1.06, .34, .20, 'neck1', .62), (.86, .36, .20, 'chest', .55), (.66, .36, .19, 'chest', .42), (.46, .34, .18, 'chest', .32), (.26, .30, .16, 'chest', .24), (.04, .28, .15, 'body', .14), (-.18, .28, .15, 'body', .10),
            (-.42, .28, .15, 'body', .10), (-.66, .30, .16, 'body', .12), (-.90, .32, .16, 'body', .14), (-1.12, .30, .14, 'tail1', .16), (-1.36, .26, .12, 'tail1', .18), (-1.60, .22, .10, 'tail2', .2), (-1.82, .20, .09, 'tail2', .2)]
    for y, L, w, b, up in comb:
        p, n = k.on_body((0, y + .06, 3), (0, 0, -1), -.02)
        k.add(shard(p, (0, -1, up + (-.2 if y < -1.05 and y > -1.5 else 0)), (0, .4, 1), L, w, .055, int(r.integers(9999)), .006), lit(MID, PALE, -.3, .9), 'stone', b, smooth=False, vary=.10)
        if y > .1 or y < -.5:
            for sx in (-1, 1):
                p, n = skin(k, (0, y, 1.3 if y > -1.2 else np.interp(-y, [1.2, 1.62, 2.1], [1.27, 1.17, 1.2])), (sx * .8, 0, 1), -.012)
                k.add(shard(p, (sx * .22, -1, up * .7 + .02), n, L * .92, w * .9, .05, int(r.integers(9999)), .006), lit(MID, LIGHT, -.3, .9), 'stone', b, smooth=False, vary=.10)

    # Embers: jagged glowing gaps in the skin --------------------------------------
    def burn(points, w, b, seed):
        crack(k, points, w, EMBER, b, seed, 0, .85, .004, .05); crack(k, points, w * .50, FIRE, b, seed, 0, 1.0, .010, .05)
    for sx in (-1, 1):
        c = lambda *p: [(sx * x, y, z) for x, y, z in p]
        burn(c((.40, .74, 1.47), (.46, .52, 1.36), (.46, .60, 1.27), (.46, .40, 1.17), (.44, .48, .98)), .13, 'chest', 3)
        burn(c((.46, .52, 1.36), (.44, .36, 1.42)), .08, 'chest', 4); burn(c((.46, .42, 1.19), (.46, .30, 1.21)), .07, 'chest', 5)
        burn(c((.28, .20, 1.50), (.33, .10, 1.40), (.33, .00, 1.33)), .10, 'chest', 5)
        burn(c((.30, -.52, 1.40), (.28, -.66, 1.42), (.28, -.70, 1.48), (.24, -.86, 1.52)), .09, 'body', 6)
        burn(c((.13, -.92, 1.60), (.14, -1.06, 1.56), (.10, -1.20, 1.50)), .11, 'body', 7)

    # Head -------------------------------------------------------------------------
    H = np.eye(4); H[:3, :3] = rot('x', -25) * 1.20; H[:3, 3] = (0, 1.44, 1.22)
    hp = lambda *p: (H @ np.append(V(*p), 1))[:3]; hv = lambda *p: unit(H[:3, :3] @ V(*p))
    k.bone('jaw', hp(0, .0, -.12), 'head', hp(0, .36, -.3))
    def head(m, c=None, kind='stone', b='head', **kw): k.add(m.at(H), c or lit(DEEP, MID, -.5, .8), kind, b, smooth=False, **kw)
    sk = [(.035, .40, -.02), (.05, .38, -.12), (.15, .13, .09), (.09, .10, .15), (.09, -.22, .18), (.19, -.20, .04), (.17, .04, -.07), (.13, -.18, -.13), (.09, .12, -.13)]
    head(hull([(s * x, y, z) for x, y, z in sk for s in (-1, 1)], .008))
    head(kit_bm(blade([(0, .22, .045), (0, .40, -.02), (0, .50, -.12), (0, .54, -.25)], [.105, .095, .055, .003], [.10, .072, .036, .003], (0, 0, 1), 8, .003, 2, .25)), lit(DEEP, '#5a4560', -.5, .8))
    head(shard((0, .34, .07), (0, -1, .22), (0, .2, 1), .50, .17, .05, 2, .006), lit(MID, PALE, -.2, .9))
    head(shard((0, .10, .15), (0, -1, .22), (0, .3, 1), .56, .19, .05, 3, .006), lit(MID, PALE, -.2, .9))
    head(shard((0, -.10, .18), (0, -1, .30), (0, .5, 1), .60, .18, .055, 4, .006), lit(MID, PALE, -.2, .9))
    for sx in (-1, 1):
        head(shard((sx * .070, .36, .030), (sx * .27, -1, .20), (sx * .5, .2, 1), .52, .14, .055, 5, .006), lit(MID, PALE, -.3, .9))           # brow
        head(shard((sx * .13, .10, .11), (sx * .18, -1, .26), (sx * .7, .1, 1), .58, .15, .05, 6, .006), lit(MID, PALE, -.3, .9))
        head(shard((sx * .06, .36, -.06), (sx * .30, -1, -.06), (sx, .3, -.2), .42, .11, .035, 7, .005))                                       # cheek
        # frill behind the eye: one wide plate with three points
        o = V(sx * 1.0, .30, .10); base = V(sx * .165, -.02, -.03)
        for d, L, w, s in ((V(sx * .42, -1, .55), .56, .22, 1), (V(sx * .46, -1, .02), .40, .20, 2), (V(sx * .30, -.62, -.85), .44, .20, 3)):
            head(shard(base, d, o, L, w, .042, 8 + s, .006), lambda v, n, d=unit(H[:3, :3] @ d), L=L, b0=hp(*base): mix('#8a6a74', '#cda9a6', smooth(.0, .8, (v - b0) @ d / (L * 1.18))))
        k.add(kit_bm(blade([hp(sx * .07, .06, -.13), hp(sx * .06, .24, -.17), hp(sx * .025, .34, -.22), hp(sx * .012, .36, -.34)], [.06, .055, .045, .003], [.05, .045, .035, .003], hv(0, .4, 1), 7, .002, 5)), lit(DEEP, MID), 'stone', 'jaw', smooth=False)
    e, o, al = hp(-.158, .125, -.004), hv(-1, .55, .12), hv(-.34, -1, .16)
    k.bone('eye_l', e, 'head')
    k.add(almond(e - o * .018, o, al, .29, .125, .04), '#1d1118', 'stone', 'eye_l', smooth=True, mirror=True)
    k.add(almond(e, o, al, .235, .086, .046), '#ff9420', 'glow', 'eye_l', smooth=True, glow=.80, mirror=True)
    k.add(almond(e + o * .024, o, al, .095, .046, .026), '#ffe884', 'glow', 'eye_l', smooth=True, glow=1, mirror=True)

    # Legs ---------------------------------------------------------------------------
    for n, (h, m, e, f, par) in legs.items():
        A, B, C = (n + '_l_' + c for c in 'abc'); w = 1.08 if n == 'leg3' else 1; g = f - e; fw = V(0, 1, 0)
        def leg(x, b, c=None, kind='stone', **kw): k.add(x, c or lit(DEEP, MID, -.8, .5), kind, b, smooth=False, mirror=True, **kw)
        leg(limb([m + (h - m) * .28, m, m + (e - m) * .5, e], [.115 * w, .115 * w, .088 * w, .080], 7, 7, .006, 3), A, lit('#4a3a48', '#77606a', -.8, .6))
        leg(limb([e + (e - m) * .10 - g * .03, e + g * .22, e + g * .62, e + g * .97], [.092, .098, .068, .058], 7, 7, .006, 4), [B, C])
        leg(shard(e - g * .10 + V(-.02, -.02, 0) - unit(m - e) * .03, g + V(0, 0, 0), unit(e - m) + V(-.5, 0, 0), .46, .19, .06, 30, .007), B, lit(MID, LIGHT, -.7, .7))
        leg(shard(e + g * .02 + V(-.05, 0, 0), g, (-1, .2, .1), .42, .17, .045, 31, .006), B, lit(MID, LIGHT, -.7, .9))
        leg(shard(e + g * .42 + fw * .03 + V(-.03, 0, 0), g, (-.6, 1, .2), .40, .15, .045, 32, .006), B, lit(DEEP, LIGHT, -.7, .9))
        leg(limb([f + V(0, 0, .10), f + V(0, .03, -.01), f + V(0, .10, -.055)], [.066, .080, .055], 7, 4, .005, 5), C, lit('#5a4348', '#8a6a68'))
        for i, (a, L) in enumerate(((32, .20), (-4, .235), (-40, .20))):
            d = rot('z', a) @ V(0, 1, 0)
            leg(limb([f + d * .02 + V(0, 0, -.035), f + d * L * .62 + V(0, 0, -.052)], [.056, .048], 6, 3, .004, i), C, lit('#5a4348', '#8a6a68'))
            leg(kit_bm(blade([f + d * L * .55 + V(0, 0, -.035), f + d * L * .95 + V(0, 0, -.045), f + d * L * 1.35 + V(0, 0, -.112)], [.046, .036, .003], [.040, .032, .003], (0, 0, 1), 5)), C, lit('#2c1d22', '#6b4b4a'), 'claw')
        leg(kit_bm(blade([f + V(0, -.04, .02), f + V(0, -.12, .0), f + V(0, -.17, -.08)], [.034, .026, .003], [.03, .024, .003], (0, 0, 1), 4)), C, lit('#2c1d22', '#6b4b4a'), 'claw')

    # Tail: thorns, then ember blades --------------------------------------------------
    tc = curve(T, 101); tw = np.gradient(tc, axis=0)
    def tb(t): return 'tail%d' % min(6, 1 + int(np.argmin([np.linalg.norm((T[i] + T[i + 1]) / 2 - tc[int(t * 100)]) for i in range(6)])))
    for i, t in enumerate(np.linspace(.36, .80, 11)):
        j = int(t * 100); w = unit(tw[j]); u = unit(np.cross(V(1, 0, 0), w)); u = -u                  # u = outer side of the arch
        for sx in (-1, 0, 1):
            if sx == 0 and i % 2: continue
            o = unit(V(sx * 1.0, 0, 0) + u * (.35 if sx else 1)); L = .15 + .10 * t
            k.add(shard(tc[j] + o * .035, w + o * .42, np.cross(V(1, 0, 0), w) if sx else V(1, 0, 0), L, .075, .022, i * 3 + sx + 1, 0),
                  lambda v, n, p=tc[j], w=w, L=L: ember(np.clip((v - p) @ w / L * (.25 + .35 * t), 0, 1)), 'stone', tb(t), smooth=False)
    end = V(0, -.92, 2.08)
    def leafy(p, d, L, w, up, b, seed, hot=1.0, bow=0.0):
        d = unit(d); u = unit(V(up) - d * (V(up) @ d)); side = np.cross(d, u)
        m = kit_bm(blade([p, p + d * L * .30 + u * bow * L * .6, p + d * L * .65 + u * bow * L * .5, p + d * L], [w * .28, w * .5, w * .40, .002], [.022, .034, .022, .002], side if abs(side[0]) < .5 else V(0, 0, 1) if 0 else side, 8, .003, seed, .0))
        k.add(m, ember(.12 + m.t * .88 * hot), 'crystal', b, smooth=False, glow=smooth(.25, 1.0, m.t) * .55 * hot)
    e0 = T[6]; leafy(e0 - V(0, .12, -.02), V(0, .86, -.34), 1.02, .27, (0, .3, 1), 'tail6', 1, 1, .10)
    for sx in (-1, 1):
        for i, (t, L, w, dn, out) in enumerate(((.97, .80, .21, -.60, .32), (.90, .68, .19, -.64, .40), (.82, .54, .16, -.62, .46))):
            j = int(t * 100); ww = unit(tw[j]); leafy(tc[j], ww + V(sx * out, 0, dn), L, w, V(sx * .7, 0, 1), tb(t), 10 + i, 1 - .12 * i, .06)

    # Saddle ----------------------------------------------------------------------------
    top = V(0, -.30, 1.66); LE = '#6e3f3d'
    k.sockets(top, top + V(-.17, .42, .27), (-.33, -.12, 1.09), 'body', hp(0, .66, -.30), 'head', (0, 1.25, 1.92))
    k.layer = 'saddle'
    k.seat(top, .66, .42, .30, color=LE, shell='#4d2f2f', rim='#5a3634', rim_kind='leather', panel=LE, emblem=None, caps=None, lean=34, sag=.07)
    k.handle(top + V(-.17, .38, -.06), top + V(.17, .38, -.06), .27, (0, .16, 1), .028, metal='#5a3634', wood='#5a3634')
    k.add(hull([(x, y, z) for x, z in ((-.20, 1.56), (.20, 1.56), (-.25, 1.44), (.25, 1.44)) for y in (-.62, .12)], .02), '#4d2f2f', 'leather', 'seat')
    k.girth((0, -.26, 1.28), (0, 1, 0), 0, 360, .13, .012, 48, buckles=(196, 344), color=LE)
    k.stirrup((-.32, -.12, 1.42), .19, 'body', size=.085, width=.05); k.stirrup((.32, -.12, 1.42), .19, 'body', size=.085, width=.05, side=1)
    k.layer = 'reinforced'
    for sx in (-1, 1):                                                                # golden side frames with a point below
        q = [(.40, -.03), (.46, -.12), (.16, -.20), (-.02, -.33), (-.20, -.20), (-.40, -.13), (-.42, .0), (-.22, -.09), (.18, -.10)]
        fr = frame(top + V(sx * .235, 0, 0), (sx, 0, .22), (0, 0, 1)); s2 = -sx if fr[1, 0] * -sx > 0 else sx
        k.add(slab([(y * (1 if fr[1, 0] > 0 else -1), z) for y, z in q], .032, .010).at(fr), GOLD, 'metal', 'seat')
        k.add(ring(top + V(sx * .17, .40, .10), (0, .16, 1), .031, .011, 9, 5), GOLD, 'metal', 'seat'); k.add(ring(top + V(sx * .17, .385, .01), (0, .16, 1), .033, .013, 9, 5), GOLD, 'metal', 'seat')
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .285, -.01, -.19), (sx, 0, .22), (0, 0, 1), .05, '#ffab3c', 'seat')
    k.layer = 'armor'
    P, O = k.loop((0, .92, 1.27), (0, 1, .12), 25, 155, 11, .02)
    for y, a in ((1.10, .05), (.97, .05)):
        P, O = k.loop((0, y, 1.26), (0, 1, a), 188, 352, 13, .016); k.strap(P, O, .15, .022, '#a58a78', GOLD, ['chest', 'neck1'], 'metal')
    for sx in (-1, 1):
        lr = 'l' if sx < 0 else 'r'
        for i, (y, z, L) in enumerate(((-.84, 1.20, .34), (-.82, 1.04, .30))):
            p, n = skin(k, (sx * .2, y, z), (sx, 0, .1), .035)
            k.add(shard(p + V(0, 0, .14), (sx * .05, -.05, -1), n, L, .26, .05, 50 + i, .012, blunt=.15), '#a58a78', 'metal', f'leg3_{lr}_a', smooth=False); k.add(ball(p + n * .055 + V(0, 0, .06), .024, 1), GOLD, 'metal', f'leg3_{lr}_a')
    P, O = k.loop((0, -.86, 1.30), (0, 1, 0), 0, 180, 20, .03); k.strap(P, O, .07, .014, LE, bone='skin')
    k.layer = 'bags'
    k.roll((-.24, -.78, 1.64), (.24, -.78, 1.64), .085, '#6e4340', 'body')
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.74, 1.42), (-sx, 0, 0), .03); k.bag(p + V(0, 0, .0), (sx, -.05, .12), (0, 0, 1), (.30, .22, .15), bone='body')
        k.strap([p + V(sx * .02, 0, .10), V(sx * .20, -.74, 1.57), V(0, -.74, 1.60)], [(sx, 0, .4), (sx * .6, 0, 1), (0, 0, 1)], .07, .014, LE, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.47, 1.40), (-sx, 0, 0), .02); k.banner(p + V(sx * .025, 0, .03), (sx, 0, .06), (0, 0, 1), (.20, .40), '#7b3f5b', '#e0a56a', bone='body')
        r0 = hp(sx * .115, .20, -.12); k.add(ring(r0, (sx, .2, 0), .058, .015, 12, 6), GOLD, 'metal', 'head')
        k.rein([r0 + V(sx * .02, -.03, -.05), (sx * .34, 1.12, .92), (sx * .42, .72, 1.02), (sx * .40, .30, 1.36), top + V(sx * .17, .42, .10)], .013, LE, ['head', 'neck1', 'chest', 'seat'])
