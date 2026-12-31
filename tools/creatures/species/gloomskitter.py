"""Gloomskitter, a six-legged night hunter with overlapping stone plates, eight eyes and two stinging tails."""
from sculpt import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm, skin, scute, cuff, tint, almond
import sculpt

PAINT['slab'] = dict(cell=.17, line=.20, thin=.018, lip=.12, tone=.10, warm=.10, fade=.45, relief=.0016, facet=.10, mottle=.30, big=5, stroke=.20, stretch=(1, 1, 1), fine=24, edge=1.4, width=.014, rough=.78, sky=.24, bump=.0014)
kit.PAINTED['slab'] = sculpt._painted('slab')

DEEP, DARK_, MID, LIGHT = '#2a1e2e', '#3c2b44', '#614767', '#94709c'
EDGE_, LILAC = '#ae8cb4', '#9a62bc'
#        y,   middle z, half width, half height: a thin neck, a heavy breast, rising to the tails
BODY = [(.74, .72, .19, .19), (.56, .77, .25, .26), (.40, .81, .35, .35), (.12, .85, .40, .39), (-.18, .89, .395, .38), (-.48, .94, .35, .33),
        (-.76, .99, .28, .26), (-1.00, 1.03, .19, .18), (-1.22, 1.06, .12, .11)]
_y = [-b[0] for b in BODY]
def prof(y): return [float(np.interp(-y, _y, [b[i] for b in BODY])) for i in (1, 2, 3)]

def shell(y0, y1, spec, seed=0, dent=.006, first=.90, wall=.16):
    """Thick shield around the back from y0 back to y1, rising all the way so that its end stands off the body. spec: (angle, how far
    this corner reaches back, how far out it stands). Returns the mesh and its columns (front, middle, rear end)."""
    grid = []; r = np.random.default_rng(seed + 40)
    for a, e, l in spec:
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); col = []
        for y, q in ((y0, first), (y0 + (y1 - y0) * .46, first + (l - first) * .66), (y1 - e, l), (y1 - e + .045, l - wall), (y0 - .02, first - .09)):
            cz, rx, rz = prof(max(y, y1 - .10)); col.append(V(s * rx * q, y, cz + c * rz * q))
        grid.append(col)
    n = len(spec); half = n // 2                                          # the same dents on both sides
    for i in range(half + 1):
        d = r.uniform(-dent, dent, (5, 3)); d[:, 0] *= i < half
        for j in range(5): grid[i][j] = grid[i][j] + d[j]; grid[n - 1 - i][j] = grid[i][j] * V(-1, 1, 1)
    v = [q for col in grid for q in col]; f = []
    for i in range(n - 1):
        for j in range(5):
            a, b, c, d = i * 5 + j, i * 5 + (j + 1) % 5, (i + 1) * 5 + (j + 1) % 5, (i + 1) * 5 + j
            f += [(a, b, c), (a, c, d)] if (i * 2 < n - 1) ^ (j % 2) else [(a, b, d), (b, c, d)]
    f += [tuple(range(5)), tuple(range((n - 1) * 5, n * 5))[::-1]]
    return kit_bm(M(v, f)), grid

def edges(k, points, bone, radius=.006, color=EDGE_, **kw):
    """The light that a painter sets on the edge of a plate: a thin line from corner to corner."""
    ms = []
    for a, b in zip(points[:-1], points[1:]):
        a, b = V(a), V(b); ms.append(tube([a, (a + b) / 2, b], [radius * .55, radius, radius * .55], 4, 3))
    k.add(join(ms), color, 'edge2', bone, smooth=True, **kw)

def shark(y0, y1, tip, z0, z1, wide, high=.62, bevel=.006):
    """Fin on the back between y0 (front) and y1: bowed in front, steep behind, its point at tip = (y, z)."""
    ty, tz = tip; my, mz = y0 + (ty - y0) * .52, z0 + (tz - z0) * high; hy, hz = ty + (y0 - ty) * .04, z1 + (tz - z1) * .40
    return hull([(0, y0, z0 - .03), (0, my, mz), (0, ty, tz), (0, y0 + (ty - y0) * .22, z0 + (tz - z0) * .26), (0, hy, hz)] + [(s * x, y, z) for s in (-1, 1) for x, y, z in
                ((wide, y0 * .5 + y1 * .5, (z0 + z1) / 2 - .06), (wide * .62, y1, z1 - .06), (wide * .42, (my + y1) / 2, (mz + z1) / 2 - .02), (wide * .3, y0 - .02, z0 - .06))], bevel)


def build(k):
    k.texture = 2048; k.warm = .3
    k.guide = dict(size=(720, 660), turn=42, high=6, at=(0, -.15, 1.09), wide=3.85, lens=130)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.12, .90), 'root', (0, .35, .84))
    k.chain(['neck1', 'head'], [(0, .56, .79), (0, .74, .76), (0, 1.20, .62)], 'body')
    k.bone('jaw', (0, .98, .58), 'head', (0, 1.25, .38)); k.bone('eye_l', (-.17, 1.05, .70), 'head')
    #        hip, elbow, knee, tip
    legs = {'leg1': (V(-.27, .44, .62), V(-.52, .56, .50), V(-.76, .70, .82), V(-1.04, .90, 0)),
            'leg2': (V(-.33, -.04, .66), V(-.58, -.10, .52), V(-.82, -.16, .86), V(-1.08, -.26, 0)),
            'leg3': (V(-.27, -.42, .72), V(-.52, -.56, .60), V(-.76, -.74, .97), V(-1.02, -1.02, 0))}
    for n, (h, d, e, f) in legs.items(): k.chain([f'{n}_l_{c}' for c in 'abc'], [h, e, e + (f - e) * .92, f], 'body')
    T = curve([V(-.07, -1.02, 1.05), V(-.18, -1.28, 1.12), V(-.34, -1.52, 1.34), V(-.49, -1.60, 1.70), V(-.58, -1.46, 2.04), V(-.62, -1.16, 2.24), V(-.62, -.88, 2.19), V(-.61, -.76, 2.07)], 11)
    sting = [T[10] + V(0, -.015, .035), V(-.61, -.72, 2.02), V(-.60, -.665, 1.90), V(-.59, -.635, 1.75), V(-.575, -.665, 1.54)]
    k.chain([f'tail_l_{i}' for i in range(1, 7)], [T[0], T[2], T[4], T[6], T[8], T[10], sting[-1]], 'body')
    def add(m, c, b, kind='scute', **kw): k.add(m, c, kind, b, smooth=kw.pop('smooth', False), **kw)

    # Trunk --------------------------------------------------------------------
    c = Clay(.022); c.limb([(0, b[0], b[1]) for b in BODY], [b[2] * .94 for b in BODY], .05)
    for h, d, e, f in legs.values(): c.ball(h + V(.02, 0, .02), (.14, .16, .15), .08)
    body = c.mesh(1700, 3); add(chip(body, .007, 1), lambda v, n: mix('#231924', '#4a3745', smooth(-.9, .7, n[:, 2])), ['body', 'neck1'], 'slab', fit=True)
    stone = lambda v, n: mix(mix(DARK_, MID, smooth(-.30, .35, n[:, 2])), LIGHT, smooth(.40, .90, n[:, 2]))

    # Back: six thick shields, each rises out from under the one before and ends in corners that stand off ------------
    side = lambda *s: [(-a, e, l) for a, e, l in s[::-1]] + [(0, .05, 1.26)] + list(s)
    for i, (y0, y1, s) in enumerate(((.47, .04, 1.1), (.10, -.34, 1.1), (-.28, -.66, .95), (-.60, -.90, .75), (-.85, -1.12, .55))):
        o = lambda l: 1 + (l - 1) * (1 + .30 * (i > 2))
        sp = side((15, .0, o(1.16)), (36, .19 * s, o(1.44)), (56, -.01 * s, o(1.20)), (77, .25 * s, o(1.46)), (95, -.06 * s, o(1.12)), (108, -.03, .97))
        m, g = shell(y0, y1, sp, i, first=.84, wall=.22)
        def dye(v, n, y0=y0, y1=y1): return stone(v, n) * (.34 + .78 * smooth(y0 - .08, y1 + .06, v[:, 1]))[:, None]
        add(m, dye, 'body', 'slab', fit=True, vary=.05)
        edges(k, [q[2] for q in g[1:-1]], 'body')
        for j in (3, 5, 6, 7, 9): edges(k, [g[j][1], g[j][2]], 'body', .0035, '#7c6084')                    # its ridges
    for i, (y0, y1) in enumerate(((.42, .12), (.16, -.16), (-.12, -.44), (-.40, -.70), (-.66, -.94))):   # belly bands
        m, g = shell(y0, y1, [(180 + a, e, l) for a, e, l in ((-62, .0, 1.0), (-38, .02, 1.06), (-14, .05, 1.09), (14, .05, 1.09), (38, .02, 1.06), (62, .0, 1.0))], 20 + i, .004, .97, .10); add(m, lit('#2a1e27', '#4d3b47', -1, .4), 'body', 'slab', vary=.05)

    # Fins on the back: they lean back, light along their edge -------------------------
    violet = lambda z0, z1: lambda v, n: mix(mix('#6a3488', '#a548cf', smooth(z0, z0 + (z1 - z0) * .45, v[:, 2])), '#d78af0', smooth(z0 + (z1 - z0) * .45, z1, v[:, 2]) * .9)
    for i, (y0, y1, ty, tz, w) in enumerate(((.46, .06, -.08, 1.62, .12), (.10, -.30, -.46, 1.70, .12), (-.26, -.60, -.80, 1.64, .11), (-.56, -.82, -1.02, 1.51, .09), (-.78, -1.02, -1.18, 1.41, .07))):
        z = lambda y: prof(y)[0] + prof(y)[2] * 1.12; grp = 'bare' if i < 4 else None
        add(shark(y0, y1, (ty, tz), z(y0) + .01, z(y1) + .05, w), violet(z(y0), tz), 'body', 'edge2', group=grp)
        my, mz = y0 + (ty - y0) * .52, z(y0) + (tz - z(y0)) * .62; edges(k, [(0, y0 + (ty - y0) * .22, z(y0) + .01 + (tz - z(y0)) * .26), (0, my, mz + .003), (0, ty, tz)], 'body', .007, '#ecbcf6', group=grp)

    # Head: a short wedge in front of a thin neck, under a brow plate with corners of its own ------
    def head(m, c=None, b='head', kind='slab', **kw): add(m, stone if c is None else c, b, kind, **kw)
    sk = [(.10, 1.10, .82), (.21, 1.03, .78), (.25, .98, .60), (.24, .74, .52), (.20, .66, .92), (.075, 1.17, .62), (.125, 1.08, .47), (.035, 1.19, .50), (.13, .70, .47), (.03, 1.13, .42)]
    head(hull([(s * x, y, z) for x, y, z in sk for s in (-1, 1)], .008), lit('#2f2232', '#574155', -.7, .7), fit=True)
    head(kit_bm(blade([(0, 1.12, .60), (0, 1.205, .52), (0, 1.225, .42), (0, 1.19, .29)], [.05, .070, .052, .003], [.075, .080, .052, .003], (0, 1, .2), 7, .002, 2)), lit('#2f2232', '#6a5068', -.5, .8))    # beak
    head(shark(1.00, .70, (.56, 1.42), .96, 1.06, .095, .60), lambda v, n: mix(MID, '#a86cc4', smooth(1.04, 1.36, v[:, 2]))); edges(k, [(0, .90, 1.075), (0, .77, 1.245), (0, .56, 1.42)], 'head', .006, '#d3a4de')
    for sx in (-1, 1):
        q = lambda *p: [V(sx * x, y, z) for x, y, z in p]
        roof = q((.0, 1.20, .82), (.0, 1.02, 1.03), (.0, .72, 1.15), (.33, .60, 1.15), (.27, 1.00, .88), (.13, 1.17, .82), (.24, .78, 1.05)); head(hull(roof + q((.24, 1.00, .80), (.11, 1.12, .76), (.24, .70, .94), (.0, .74, .97), (0, 1.12, .77)), .009))
        cheek = q((.275, 1.00, .87), (.26, .76, 1.03), (.36, .70, 1.01), (.50, .57, .85), (.37, .74, .72), (.31, .92, .69), (.255, 1.02, .74), (.37, .78, .86)); head(hull(cheek + q((.22, .74, .72), (.22, .74, .94), (.22, .95, .74)), .009))
        head(hull(q((.23, 1.00, .60), (.35, .70, .64), (.39, .60, .58), (.29, .70, .48), (.13, 1.04, .46), (.16, .74, .46)), .007), lit('#2f2232', MID, -.8, .7))
        edges(k, [roof[2], roof[3], roof[6], roof[4], roof[5], roof[0]], 'head'); edges(k, [roof[0], roof[1], roof[2]], 'head', .005); edges(k, [cheek[2], cheek[3], cheek[4], cheek[5], cheek[6]], 'head'); edges(k, [cheek[0], cheek[7], cheek[3]], 'head', .0035, '#7c6084')
    # eyes: four on each side in two rows, slanted, set into dark sockets under the brow
    eyes = [((-.34, 1, .08), .105, .056), ((-1.00, 1, .12), .150, .074), ((-.42, 1, -.30), .070, .046), ((-1.02, 1, -.28), .088, .054)]
    c0 = V(0, .90, .72); mid = np.mean([skin(k, c0, d)[0] for d, L, h in eyes], axis=0)
    k.bones['eye_l']['at'] = mid; k.bones['eye_r']['at'] = mid * V(-1, 1, 1)
    for d, L, h in eyes:
        p, n = skin(k, c0, d); al = V(-.62, -.45, .50)
        k.add(almond(p, n, al, L * 1.42, h * 1.55, .008, .9, 2), '#1c1020', 'smooth', 'eye_l', smooth=True, mirror=True)
        m = almond(p + n * .003, n, al, L, h, .016, .9, 3); far = np.linalg.norm(m.v - p, axis=1) / (L / 2); k.add(m, mix('#ff8fe0', '#d22fc0', smooth(.15, .8, far)), 'glow', 'eye_l', smooth=True, glow=.72, mirror=True)
        k.add(almond(p + n * .014, n, al, L * .42, h * .42, .009, .9, 2), '#ffe2fa', 'glow', 'eye_l', smooth=True, glow=.9, mirror=True)
    # mandibles
    for sx in (-1, 1):
        m = kit_bm(blade([(sx * .16, .97, .56), (sx * .29, 1.06, .55), (sx * .345, 1.17, .44), (sx * .305, 1.25, .30), (sx * .19, 1.31, .17)], [.06, .104, .094, .058, .003], [.055, .070, .058, .034, .003], (sx * .35, .55, 1), 10, .003, 6, .2))
        head(m, mix(mix('#7d5a90', '#bd8cd6', smooth(.02, .25, m.t)), '#e6c2ee', smooth(.35, 1, m.t)), 'jaw', 'edge2')
        head(limb([(sx * .11, .90, .56), (sx * .21, 1.00, .56)], [.070, .075], 6, 3, .004), lit('#2f2232', MID), 'jaw')

    # Legs ------------------------------------------------------------------------
    for i, (n, (h, d, e, f)) in enumerate(legs.items()):
        A, B, C = (f'{n}_l_{c}' for c in 'abc'); g = f - e; w = unit(g); o = unit(V(f[0] - h[0], (f - h)[1], 0)); o = unit(o - w * (o @ w)); s = np.cross(w, o)
        def leg(m, b, c=None, kind='slab', **kw): add(m, lit('#33252f', '#624b5c', -.8, .7) if c is None else c, b, kind, mirror=True, **kw)
        leg(cuff(h + V(.06, 0, .03), h + (d - h) * .62, .125, .120, (0, 0, 1), 7, .05, 1, 1.05, i), A)
        leg(cuff(h + (d - h) * .40, d + (d - h) * .08, .082, .084, (0, 0, -1), 7, .05, 1, 1.05, i + 3), A, lit('#3a2a35', '#6e5665', -.8, .7)); leg(ball(d, .088, 2), A, '#43313d')
        leg(cuff(d - (e - d) * .05, e - (e - d) * .05, .074, .080, (0, 0, 1), 7, .08, 1, 1.05, i + 6), A, lit('#3a2a35', '#6e5665', -.8, .7))
        P = lambda t, x, y: e + g * t + s * x + o * y                                          # knee armour: pointed above, a ridge outside
        leg(hull([P(-.25, 0, .02), P(-.04, .080, .03), P(-.04, -.080, .03), P(-.04, .06, -.085), P(-.04, -.06, -.085), P(.17, .118, .03), P(.17, -.118, .03), P(.06, 0, .115), P(.24, 0, .135), P(.20, .07, -.095), P(.20, -.07, -.095),
                  P(.44, .080, .035), P(.44, -.080, .035), P(.54, 0, .080), P(.46, 0, -.06)], .009), B, stone, 'slab'); edges(k, [P(-.25, 0, .025), P(.06, 0, .122), P(.24, 0, .142), P(.54, 0, .086)], B, mirror=True)
        leg(limb([P(.36, 0, .0), P(.60, 0, .0)], [.072, .055], 6, 3, .004, 5), B)
        m = kit_bm(blade([P(.17, 0, .165), P(.36, 0, .135), P(.54, 0, .080), P(.78, 0, .040), P(1.0, 0, 0)], [.010, .080, .100, .064, .003], [.020, .045, .072, .048, .003], tuple(s), 12, .002, 6, .0))   # claw
        lo, hi = {'leg1': ('#a878c8', '#e0b4ec'), 'leg2': ('#83618a', '#b48cb8'), 'leg3': ('#83618a', '#b48cb8')}[n]
        leg(m, [B, C], mix(mix('#6c5580', lo, smooth(.0, .20, m.t)), hi, smooth(.25, .85, m.t)), 'edge2')

    # Tails: armour rings, each out of the one before ------------------------------------------
    for i in range(10):
        p, q = T[i], T[i + 1]; w = unit(q - p); L = np.linalg.norm(q - p); out = unit(np.cross(w, V(1, 0, 0))); out = out if out @ (p - V(-.45, -1.12, 1.66)) > 0 else -out
        rr = np.interp(i, [0, 3, 9], [.128, .120, .088]); b = f'tail_l_{i // 2 + 1}'; sd = np.cross(w, out); pts = []
        for t, r1 in ((-.02, .66), (.20, .95), (.74, 1.12), (.98, .84)):
            for j in range(6): a = math.radians(j * 60); pts.append(p + w * L * (t + (.13 if j == 0 and t > .5 else 0)) + (out * math.cos(a) * (1.12 if j == 0 else 1.0) + sd * math.sin(a)) * rr * r1)
        add(hull(pts, .008), stone, b, 'slab', mirror=True, vary=.06); edges(k, [pts[6], pts[12]], b, .0045, mirror=True); edges(k, [pts[13], pts[12], pts[17]], b, .0045, mirror=True)
        add(ball(p, rr * .72, 2), '#2a1e2e', b, mirror=True)
    # Stings: a drop of dark red with a flame in it
    m = tube(sting, [.066, .116, .112, .062, .003], 8, 17, 1.12, (0, 1, 0)); y_ = np.interp(-m.v[:, 2], [-p[2] for p in sting], [p[1] for p in sting])
    inner = smooth(-.03, .07, m.v[:, 1] - y_); heat = np.clip(m.t * .86 - .20 + .62 * inner * smooth(.35, .7, m.t), 0, 1)
    col = mix(mix(mix('#662042', '#c0205a', smooth(0, .20, heat)), '#fb4a54', smooth(.30, .56, heat)), '#ffd9a0', smooth(.60, .84, heat))
    add(chip(m, .004, 3), col, 'tail_l_6', 'glow', glow=smooth(.12, .9, heat) * .80, mirror=True)


    # Saddle --------------------------------------------------------------------------
    top = V(0, -.26, 1.54); LE, RED_, HULL = '#6b4338', '#74353c', '#4a3032'
    k.sockets(top, top + V(-.18, .38, .23), (-.57, -.10, .95), 'body', (0, 1.44, .38), 'head', (0, .75, 1.56))
    ys = (.20, .06, -.12, -.32, -.50, -.62); rings = []
    for i, y in enumerate(ys):
        w = (62, 60, 62, 66, 60, 48)[i]; P, O = k.loop((0, y, .93), (0, 1, 0), 90 - w, 90 + w, 17, .040); c = V(0, y, .93); far = np.linalg.norm(P - c, axis=1)
        for d in (-.09, -.045, .045, .09): far = np.maximum(far, np.linalg.norm(k.loop((0, y + d, .93), (0, 1, 0), 90 - w, 90 + w, 17, .034)[0] - c - V(0, d, 0), axis=1))    # over the corners between the rings
        P = c + (P - c) * (far / np.linalg.norm(P - c, axis=1))[:, None]
        P[:, 2] = np.maximum(P[:, 2], np.interp(y, [-.62, -.5, .1, .20], [1.40, 1.48, 1.45, 1.37]) - 2.6 * P[:, 0] ** 2); rings.append((P, O))
    v = [p for P, O in rings for p in P] + [p - o * .03 for P, O in rings for p, o in zip(P, O)]; f = []; nn = 17; N = nn * len(ys)
    for j in range(len(ys) - 1):
        for i in range(nn - 1): a = j * nn + i; f += [(a, a + 1, a + nn + 1, a + nn), (N + a, N + a + nn, N + a + nn + 1, N + a + 1)]
    edge = [(0, i) for i in range(nn)] + [(j, nn - 1) for j in range(1, len(ys))] + [(len(ys) - 1, i) for i in range(nn - 2, -1, -1)] + [(j, 0) for j in range(len(ys) - 2, 0, -1)]
    for q, (a, b) in enumerate(edge): a2, b2 = edge[(q + 1) % len(edge)]; f.append((a * nn + b, N + a * nn + b, N + a2 * nn + b2, a2 * nn + b2))
    rim = [rings[a][0][b] for a, b in edge]
    k.layer = 'saddle'
    k.add(kit_bm(M(v, f)), '#4c3c50', 'leather', 'seat', smooth=40)
    k.seat(top, .60, .44, .44, color=RED_, shell=HULL, rim='#5a3634', rim_kind='leather', panel=HULL, emblem=None, caps=None, lean=16, sag=.05)
    k.add(hull([(x, top[1] + y, z) for x, z in ((-.20, 1.47), (.20, 1.47), (-.25, 1.34), (.25, 1.34)) for y in (-.29, .29)], .02), HULL, 'leather', 'seat')
    B = rot('x', 16)                                                                        # quilted cushion of the backrest
    for i, z in enumerate((.09, .22, .345)):
        for x in (-1, 1):
            k.add(box((0, 0, 0), ((.086, .086, .072)[i], .026, (.062, .062, .056)[i]), .024, segments=1).move(x * (.089, .089, .075)[i], .026, z).turn('x', 16).move(top + V(0, -.294, .029)), RED_, 'leather', 'seat', smooth=True)
    for sx in (-1, 1):                                                                      # a grip on each side
        a, b = top + V(sx * .18, .50, -.12), top + V(sx * .18, .27, -.08)
        pts = [a - V(0, 0, .12), a + V(0, .01, .20), a + V(0, -.03, .315), (a + b) / 2 + V(0, 0, .345), b + V(0, .03, .275), b + V(0, -.01, .16), b - V(0, 0, .12)]
        k.add(tube(pts, .031, 8, 26), LE, 'leather', 'seat', smooth=True)
        c = curve(pts, 27)
        for i in range(3, 24, 3): k.add(ring(c[i], c[i + 1] - c[i - 1], .030, .008, 8, 4), DARK, 'leather', 'seat')
        for p in (a, b): k.add(ring(p + V(0, 0, .035), (0, 0, 1), .034, .012, 9, 5), DARK, 'leather', 'seat')
    k.girth((0, .10, .92), (0, 1, 0), 0, 360, .085, .020, 48, buckles=(200, 340), color=LE)
    k.girth((0, -.66, .95), (0, 1, 0), 0, 360, .075, .012, 48, buckles=(172, 8), color=LE)
    for sx in (-1, 1): k.stirrup((sx * .57, -.10, 1.33), .25, 'body', size=.085, width=.06, side=sx)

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
    k.roll((-.21, -.72, 1.45), (.21, -.72, 1.45), .070, '#6a4a63', 'body')
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.80, 1.12), (-sx, 0, 0), .02); k.bag(p, (sx, -.25, .25), (0, 0, 1), (.20, .16, .10), LE, 'body')
        k.strap([p + V(sx * .02, 0, .08), V(sx * .19, -.78, 1.33), V(0, -.76, 1.38)], [(sx, 0, .4), (sx * .6, 0, 1), (0, 0, 1)], .05, .012, LE, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, .275, 1.10), (-sx, 0, 0), .062); k.banner(p, (sx, 0, .30), (0, 0, 1), (.14, .30), '#6b3f8a', bone='body')
        k.lantern(top + V(sx * .29, -.33, -.02), .045, '#d98cff', 'seat', hook=.05)
