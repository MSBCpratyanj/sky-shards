"""Wyrmcoil, a floating serpent of plates with lightning between them.
It rests stretched along Y with a gentle wave up and down; the game coils it."""
from kit import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm, skin, almond, crack
from hollowjaw import grip

DEEP, MID, LIGHT = '#2c2338', '#4a3a60', '#7b5a86'
CYAN = '#38ecec'
ZS = [(-3.6, 1.98), (-3.0, 1.78), (-2.4, 1.58), (-1.6, 1.44), (-.8, 1.48), (0, 1.60), (.7, 1.75), (1.25, 1.85), (1.7, 1.86), (2.0, 1.80), (2.8, 1.60)]
RS = [(-3.6, .02), (-3.3, .06), (-3.0, .095), (-2.4, .165), (-1.6, .235), (-.8, .280), (0, .270), (.7, .285), (1.4, .265), (2.0, .215), (2.8, .12)]
_z = curve(ZS, 200)
def mid(y): return V(0, y, np.interp(y, _z[:, 0], _z[:, 1]))
def rad(y): return float(np.interp(y, [q[0] for q in RS], [q[1] for q in RS]))
def way(y): return unit(mid(y + .06) - mid(y - .06))              # along the body, towards the head
def off(y, a):                                                     # away from the spine: 0 = up, 90 = right, 180 = down
    t = way(y); a = math.radians(a); return V(0, -t[2], t[1]) * math.cos(a) + V(math.sin(a), 0, 0)
def horn(t, lo='#5f4470'): return mix(mix(mix(lo, '#8d6595', smooth(0, .30, t)), '#c596b2', smooth(.25, .65, t)), '#f3c3a6', smooth(.66, 1, t))

def build(k):
    k.bone('root', (0, 0, 0)); k.bone('body', mid(0), 'root', mid(.35))
    necks, tails = [.35, .80, 1.24, 1.64], [-.40, -.86, -1.32, -1.78, -2.22, -2.64, -3.02]
    k.chain([f'neck{i + 1}' for i in range(4)] + ['head'], [mid(y) for y in necks] + [mid(1.98), mid(2.7)], 'body')
    k.chain([f'tail{i + 1}' for i in range(7)], [mid(y) for y in tails] + [mid(-3.5)], 'body')
    def bone_at(y):
        if y > 1.98: return 'head'
        if y >= .35: return f'neck{sum(y >= q for q in necks)}'
        return 'body' if y > -.40 else f'tail{sum(y <= q for q in tails)}'
    row = [f'tail{i}' for i in range(7, 0, -1)] + ['body'] + [f'neck{i}' for i in range(1, 5)] + ['head']

    # The core glows through every gap between the segments --------------------------
    ys = np.linspace(-3.45, 2.10, 40)
    k.add(tube([mid(y) for y in ys], [rad(y) * .90 for y in ys], 10, 52), '#25b9c4', 'glow', row, smooth=True, glow=.75, power=6); plates = []

    # Segments: big angular sleeves, each one's jagged rear edge over the next ------------
    r = np.random.default_rng(21); edges = [2.08, 1.72, 1.30, .86, .42, 0, -.42, -.84, -1.25, -1.64, -2.01, -2.35, -2.66, -2.93, -3.16, -3.34]
    n = 10
    for j in range(len(edges) - 1)[::-1]:
        y0, y1 = edges[j], edges[j + 1]; L = y0 - y1; v = []
        for t, q in ((-.08, .92), (.08, 1.02), (.60, 1.12), (1.0, 1.19)):
            y = y0 - L * t
            for i in range(n):
                a = 360 * (i + .5) / n; v.append(mid(y) + off(y, a) * rad(y) * q - way(y) * (0 if t < 1 else .03 + .26 * L * (i % 2) + r.uniform(-.02, .02)))
        v += [mid(y1) + (p - mid(y1)) * .86 + way(y1) * .03 for p in v[3 * n:4 * n]]
        f = [(a_ * n + i, a_ * n + (i + 1) % n, a_ * n + n + (i + 1) % n, a_ * n + n + i) for a_ in range(4) for i in range(n)]
        k.add(kit_bm(chip(M(v, f), .008 * min(1, rad(y0) / .2), j)), lit(DEEP, MID, -.5, .9), 'chitin', bone_at((y0 + y1) / 2), smooth=False, fit=True, vary=.10)
    # Large plates on every segment: back, flank and belly; some of them light
    for j in range(len(edges) - 2)[::-1]:
        y0, y1 = edges[j], edges[j + 1]; L = y0 - y1; ym = (y0 + y1) / 2; b = bone_at(ym); R = rad(ym); y = y0 - L * .10
        for a, w, ln, lt in ((32, 1.12, 1.20, 0), (84, 1.42, 1.28, j % 3 == 1), (142, 1.25, 1.14, j % 3 == 2)):
            for sx in (-1, 1):
                d = off(y, sx * a); p, _ = k.on_body(mid(y) + d * 1.2, -d, -.012)
                m = shard(p, -way(y) + d * .15, d, L * ln * r.uniform(.95, 1.06), R * w * r.uniform(.96, 1.06), .060 * R / .28, int(r.integers(9999)), .008 if R > .12 else .003, blunt=.12)
                plates.append((m, lit('#45335a', '#8a6498', -.6, .9) if lt else lit('#30263e', '#5a4870', -.6, .9), b))
    for m, c, b in plates: k.add(m, c, 'chitin', b, smooth=False, vary=.12, fit=True)

    # Lightning: a long branching bolt behind the head, then one across every other seam -------------
    def bolt(ps, w, seed):
        for sx in (-1, 1):
            q = [mid(y) + off(y, sx * a) * rad(y) * 1.45 for y, a in ps]; crack(k, q, w, CYAN, sorted({bone_at(y) for y, a in ps}), seed + sx, .010, 1.0, .011, .075)
    bolt([(2.02, 122), (1.84, 108), (1.66, 92), (1.50, 72), (1.36, 62), (1.30, 38), (1.22, 24)], .052, 60); bolt([(1.50, 72), (1.42, 86), (1.16, 82), (1.06, 94)], .038, 63); bolt([(1.66, 92), (1.70, 74), (1.62, 58)], .036, 66)
    bolt([(.98, 28), (.88, 48), (.76, 60), (.72, 84), (.60, 104)], .052, 69); bolt([(.76, 60), (.60, 56)], .036, 72)
    for i, (y, w) in enumerate(((-.60, .050), (-1.06, .050), (-1.47, .046), (-1.86, .042), (-2.22, .034), (-2.54, .028))):
        bolt([(y + .10, 26), (y - .02, 44), (y + .05, 66), (y - .05, 86), (y + .04, 108), (y - .04, 134)], w, 80 + i * 6); bolt([(y + .05, 66), (y + .16, 74), (y + .22, 88)], w * .75, 83 + i * 6)

    # Blades: a comb above, large curved ones at the sides and below ------------------------------
    def fin(y, a, L, w, rise=1.0, seed=0):
        for sx in ((1,) if a in (0, 180) else (-1, 1)):
            d = off(y, sx * a); p, _ = k.on_body(mid(y) + d * 1.2, -d, -.05); bk = -way(y)
            pts = [p - bk * .02, p + d * L * .30 * rise + bk * L * .20, p + d * L * .52 * rise + bk * L * .52, p + d * L * .68 * rise + bk * L * .88]
            m = kit_bm(blade(pts, [w * .50, w * .56, w * .36, .002], [w * .26, w * .20, w * .10, .002], unit(d * .55 - bk), 9, .005, seed, .15)); k.add(m, horn(m.t), 'chitin', bone_at(y), smooth=False)
            k.add(shard(p + d * .02 - bk * .10, bk + d * .62, d, L * .40, w * .95, w * .26, seed + 5, .006), lit('#4b375c', LIGHT), 'chitin', bone_at(y), smooth=False)
    for i, (y, L, w) in enumerate(((1.86, .74, .27), (1.46, .82, .30), (1.04, .58, .25), (-.98, .84, .32), (-1.55, .76, .29), (-2.06, .62, .24), (-2.50, .48, .18), (-2.86, .36, .13))): fin(y, 0, L, w, 1.15, seed=i)
    for i, (y, a, L, w, ri) in enumerate(((1.74, 128, .80, .27, 1.0), (1.16, 100, .76, .27, .9), (-.58, 98, 1.20, .40, 1.05), (-1.12, 138, .92, .33, 1.1), (-1.58, 94, .98, .31, 1.05), (-2.02, 136, .68, .24, 1.1), (-2.42, 96, .62, .20, 1.0), (-2.78, 124, .44, .15, 1.0))): fin(y, a, L, w, ri, 20 + i)
    # tail: long pointed fins
    for d, L, w, s in ((V(0, -1, .10), .92, .22, 1), (V(.42, -1, .28), .62, .16, 2), (V(-.42, -1, .28), .62, .16, 3), (V(0, -1, .75), .46, .14, 4), (V(0, -1, -.50), .52, .15, 5)):
        p = mid(-3.24 if s > 1 else -3.30); d = unit(d); m = kit_bm(blade([p, p + d * L * .30, p + d * L * .62 + V(0, 0, .02), p + d * L + V(0, 0, .07)], [.045, w * .5, w * .36, .002], [.040, .036, .022, .002], V(0, 0, 1) if abs(d[0]) < .1 else V(-d[0] * .6, 0, 1), 9, .003, s, .1)); k.add(m, horn(m.t), 'chitin', 'tail7', smooth=False)

    # Head -------------------------------------------------------------------------------------
    H = np.eye(4); H[:3, :3] = rot('x', -20) * 1.14; H[:3, 3] = (0, 2.24, 1.76)
    hp = lambda *p: (H @ np.append(V(*p), 1))[:3]; hv = lambda *p: unit(H[:3, :3] @ V(*p))
    k.bone('jaw', hp(0, .02, -.12), 'head', hp(0, .45, -.25))
    hd = lambda m, c=None, b='head', kind='chitin', **kw: k.add(m.at(H), lit(DEEP, MID, -.5, .9) if c is None else c, kind, b, smooth=False, **kw)
    sk = [(.055, .50, -.03), (.06, .46, -.14), (.17, .20, .10), (.10, .06, .20), (.12, -.26, .20), (.23, -.12, .04), (.20, .14, -.07), (.16, -.24, -.15), (.09, .20, -.15)]
    hd(hull([(s * x, y, z) for x, y, z in sk for s in (-1, 1)], .010), fit=True)
    hd(kit_bm(blade([(0, .30, .05), (0, .50, -.01), (0, .64, -.09), (0, .70, -.22)], [.12, .095, .055, .003], [.125, .080, .038, .003], (0, .3, 1), 8, .003, 2, .25)))
    hd(shard((0, .56, .015), (0, -1, .32), (0, .3, 1), .72, .17, .055, 3, .008), lit('#3c2d4e', LIGHT))
    hd(shard((0, .10, .175), (0, -1, .10), (0, 0, 1), .50, .30, .06, 4, .008), lit(DEEP, MID))
    for sx in (-1, 1):
        # broad brow plate that runs out into a long horn
        m = hull([(sx * x, y, z) for x, y, z in ((.055, .50, .03), (.12, .40, .055), (.20, .16, .10), (.285, -.14, .16), (.27, -.24, .30), (.17, -.20, .33), (.10, .10, .235), (.06, .36, .115), (.23, -.06, .27), (.15, .28, .15), (.12, -.10, .20), (.20, -.20, .15))], .010)
        hd(m, lambda v, n, s=0: mix('#85608a', '#cfa2b4', smooth(-.3, .8, n[:, 2] * .7 + n[:, 1] * .3)))
        m = kit_bm(blade([(sx * .20, -.06, .22), (sx * .245, -.30, .33), (sx * .27, -.56, .52), (sx * .245, -.78, .82)], [.10, .105, .068, .003], [.062, .056, .036, .003], (0, .55, 1), 9, .003, 6, .2)); hd(m, horn(.30 + .70 * m.t))
        hd(shard((sx * .17, .16, -.05), (sx * .36, -1, -.05), (sx, .2, -.1), .52, .20, .05, 7, .007), lit('#3c2d4e', LIGHT))
        m = kit_bm(blade([(sx * .19, .0, -.10), (sx * .29, -.18, -.16), (sx * .37, -.40, -.26), (sx * .38, -.62, -.44)], [.055, .075, .050, .002], [.030, .032, .02, .002], (0, .5, 1), 8, .003, 8, .2)); hd(m, horn(m.t))
        hd(shard((sx * .05, .50, -.055), (sx * .26, -1, -.02), (sx, .3, 0), .42, .11, .035, 9, .006), lit('#3c2d4e', LIGHT))
        k.add(kit_bm(blade([hp(sx * .09, .02, -.15), hp(sx * .075, .26, -.19), hp(sx * .035, .44, -.21), hp(sx * .012, .54, -.32)], [.065, .060, .048, .003], [.06, .05, .036, .003], hv(0, .3, 1), 7, .002, 5)), lit(DEEP, MID), 'chitin', 'jaw', smooth=False)
    e, o, al = hp(-.182, .225, .008), hv(-1, .62, .10), hv(-.36, -1, .30)
    k.bone('eye_l', e, 'head')
    k.add(almond(e - o * .018, o, al, .30, .135, .04), '#170f20', 'chitin', 'eye_l', smooth=True, mirror=True)
    k.add(almond(e, o, al, .245, .092, .044), CYAN, 'glow', 'eye_l', smooth=True, glow=.80, mirror=True)
    k.add(almond(e + o * .024, o, al, .10, .046, .026), '#ccfffb', 'glow', 'eye_l', smooth=True, glow=1, mirror=True)

    # Harness: seat on the body, belts on several segments ---------------------------------------
    k._bvh = None; top = V(0, -.04, 2.05); LE = '#6e3f3d'; foot = V(-.43, .10, 1.55)
    k.sockets(top, top + V(-.16, .39, .21), foot, 'body', hp(0, .76, -.20), 'head', hp(0, -.60, .90))
    k.layer = 'saddle'
    k.seat(top, .60, .44, .44, color=LE, shell='#4d2f2f', rim=GOLD, rim_kind='metal', panel='#5d3537', emblem=None, caps=None, lean=14)
    grip(k, top + V(-.16, .355, -.07), top + V(.16, .355, -.07), .22, (0, .12, 1), .028, LE)
    k.add(hull([(x, y, z) for x, z in ((-.20, 1.97), (.20, 1.97), (-.27, 1.80), (.27, 1.80)) for y in (-.36, .36)], .03), '#4d2f2f', 'leather', 'seat')
    k.girth(mid(-.06), (0, 1, 0), 2, 178, .52, .030, 20, color='#5d3537')                     # saddle cloth of thick leather
    for y, bk in ((.27, (205, 335)), (-.38, ()), (-.86, (150, 30)), (-1.40, (150, 30)), (.66, (150, 30))):
        k.girth(mid(y), way(y), 0, 360, .12, .032, 28, buckles=bk, color=LE)                   # the body bends between them
    for sx in (-1, 1):
        k.strap([(sx * .24, .10, 1.985), (sx * .36, .10, 1.93), (sx * .435, .10, 1.83)], [(sx * .3, 0, 1), (sx * .7, 0, .7), (sx, 0, .2)], .06, .014, LE, bone='body')
        k.stirrup((sx * .435, .10, 1.83), .145, 'body', size=.085, width=.06, side=sx)
        for ya, yb in ((-.40, -.84), (-.88, -1.38), (.29, .64)):
            pts = [k.on_body(mid(y) + off(y, sx * 62) * 1.2, -off(y, sx * 62), .035) for y in np.linspace(ya, yb, 5)]; k.strap([p for p, _ in pts], [n_ for _, n_ in pts], .055, .012, LE, bone='skin')
    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .235, .34, -.08), top + V(sx * .255, .05, -.12), top + V(sx * .24, -.28, -.06)], .024, 7, 12), GOLD, 'metal', 'seat', smooth=True)
        k.add(hull([top + V(sx * x, y, z) for x, y, z in ((.24, .10, -.09), (.24, -.12, -.09), (.31, .07, -.22), (.31, -.09, -.22), (.33, .07, -.22), (.33, -.09, -.22), (.275, .10, -.09), (.275, -.12, -.09))], .008), GOLD, 'metal', 'seat')
    for y in (.215, -.335):
        P, O = k.loop(mid(y), (0, 1, 0), 2, 178, 20, .046); k.add(tube(P, .014, 5, 16), GOLD, 'metal', 'skin', smooth=True)
    for y in (.66, -.86, -1.40):
        P, O = k.loop(mid(y), way(y), 0, 360, 9, .040)
        for i in (0, 2, 4, 6): k.add(ball(P[i], .024, 1), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .328, -.01, -.16), (sx, 0, .35), (0, 0, 1), .045, CYAN, 'seat')
    k.gem(top + V(0, .415, .16), (0, 1, .12), (0, 0, 1), .045, CYAN, 'seat')
    k.layer = 'armor'
    for y, L in ((.98, .40), (-1.00, .36), (-1.58, .36)):
        for sx in (-1, 1):
            d = off(y, sx * 40); p, _ = k.on_body(mid(y) + d * 1.2, -d, .035); w = -way(y) + d * .10
            k.add(shard(p, w, d, L, .30, .050, 71, .010, blunt=.12), GOLD, 'metal', bone_at(y), smooth=False)
            k.add(shard(p + unit(w) * L * .07 + d * .022, w, d, L * .82, .225, .055, 71, .010, blunt=.12), '#6d6478', 'metal', bone_at(y), smooth=False)
    k.layer = 'bags'
    k.roll((-.27, -.50, 1.99), (.27, -.50, 1.99), .110, '#7a5244', 'body')
    for sx in (-1, 1): p, n = k.on_body((sx * 2, -.32, 1.68), (-sx, 0, 0), .05); k.bag(p + V(0, 0, .02), (sx, -.05, .18), (0, 0, 1), (.22, .20, .11), bone='body', buckle=False)
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.10, 1.70), (-sx, 0, 0), .04); k.banner(p + V(sx * .03, 0, .10), (sx, 0, .25), (0, 0, 1), (.20, .40), '#7b3f6b', '#d9b48a', bone='body')
        r0 = hp(sx * .105, .24, -.17); k.add(ring(r0, (sx, .15, 0), .060, .016, 12, 6), GOLD, 'metal', 'head')
        k.rein([r0 + V(sx * .02, -.03, -.05), (sx * .42, 1.75, 1.34), (sx * .54, 1.15, 1.40), (sx * .48, .66, 1.76), top + V(sx * .17, .375, .08)], .017, LE, ['head', 'neck4', 'neck3', 'neck2', 'neck1', 'seat'])
