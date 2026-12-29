"""Shardback, a boar of dark stone with a crest of violet crystals."""
from kit import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm, skin, almond

DEEP, MID, LIGHT = '#37283a', '#533f55', '#836878'
CUFF, SAND = '#9a7768', '#cba58e'

def quartz(base, way, h, r, lean=0.0, seed=0, flat=.72, sides=6):
    """Broad crystal with a slanted point: M.t 0..1 from the foot to the tip."""
    rr = np.random.default_rng(seed); w = unit(way); side = np.cross(w, V(1, 0, 0)); side = unit(side) if np.linalg.norm(side) > .1 else V(0, 1, 0); x = np.cross(side, w); v, f, t = [], [], []
    for z, q in ((0, .72), (.34, 1.0), (.66, .82)):
        for s in range(sides):
            a = 2 * math.pi * (s + .3) / sides; zz = z + (.10 * math.cos(a) * (z > .3)) + rr.uniform(-.02, .02)
            v.append(V(base) + w * h * zz + (x * math.sin(a) * flat - side * math.cos(a)) * r * q * rr.uniform(.92, 1.06)); t.append(zz)
    v.append(V(base) + w * h - side * -r * lean); t.append(1.0); n = sides
    for j in range(2):
        for s in range(n): a, b = j * n + s, j * n + (s + 1) % n; f.append((a, b, b + n, a + n))
    f += [(2 * n + s, 2 * n + (s + 1) % n, 3 * n) for s in range(n)] + [tuple(range(n))[::-1]]
    m = kit_bm(M(v, f)); m.t = np.array(t); return m

def build(k):
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.10, 1.18), 'root', (0, .45, 1.20))
    k.chain(['neck1', 'head'], [(0, .72, 1.22), (0, .98, 1.12), (0, 1.55, .88)], 'body')
    k.bone('jaw', (0, 1.12, .76), 'head', (0, 1.50, .64)); k.bone('eye_l', (-.30, 1.27, 1.05), 'head')
    k.chain(['tail1', 'tail2'], [(0, -1.12, 1.36), (0, -1.38, 1.34), (0, -1.86, 1.16)], 'body')
    legs = {'leg1': (V(-.36, .52, 1.06), V(-.45, .44, .62), V(-.46, .56, .17)), 'leg2': (V(-.34, -.74, 1.08), V(-.44, -.86, .60), V(-.45, -.80, .17))}
    for n, p in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], list(p) + [p[2] + V(0, .22, -.10)], 'body')

    # Trunk and legs -----------------------------------------------------------------
    parts = [ball((0, .44, 1.20), (.53, .58, .54), 4), ball((0, -.15, 1.18), (.52, .70, .47), 4), ball((0, -.72, 1.17), (.46, .50, .46), 4), ball((0, .86, 1.12), (.40, .36, .40), 3),
             tube([(0, -1.0, 1.34), (0, -1.24, 1.37), (0, -1.46, 1.30)], [.15, .085, .060], 8, 7)]
    for n, (h, b, c) in legs.items():
        s = 1 if n == 'leg1' else 1.04
        for sx in (-1, 1): F = V(-sx, 1, 1); parts.append(tube([(h + V(.06, 0, .10)) * F, (h * .5 + b * .5) * F, b * F, (b * .4 + c * .6) * F, (c + V(0, 0, -.12)) * F], [.27 * s, .28 * s, .205 * s, .165 * s, .19 * s], 12, 13))
    k.add(blend(parts, .042, 3, 2600), lit(DEEP, MID, -.7, .7), 'stone', ['body', 'neck1', 'head', 'tail1', 'tail2'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], smooth=False, fit=True)

    r = np.random.default_rng(12); first = len(k.parts)
    def slab_(c, d, way, L, w, b, th=.09, col=None, lift=.0, blunt=.16, bevel=.010, **kw):
        p, n = skin(k, c, d, lift); way = unit(way); way = way - n * (way @ n) * .88
        k.add(shard(p - unit(way) * L * .3, way, n + unit(way) * .10, L, w, th, int(r.integers(9999)), bevel, blunt=blunt), col or lit(DEEP, LIGHT, -.6, 1.1), 'stone', b, smooth=False, vary=.12, **kw)
    # overlapping slabs on flanks and back, from the rump forwards
    for y, rows in ((-1.02, (35, 0, 72, 108)), (-.74, (18, 54, 90)), (-.44, (0, 38, 74, 108)), (-.14, (20, 56, 92, 124)), (.16, (0, 40, 76, 108)), (.42, (22, 60))):
        for a in sorted(rows, key=lambda a: -a):
            for sx in ((1,) if a == 0 else (-1, 1)):
                d = V(sx * math.sin(math.radians(a)), 0, math.cos(math.radians(a)))
                slab_((0, y, 1.18), d, (0, -1, -.45 * abs(d[0])), .50 * r.uniform(.92, 1.08), .40 * r.uniform(.92, 1.08), 'body')

    # Head ---------------------------------------------------------------------------
    hd = lambda m, c=None, b='head', kind='stone', **kw: k.add(m, lit(DEEP, LIGHT, -.6, 1.1) if c is None else c, kind, b, smooth=False, **kw)
    sk = [(.17, 1.50, 1.02), (.21, 1.50, .80), (.30, 1.24, 1.20), (.36, 1.18, .86), (.20, 1.12, 1.40), (.36, .86, 1.36), (.42, .84, .92), (.24, 1.2, .72), (.26, .86, .74)]
    hd(hull([(s * x, y, z) for x, y, z in sk for s in (-1, 1)], .016), lit(DEEP, MID), fit=True)
    # snout: a blunt trunk with a leaning disc and two slanted nostrils
    N = frame((0, 1.60, .895), (0, 1, .16), (0, 0, 1)); ro = [(-.10, .155), (.10, .155), (.185, .06), (.20, -.06), (.13, -.145), (-.13, -.145), (-.20, -.06), (-.185, .06)]
    hd(hull([(x * 1.08, 1.34, .92 + z * 1.12) for x, z in ro] + [tuple((N @ V(x * .96, y * .96, -.03, 1))[:3]) for x, y in ro], .010), lit('#4a3a4a', '#7b5f72', -.7, .9))
    hd(hull([(x, y, z) for x, y in ro for z in (-.05, .015)] + [(x * .85, y * .85, .04) for x, y in ro], .010).at(N), lit('#5d4760', '#92708a', -.7, .8))
    hd(shard((0, 1.60, 1.045), (0, -1, .32), (0, .3, 1), .46, .26, .06, 3, .010, blunt=.2), lit(MID, '#8a6d7d'))
    for sx in (-1, 1):
        k.add(almond((N @ V(sx * .078, -.005, .040, 1))[:3], N[:3, 2], N[:3, :3] @ V(-sx * .22, 1, 0), .135, .062, .012, .6, 2), '#150d14', 'skin', 'head', smooth=True)
        hd(shard((sx * .20, 1.44, .98), (sx * .28, -1, .12), (sx, .2, .3), .42, .20, .06, 5, .010), lit(DEEP, LIGHT))                                  # side of the snout
        # brow: two long stones that rise from the bridge of the nose, and forelocks behind
        hd(shard((sx * .11, 1.40, 1.10), (sx * .16, -.72, .66), (sx * .35, .7, .6), .68, .27, .13, 6, .012), lit(DEEP, '#8f7680', -.5, 1.0))
        hd(shard((sx * .22, 1.30, 1.10), (sx * .52, -.86, .42), (sx * .7, .4, .7), .62, .23, .11, 7, .012), lit(DEEP, '#8f7680', -.5, 1.0))
        hd(shard((sx * .06, 1.22, 1.30), (sx * .10, -.60, .80), (0, .8, .6), .58, .26, .12, 8, .012), lit(DEEP, LIGHT, -.5, 1.0))
        # cheeks
        hd(shard((sx * .27, 1.26, .93), (sx * .42, -1, .10), (sx, .35, .1), .66, .36, .10, 9, .012), lit(DEEP, '#8f7680', -.7, .9))
        hd(shard((sx * .24, 1.24, .80), (sx * .42, -.9, -.42), (sx, .4, -.1), .48, .28, .08, 10, .012), lit(DEEP, LIGHT, -.7, .9))
        # tusks
        q = [V(sx * .19, 1.38, .76), V(sx * .37, 1.56, .665), V(sx * .55, 1.72, .73), V(sx * .62, 1.78, .96), V(sx * .55, 1.74, 1.26)]
        t = limb(q, [.085, .115, .110, .078, .004], 6, 9, .006, 4); hd(t, mix(mix('#8d6a58', '#c9a58a', smooth(0, .3, t.t)), '#ecd2b4', smooth(.4, 1, t.t)), kind='bone')
        hd(shard(q[0] + V(0, -.03, .05), q[1] - q[0], (sx * .3, .2, 1), .22, .22, .06, 11, .008), lit(DEEP, LIGHT))
    e, o, al = V(-.335, 1.275, 1.06), unit(V(-1, .75, .12)), V(.42, .62, -.36)
    k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    k.add(almond(e - o * .03, o, al, .28, .19, .05), '#1b0f1c', 'stone', 'eye_l', smooth=True, mirror=True)
    k.add(almond(e, o, al, .20, .115, .055), '#f03cc8', 'glow', 'eye_l', smooth=True, glow=.80, mirror=True)
    k.add(almond(e + o * .034, o, al, .085, .055, .026), '#ffc4f2', 'glow', 'eye_l', smooth=True, glow=1, mirror=True)
    hd(hull([(s * x, y, z) for x, y, z in ((.12, 1.52, .73), (.09, 1.50, .64), (.19, 1.16, .76), (.16, 1.14, .60), (.13, 1.40, .75)) for s in (-1, 1)], .012), lit('#4a3444', '#7b5f72', -.8, .6), 'jaw')
    hd(hull([(s * x, y, z) for x, y, z in ((.11, 1.50, .755), (.15, 1.2, .765), (.10, 1.48, .735), (.14, 1.2, .74)) for s in (-1, 1)]), '#6e2f4a', 'jaw', 'skin')

    # Mane: pointed stones around the neck, each row over the next one --------------------
    for y, z0, rows, L, b in ((.62, 1.20, (16, 48, 80), .56, 'body'), (.84, 1.16, (0, 32, 64, 96), .54, 'neck1'), (1.00, 1.14, (18, 50, 84), .48, 'neck1')):
        for a in rows:
            for sx in ((1,) if a == 0 else (-1, 1)):
                d = V(sx * math.sin(math.radians(a)), .10, math.cos(math.radians(a))); p, n = skin(k, (0, y, z0), d, -.03)
                k.add(shard(p, unit(V(d[0] * .62, -1, .62 * d[2] - .15)), n, L * r.uniform(.92, 1.12), .29 * r.uniform(.95, 1.1), .12, int(r.integers(9999)), .012), lit(DEEP, '#8a717b', -.5, 1.0), 'stone', b, smooth=False, vary=.12)

    # Crystals -------------------------------------------------------------------------------
    def grow(x, y, h, rad, way, b='body', seed=0, sink=.10, small=True):
        p, n = k.on_body((x, y, 3), (0, 0, -1)); w = unit(way)
        for i, (dx, hh) in enumerate(((0, 1), (.62, .55))[:2 if small else 1]):
            m = quartz(p - w * sink * h + V(dx * rad * (1 if x >= 0 else -1), .5 * rad * dx, 0), w + V(dx * .30 * (1 if x >= 0 else -1), .10 * dx, 0), h * hh * 1.1, rad * (1 if i == 0 else .62), .55, seed + i * 7)
            c = mix(mix('#e86fc0', '#9a50bd', smooth(.10, .42, m.t)), '#c58be6', smooth(.45, 1.0, m.t)); k.add(m, c, 'crystal', b, smooth=False, glow=.42 * (1 - smooth(.05, .6, m.t)) + .13)
    grow(0, 1.12, .42, .11, (0, -.42, 1), 'neck1', 1); grow(0, .92, .60, .15, (0, -.38, 1), 'neck1', 2); grow(0, .67, .94, .225, (0, -.20, 1), 'body', 3)
    for sx in (-1, 1):
        grow(sx * .32, .53, .62, .19, (sx * .60, -.32, 1), 'body', 4 + sx); grow(sx * .22, .86, .46, .13, (sx * .50, -.45, 1), 'neck1', 8 + sx, small=False)
        grow(sx * .45, .40, .36, .14, (sx * 1.0, -.30, .7), 'body', 12 + sx, small=False); grow(sx * .30, -.80, .38, .13, (sx * .6, -.75, 1), 'body', 16 + sx, small=False)
    grow(0, -.78, .66, .20, (0, -.72, 1), 'body', 21); grow(0, -1.00, .42, .14, (0, -.95, 1), 'body', 22); grow(0, -1.16, .28, .10, (0, -1.2, 1), 'tail1', 23, small=False)
    # tail tuft
    tc = V(0, -1.42, 1.31)
    for i, (dx, dz, h) in enumerate(((0, .0, .46), (.42, .25, .36), (-.42, .25, .36), (.30, -.42, .34), (-.30, -.42, .34), (0, .55, .34))):
        m = quartz(tc, (dx, -1, dz - .22), h, .095, .3, 30 + i); k.add(m, mix(mix('#e86fc0', '#9a50bd', smooth(.10, .45, m.t)), '#cf98ea', smooth(.5, 1.0, m.t)), 'crystal', 'tail2', smooth=False, glow=.40 * (1 - smooth(.05, .6, m.t)) + .13)

    # Legs ----------------------------------------------------------------------------------------
    for n, (h, b, c) in legs.items():
        A, B, C = (n + '_l_' + q for q in 'abc'); fr_ = n == 'leg1'
        lg = lambda m, col, bone, kind='stone': k.add(m, col, kind, bone, smooth=False, mirror=True, vary=.10)
        def on(z, a, lift=0.0):
            q = b * ((z - c[2]) / (b[2] - c[2])) + c * (1 - (z - c[2]) / (b[2] - c[2])) if z < b[2] else h * ((z - b[2]) / (h[2] - b[2])) + b * (1 - (z - b[2]) / (h[2] - b[2]))
            d = rot('z', a) @ V(-1, 0, 0); p, nn = skin(k, q, d, lift); return p, d
        for z, a, L, w, col, bn in ((1.22, -25, .52, .44, None, A), (1.22, 35, .50, .40, None, A), (.98, 5, .46, .40, SAND if fr_ else None, A), (.86, -48, .38, .30, SAND if fr_ else None, A), (.72, 30, .36, .30, '#6d4f66' if fr_ else None, B), (.60, -30, .32, .28, None, B)):
            p, d = on(z, a, .0); col_ = lit(DEEP, LIGHT, -.6, 1.0) if col is None else lit(lighter(col, .72), col, -.6, .7)
            lg(shard(p + V(0, 0, L * .35), V(0, 0, -1) + d * (.10 if z > 1 else .02), d + V(0, 0, .15), L, w, .09, int(r.integers(9999)), .010, blunt=.18), col_, bn)
        for i in range(7):                                                                          # cuffs
            a = i * 360 / 7 + 10; p, d = on(.26, a, -.015); lg(plate(p + V(0, 0, .0), d + V(0, 0, .18), (0, 0, 1), (.115, .115 + .02 * (i % 2)), .07, 70 + i, 7, .0), lit(CUFF, SAND, -.7, .8), C)
        for i, (a, x) in enumerate(((20, -.085), (-20, .085), (75, -.15), (-75, .15))):               # split hooves
            q = c + V(x * 1.0, .10 if i < 2 else -.02, -.17); w_, l_ = (.082, .155) if i < 2 else (.06, .11)
            lg(hull([(q[0] + u * w_, q[1] + v_ * l_, q[2] + z) for u in (-1, 1) for v_, z in ((-1, 0), (1, 0), (-1, .12), (.35, .155), (.8, .07))], .012).turn('z', a * .35, tuple(q)), lit('#2a1b22', '#5e444c'), C, 'claw')
    for p in k.parts[first:]:
        if p['kind'] == 'stone' and set(p['weights']) <= {'body'}: p['fit'] = True
    k._bvh = None

    # Saddle -----------------------------------------------------------------------------------------
    p, n = k.on_body((-3, -.04, 1.56), (1, 0, 0)); FOOT = V(max(p[0] - .115, -.49), -.04, 1.56)
    top = V(0, -.24, 1.99); LE = '#6e3f3d'
    k.sockets(top, top + V(-.18, .44, .21), FOOT, 'body', (0, 1.72, .78), 'head', (0, 1.0, 2.0))
    k.layer = 'saddle'
    k.seat(top, .62, .48, .46, color=LE, shell='#4d2f2f', rim='#5a3634', rim_kind='leather', panel='#5d3537', emblem=None, caps=GOLD, lean=12)
    k.handle(top + V(-.19, .40, -.08), top + V(.19, .40, -.08), .26, (0, .10, 1), .034, metal='#5a3634', wood='#5a3634')
    k.add(hull([(x, y, z) for x, z in ((-.24, 1.90), (.24, 1.90), (-.30, 1.74), (.30, 1.74)) for y in (-.60, .20)], .02), '#4d2f2f', 'leather', 'seat')
    P, O = k.loop((0, -.22, 1.18), (0, 1, 0), 28, 152, 23, .035); k.strap(P, O, .72, .035, '#4d3440', '#3c2631', 'body')
    k.girth((0, .0, 1.18), (0, 1, 0), 0, 360, .13, .016, 40, buckles=(176, 364), color=LE)
    k.girth((0, -.44, 1.18), (0, 1, 0), 0, 360, .13, .016, 40, buckles=(176, 364), color=LE)
    for sx in (-1, 1):                                                              # short stirrups beside the blanket
        k.stirrup((sx * -FOOT[0], FOOT[1], FOOT[2] + .34), .20, 'body', size=.088, width=.055, side=sx)
        k.strap([(sx * .24, FOOT[1], 1.90), (sx * .38, FOOT[1], 1.93), (sx * (-FOOT[0] - .02), FOOT[1], 1.92), (sx * -FOOT[0], FOOT[1], FOOT[2] + .32)], [(0, 0, 1), (0, 0, 1), (sx * .7, 0, .7), (sx, 0, 0)], .055, .014, LE, bone='body')
    k.layer = 'reinforced'
    for y in (.13, -.57):
        P, O = k.loop((0, y, 1.18), (0, 1, 0), 24, 156, 23, .040); k.strap(P, O, .10, .055, '#b8923f', '#e0bd68', 'body', 'metal')
        for i in (1, 5, 17, 21): k.add(ball(P[i] + O[i] * .055, .022, 1), '#8f6f2e', 'metal', 'body')
    for sx in (-1, 1):
        for y in (.40,): k.add(ring(top + V(sx * .19, y + .012, .06), (0, .1, 1), .038, .013, 9, 5), GOLD, 'metal', 'seat'); k.add(ring(top + V(sx * .11, y + .03, .195), (1, 0, 0), .040, .013, 9, 5), GOLD, 'metal', 'seat')
        k.add(tube([top + V(sx * .27, .28, -.05), top + V(sx * .285, .0, -.08), top + V(sx * .27, -.28, -.04)], .024, 7, 10), GOLD, 'metal', 'seat', smooth=True)
    B = rot('x', 12); arch = [B @ V(x, 0, z) + top + V(0, -.305, .03) for x, z in ((-.24, .28), (-.16, .45), (0, .505), (.16, .45), (.24, .28))]
    k.add(tube(arch, .024, 7, 22), GOLD, 'metal', 'seat', smooth=True)
    k.layer = 'advanced'
    k.gem(top + V(0, .455, .185), (0, 1, .2), (0, 0, 1), .052, '#d87cf0', 'seat')
    for y in (.13, -.57):
        for a in (40, 140): P, O = k.loop((0, y, 1.18), (0, 1, 0), a, a + 1, 3, .10); k.gem(P[1], O[1], (0, 0, 1), .045, '#d87cf0', 'body')
    k.layer = 'armor'
    for a0 in (36, 58, 122, 144):
        for y in (-.05, -.39):
            P, O = k.loop((0, y, 1.18), (0, 1, 0), a0 - .5, a0 + .5, 3, .072); k.add(plate(P[1], O[1], (0, 1, 0), (.150, .105), .04, a0 + int(y * 10) + 20, 7, 0), '#8f7a78', 'metal', 'body')
    for sx in (-1, 1):
        b = 'leg1_l_a' if sx < 0 else 'leg1_r_a'
        for i, (z, w) in enumerate(((1.24, .24), (1.04, .21))):
            p, n = skin(k, (sx * .36, .50, z), (sx, .1, .1), .075); k.add(plate(p, unit(V(sx, .1, .35)), (0, 0, 1), (w, w * .62), .055, 20 + i, 8, .012), '#8f7a78', 'metal', b); k.add(ball(p + V(sx * .055, 0, .02), .030, 1), GOLD, 'metal', b)
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, -.86, 1.42), (-sx, 0, 0), .02); q = p + V(sx * .0, 0, .02)
        k.bag(q, (sx, -.12, .12), (0, 0, 1), (.36, .28, .18), bone='body'); k.bag(q + V(sx * .17, -.02, -.05), (sx, -.12, .08), (0, 0, 1), (.24, .18, .10), '#7d4d3e', 'body', buckle=False)
        k.strap([q + V(sx * .03, 0, .14), V(sx * .30, -.74, 1.70), V(sx * .20, -.56, 1.80)], [(sx, 0, .5), (sx * .6, 0, 1), (0, 0, 1)], .08, .016, LE, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        a = 152 if sx < 0 else 28; P, O = k.loop((0, -.22, 1.18), (0, 1, 0), a - 8, a - 7, 3, .085) if sx > 0 else k.loop((0, -.22, 1.18), (0, 1, 0), a + 7, a + 8, 3, .085)
        k.banner(P[1] + V(sx * .035, -.13, .16), (sx, 0, .10), (0, 0, 1), (.26, .50), '#7b3f5b', '#d9b06a', bone='body')
    P, O = k.loop((0, .28, 1.10), (0, 1, -.42), 150, 390, 40, .03); k.strap(P, O, .09, .016, LE, bone='skin')
