from kit import *
from petalfin import trunk, drape, trim, around, inflate, lock, plates, orb, hug

WHITE, WHITE2, TEAL, TEAL2, SAND, ORANGE, ORANGE2, CORAL, CORAL2, CLAW = '#d3bfb0', '#efdfd2', '#3f9486', '#84c3a4', '#e5cfa8', '#c9793c', '#e39a55', '#cf4f68', '#f0838e', '#54424f'
LEATHER, EDGE = '#63403a', '#a9683f'
QUILL = (.40, .80, 1.0, .96, .72, .36, .03)

def feather(k, at, way, up, L, W, bone, c=(TEAL, TEAL2, SAND), droop=.12, fold=.10, rows=7, thick=.014, mirror=False, jitter=0, a=.35, b=.62):
    """Long feather: dark foot, pale tip, a light quill in the middle."""
    m = leaf(at, way, up, L, W, droop, -fold, thick, rows, QUILL); t = m.t + jitter
    col = mix(mix(c[0], c[1], smooth(.05, a + .1, t)), c[2], smooth(a, b + .2, t))
    mid = np.tile([0, 1, 0, 0, 1, 0], len(m.v) // 6) * 1.0
    k.add(m, mix(col, '#f4ead4', mid * .40), 'feather', bone, mirror=mirror, smooth=50)

def build(k):
    k.zoom = .93
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.02, 1.46), 'root', (0, .32, 1.52))
    neck = [(0, .36, 1.62), (0, .50, 1.86), (0, .535, 2.10), (0, .58, 2.30)]
    k.chain(['neck1', 'neck2', 'neck3'], neck, 'body')
    k.bone('head', (0, .59, 2.34), 'neck3', (0, .86, 2.42)); k.bone('jaw', (0, .78, 2.36), 'head', (0, .98, 2.24)); k.bone('eye_l', (-.13, .74, 2.46), 'head')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.20, .02, 1.28), (-.26, -.15, .86), (-.27, .0, .10), (-.27, .26, .04)], 'body')
    k.chain(['tail1', 'tail2', 'tail3'], [(0, -.42, 1.50), (0, -.75, 1.46), (0, -1.08, 1.38), (0, -1.45, 1.26)], 'body')
    k.bone('fin1_l', (-.34, .22, 1.56), 'body', (-.40, -.25, 1.32))
    NECK = ['body', 'neck1', 'neck2', 'neck3', 'head']

    # Body and neck -----------------------------------------------------------
    core = blend([ball((0, .02, 1.45), (.31, .46, .29), 4), ball((0, .24, 1.49), (.29, .28, .29), 4), ball((0, -.32, 1.46), (.22, .30, .20), 3)], .035, 6, 1000)
    neckm = blend([tube([(0, .26, 1.50), (0, .42, 1.70), (0, .505, 1.90), (0, .535, 2.10), (0, .58, 2.32)], [.27, .205, .145, .118, .115], 14, 16)], .03, 3, 900)
    def coat(v, n):
        back = smooth(-.05, .55, -n[:, 1] * .8 + n[:, 2] * .8 - .25 + .5 * smooth(.2, -.4, v[:, 1]))
        return mix(WHITE, TEAL, back)
    k.add(core, coat, 'feather', ['body', 'neck1', 'tail1'], fit=True, smooth=True); k.add(neckm, coat, 'feather', NECK, fit=True, smooth=True)
    r = np.random.default_rng(12)

    # Head ----------------------------------------------------------------------
    skull = blend([ball((0, .66, 2.42), (.150, .19, .145), 4), ball((0, .78, 2.40), (.120, .14, .115), 4), tube([(0, .57, 2.28), (0, .62, 2.38)], [.118, .12], 12, 5)], .018, 5, 1200)
    k.add(skull, lambda v, n: mix(WHITE2, TEAL2, .8 * smooth(.60, .50, v[:, 1]) * smooth(2.40, 2.50, v[:, 2])), 'feather', ['head', 'neck3'], smooth=True, fit=True)
    k._bvh = BVHTree.FromPolygons([tuple(p) for p in skull.v], skull.f)
    # beak: a hooked upper part over a short lower one
    up_ = tube([(0, .80, 2.425), (0, .90, 2.430), (0, .985, 2.390), (0, 1.045, 2.310), (0, 1.060, 2.222)], [.092, .088, .070, .040, .004], 12, 14, [1.05, 1.05, 1.05, 1.1, 1])
    lo = tube([(0, .78, 2.350), (0, .90, 2.350), (0, .965, 2.322), (0, 1.015, 2.275)], [.078, .070, .050, .008], 10, 9, .55)
    beak = grad((0, .75, -.66), (-1.03, '#f0c27c'), (-.88, '#e2a04a'), (-.72, '#b9742f'))
    k.add(up_, beak, 'claw', 'head', smooth=True); k.add(lo, '#c2853f', 'claw', 'jaw', smooth=True)
    for sx in (-1, 1): k.add(tube([(sx * .094, .800, 2.362), (sx * .085, .88, 2.372), (sx * .068, .955, 2.350), (sx * .046, 1.010, 2.306)], [.004, .006, .006, .003], 5, 10), '#8a5427', 'skin', 'head', smooth=True)
    k.add(orb((-.062, .950, 2.430), (.008, .020, .011), 6, 5, ('z', 25)), '#8a5427', 'skin', 'head', mirror=True)
    p, n = k.on_body((-1, .755, 2.455), (1, 0, 0), -.008); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    k.eye(p, unit(n + V(-.05, .28, .04)), .046, ring_color='#bfa694', bulge=.75)
    # brow and cheek feathers sweeping back
    for y, z, L, W, c in ((.66, 2.53, .24, .10, (WHITE2, TEAL2, TEAL)), (.62, 2.46, .28, .11, (WHITE2, TEAL2, TEAL)), (.60, 2.37, .24, .10, (WHITE, WHITE2, TEAL2)), (.56, 2.50, .30, .11, (TEAL2, TEAL, TEAL2))):
        p, n = k.on_body((-1, y, z), (1, 0, 0), .002); feather(k, p, V(-.12, -1, -.18) + n * .12, n, L, W, ['head', 'neck3'], c, .10, rows=5, thick=.010, mirror=True)
    for x in (-.05, .05, 0): p, n = k.on_body((x, .62, 3), (0, 0, -1), .002); feather(k, p, (x * 2, -1, .06), n, .28, .11, ['head', 'neck3'], (WHITE2, TEAL2, TEAL), .25, rows=5, thick=.010)

    # Coral antlers ---------------------------------------------------------------
    k.chain(['crest1_l', 'crest2_l'], [(-.075, .62, 2.54), (-.23, .42, 2.69), (-.44, .20, 2.86)], 'head')
    def coral(pts, r0, r1):
        pts = [(x * (1 + .5 * (.66 - y)), .66 - (.66 - y) * .80, z) for x, y, z in pts]        # away from the rider's head
        n = len(pts); rad = list(np.linspace(r0, r1, n)); rad[-1] = r1 * 1.18
        end = V(pts[-1]) + unit(V(pts[-1]) - V(pts[-2])) * r1 * .95
        m = tube(list(pts) + [tuple(end)], rad + [r1 * .30], 7, n * 2 + 2)
        k.add(m, lambda v, q: mix(mix(CORAL, CORAL2, smooth(2.55, 2.90, v[:, 2])), '#ffc1b8', .5 * smooth(r0 * 5, 0, np.linalg.norm(v - end, axis=1)) * (n > 2)), 'leaf', ['head', 'crest1_l', 'crest2_l'], mirror=True, smooth=True)
    coral([(-.065, .66, 2.52), (-.12, .52, 2.60), (-.20, .36, 2.66), (-.28, .18, 2.73), (-.33, .04, 2.84)], .042, .032)
    coral([(-.20, .36, 2.66), (-.27, .30, 2.77), (-.29, .24, 2.90)], .032, .028)
    coral([(-.27, .20, 2.72), (-.35, .06, 2.70), (-.42, -.06, 2.73)], .030, .026)
    coral([(-.12, .52, 2.60), (-.15, .52, 2.72), (-.16, .46, 2.86)], .032, .027)
    coral([(-.15, .515, 2.70), (-.21, .55, 2.77), (-.24, .56, 2.83)], .024, .022)
    coral([(-.12, .50, 2.59), (-.22, .38, 2.55), (-.31, .22, 2.55), (-.35, .12, 2.51)], .030, .025)
    coral([(-.25, .32, 2.55), (-.33, .30, 2.50)], .022, .021)
    coral([(-.30, .12, 2.76), (-.27, .02, 2.78), (-.25, -.05, 2.84)], .024, .022)

    # Legs ------------------------------------------------------------------------
    k._bvh = None
    ax = [(-.19, .04, 1.36), (-.215, .0, 1.16), (-.250, -.115, .94), (-.262, -.155, .84), (-.268, -.12, .70), (-.272, -.045, .36), (-.272, .0, .12), (-.272, .02, .07)]
    leg = tube(ax, [.150, .118, .076, .084, .062, .054, .064, .058], 10, 38); t = np.repeat(np.arange(38), 10)
    ripple = np.where((leg.t > .47), 1 + .055 * np.cos(t * math.pi), 1.0); mids = np.repeat(np.array([leg.v[i * 10:i * 10 + 10].mean(0) for i in range(38)]), 10, 0)
    leg.v = mids + (leg.v - mids) * ripple[:, None]
    lc = mix(mix('#a85f35', ORANGE2, smooth(1.25, .75, leg.v[:, 2])), ORANGE, .5 * (np.cos(t * math.pi) < 0) * (leg.t > .47))
    k.add(leg, lc, 'bone', ['body', 'leg1_l_a', 'leg1_l_b', 'leg1_l_c'], mirror=True, smooth=True, fit=False)
    foot = V(-.272, .0, 0)
    for a, L in ((-34, .27), (0, .31), (34, .27), (180, .17)):
        d = rot('z', a) @ V(0, 1, 0); q = [foot + V(0, 0, .105), foot + d * L * .30 + V(0, 0, .085), foot + d * L * .66 + V(0, 0, .060), foot + d * L + V(0, 0, .045)]
        toe = tube(q, [.052, .050, .044, .040], 8, 11, .86); tt = np.repeat(np.arange(11), 8); g = np.repeat(np.array([toe.v[i * 8:i * 8 + 8].mean(0) for i in range(11)]), 8, 0); toe.v = g + (toe.v - g) * (1 + .05 * np.cos(tt * math.pi))[:, None]
        k.add(toe, mix(ORANGE2, ORANGE, .5 * (np.cos(tt * math.pi) < 0)), 'bone', 'leg1_l_c', mirror=True, smooth=True)
        k.add(tube([foot + d * L * .93 + V(0, 0, .050), foot + d * (L + .05) + V(0, 0, .052), foot + d * (L + .14) + V(0, 0, .004)], [.043, .036, .003], 8, 8), grad('z', (0, '#7a6474'), (.07, CLAW)), 'claw', 'leg1_l_c', mirror=True, smooth=True)
    # feathered thighs
    for z, count, L in ((1.10, 6, .16), (1.20, 7, .20), (1.30, 7, .22)):
        c = V(np.interp(z, [.94, 1.16, 1.36], [-.25, -.215, -.19]), np.interp(z, [.94, 1.16, 1.36], [-.115, 0, .04]), z)
        for i in range(count):
            a = 2 * math.pi * (i + .5 * (z == 1.2)) / count; o = V(math.cos(a), math.sin(a), 0)
            lock(k, c + o * np.interp(z, [.94, 1.16, 1.36], [.076, .118, .150]), V(0, -.25, -1) + o * .10, o, L, .13, ('#b06a40', '#d08c58') if z == 1.10 else (WHITE, WHITE2), ['body', 'leg1_l_a'], thick=.012, rows=3, mirror=True)

    # Feathers of neck and chest ------------------------------------------------------
    k._bvh = None
    W_ = (WHITE, WHITE2)
    for j, (y, z, rad, count, L, wd) in enumerate(((.575, 2.24, .12, 9, .17, .115), (.545, 2.13, .12, 9, .20, .13), (.53, 2.01, .13, 9, .24, .15), (.50, 1.89, .15, 10, .27, .165), (.45, 1.77, .19, 11, .30, .18), (.38, 1.66, .24, 11, .32, .19), (.31, 1.55, .28, 11, .32, .20), (.27, 1.44, .28, 10, .30, .20), (.22, 1.34, .26, 8, .26, .18))):
        for i in range(count):
            a = 2 * math.pi * (i + .5 * (j % 2)) / count + r.uniform(-.05, .05); o = V(math.sin(a), math.cos(a), 0)       # 0 = in front
            if o[1] < -.55 or (j > 5 and o[1] < -.1): continue
            p, n = k.on_body(V(0, y, z) + o * .9 + V(0, 0, .02), -o + V(0, 0, -.02), .002)
            green = o[1] < -.18 and j < 6
            m = V(0, 0, -1) + n * (.20 + .05 * j * (o[1] > 0)) + V(0, -.10, 0)
            if green: feather(k, p, m + V(0, -.12, 0), n, L * 1.15, wd * .85, NECK, (TEAL, TEAL2, TEAL2), .10, rows=4, thick=.012)
            else: lock(k, p, m, n, L * r.uniform(.92, 1.1), wd, W_, NECK, thick=.014, rows=4, jitter=r.uniform(-.2, .15), shape=(.55, .85, 1.0, .92, .62, .04), curl=.10, dome=-.18)
    for z, L in ((2.34, .24), (2.22, .26), (2.10, .28), (1.97, .30), (1.84, .32), (1.72, .32)):                                 # green mane
        for x in (-.045, .045):
            y = np.interp(z, [1.5, 1.7, 1.9, 2.1, 2.32], [.26, .42, .505, .535, .58]); p, n = k.on_body((x, y - .8, z), (0, 1, 0), .004)
            feather(k, p, V(x * 3, -.42, -1), n + V(x * 4, 0, 0), L, .13, NECK, (TEAL, TEAL, TEAL2), .12, rows=4, thick=.012)

    # Back, folded wing feathers, belly ---------------------------------------------------
    for j, (y, L) in enumerate(((.26, .30), (.10, .32), (-.06, .32), (-.22, .32), (-.36, .30))):
        for i in range(7):
            a = 90 + (i - 3 + .5 * (j % 2)) * 24; s, d = around(y, 1.46)(a); p, n = k.on_body(s, d, .003)
            feather(k, p, V(p[0] * .25, -1, -.25 * abs(p[0]) * 3) + n * .07, n, L, .19, 'body' if y > -.2 else ['body', 'tail1'], (TEAL, TEAL2 if abs(i - 3) > 1 else '#5faa94', TEAL2), .08, rows=3, thick=.012, jitter=r.uniform(-.1, .1))
    for i, (y, z, wy, wz, L, W) in enumerate(((.20, 1.40, -.55, -.95, .38, .17), (.10, 1.40, -.70, -.85, .42, .18), (.26, 1.50, -.55, -.95, .42, .18), (.17, 1.52, -.72, -.75, .48, .19), (.08, 1.53, -.88, -.60, .50, .19), (.28, 1.60, -.70, -.80, .42, .18), (.20, 1.63, -.88, -.55, .46, .18), (.10, 1.64, -1, -.35, .44, .17))):
        s = V(-1.2, y, z); p, n = k.on_body(s, (1, 0, 0), .012 + .006 * i)
        feather(k, p, V(-.16, wy, wz) + n * .10, n, L, W, ['body', 'fin1_l'], (TEAL, TEAL2, SAND) if i > 2 else (WHITE, WHITE2, SAND), .02, mirror=True, a=.25, b=.55)
    for i in range(5):
        for j, y in enumerate((.12, -.08, -.24)):
            x = (i - 2) * .10; p, n = k.on_body((x, y, .6), (0, 0, 1), .002); lock(k, p, V(x, -1, -.10) + n * .20, n, .24, .17, W_, 'body', thick=.012, rows=3, curl=-.05)

    # Tail: three fans of long feathers -----------------------------------------------------
    T = ['body', 'tail1', 'tail2', 'tail3']
    for layer, (count, spread, z, y, L, W, fall) in enumerate(((5, .22, 1.30, -.38, .76, .26, -1.20), (7, .42, 1.36, -.42, 1.06, .30, -.95), (8, .52, 1.43, -.44, 1.20, .31, -.66), (7, .50, 1.50, -.44, 1.20, .31, -.36), (5, .36, 1.56, -.40, 1.00, .28, -.08), (3, .20, 1.60, -.36, .72, .24, .14))):
        for i in range(count):
            u = 2 * i / (count - 1) - 1; side = u * spread
            at = V(u * .15, y + .05 * abs(u), z - .05 * abs(u)); w = V(side, -1, fall - .20 * abs(u) + r.uniform(-.05, .05))
            feather(k, at, w, V(u * 1.1, .20 + fall * -.3, 1), L * r.uniform(.90, 1.08) * (1 - .10 * abs(u)), W, T, (TEAL, TEAL2, SAND), .16, jitter=r.uniform(-.08, .12), a=.34, b=.60)

    # Saddle ------------------------------------------------------------------------------------
    gear = inflate(blend([ball((0, .02, 1.45), (.31, .46, .29), 4), ball((0, .24, 1.49), (.29, .28, .29), 4), ball((0, -.32, 1.47), (.25, .30, .22), 3), tube([(0, .26, 1.50), (0, .42, 1.70), (0, .47, 1.80)], [.27, .205, .18], 12, 8)], .04, 5, 1500), .045)
    trunk(k, gear); zt = k.on_body((0, -.10, 3), (0, 0, -1))[0][2]; top = V(0, -.12, zt + .10)
    k.sockets(top, top + V(-.17, .42, .24), (-.45, .08, top[2] - .50), 'body', (0, 1.16, 2.26), 'head', (0, .55, 2.98))
    ray = around(0, 1.47)
    def pad(u, v):
        half = np.interp(v, [0, .10, .25, .42, .55, .70, .88, 1], [44, 60, 66, 54, 60, 66, 56, 40]); return ray(90 + (u * 2 - 1) * half, .22 - .66 * v)
    k.layer = 'saddle'
    m, B, O, on = drape(k, pad, 12, 12, .020, .026, 2); Bp, Op = B, O; k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B, O, .016, EDGE, 'leather')
    k.seat(top, .56, .40, .36, shell=LEATHER, rim=EDGE, rim_kind='leather', panel=LEATHER, emblem='', caps=None, lean=20)
    e = rot('x', 20) @ V(0, .030, .20) + top + V(0, -.274, .03); eo = rot('x', 20) @ V(0, 1, 0); fr = frame(e, eo, (0, 0, 1))     # the sun
    k.add(orb((0, 0, 0), (.030, .030, .010), 10, 5).at(fr), GOLD, 'metal', 'seat')
    for i in range(10):
        q = rot('z', 36 * i) @ V(0, 1, 0); k.add(leaf(q * .038, q, (0, 0, 1), .036 if i % 2 else .026, .016, 0, .1, .006, 2, (1, .7, .05)).at(fr), GOLD, 'metal', 'seat')
    zp = k.on_body((0, .24, 3), (0, 0, -1))[0][2]; g = V(0, .22, top[2] - .06)
    k.handle(g + V(-.20, 0, 0), g + V(.20, 0, 0), .28, (0, .16, 1), .026, grip=LEATHER, bone='body')
    for sx in (-1, 1):
        q, n = k.on_body(*ray(90 - sx * 42, .20), .02); k.add(tube([g + V(sx * .20, 0, 0), (g + V(sx * .20, 0, 0) + q) / 2 + V(sx * .02, 0, 0), q], .026, 7, 6), GOLD, 'metal', 'body', smooth=True); k.add(box((0, 0, .01), (.045, .035, .016), .006, segments=1).at(frame(q, n, (0, 1, 0))), GOLD, 'metal', 'body')
    # breast strap and belly strap
    C, X = (0, .30, 1.46), (0, .62, .78)
    P, O = k.loop(C, X, 130, 410, 36, .030); P = P + O * (.062 * np.exp(-((np.linspace(130, 410, 36) - 270) / 62) ** 2))[:, None]     # over the breast feathers
    k.strap(P, O, .085, color=LEATHER, edge=EDGE)
    for i in (9, 26): k.buckle(P[i] + O[i] * .014, O[i], np.cross(O[i], unit(X)), .062)
    k.girth((0, -.12, 1.46), (0, 1, 0), 130, 410, .075, .014, 30, buckles=(168, 12), color=LEATHER, edge=EDGE)
    for sx in (-1, 1):
        q = V(sx * .45, .08, top[2] - .30); ps = [k.on_body(*ray(90 - sx * a, .08), .058) for a in (38, 50, 62)]
        k.strap([a for a, _ in ps] + [q + V(0, 0, .02), q - V(0, 0, .02)], [b for _, b in ps] + [V(sx, 0, .3), V(sx, 0, 0)], .055, bone='body', color=LEATHER, edge=EDGE); k.stirrup(q, .12, 'body', side=sx)
    k.layer = 'reinforced'
    trim(k, Bp, Op, .019)
    P, W3 = k.loop(C, X, 268, 272, 3, .106); k.buckle(P[1], W3[1], (0, .5, 1), .10)
    k.add(tube([top + rot('x', 20) @ V(x, 0, z) + V(0, -.274, .03) for x, z in ((-.17, .20), (-.13, .325), (0, .378), (.13, .325), (.17, .20))], .036, 7, 14, 1.1), GOLD, 'metal', 'seat', smooth=True)
    k.layer = 'advanced'
    k.gem(P[1] + W3[1] * .012, W3[1], (0, .5, 1), .088)
    for sx in (-1, 1): a, b = on(.5 + sx * .42, .25); k.gem(a, b, (0, 0, 1), .036)
    k.layer = 'armor'
    cells = [lambda u, v, a0=a0, a1=a1, z0=z0, z1=z1: (V(1.6 * math.sin(math.radians(a0 + (a1 - a0) * u)), .32 + 1.6 * math.cos(math.radians(a0 + (a1 - a0) * u)), z0 + (z1 - z0) * v + .05 * abs(u * 2 - 1)), -V(math.sin(math.radians(a0 + (a1 - a0) * u)), math.cos(math.radians(a0 + (a1 - a0) * u)), 0))
             for a0, a1, z0, z1 in ((-30, 30, 1.60, 1.76), (30, 78, 1.52, 1.72), (-30, -78, 1.52, 1.72))]
    plates(k, cells, '#8b8790', lift=.036, bone=['body', 'neck1'])
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.30, 1.40), (-sx, 0, 0), .03); p = V(sx * max(abs(p[0]), .36), -.31, 1.36); o = V(sx, -.12, .04)
        k.bag(p, o, (0, 0, 1), (.23, .20, .13), LEATHER, 'body', buckle=False); k.buckle(p + unit(o) * .142 + V(0, 0, -.02), o, (0, 0, 1), .028, bone='body')
        a, b = on(.5 + sx * .44, .80); k.strap([a, (a + p) / 2 + V(sx * .04, 0, .06), p + V(sx * .055, 0, .10)], [b, V(sx, 0, .5), V(sx, 0, .3)], .05, bone='body', color=LEATHER, edge=EDGE)
    q, n = k.on_body((0, -.50, 3), (0, 0, -1), .05); c = V(0, -.53, top[2] + .06)
    k.roll(c + V(-.22, 0, 0), c + V(.22, 0, 0), .082, '#7f8a5e')
    for sx in (-1, 1): k.strap([V(sx * .12, -.36, top[2] - .03), V(sx * .12, -.45, top[2] - .04), c + V(sx * .12, 0, -.088)], V(0, 0, 1), .05, bone='body', color=LEATHER, edge=EDGE)
    k.layer = 'decor'
    for sx in (-1, 1):
        a, b = on(.5 + sx * .47, .62); k.banner(a + b * .01, V(sx, 0, .1), (0, 0, 1), (.12, .24), '#2f8f86', bone='body')
        k.rein([g + V(sx * .19, .03, .22), V(sx * .24, .42, 2.00), V(sx * .17, .66, 2.28), V(sx * .085, .84, 2.35)], .009, LEATHER, ['body', 'neck2', 'neck3', 'head'])
    k.lantern(g + V(-.24, .02, .02), .042, '#ffd56a', 'body', hook=.04)
