"""Gloomskitter, a six-legged night hunter with overlapping stone plates, eight eyes and two stinging tails."""
from kit import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm, skin

DEEP, DARK_, MID, LIGHT = '#21172c', '#36263f', '#523d62', '#775b90'
LILAC, PALE = '#9560bd', '#c9a0e2'
#        y,   middle z, half width, half height
BODY = [(.92, .86, .20, .20), (.70, .88, .29, .27), (.45, .895, .36, .335), (.15, .91, .395, .36), (-.15, .915, .395, .35), (-.45, .92, .355, .31),
        (-.75, .95, .285, .255), (-1.00, .985, .20, .175), (-1.22, 1.02, .13, .115)]
_y = [-b[0] for b in BODY]
def prof(y): return [float(np.interp(-y, _y, [b[i] for b in BODY])) for i in (1, 2, 3)]

def shell(y0, y1, spec, seed=0, dent=.011, bulge=1.06):
    """Faceted plate lying around the back (0 = top) or belly (180), from y0 back to y1. Its end stands off the body.
    spec: (angle, how far this corner reaches back, how far it stands off)."""
    grid = []
    for a, e, l in spec:
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); col = []
        for y, k_ in ((y0, .985), (y0 + (y1 - y0) * .42, bulge + l * .35), (y1 - e, 1.03 + l), (y1 - e * .8 + .02, .95 + l * .7), (y0 - .02, .90)):
            cz, rx, rz = prof(max(y, y1 - .06)); col.append((s * rx * k_, y, cz + c * rz * k_))
        grid.append(col)
    n = len(spec); v = [p for col in grid for p in col]; f = []
    for i in range(n - 1):
        for j in range(5):
            a, b, c, d = i * 5 + j, i * 5 + (j + 1) % 5, (i + 1) * 5 + (j + 1) % 5, (i + 1) * 5 + j
            f += [(a, b, c), (a, c, d)] if (i * 2 < n - 1) ^ (j % 2) else [(a, b, d), (b, c, d)]
    f += [tuple(range(5)), tuple(range((n - 1) * 5, n * 5))[::-1]]
    return kit_bm(chip(M(v, f), dent, seed))

def fin(y0, y1, tip, z0, z1, wide, high=.6, bevel=.005):
    """Shark fin on the back between y0 (front) and y1, its point at tip = (y, z)."""
    ty, tz = tip; my, mz = y0 + (ty - y0) * .50, z0 + (tz - z0) * high
    return hull([(0, y0, z0 - .01), (0, my, mz), (0, ty, tz)] + [(s * x, y, z) for s in (-1, 1) for x, y, z in
                ((wide, y0 * .55 + y1 * .45, (z0 + z1) / 2 - .05), (wide * .62, y1, z1 - .04), (wide * .34, (my + y1) / 2 - .02, (mz + z1) / 2), (wide * .3, y0 - .02, z0 - .04))], bevel)


def build(k):
    k.zoom = .97
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.12, .92), 'root', (0, .35, .90))
    k.chain(['neck1', 'head'], [(0, .56, .89), (0, .74, .88), (0, 1.20, .80)], 'body')
    k.bone('jaw', (0, .98, .70), 'head', (0, 1.25, .50)); k.bone('eye_l', (-.17, 1.05, .82), 'head')
    #        hip, elbow, knee, tip
    legs = {'leg1': (V(-.26, .44, .74), V(-.50, .54, .61), V(-.67, .62, .95), V(-.92, .80, 0)),
            'leg2': (V(-.32, -.04, .74), V(-.54, -.12, .61), V(-.72, -.20, .92), V(-.96, -.32, 0)),
            'leg3': (V(-.26, -.42, .78), V(-.47, -.56, .66), V(-.66, -.70, .97), V(-.90, -1.02, 0))}
    for n, (h, d, e, f) in legs.items(): k.chain([f'{n}_l_{c}' for c in 'abc'], [h, e, e + (f - e) * .92, f], 'body')
    T = curve([V(-.07, -1.02, 1.00), V(-.17, -1.30, 1.06), V(-.33, -1.60, 1.28), V(-.48, -1.70, 1.66), V(-.57, -1.56, 2.00), V(-.61, -1.26, 2.20), V(-.61, -.98, 2.16), V(-.60, -.86, 2.05)], 11)
    sting = [T[10] + V(0, -.01, .03), V(-.595, -.76, 1.95), V(-.585, -.705, 1.82), V(-.575, -.70, 1.68), V(-.56, -.735, 1.52)]
    k.chain([f'tail_l_{i}' for i in range(1, 7)], [T[0], T[2], T[4], T[6], T[8], T[10], sting[-1]], 'body')

    # Trunk --------------------------------------------------------------------
    def tone(v, n): return mix(DEEP, mix(DARK_, MID, smooth(.2, 1, n[:, 2])), smooth(-.8, .5, n[:, 2]))
    parts = [tube([(0, b[0], b[1]) for b in BODY], [b[2] * .97 for b in BODY], 18, 30, [b[3] / b[2] for b in BODY])]
    for h, d, e, f in legs.values():
        for sx in (-1, 1): parts.append(ball((h + V(.02, 0, .0)) * V(-sx, 1, 1), (.13, .15, .13), 3))
    k.add(blend(parts, .04, 3, 2200), tone, 'stone', ['body', 'neck1'], smooth=False, fit=True)

    # Back plates, each row over the next --------------------------------------
    side = lambda *s: [(-a, e, l) for a, e, l in s[::-1]] + [(0, .02, .05)] + list(s)
    rows = [(.70, .20, 1.0), (.26, -.20, 1.0), (-.12, -.50, .92), (-.42, -.76, .8), (-.68, -.98, .7), (-.90, -1.14, .55)]
    for i, (y0, y1, s) in enumerate(rows):
        sp = side((13, -.02 * s, .04), (33, .15 * s, .20 if i else .15), (54, -.05 * s, .06), (80, .22 * s, .32 if i else .25), (101, -.03 * s, .08), (118, .02, .02))
        def dye(v, n, y0=y0, y1=y1): return lit(DARK_, LIGHT, -.3, .9)(v, n) * (.36 + .80 * smooth(y0 - .10, y1 - .12, v[:, 1]))[:, None]
        k.add(shell(y0, y1, sp, i), dye, 'stone', 'body', smooth=False, fit=True, vary=.07)
    for i, (y0, y1) in enumerate(((.66, .34), (.38, .04), (.08, -.28), (-.24, -.58), (-.54, -.86), (-.82, -1.08))):   # belly bands
        sp = [(180 + a, e, l) for a, e, l in ((-62, .0, .0), (-38, .02, .03), (-14, .05, .05), (14, .05, .05), (38, .02, .03), (62, .0, .0))]
        k.add(shell(y0, y1, sp, 20 + i, .005, 1.02), lit(DEEP, '#5a4a58', -1, .4), 'stone', 'body', smooth=False, vary=.06)

    # Fins on the back ----------------------------------------------------------
    violet = lambda z0, z1: lambda v, n: mix(mix('#5f4775', LILAC, smooth(z0, z0 + (z1 - z0) * .55, v[:, 2])), '#b484d8', smooth(z0 + (z1 - z0) * .45, z1, v[:, 2]))
    for y0, y1, ty, tz, w in ((.74, .26, .20, 1.66, .15), (.30, -.12, -.18, 1.53, .16), (-.06, -.44, -.50, 1.50, .15), (-.40, -.72, -.79, 1.44, .125), (-.68, -.94, -1.01, 1.36, .10)):
        z = lambda y: prof(y)[0] + prof(y)[2] * 1.04
        k.add(fin(y0, y1, (ty, tz), z(y0), z(y1) + .02, w), violet(z(y0), tz), 'leaf', 'body', smooth=False)

    # Head -----------------------------------------------------------------------
    def head(m, c=None, kind='stone', b='head', **kw): k.add(m, lit(DARK_, LIGHT, -.35, .9) if c is None else c, kind, b, smooth=False, **kw)
    sk = [(.14, .60, 1.18), (.30, .58, 1.02), (.31, .62, .78), (.18, .66, .58), (.10, 1.02, 1.14), (.255, .95, 1.00), (.05, 1.21, .98), (.225, 1.08, .74), (.12, 1.14, .57), (.05, 1.26, .72)]
    head(hull([(s * x, y, z) for x, y, z in sk for s in (-1, 1)], .008), lit(DARK_, MID, -.6, .8), fit=True)
    head(kit_bm(blade([(0, 1.12, .86), (0, 1.24, .74), (0, 1.27, .60), (0, 1.235, .42)], [.05, .075, .065, .003], [.09, .10, .075, .003], (0, 1, .2), 7, .002, 2)), lit(DEEP, MID, -.5, .8))    # beak
    head(shard((0, 1.24, .82), (0, -.62, .72), (0, 1, .8), .60, .17, .045, 3, .007))                   # forehead
    head(fin(.98, .64, (.56, 1.45), 1.09, 1.19, .10, .55), lambda v, n: mix(MID, '#80609c', smooth(1.12, 1.42, v[:, 2])))
    for sx in (-1, 1):
        head(shard((sx * .07, 1.17, 1.02), (sx * .34, -1, .36), (sx * .62, .35, 1), .74, .32, .085, 4, .009))              # brow, ends in a point
        head(shard((sx * .245, .95, .92), (sx * .36, -1, .06), (sx * 1, .30, .30), .52, .34, .085, 5, .009))              # cheek
        head(shard((sx * .215, .99, .67), (sx * .30, -1, -.02), (sx * 1, .2, -.35), .46, .20, .05, 6, .007), lit(DEEP, MID, -.8, .7))
    # eyes: four on each side
    eyes = [((-.42, 1, .25), .029, .040), ((-1.12, 1, .42), .041, .058), ((-.46, 1, -.19), .027, .033), ((-1.0, 1, -.10), .036, .043)]
    c0 = V(0, .92, .82); mid = np.mean([skin(k, c0, d)[0] for d, w, h in eyes], axis=0)
    k.bones['eye_l']['at'] = mid; k.bones['eye_r']['at'] = mid * V(-1, 1, 1)
    for d, w, h in eyes:
        p, n = skin(k, c0, d); fr = frame(p, n + V(-.1, .1, 0), (-.25, 0, 1))
        k.add(ball((0, 0, -.004), (w * 1.32, h * 1.32, .016), 2).at(fr), '#24142c', 'skin', 'eye_l', mirror=True)
        k.add(ball((0, 0, .004), (w, h, .026), 3).at(fr), '#ff3fb4', 'glow', 'eye_l', smooth=True, glow=.85, mirror=True)
        k.add(ball((w * .1, h * .2, .021), (w * .50, h * .48, .012), 2).at(fr), '#ffd0f4', 'glow', 'eye_l', smooth=True, glow=1, mirror=True)
    # mandibles
    for sx in (-1, 1):
        m = kit_bm(blade([(sx * .18, 1.00, .68), (sx * .29, 1.09, .65), (sx * .335, 1.22, .53), (sx * .29, 1.33, .38), (sx * .16, 1.40, .24)], [.06, .098, .088, .058, .003], [.055, .065, .055, .034, .003], (sx * .35, .55, 1), 10, .003, 6, .2))
        head(m, mix(mix('#6d5080', '#b185d2', smooth(.02, .25, m.t)), '#e0c0f2', smooth(.35, 1, m.t)), 'claw', 'jaw')
        head(limb([(sx * .12, .96, .70), (sx * .22, 1.05, .69)], [.075, .078], 6, 3, .004), lit(DEEP, MID), b='jaw')

    # Legs ------------------------------------------------------------------------
    for n, (h, d, e, f) in legs.items():
        A, B, C = (f'{n}_l_{c}' for c in 'abc'); g = f - e; w = unit(g); o = unit(V(f[0] - h[0], (f - h)[1], 0)); o = unit(o - w * (o @ w)); s = np.cross(w, o)
        def leg(m, b, c=None, kind='stone', **kw): k.add(m, lit(DEEP, MID, -.8, .7) if c is None else c, kind, b, smooth=False, mirror=True, **kw)
        leg(limb([h + V(.06, 0, .02), h + (d - h) * .45], [.115, .105], 8, 3, .005, 1), A)
        leg(limb([h + (d - h) * .30, d + (d - h) * .10], [.082, .074], 7, 3, .005, 2), A, lit(DARK_, '#665468', -.8, .7))
        leg(ball(d, .082, 2), A)
        leg(limb([d, d * .45 + e * .55, e], [.072, .078, .060], 7, 4, .005, 3), A, lit(DARK_, '#665468', -.8, .7))
        # knee armour: pointed above, a ridge outside
        P = lambda t, x, y: e + g * t + s * x + o * y
        leg(hull([P(-.13, 0, -.005), P(-.02, .075, .03), P(-.02, -.075, .03), P(-.03, .055, -.075), P(-.03, -.055, -.075), P(.17, .105, .03), P(.17, -.105, .03), P(.06, 0, .115), P(.24, 0, .125), P(.20, .06, -.085), P(.20, -.06, -.085),
                  P(.44, .072, .035), P(.44, -.072, .035), P(.50, 0, .075), P(.46, 0, -.06)], .009), B, lit(DARK_, LIGHT, -.7, .75))
        leg(limb([P(.36, 0, .0), P(.60, 0, .0)], [.070, .055], 6, 3, .004, 5), B)
        # claw: a long blade whose upper point lies over the knee armour
        m = kit_bm(blade([P(.27, 0, .120), P(.40, 0, .105), P(.56, 0, .060), P(.78, 0, .035), P(1.0, 0, 0)], [.010, .072, .088, .056, .003], [.018, .040, .066, .046, .003], tuple(s), 12, .002, 6, .0))
        lo, hi = {'leg1': ('#9d74c0', '#d0aae6'), 'leg2': ('#7f6296', '#a880c4'), 'leg3': ('#7f6296', '#a880c4')}[n]
        leg(m, [B, C], mix(mix('#66527a', lo, smooth(.0, .25, m.t)), hi, smooth(.3, .95, m.t)), 'claw')

    # Tails -------------------------------------------------------------------------
    way = np.gradient(T, axis=0)
    for i in range(10):
        p, q = T[i], T[i + 1]; w = unit(q - p); L = np.linalg.norm(q - p); out = unit(np.cross(w, V(1, 0, 0))); out = out if out @ (p - V(-.45, -1.22, 1.6)) > 0 else -out
        r = np.interp(i, [0, 3, 9], [.118, .108, .080]); sd = np.cross(w, out); pts = []
        for t, r1 in ((-.10, .66), (.22, .92), (.80, 1.10), (1.04, .88)):
            for j in range(6):
                a = math.radians(j * 60); u = math.cos(a) * (1.10 if j == 0 else 1.0)
                pts.append(p + w * L * (t + (.10 if j == 0 and t > .5 else 0)) + (out * u + sd * math.sin(a)) * r * r1)
        k.add(hull(pts, .008), lit(DARK_, LIGHT, -.7, .9), 'stone', f'tail_l_{i // 2 + 1}', smooth=False, mirror=True, vary=.06)
        k.add(ball(p, r * .74, 2), DEEP, 'stone', f'tail_l_{i // 2 + 1}', mirror=True)
    m = tube(sting, [.058, .100, .104, .060, .003], 8, 15, 1.12, (0, 1, 0))
    inner = smooth(-.05, .07, (m.v[:, 1] - np.interp(-m.v[:, 2], [-p[2] for p in sting], [p[1] for p in sting])))
    heat = np.clip(m.t * 1.0 - .20 + .42 * inner * smooth(.30, .6, m.t), 0, 1)
    col = mix(mix(mix('#5d1c3c', '#c81c44', smooth(0, .22, heat)), '#ff4a44', smooth(.30, .60, heat)), '#ffd872', smooth(.62, .92, heat))
    k.add(chip(m, .004, 3), col, 'glow', 'tail_l_6', smooth=False, glow=smooth(.05, .9, heat) * .85, mirror=True)
    for a in (0, 120, 240):
        w = unit(sting[1] - sting[0]); u = rot(tuple(w), a) @ unit(np.cross(w, V(1, 0, 0)))
        k.add(shard(sting[0] + u * .062 - w * .02, w + u * .30, u, .19, .15, .028, 80 + a, .004), lit('#5a2c48', '#8a3a58'), 'stone', 'tail_l_6', smooth=False, mirror=True)

    # Saddle --------------------------------------------------------------------------
    top = V(0, -.26, 1.55); LE, RED_, HULL = '#6b4338', '#74353c', '#4a3032'
    k.sockets(top, top + V(-.18, .38, .23), (-.48, -.10, 1.11), 'body', (0, 1.45, .52), 'head', (0, .75, 1.66))
    ys = (.20, .06, -.12, -.32, -.50, -.62); rings = []
    for i, y in enumerate(ys):
        w = (62, 60, 62, 66, 60, 48)[i]; P, O = k.loop((0, y, .93), (0, 1, 0), 90 - w, 90 + w, 17, .026)
        P[:, 2] = np.maximum(P[:, 2], np.interp(y, [-.62, -.5, .1, .20], [1.38, 1.49, 1.49, 1.44]) - 2.6 * P[:, 0] ** 2); rings.append((P, O))
    v = [p for P, O in rings for p in P] + [p - o * .03 for P, O in rings for p, o in zip(P, O)]; f = []; nn = 17; N = nn * len(ys)
    for j in range(len(ys) - 1):
        for i in range(nn - 1): a = j * nn + i; f += [(a, a + 1, a + nn + 1, a + nn), (N + a, N + a + nn, N + a + nn + 1, N + a + 1)]
    edge = [(0, i) for i in range(nn)] + [(j, nn - 1) for j in range(1, len(ys))] + [(len(ys) - 1, i) for i in range(nn - 2, -1, -1)] + [(j, 0) for j in range(len(ys) - 2, 0, -1)]
    for q, (a, b) in enumerate(edge): a2, b2 = edge[(q + 1) % len(edge)]; f.append((a * nn + b, N + a * nn + b, N + a2 * nn + b2, a2 * nn + b2))
    rim = [rings[a][0][b] for a, b in edge]
    k.layer = 'saddle'
    k.add(kit_bm(M(v, f)), '#4c3c50', 'leather', 'seat', smooth=40)
    k.seat(top, .60, .44, .44, color=RED_, shell=HULL, rim='#5a3634', rim_kind='leather', panel=HULL, emblem=None, caps=None, lean=16, sag=.05)
    k.add(hull([(x, top[1] + y, z) for x, z in ((-.20, 1.48), (.20, 1.48), (-.25, 1.36), (.25, 1.36)) for y in (-.29, .29)], .02), HULL, 'leather', 'seat')
    B = rot('x', 16)                                                                        # quilted cushion of the backrest
    for i, z in enumerate((.09, .22, .345)):
        for x in (-1, 1):
            k.add(box((0, 0, 0), ((.086, .086, .072)[i], .026, (.062, .062, .056)[i]), .024, segments=1).move(x * (.089, .089, .075)[i], .026, z).turn('x', 16).move(top + V(0, -.294, .029)), RED_, 'leather', 'seat', smooth=True)
    for sx in (-1, 1):                                                                      # a grip on each side
        a, b = top + V(sx * .18, .50, -.12), top + V(sx * .18, .27, -.08)
        pts = [a, a + V(0, .01, .20), a + V(0, -.03, .315), (a + b) / 2 + V(0, 0, .345), b + V(0, .03, .275), b + V(0, -.01, .16), b]
        k.add(tube(pts, .031, 8, 26), LE, 'leather', 'seat', smooth=True)
        c = curve(pts, 27)
        for i in range(3, 24, 3): k.add(ring(c[i], c[i + 1] - c[i - 1], .030, .008, 8, 4), DARK, 'leather', 'seat')
        for p in (a, b): k.add(ring(p + V(0, 0, .035), (0, 0, 1), .034, .012, 9, 5), DARK, 'leather', 'seat')
    k.girth((0, .10, .92), (0, 1, 0), 0, 360, .085, .020, 48, buckles=(200, 340), color=LE)
    k.girth((0, -.66, .95), (0, 1, 0), 0, 360, .075, .012, 48, buckles=(172, 8), color=LE)
    for sx in (-1, 1): k.stirrup((sx * .48, -.10, 1.40), .17, 'body', size=.075, width=.05, side=sx)

    k.layer = 'reinforced'
    k.add(tube(rim + [rim[0]], .017, 6, 84), GOLD, 'metal', 'seat', smooth=True)
    arch = [(-.202, 0), (-.206, .26), (-.176, .40), (0, .452), (.176, .40), (.206, .26), (.202, 0)]
    k.add(tube([B @ V(x * 1.05, -.004, z * 1.02) + top + V(0, -.294, .029) for x, z in arch], .036, 6, 30, 1.2), GOLD, 'metal', 'seat', smooth=35)
    for sx in (-1, 1):
        k.add(hull([(sx * x, top[1] + y, top[2] + z) for x in (.215, .275) for y, z in ((.32, -.03), (.32, -.10), (.06, -.05), (.06, -.13), (-.30, .03), (-.30, -.07))], .010), GOLD, 'metal', 'seat')
        for y in (.24, .10, -.06, -.20): k.add(ball(top + V(sx * .277, y, -.075 + (y < 0) * .035), .012, 1), '#7d5f2c', 'metal', 'seat')
    k.layer = 'armor'
    for sx in (-1, 1):                                                                       # pointed side shield below the seat
        p, n = k.on_body((sx * 2, -.42, 1.10), (-sx, 0, 0), .045); q = [(-.12, .24), (.12, .24), (.20, .10), (.0, -.32), (-.20, .10)]
        fr = frame(p, (sx, 0, .22), (0, 0, 1))
        k.add(hull([(x * 1.1, y * 1.1, 0) for x, y in q] + [(x, y, .02) for x, y in q], .005).at(fr), GOLD, 'metal', 'body')
        k.add(hull([(x * .84, y * .84, .016) for x, y in q] + [(x * .74, y * .74, .032) for x, y in q], .005).at(fr), '#5d4a55', 'metal', 'body')
    for y, a, w in ((.275, .0, .12),):                                                        # collar in front of the saddle
        P, O = k.loop((0, y, .92), (0, 1, a), 24, 80, 11, .024); k.strap(P, O, w, .02, '#5d4a55', GOLD, 'body', 'metal')
        P, O = k.loop((0, y, .92), (0, 1, a), 100, 156, 11, .024); k.strap(P, O, w, .02, '#5d4a55', GOLD, 'body', 'metal')
    k.layer = 'advanced'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.42, 1.10), (-sx, 0, 0), .078); fr = frame(p, (sx, 0, .22), (0, 0, 1))
        k.gem(p + V(0, 0, .01), (sx, 0, .22), (0, 0, 1), .115, '#c44df0', 'body')
    k.gem(rings[0][0][8] + V(0, .0, -.03), (0, 1, .5), (0, 0, 1), .035, '#c44df0', 'seat')
    k.layer = 'bags'
    k.roll((-.21, -.70, 1.42), (.21, -.70, 1.42), .070, '#6a4a63', 'body')
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.80, 1.12), (-sx, 0, 0), .02); k.bag(p, (sx, -.25, .25), (0, 0, 1), (.20, .16, .10), LE, 'body')
        k.strap([p + V(sx * .02, 0, .08), V(sx * .17, -.76, 1.31), V(0, -.74, 1.36)], [(sx, 0, .4), (sx * .6, 0, 1), (0, 0, 1)], .05, .012, LE, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, .275, 1.10), (-sx, 0, 0), .062); k.banner(p, (sx, 0, .30), (0, 0, 1), (.14, .30), '#6b3f8a', bone='body')
        k.lantern(top + V(sx * .29, -.33, -.02), .045, '#d98cff', 'seat', hook=.05)
