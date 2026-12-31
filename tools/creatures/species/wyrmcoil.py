"""Wyrmcoil, a floating serpent of plates with lightning between them.
It rests stretched along Y with a gentle wave up and down; the game (and k.guide_pose) coils it."""
from sculpt import *
import sculpt
from riftclaw import shard, kit_bm, almond, crack
from hollowjaw import grip

DARK_, DEEP, MID, LIGHT = '#281f33', '#3a2d4b', '#56426d', '#80608f'
CYAN = '#2fe6e6'
LEATHER, EDGE = '#6e3f3d', '#935a4c'
PAINT['scute'] = dict(cell=.30, line=.10, thin=.012, lip=.10, tone=.07, warm=.07, fade=.65, relief=.0012, facet=.055, mottle=.20, big=4, stroke=.12, stretch=(1, 1, 1), fine=32, edge=.62, width=.013, rough=.62, sky=.30, bump=.0012)
PAINT['sickle'] = dict(cell=.34, line=.05, thin=.012, lip=.06, tone=.05, warm=.06, fade=.6, relief=.0006, facet=.040, mottle=.12, big=4, stroke=.05, stretch=(1, 1, 1), fine=22, edge=.55, width=.010, rough=.56, sky=.20, bump=.0010)
for _k in ('scute', 'sickle'): sculpt.kit.PAINTED[_k] = sculpt._painted(_k)

ZS = [(-4.05, 1.96), (-3.4, 1.76), (-2.7, 1.57), (-1.75, 1.44), (-.8, 1.48), (0, 1.60), (.7, 1.75), (1.25, 1.85), (1.7, 1.86), (2.0, 1.80), (2.8, 1.60)]
RS = [(-4.05, .035), (-3.7, .068), (-3.4, .100), (-2.7, .170), (-1.75, .245), (-.8, .285), (0, .285), (.7, .290), (1.4, .265), (2.0, .215), (2.8, .12)]
_z = curve(ZS, 200)
def mid(y): return V(0, y, np.interp(y, _z[:, 0], _z[:, 1]))
def rad(y): return float(np.interp(y, [q[0] for q in RS], [q[1] for q in RS]))
def way(y): return unit(mid(y + .06) - mid(y - .06))              # along the body, towards the head
def off(y, a):                                                     # away from the spine: 0 = up, 90 = right, 180 = down
    t = way(y); a = math.radians(a); return V(0, -t[2], t[1]) * math.cos(a) + V(math.sin(a), 0, 0)
def horn(t, lo='#6c4c85', a=.0): t = np.clip(a + (1 - a) * np.asarray(t), 0, 1); return mix(mix(mix(lo, '#a878ae', smooth(.02, .36, t)), '#dda0b0', smooth(.32, .72, t)), '#f8c6a2', smooth(.76, 1, t))
def tone(lo, hi): return lambda v, n: mix(lo, hi, smooth(-.7, .95, n[:, 2]))

def loft(st, across):
    """Faceted blade through exact stations (point, half width, half thickness, ridge -1..1): sharp corners stay sharp."""
    P = np.array([V(s[0]) for s in st]); T = np.gradient(P, axis=0); v, f, t = [], [], []; n = len(st); run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    for i, (p, w, h, r) in enumerate(st):
        d = unit(T[i]); ac = V(across[i]) if np.ndim(across) > 1 else V(across); a = unit(ac - d * (ac @ d)); s = np.cross(d, a)
        for x, y in ((1, 0), (r, 1), (-1, 0), (r, -1)): v.append(V(p) + a * w * x + s * h * y); t.append(run[i] / run[-1])
    for i in range(n - 1):
        for q in range(4): a, b = i * 4 + q, i * 4 + (q + 1) % 4; f.append((a, a + 4, b + 4, b))
    f += [(0, 1, 2, 3), tuple(range((n - 1) * 4, n * 4))[::-1]]; m = M(v, f); m.t = np.array(t); return kit_bm(m)

class Lifted(dict):
    """The pose of the drawing hangs higher than the pose at rest; the pictures lift the whole model."""
    up = .92
    def items(s): bpy.data.objects['Rig'].location = (0, 0, s.up); return super().items()

def build(k):
    k.texture = 2048; k.warm = True
    k.guide = dict(size=(720, 660), turn=27, high=6, at=(0, .56, 1.56), wide=4.70, lens=120)
    k.bone('root', (0, 0, 0)); k.bone('body', mid(0), 'root', mid(.35))
    necks, tails = [.35, .80, 1.24, 1.64], [-.40, -.92, -1.46, -2.00, -2.52, -3.00, -3.42]
    k.chain([f'neck{i + 1}' for i in range(4)] + ['head'], [mid(y) for y in necks] + [mid(1.98), mid(2.7)], 'body')
    k.chain([f'tail{i + 1}' for i in range(7)], [mid(y) for y in tails] + [mid(-3.95)], 'body')
    def bone_at(y):
        if y > 1.98: return 'head'
        if y >= .35: return f'neck{sum(y >= q for q in necks)}'
        return 'body' if y > -.40 else f'tail{sum(y <= q for q in tails)}'
    row = [f'tail{i}' for i in range(7, 0, -1)] + ['body'] + [f'neck{i}' for i in range(1, 5)] + ['head']
    # The pose of the drawing: how steep each piece of the body points (degrees, towards the head) -------------
    pose, last = Lifted(), 0
    ends = necks + [1.98, 2.7]; steep = lambda a, b: math.degrees(math.atan2(*(mid(b) - mid(a))[[2, 1]]))
    base = 14 - steep(0, .35); pose['body'] = (base, 0, 0); last = base
    for i, a in enumerate((8, 0, -9, -18, -24)): q = a - steep(ends[i], ends[i + 1]); pose[(['neck1', 'neck2', 'neck3', 'neck4', 'head'])[i]] = (q - last, 0, (0, 0, 2, 4, 6)[i]); last = q
    last = base; ends = tails + [-3.95]
    for i, a in enumerate((52, 104, 146, 164, 170, 112, 14)): q = a - steep(ends[i + 1], ends[i]); pose[f'tail{i + 1}'] = (q - last, 0, 0); last = q
    k.guide_pose = pose

    # A dark core with light in it -------------------------------------------------------------------------
    ys = np.linspace(-3.88, 2.10, 46)
    k.add(tube([mid(y) for y in ys], [rad(y) * (.88 if y > -2.9 else .62) for y in ys], 10, 56), '#1fa4b0', 'glow', row, smooth=True, glow=.55, power=6)

    # Segments: big faceted sleeves, the ragged rear edge of each lies over the next one ------------------------------
    r = np.random.default_rng(21); edges = [2.10, 1.70, 1.24, .80, .36, -.08, -.52, -.98, -1.46, -1.92, -2.34, -2.72, -3.05, -3.33, -3.57, -3.77]
    ang = [0, 40, 80, 122, 158, 202, 238, 280, 320]; jag = [.34, .02, .30, .05, .22, .22, .05, .30, .02]; n = len(ang)
    for j in range(len(edges) - 1)[::-1]:
        y0, y1 = edges[j], edges[j + 1]; L = y0 - y1; v = []; turn_ = r.uniform(-3, 3)
        for t, q in ((-.12, .90), (.06, 1.00), (.52, 1.10), (1.0, 1.21)):
            y = y0 - L * t
            for i in range(n):
                a = ang[i]; w = q * (1.07 if i == 0 else 1.0) * (1.05 if jag[i] > .2 else .99)
                v.append(mid(y) + off(y, a + turn_ * (i > 0)) * rad(y) * w - way(y) * (0 if t < 1 else L * (jag[i] * (.85 if (i + j) % 2 else 1.1) - .06)))
        v += [mid(y1) + (p - mid(y1)) * .84 + way(y1) * .03 for p in v[3 * n:4 * n]]
        f = [(a_ * n + i, a_ * n + (i + 1) % n, a_ * n + n + (i + 1) % n, a_ * n + n + i) for a_ in range(4) for i in range(n)]
        pale = np.clip(.10 + .045 * j, 0, .55)
        k.add(kit_bm(M(v, f)), tone(mix(DARK_, DEEP, pale), mix(MID, LIGHT, pale)), 'scute', row, smooth=False, fit=True, vary=.08, power=7)
    # A second plate on the flanks, some of them light
    plates = []
    for j, a, w, ln in ((11, 74, 1.5, 1.35), (9, 70, 1.5, 1.35), (8, 112, 1.35, 1.15), (6, 66, 1.55, 1.40), (5, 104, 1.30, 1.10), (3, 112, 1.25, 1.05), (2, 82, 1.45, 1.10), (0, 116, 1.30, 1.10)):
        y0, y1 = edges[j], edges[j + 1]; L = y0 - y1; R = rad((y0 + y1) / 2); y = y0 - L * .02; lt = j in (11, 9, 6)
        for sx in (-1, 1):
            d = off(y, sx * a); p, _ = k.on_body(mid(y) + d * 1.2, -d, -.012)
            m = shard(p, -way(y) + d * .19, d, L * ln, R * w, .060 * R / .28 + .006, j * 31 + 7, .006 if R > .12 else .003, blunt=.12); plates.append((m, tone('#5a4273', '#9a6ea4') if lt else tone(DARK_, MID)))
    for m, c in plates: k.add(m, c, 'scute', row, smooth=False, vary=.09, fit=True, power=7)

    # Lightning: angular, branching ---------------------------------------------------------------------------------
    def bolt(ps, w, seed):
        for sx in (-1, 1):
            q = [mid(y) + off(y, sx * a) * rad(y) * 1.5 for y, a in ps]; crack(k, q, w, CYAN, row, seed + sx, .004, .85, .010, .10)
    bolt([(2.02, 128), (1.88, 112), (1.76, 92), (1.60, 80), (1.52, 56), (1.36, 46), (1.30, 24), (1.22, 14)], .056, 60); bolt([(1.52, 56), (1.38, 74), (1.22, 76), (1.12, 92)], .044, 63); bolt([(1.60, 80), (1.66, 58), (1.62, 44)], .038, 66)
    bolt([(.60, 14), (.70, 34), (.84, 46), (.88, 70), (1.00, 92)], .054, 69); bolt([(.84, 46), (.98, 42)], .036, 72)
    for i, (y, w, br) in enumerate(((-.56, .046, 0), (-1.06, .050, 1), (-1.54, .050, 0), (-2.00, .046, 1), (-2.80, .032, 0))):
        bolt([(y + .10, 22), (y + .02, 48), (y - .06, 74), (y - .02, 104), (y + .08, 138)], w, 80 + i * 6)
        if br: bolt([(y - .06, 74), (y + .10, 68), (y + .17, 54)], w * .75, 83 + i * 6)

    # Blades: a comb along the back, great ones at the sides, smaller ones below -------------------------------------
    def fin(y, a, L, w, rise=1.0, group=None, lo='#664a80', bow=1.0, flat=False):
        """Broad sickle: rises from the body, then sweeps back to a thin point."""
        for sx in ((1,) if a in (0, 180) else (-1, 1)):
            d = off(y, sx * a); p, _ = k.on_body(mid(y) + d * 1.2, -d, -.06); bk = -way(y); st = []
            for t, wd, h in ((0, .46, .17), (.16, .56, .15), (.36, .52, .12), (.58, .40, .09), (.80, .22, .05), (1.0, .004, .004)):
                st.append((p + bk * L * (.10 * t + .82 * t ** (1.25 + .35 * bow)) + d * L * rise * (.92 * t - .42 * bow * t * t), wd * w * 1.12, h * w, .22 if t < .9 else 0))
            m = loft(st, unit(off(y, 0) + d * .5) if flat else unit(bk - d * .25)); k.add(m, horn(m.t, lo), 'sickle', bone_at(y), smooth=False, group=group)
            k.add(shard(p + d * .015 + way(y) * w * .45, bk + d * .30, d, w * 1.5, w * 1.05, w * .26, int(y * 100) % 977, .006), tone(DEEP, '#6f5386'), 'scute', bone_at(y), smooth=False, group=group)
    for y, L, w, ri, g in ((1.72, .92, .24, .95, None), (1.20, .76, .22, .9, None), (.82, .50, .18, .95, None), (.12, .90, .23, .72, 'bare'), (-.66, 1.20, .30, .90, None), (-1.36, 1.10, .28, .95, None), (-1.98, .74, .22, 1.0, None), (-2.44, .58, .18, 1.0, None), (-2.92, .40, .14, 1.0, None)): fin(y, 0, L, w, ri, g)
    for y, a, L, w, ri, g, fl in ((1.80, 120, .92, .24, .66, None, False), (.46, 72, 1.16, .32, .34, 'bare', True), (-.80, 128, .66, .20, .8, None, False), (-2.60, 100, .56, .17, .75, None, False)): fin(y, a, L, w, ri, g, flat=fl)
    for y, L, w in ((-1.10, .62, .18), (-1.74, .50, .17), (-2.36, .86, .22), (-2.80, .90, .20), (-3.12, .56, .15)): fin(y, 180, L, w, .85)
    # tail: one long blade that goes on where the body ends, a shorter one beside it
    for d, L, w, s in ((V(0, -1, .06), 1.05, .15, 1), (V(0, -1, .62), .66, .12, 2), (V(0, -1, -.42), .42, .10, 3)):
        p = mid(-3.52 if s > 1 else -3.64); d = unit(d); b = V(0, -d[2], d[1]) * (-1 if s == 2 else 1)
        st = [(p + d * L * t + b * L * .10 * (t * t - t), wd * w, h, .1) for t, wd, h in ((0, .5, .05), (.14, .72, .045), (.36, .68, .034), (.66, .40, .02), (1, .004, .003))]
        m = loft(st, V(0, 0, 1)); k.add(m, horn(m.t, '#54406b'), 'sickle', 'tail7', smooth=False)

    # Head: a dark wedge under two broad pale brow plates that run out into horns ---------------------------------------------
    H = np.eye(4); H[:3, :3] = rot('x', -20) * 1.14; H[:3, 3] = (0, 2.22, 1.76)
    hp = lambda *p: (H @ np.append(V(*p), 1))[:3]; hv = lambda *p: unit(H[:3, :3] @ V(*p))
    k.bone('jaw', hp(0, .02, -.12), 'head', hp(0, .45, -.25))
    hd = lambda m, c=None, b='head', kind='scute', **kw: k.add(m.at(H), tone(DARK_, MID) if c is None else c, kind, b, smooth=False, **kw)
    hd(hull([(s * x, y, z) for x, y, z in ((.020, .72, -.23), (.055, .60, -.03), (.085, .54, -.15), (.115, .30, .08), (.165, .24, -.07), (.10, .02, .22), (.225, .02, .02), (.20, -.10, -.14), (.12, -.30, .22), (.24, -.26, .06), (.13, -.34, -.14), (.09, .22, -.14)) for s in (-1, 1)], .010), fit=True)
    m = loft([((0, .70, -.19), .025, .02, 0), ((0, .60, .0), .055, .035, 0), ((0, .36, .10), .075, .035, 0), ((0, .08, .205), .095, .04, 0), ((0, -.22, .25), .10, .045, 0), ((0, -.48, .23), .02, .02, 0)], (1, 0, 0)); hd(m, tone(DEEP, '#6a5282'))     # the ridge between them
    for sx in (-1, 1):
        S = lambda x, y, z: V(sx * x, y, z); st = [(S(.060, .60, -.06), .018, .016, 0), (S(.100, .47, .035), .078, .030, .1), (S(.150, .30, .115), .118, .040, .15), (S(.205, .06, .215), .150, .046, .15), (S(.240, -.12, .300), .185, .050, .1), (S(.262, -.175, .365), .098, .050, .1),
                                                   (S(.290, -.36, .490), .092, .046, .1), (S(.325, -.56, .555), .082, .038, .1), (S(.345, -.78, .580), .048, .022, .1), (S(.340, -1.00, .530), .003, .003, 0)]
        ac = [(sx * .55, 0, -.85)] * 5 + [(sx * .50, 0, -.85), (sx * .4, -.0, -.9), (sx * .3, .0, -1), (sx * .2, .1, -1), (sx * .2, .2, -1)]
        m = loft(st, ac); hd(m, lambda v, n, t=m.t: mix(mix(mix('#a57593', '#d5a2ae', smooth(-.6, .8, n[:, 2] * .8 + n[:, 1] * .3)), '#e2a9ad', smooth(.55, .8, t)), '#f6c6ac', smooth(.80, 1, t)), kind='sickle')
        hd(shard(S(.10, .50, -.10), S(.30, -1, .06), S(1, .25, -.2), .60, .17, .045, 7, .007), tone(DARK_, '#4e3c63'))                 # cheek
        hd(shard(S(.20, .06, -.06), S(.30, -1, -.18), S(1, .2, .1), .46, .24, .055, 9, .007), tone(DEEP, '#65507e'))
        k.add(loft([(hp(sx * .10, .0, -.15), .080, .055, 0), (hp(sx * .088, .24, -.20), .070, .050, 0), (hp(sx * .045, .44, -.23), .052, .036, 0), (hp(sx * .012, .60, -.38), .004, .004, 0)], hv(0, .3, 1)), tone(DARK_, MID), 'scute', 'jaw', smooth=False)
    e, o, al = hp(-.178, .235, -.012), hv(-1, .55, .05), hv(-.30, -1, .36)
    k.bone('eye_l', e, 'head')
    k.add(almond(e - o * .012, o, al, .37, .175, .034), '#150e1c', 'scute', 'eye_l', smooth=True, mirror=True)
    k.add(almond(e + o * .004, o, al, .310, .124, .042), CYAN, 'glow', 'eye_l', smooth=True, glow=.60, mirror=True)
    k.add(almond(e + o * .026, o, al, .15, .060, .024), '#b6fbf4', 'glow', 'eye_l', smooth=True, glow=.85, mirror=True)

    # Harness: seat on the body, belts on several segments ---------------------------------------
    k._bvh = None; top = V(0, -.04, 2.06); LE = LEATHER; foot = V(-.45, .10, 1.55)
    k.sockets(top, top + V(-.16, .39, .21), foot, 'body', hp(0, .76, -.20), 'head', hp(0, -.60, .90))
    k.layer = 'saddle'
    k.seat(top, .60, .44, .44, color=LE, shell='#4d2f2f', rim=GOLD, rim_kind='metal', panel='#5d3537', emblem=None, caps=None, lean=14)
    grip(k, top + V(-.16, .355, -.07), top + V(.16, .355, -.07), .22, (0, .12, 1), .028, LE)
    k.add(hull([(x, y, z) for x, z in ((-.20, 1.98), (.20, 1.98), (-.27, 1.80), (.27, 1.80)) for y in (-.36, .36)], .03), '#4d2f2f', 'leather', 'seat')
    k.girth(mid(-.06), (0, 1, 0), 2, 178, .56, .034, 20, color='#5d3537')                     # saddle cloth of thick leather
    for y, bk in ((.27, (205, 335)), (-.38, ()), (-.80, (150, 30)), (-1.44, (150, 30)), (.62, (150, 30))):
        k.girth(mid(y), way(y), 0, 360, .12, .034, 28, buckles=bk, color=LE)                   # the body bends between them
    for sx in (-1, 1):
        k.strap([(sx * .25, .10, 1.985), (sx * .38, .10, 1.93), (sx * .455, .10, 1.83)], [(sx * .3, 0, 1), (sx * .7, 0, .7), (sx, 0, .2)], .06, .014, LE, bone='body')
        k.stirrup((sx * .455, .10, 1.83), .145, 'body', size=.085, width=.06, side=sx)
        for ya, yb in ((-.40, -.78), (-.84, -1.42), (.29, .60)):
            pts = [k.on_body(mid(y) + off(y, sx * 62) * 1.2, -off(y, sx * 62), .040) for y in np.linspace(ya, yb, 5)]; k.strap([p for p, _ in pts], [n_ for _, n_ in pts], .055, .012, LE, bone='skin')
    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .235, .34, -.08), top + V(sx * .255, .05, -.12), top + V(sx * .24, -.28, -.06)], .024, 7, 12), GOLD, 'metal', 'seat', smooth=True)
        k.add(hull([top + V(sx * x, y, z) for x, y, z in ((.24, .10, -.09), (.24, -.12, -.09), (.31, .07, -.22), (.31, -.09, -.22), (.33, .07, -.22), (.33, -.09, -.22), (.275, .10, -.09), (.275, -.12, -.09))], .008), GOLD, 'metal', 'seat')
    for y in (.235, -.355):
        P, O = k.loop(mid(y), (0, 1, 0), 2, 178, 20, .050); k.add(tube(P, .014, 5, 16), GOLD, 'metal', 'skin', smooth=True)
    for y in (.62, -.80, -1.44):
        P, O = k.loop(mid(y), way(y), 0, 360, 9, .044)
        for i in (0, 2, 4, 6): k.add(ball(P[i], .024, 1), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .328, -.01, -.16), (sx, 0, .35), (0, 0, 1), .045, CYAN, 'seat')
    k.gem(top + V(0, .415, .16), (0, 1, .12), (0, 0, 1), .045, CYAN, 'seat')
    k.layer = 'armor'
    for y, L in ((1.02, .40), (-1.00, .36), (-1.62, .34)):
        for sx in (-1, 1):
            d = off(y, sx * 40); p, _ = k.on_body(mid(y) + d * 1.2, -d, .035); w = -way(y) + d * .10
            k.add(shard(p, w, d, L, .30, .050, 71, .010, blunt=.12), GOLD, 'metal', bone_at(y), smooth=False)
            k.add(shard(p + unit(w) * L * .07 + d * .022, w, d, L * .82, .225, .055, 71, .010, blunt=.12), '#6d6478', 'metal', bone_at(y), smooth=False)
    k.layer = 'bags'
    k.roll((-.27, -.52, 2.00), (.27, -.52, 2.00), .110, '#7a5244', 'body')
    for sx in (-1, 1): p, n = k.on_body((sx * 2, -.32, 1.68), (-sx, 0, 0), .05); k.bag(p + V(0, 0, .02), (sx, -.05, .18), (0, 0, 1), (.22, .20, .11), bone='body', buckle=False)
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.10, 1.70), (-sx, 0, 0), .04); k.banner(p + V(sx * .03, 0, .10), (sx, 0, .25), (0, 0, 1), (.20, .40), '#7b3f6b', '#d9b48a', bone='body')
        r0 = hp(sx * .115, .24, -.19); k.add(ring(r0, (sx, .15, 0), .060, .016, 12, 6), GOLD, 'metal', 'head')
        k.rein([r0 + V(sx * .02, -.03, -.05), (sx * .42, 1.75, 1.34), (sx * .54, 1.15, 1.40), (sx * .48, .66, 1.76), top + V(sx * .17, .375, .08)], .017, LE, ['head', 'neck4', 'neck3', 'neck2', 'neck1', 'seat'])
