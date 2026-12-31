"""Sporefang, a spider that carries a glowing mushroom."""
from sculpt import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm, skin, almond, scute, cuff, tint

DEEP, DARK_, MID, LIGHT = '#33222f', '#4b3349', '#7a5078', '#a877a4'
CREAM_, TAN, TIP, KNEE = '#c4a3a6', '#b98f86', '#a5764f', '#c795a4'
LIP, TOP, TOP2, UNDER = '#d58cc2', '#874a88', '#a865a6', '#3f2539'

def shelf(at, up, front, R, H, lobes=6, seed=0, depth=1.0, n=26, thick=.16, wave=.10):
    """A mushroom shelf: scalloped border with a thick light lip, creases that run in between the lobes, hollow below.
    front = where its broad side looks; depth = how far it reaches that way. Returns (mesh, colours)."""
    r = np.random.default_rng(seed + 11); fr = frame(at, up, front); v, c, f = [], [], []; a_ = 2 * math.pi * np.arange(n) / n; off = r.uniform(0, 6.28)
    ph = lobes * .5 * (a_ + .22 * np.sin(a_ * 2 + off)) + off; sc = np.abs(np.sin(ph)) ** .55; big = 1 + .10 * np.sin(a_ * 2 + off * 2) + r.uniform(-.025, .025, n); dip = r.uniform(-.03, .03, n)
    #        radius, height (R), colour, how much the lobes show
    for q, z, col, w in ((.20, -.10, '#33202f', 0), (.62, -.08, UNDER, .5), (.88, -thick * 1.15, '#7d4a70', 1), (.985, -thick * .95, '#c987b6', 1), (1.02, -thick * .30, LIP, 1), (.94, .02, TOP2, 1), (.74, H * .50 / R, TOP, .8), (.45, H * .86 / R, '#965b97', .45), (.17, H / R, TOP, .1)):
        for i, a in enumerate(a_):
            s = big[i] * (1 - 1.9 * wave * (1 - sc[i]) * w); up_ = (z + dip[i] * (q > .5) - .55 * wave * (1 - sc[i]) * w * (q > .4)) * R + r.uniform(-.010, .010) * R
            v.append((math.cos(a) * q * R * s, math.sin(a) * q * R * s * depth, up_)); c.append(rgb(col) * r.uniform(.90, 1.10) * (1 - .22 * (1 - sc[i]) * w))
    m = 9
    for j in range(m - 1):
        for i in range(n): a, b = j * n + i, j * n + (i + 1) % n; f += [(a, b, b + n), (a, b + n, a + n)] if (i + j) % 2 else [(a, b, a + n), (b, b + n, a + n)]
    f += [tuple(range(n))[::-1], tuple(range((m - 1) * n, m * n))]
    return M(v, f).at(fr), np.array(c)

def build(k):
    k.view = 'right'; k.texture = 2048; k.warm = .1
    k.guide = dict(size=(720, 660), turn=55, high=8, at=(0, .33, 1.17), wide=4.6, lens=130)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, .25, 1.30), 'root', (0, .55, 1.30))
    k.bone('head', (0, .62, 1.30), 'body', (0, 1.05, 1.30)); k.bone('jaw', (0, .94, 1.18), 'head', (0, 1.10, .72)); k.bone('eye_l', (-.13, 1.02, 1.46), 'head')
    k.bone('tail1', (0, -.10, 1.38), 'body', (0, -.95, 2.05))
    legs = {}
    for i, a in enumerate((55, 83, 111, 140)):
        d = V(-math.sin(math.radians(a)), math.cos(math.radians(a)), 0); c = V(0, .34, 0); L = (1.16, 1.14, 1.13, 1.18)[i]; up_ = (0, .03, 0, -.08)[i]
        p = [c + d * V(.42, .42, 0) + V(0, 0, 1.18), c + d * .74 + V(0, 0, .99), c + d * 1.00 * L + V(0, 0, 1.76 + up_), c + d * 1.38 * L + V(0, 0, 1.02), c + d * 1.52 * L]
        legs[f'leg{i + 1}'] = (p, d); f = p[4] + (p[3] - p[4]) * .10
        k.chain([f'leg{i + 1}_l_{q}' for q in 'abc'], [p[0], p[2], f, p[4]], 'body')
    def add(m, c, b, kind='scute', **kw): k.add(m, c, kind, b, smooth=kw.pop('smooth', False), **kw)
    r = np.random.default_rng(6)

    # Body: a boulder of a breast, its shield drawn out over the face ---------------------
    c = Clay(.024); c.ball((0, .36, 1.27), (.50, .56, .33)); c.ball((0, .72, 1.24), (.38, .32, .28), .10); c.ball((0, -.04, 1.36), (.34, .32, .30), .10)
    for p, d in legs.values(): c.ball(p[0] + d * .02, (.15, .15, .15), .06)
    body = c.mesh(1700, 3); add(chip(body, .006, 1), lambda v, n: mix(DEEP, '#6d4a68', smooth(-.7, .8, n[:, 2])), ['body', 'head'], fit=True)
    c = Clay(.024); c.ball((0, .32, 1.42), (.47, .50, .27)); c.ball((0, .72, 1.45), (.46, .42, .27), .12); c.ball((0, .98, 1.38), (.30, .18, .19), .10)
    c.ball((-.40, .74, 1.37), (.17, .28, .065), .06, ('y', -16)); c.ball((-.34, .30, 1.36), (.18, .30, .07), .06, ('y', -14)); c.ball((0, .40, 1.05), (.9, 1.0, .20), .02, cut=True)
    dome = c.mesh(1100, 2)
    violet = lambda v, n: mix(mix('#3f2539', '#7d4a7a', smooth(-.5, .45, n[:, 2])), '#a872a8', smooth(.45, 1, n[:, 2]) * .85)
    add(chip(dome, .019, 2), violet, ['body', 'head'], fit=True)
    k._bvh = BVHTree.FromPolygons([tuple(p) for p in dome.v], dome.f)
    # lobes of the shield: wavy borders over cheeks and flanks
    for sx in (-1, 1):
        for i, (x, y, z, wx, wy, wz, L, W, b) in enumerate(((.33, .98, 1.40, .75, .25, -.60, .24, .30, 'head'), (.40, .78, 1.42, 1, -.05, -.42, .26, .36, 'head'), (.42, .50, 1.42, 1, -.25, -.40, .27, .36, 'body'), (.38, .22, 1.42, 1, -.45, -.36, .26, .36, 'body'))):
            q, n = k.nearest((sx * x, y, z)); add(scute(q - V(sx * wx, wy, wz) * .16, (sx * wx, wy, wz), (sx * .5, .1, 1), L * 1.25, W * 1.45, (.90, 1.0, .98, .86, .55), .055, .10, .10, .16, i + 5), violet, b)
        for x, y, L, W, i in ((.05, 1.13, .17, .13, 0), (.155, 1.10, .20, .15, 1), (.27, 1.02, .19, .16, 2)):                       # fringe over the fangs
            q, n = k.nearest((sx * x, y + .1, 1.29)); add(scute(q + V(0, .0, .06), (sx * .12, .10, -1), (sx * x, .8, .1), L, W, 'shield', .04, .16, .10, .12, i + 20), lit('#573a52', '#a07099', -.6, .8), 'head')
    # eyes: two big, two at the sides, small ones below
    for sx in (-1, 1):
        for x, z, s_, b in ((.120, 1.475, .074, 'eye'), (.300, 1.425, .058, 'head'), (.175, 1.355, .026, 'head'), (.095, 1.350, .021, 'head'), (.375, 1.385, .024, 'head')):
            b = ('eye_l' if sx < 0 else 'eye_r') if b == 'eye' else b; way = unit(V(sx * x * .9, 1, .0)); p, o = k.on_body(V(sx * x, .80, z) + way * .9, -way, .0); o = unit(o + V(sx * .1, .35, .05)); fr = frame(p, o, (sx * .55, 0, 1))
            if b != 'head': k.bones[b]['at'] = p
            k.add(tube([(0, 0, -.03), (0, 0, .006), (0, 0, .012)], [s_ * 1.36, s_ * 1.28, s_ * .98], 9, 3).at(fr), '#4e2c3c', 'scute', 'head', smooth=False)
            k.add(ball((0, 0, .009 * (s_ < .05)), (s_ * .86, s_ * 1.14, s_ * .55), 3 if s_ > .06 else 2 if s_ > .05 else 1).at(fr), '#ff8c22', 'glow', b, smooth=True, glow=.62)
            if s_ > .03: k.add(ball((0, 0, s_ * .22), (s_ * .50, s_ * .70, s_ * .42), 2).at(fr), '#ffc95e', 'glow', b, smooth=True, glow=.85)
        # fangs, thick and bent, violet at the root and cream below; small feelers between them
        q = [V(sx * .20, .92, 1.22), V(sx * .275, 1.12, 1.14), V(sx * .30, 1.25, .94), V(sx * .25, 1.28, .70), V(sx * .14, 1.20, .46)]
        m = limb(q, [.10, .122, .098, .062, .004], 7, 10, .005, 3); add(m, mix(mix('#7d5474', '#c9a3a0', smooth(.20, .46, m.t)), '#b07b55', smooth(.66, 1, m.t)), 'jaw')
        add(scute(q[0] + V(sx * .02, .10, .08), q[2] - q[0] + V(0, .05, .12), (sx * .5, 1, .5), .32, .24, 'shield', .05, .16, .20, .15, 25), lit('#573a52', LIGHT), 'jaw')
        add(limb([(sx * .10, 1.00, 1.18), (sx * .11, 1.14, 1.02), (sx * .10, 1.14, .84)], [.055, .045, .008], 6, 5, .004, 5), lit(DARK_, '#8a5f84'), 'jaw')
    for i in range(4): add(scute((0, .80 - i * .27, 1.00 - .02 * (i in (1, 2))), (0, -1, 0), (0, 0, -1), .40, .42 - .03 * i, 'broad', .04, .10, .12, .05, 40 + i), lit(DEEP, '#5d4059', -1, .4), 'body')
    k._bvh = None

    # The mushroom: a ribbed stalk that opens like a funnel -----------------------------------
    B, O = V(0, -.06, 1.38), V(0, -.94, 2.08); U = unit(V(0, -.50, 1)); W0 = unit(V(0, -.80, .62)); X = V(1, 0, 0); F = np.cross(U, X)
    def funnel(t, a, lift=0.0):
        """Point and outer direction on the gills: t 0 at the stalk, 1 at the rim; angle 90 = front."""
        n = unit(W0 * (1 - t) + U * t); e = np.cross(n, X); R = np.interp(t, [0, .2, .45, .7, 1], [.27, .29, .41, .63, .86]); a = math.radians(a)
        o = X * math.cos(a) + e * math.sin(a); c = B + (O - B) * t - V(0, 0, .10 * math.sin(math.pi * t))
        return c + o * (R + lift), unit(o * .8 - n * .6)
    v, f = [], []; ts = np.linspace(0, 1.0, 7); na = 24
    for t in ts:
        for i in range(na): v.append(funnel(t, 360 * i / na)[0])
    for j in range(len(ts) - 1):
        for i in range(na): a, b = j * na + i, j * na + (i + 1) % na; f.append((a, b, b + na, a + na))
    f += [tuple(range(na))[::-1], tuple(range((len(ts) - 1) * na, len(ts) * na))]
    add(kit_bm(chip(M(v, f), .012, 2)), lambda v, n: mix('#2e1b28', '#4d2f46', smooth(1.4, 2.5, v[:, 2])), 'tail1', fit=True)
    for i in range(18):                                                                # ribs like roots, thick at the stalk, forked at the rim
        a = i * 20 + r.uniform(-4, 4); bend = 7 * math.sin(i * 2.1); pts = [funnel(t, a + bend * math.sin(t * 3.1), lf)[0] for t, lf in ((.0, .0), (.25, .005), (.55, -.01), (.80, -.005), (.99, -.03))]
        m = limb(pts, [.075, .060, .048, .052, .070], 5, 8, .006, i); add(m, lambda v, n, m=m: mix(lit('#3b2434', '#744a69', -.8, .6)(v, n), '#472b40', .5 * smooth(.6, 1, m.t)), 'tail1', vary=.10)
    pores = ((70, .62, .32, .17), (90, .70, .40, .20), (110, .60, .30, .16), (50, .68, .34, .17), (30, .60, .28, .16), (10, .69, .36, .18), (-10, .62, .26, .14), (-30, .70, .34, .15), (130, .70, .36, .18), (150, .61, .28, .16), (170, .69, .34, .18), (190, .62, .26, .14), (210, .70, .34, .15), (-50, .76, .30, .13), (230, .76, .30, .13), (90, .40, .20, .09), (50, .42, .18, .08), (130, .42, .18, .08), (-70, .76, .28, .13), (250, .76, .28, .13), (10, .44, .18, .08), (170, .44, .18, .08))
    for a, t, L, w in pores:
        a = a; p, o = funnel(t, a, -.004); q0, q1 = funnel(t - .1, a)[0], funnel(t + .1, a)[0]; way = unit(q1 - q0); o = unit(np.cross(way, np.cross(o, way)))
        k.add(almond(p - o * .012, o, way, L * 1.22, w * 1.36, .036, .8, 2), '#8a3a1c', 'glow', 'tail1', smooth=True, glow=.35)
        k.add(almond(p, o, way, L, w, .042, .8, 2), '#ff8a26', 'glow', 'tail1', smooth=True, glow=.68); k.add(almond(p + o * .018, o, way, L * .66, w * .62, .032, .8, 2), '#ffc860', 'glow', 'tail1', smooth=True, glow=.88)
    # Shelves grow out of the rim and over each other, none like the next
    def spots(m, c, seed):
        """Dark, worn patches on the top of a shelf."""
        q = np.random.default_rng(seed + 70).uniform(-1, 1, len(m.v)); q[:26 * 5] = -1; f = (q - .45) * .05
        add(m, c, 'tail1', over=('#6b3a72', lambda v, n_: f, .012))
    def cap(phi, rho, h, R, H, lean, lobes, seed, depth=.92, stem=0, wave=.10, n=26):
        """phi: 90 = front, 0 = right; rho, h = place out from the middle of the funnel and above its rim; lean = how far it looks outwards."""
        a = math.radians(phi); o = X * math.cos(a) + F * math.sin(a); at = O + o * rho + U * h; up = unit(U * .72 + V(0, 0, .28) + o * lean)
        m, c = shelf(at, up, o, R, H, lobes, seed, depth, n, wave=wave); spots(m, c, seed)
        if stem:
            q = at - up * stem - o * R * .45; m = limb([q, (q + at) / 2 - o * .02, at - up * R * .06], [R * .30, R * .32, R * .56], 9, 6, .008, seed); add(m, mix('#6d4158', '#54344e', m.t), 'tail1')
            for i in range(5): b = phi - 100 + i * 50; e = X * math.cos(math.radians(b)) + F * math.sin(math.radians(b)); k.add(almond(at - up * (stem * .42) - o * R * .12 + e * R * .36, e - up * .4, up, R * .36, R * .13, .02, 1, 1), '#ff9a3c', 'glow', 'tail1', smooth=True, glow=.7)
    m, c = shelf(O + U * .10, U, F, .92, .60, 9, 1, 1.0, 26, .10); spots(m, c * .80, 1)            # what they grow from
    for q in ((12, .64, .06, .60, .24, .42, 7, 2), (74, .57, .16, .52, .20, .36, 6, 3), (132, .66, .06, .56, .22, .44, 7, 4), (192, .66, .10, .58, .22, .42, 7, 5), (250, .74, -.04, .56, .20, .44, 6, 6), (312, .72, -.02, .58, .20, .46, 6, 7),
              (52, .40, .44, .56, .20, .26, 7, 8), (166, .42, .42, .54, .20, .32, 7, 9), (285, .38, .38, .56, .22, .26, 7, 10)): cap(*q)
    cap(330, .40, .82, .42, .14, .16, 7, 11, .95, .32); cap(110, .20, .72, .44, .16, .10, 6, 12, .9)
    cap(16, .66, .50, .30, .10, .25, 5, 13, .85, .0, .10, 20); cap(150, .62, .52, .27, .10, .30, 5, 14, .85, 0, .1, 20)
    cap(322, 1.00, .30, .38, .13, .28, 6, 15, .95, .28, .1, 22); cap(222, .96, .28, .36, .12, .30, 6, 16, .95, .26, .1, 22); cap(282, 1.08, -.12, .44, .15, .30, 6, 17, .9, .0, .1, 22)

    # Legs: dark and thin to the knee, then a spotted shin with a knob, then a long cream spike ---------
    for i, (n, (p, d)) in enumerate(legs.items()):
        A, B_, C = (n + '_l_' + q for q in 'abc'); h, e, kn, an, ft = p; rr = np.random.default_rng(i + 3)
        add(limb([h - d * .12, h * .45 + e * .55, e], [.150, .125, .108], 7, 5, .008, i), lit('#2f1e2c', '#553852', -.8, .8), A, mirror=True); add(chip(ball(e, .112, 2), .006, i), lit('#2f1e2c', '#553852', -.8, .8), A, mirror=True)
        add(limb([e, (e + kn) / 2 + d * .015, kn - V(0, 0, .02)], [.092, .100, .092], 7, 6, .008, i + 5), lambda v, n_: mix(mix('#34212f', '#5e3e5b', smooth(-.6, .7, n_[:, 2])), '#8a6079', smooth(1.52, 1.80, v[:, 2])), A, mirror=True)
        add(chip(ball(kn + V(0, 0, .01), (.092, .092, .080), 2), .008, i), KNEE, B_, mirror=True)
        m = limb([kn - (an - kn) * .05 + V(0, 0, .02), kn + (an - kn) * .10, kn + (an - kn) * .55, an - (an - kn) * .06, an + (ft - an) * .08, an + (ft - an) * .46, ft], [.060, .092, .098, .142, .134, .078, .004], 9, 30, .0085, i + 9)
        z = m.v[:, 2]; c = mix(mix(TIP, TAN, smooth(.10, .62, z)), CREAM_, smooth(.60, 1.0, z)); c = mix(c, '#8f6285', smooth(.98, 1.26, z)); c = mix(c, KNEE, smooth(1.58, 1.82, z))
        c = c * (1 + rr.uniform(-.06, .06, len(z)))[:, None]; noise = rr.uniform(-1, 1, len(z)); field = (noise - .20 - 3 * smooth(.98, .80, z) - 3 * smooth(1.55, 1.75, z)) * .05
        add(m, c, [B_, C], mirror=True, over=('#6b4266', lambda v, n_, f_=field: f_, .006))
        g = an - kn; o = unit(d + V(0, 0, .45))
        for t, q, L, w in ((.02, 0, .34, .18), (.40, 0, .36, .20), (.16, 80, .36, .18), (.22, -80, .36, .18)):                                         # a few flat slabs on the shin
            oo = rot(tuple(unit(g)), q) @ o; m = scute(kn + g * t + oo * .070, g / np.linalg.norm(g) + oo * .08, oo, L, w, 'broad', .03, .10, .22, .02, int(t * 100) + q + 100 + i)
            f2 = (rr.uniform(-1, 1, len(m.v)) - .35) * .04; add(m, lambda v, n_: mix(mix('#744970', '#a87a99', smooth(-.4, .8, n_[:, 2])), KNEE, smooth(1.50, 1.80, v[:, 2])), B_, mirror=True, vary=.08, over=('#6b4266', lambda v, n_, f_=f2: f_, .006))

    for p in k.parts:
        if p['layer'] is None and set(p['weights']) <= {'body', 'head'}: p['fit'] = True
    k._bvh = None

    # Saddle: a frame of beams stands on the breast and carries the seat ---------------
    top = V(0, .44, 2.17); LE = '#6e3f3d'; ROPE = '#c3a57e'; Z = 2.03
    k.sockets(top, top + V(-.18, .46, .17), (-.33, .62, 1.60), 'body', (0, 1.42, 1.08), 'head', (0, -.90, 3.05))
    k.layer = 'saddle'
    k.seat(top, .60, .46, .42, color=LE, shell='#4d2f2f', rim=WOOD, rim_kind='wood', panel='#5d3537', emblem=None, caps=GOLD, lean=12)
    def beam(pts, rad=.036, c='#7a4f3a', b='seat'): k.add(limb(pts, rad, 7, max(3, len(pts) * 2), .003, 1), c, 'wood', b, smooth=35)
    def lash(p, w, rad=.052, b='seat', n=3):
        w = unit(w)
        for i in range(n): k.add(ring(V(p) + w * (i - (n - 1) / 2) * .030, w, rad, .016, 8, 3), ROPE, 'rope', b, smooth=True)
    feet = {}
    for sx in (-1, 1):
        for y0, y1 in ((.80, .84), (.08, .06)):                                     # the four curved posts
            p, n = k.on_body((sx * 2, y0, 1.30), (-sx, 0, 0), .02); feet[sx, y0] = p
            pts = [p + V(sx * .01, 0, -.10), p + V(sx * .03, 0, .10), V(sx * .47, (y0 + y1) / 2 + .02 * (1 if y0 > .4 else -1), 1.76), V(sx * .37, y1, Z)]
            beam(pts, .052); lash(p + V(sx * .025, 0, .08), pts[1] - pts[0], .064, n=4); lash(V(sx * .385, y1, Z - .06), pts[3] - pts[2], .062)
        beam([(sx * .37, -.06, Z + .02), (sx * .37, 1.00, Z + .02)], .038)
        lash((sx * .37, .84, Z + .02), (0, 1, 0), .052, n=2); lash((sx * .37, .06, Z + .02), (0, 1, 0), .052, n=2)
        for y in (.91, .46, -.02): beam([(sx * .37, y, Z), (sx * .39, y, Z + .28)] if y > .5 or y < .2 else [(sx * .37, y, Z - .01), (sx * .37, y, Z + .05)], .030)
        k.stirrup((sx * .33, .62, Z), .295, 'seat', size=.085, width=.05, side=sx)
    for y in (.10, .46, .80): beam([(-.45, y, Z - .035), (.45, y, Z - .035)], .036)
    for i in range(5): k.add(box((0, .12 + i * .165, Z + .012), (.33, .075, .014), .006), ['#8a5a3c', '#7a4f3a'][i % 2], 'wood', 'seat')
    beam([(-.39, .91, Z + .28), (.39, .91, Z + .28)], .030); k.add(tube([(-.24, .91, Z + .28), (.24, .91, Z + .28)], .040, 8, 4), LE, 'leather', 'seat', smooth=True)
    for sx in (-1, 1): lash((sx * .37, .91, Z + .28), (1, 0, 0), .045, n=2)
    k.girth((0, .10, 1.28), (0, 1, 0), 0, 360, .10, .012, 44, buckles=(222, 318), color=LE)
    k.girth((0, .62, 1.28), (0, 1, .0), 180, 360, .10, .012, 24, color=LE); k.girth((0, .62, 1.28), (0, 1, 0), -8, 188, .08, .012, 24, color=LE)
    k.layer = 'reinforced'
    for sx in (-1, 1):
        beam([(sx * .39, .91, Z + .28), (sx * .41, .50, Z + .29), (sx * .39, -.02, Z + .28)], .028); lash((sx * .39, -.02, Z + .28), (0, 1, 0), .044, n=2)
        for y in (.22, .70): k.add(hull([(sx * x, y + q, z) for x, z in ((.33, Z + .065), (.42, Z + .065), (.42, Z - .06), (.40, Z + .075)) for q in (-.045, .045)], .008), GOLD, 'metal', 'seat'); k.add(ball((sx * .425, y, Z), .018, 1), '#8f6f2e', 'metal', 'seat')
        for y0 in (.80, .08): k.add(ring(feet[sx, y0] + V(sx * .012, 0, -.055), (0, 0, 1), .052, .016, 9, 5), GOLD, 'metal', 'seat')
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem((sx * .435, .46, Z + .02), (sx, 0, 0), (0, 0, 1), .055, '#ffab3c', 'seat')
    k.gem((0, .95, Z + .28), (0, 1, 0), (0, 0, 1), .045, '#ffab3c', 'seat')
    k.layer = 'armor'
    for sx in (-1, 1):                                                                  # side screens and a breast plate
        for i in range(3):
            y = .62 - i * .20; k.add(plank((sx * .400, y, Z + .29), (0, 0, -1), (sx, 0, .05), .30, .17, .03, 'point', 50 + i), '#8a5f4a', 'timber', 'seat', smooth=False)
        P, O_ = k.loop((0, .46, 1.28), (0, 1, 0), 62 if sx > 0 else 118, 12 if sx > 0 else 168, 7, .02); k.strap(P, O_, .20, .022, '#a58a78', GOLD, 'body', 'metal')
    k.layer = 'bags'
    k.roll((-.24, -.02, Z + .09), (.24, -.02, Z + .09), .075, '#8a5a50', 'seat')
    for sx in (-1, 1): k.bag((sx * .40, .16, 1.86), (sx, 0, 0), (0, 0, 1), (.24, .19, .12), bone='seat')
    k.layer = 'decor'
    for sx in (-1, 1):
        beam([(sx * .36, 1.00, Z + .10), (sx * .50, 1.02, Z + .13)], .020); k.lantern((sx * .49, 1.02, Z + .13), .120, '#ffb347', 'seat', hook=.04)
        k.banner((sx * .425, .46, Z - .04), (sx, 0, .04), (0, 0, 1), (.24, .42), '#7b3f6b', '#d9b48a', bone='seat')
