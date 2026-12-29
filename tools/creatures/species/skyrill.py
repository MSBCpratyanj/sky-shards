from kit import *

FUR, PALE, BACK, CORAL, PEACH, CLAW = '#d2b698', '#ecdcc4', '#94705c', '#ee6f5f', '#f0c69c', '#6b3f3a'
PLUM, PINK = '#6b4256', '#b56a72'

HC = V(0, 1.0, 1.68)
TILT = rot('x', 11)
def H(*p): return HC + TILT @ (V(*p) - HC) * 1.2      # the head is larger than first drawn and looks up

def build(k):
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.25, .92), 'root', (0, .25, 1.0)); k.bone('chest', (0, .35, 1.06), 'body', (0, .6, 1.2))
    k.bone('neck1', (0, .66, 1.26), 'chest'); k.bone('neck2', (0, .82, 1.46), 'neck1'); k.bone('head', (0, .98, 1.66), 'neck2', H(0, 1.45, 1.84))
    k.bone('jaw', H(0, 1.12, 1.66), 'head', H(0, 1.45, 1.74)); k.bone('eye_l', (-.25, 1.24, 1.88), 'head')
    k.bone('ear_l', H(-.20, .96, 1.98), 'head', (-.64, .55, 2.30))
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.21, .42, .94), (-.29, .50, .50), (-.31, .42, .11), (-.32, .62, .05)], 'chest')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.22, -.68, .86), (-.33, -.52, .50), (-.36, -.80, .11), (-.37, -.58, .05)], 'body')
    arm = [V(-.20, .52, 1.20), V(-.74, .52, 1.27), V(-1.24, .46, 1.13), V(-1.50, .50, 1.03)]
    k.chain(['wing_l_a', 'wing_l_b', 'wing_l_c'], arm, 'chest')
    TAIL = [V(-.10, -.88, 1.02), V(-.24, -1.18, 1.16), V(-.40, -1.42, 1.50), V(-.52, -1.66, 1.92), V(-.66, -2.02, 2.30)]
    k.chain(['tail_l_1', 'tail_l_2', 'tail_l_3', 'tail_l_4'], TAIL, 'body')

    # Skin ----------------------------------------------------------------
    trunk = [tube([(0, -.98, .92), (0, -.70, .93), (0, -.20, .92), (0, .28, 1.01), (0, .55, 1.17), (0, .78, 1.44), (0, .98, 1.70)], [.10, .30, .325, .345, .33, .275, .25], 16, 26, [.95, 1, 1, 1.05, 1, 1, 1]),
        ball(H(0, 1.09, 1.81), (.345, .39, .32), 4), ball(H(0, 1.31, 1.78), (.235, .31, .20), 3), ball(H(0, 1.46, 1.835), (.140, .165, .115), 3),
        ball(H(-.14, 1.10, 1.69), (.22, .27, .20), 3), ball(H(.14, 1.10, 1.69), (.22, .27, .20), 3)]
    limbs = []
    for x in (-1, 1):
        limbs += [tube([(x * .17, .40, 1.02), (x * .25, .46, .74), (x * .29, .49, .50), (x * .30, .44, .28), (x * .31, .42, .10)], [.20, .145, .098, .076, .085], 12, 14),
            ball((x * .315, .50, .065), (.115, .155, .068), 3),
            tube([(x * .17, -.68, .92), (x * .27, -.60, .68), (x * .33, -.54, .50), (x * .35, -.70, .30), (x * .36, -.80, .12)], [.27, .205, .12, .072, .08], 12, 14),
            ball((x * .365, -.70, .065), (.115, .165, .068), 3),
            tube([p * V(-x, 1, 1) for p in arm[:3]] + [V(x * 1.36, .48, 1.08)], [.165, .105, .068, .075], 12, 16), ball((x * 1.33, .48, 1.085), (.115, .10, .05), 3, ('y', x * 22))]
    skin = blend(trunk + limbs, .026, 5, 4800)
    def hide(v, n):
        y, z = v[:, 1], v[:, 2]
        spine = np.interp(y, [-1, -.2, .3, .55, .8, 1.0, 1.1, 1.5], [1.1, 1.18, 1.26, 1.36, 1.56, 1.84, 2.0, 1.95])
        near = np.abs(v[:, 0]) < .45
        back = np.where(near, smooth(-.10, .03, z - spine) * smooth(.15, .85, n[:, 2] - .5 * n[:, 1]) * (1 - .55 * smooth(.95, 1.15, y)), 0)
        belly = smooth(.25, -.7, n[:, 2] - .75 * n[:, 1])
        return mix(mix(FUR, PALE, belly), rgb(BACK), back)
    bones = ['body', 'chest', 'neck1', 'neck2', 'head'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'] + [f'wing_{s}_{p}' for s in 'lr' for p in 'abc']
    k.add(skin, hide, 'feather', bones, fit=True, smooth=True)
    # Fur in chunks that follow the body
    r = np.random.default_rng(3)
    def lock(p, n, way, length, width, bone, tint=None, out=.30, rows=2, mirror=False):
        w = unit(V(way) - n * (V(way) @ n)); m = leaf(p - n * .012 - w * length * .15, w + n * out, n, length, width, .06, -.25, .02, rows, (.55, .95, 1, .8, .45, .03))
        c = tint if tint is not None else hide(p[None], n[None])[0]
        k.add(m, mix(c * .80, np.clip(c * 1.22, 0, 1), m.t) * r.uniform(.92, 1.10), 'feather', bone, mirror=mirror)
    trunkb = ['body', 'chest', 'neck1', 'neck2', 'head']
    for sx in (-1, 1):
        for a, y, z, l in ((0, 1.02, 1.70, .24), (1, 1.06, 1.62, .25), (2, 1.12, 1.56, .23), (3, .98, 1.80, .20), (4, 1.20, 1.60, .19), (5, .94, 1.66, .20), (6, 1.0, 1.55, .20)):   # cheeks
            p, n = k.on_body(H(sx * 2, y, z), (-sx, 0, 0)); lock(p, n, (0, -.8, -.75), l * 1.25, .17, 'head', rgb(PALE) if a != 3 else None, .40)
        for i in range(16):                                        # sides of the neck and flanks
            y, z = ((.74 + .2 * r.random(), 0) if i < 10 else (r.uniform(-.5, .25), .95 + r.uniform(-.12, .12))); z = z or 1.38 + (y - .74) * 1.2 + r.uniform(-.14, .12)
            p, n = k.on_body((sx * 2, y, z), (-sx, 0, 0)); lock(p, n, (0, -.7, -.6), .26, .14, trunkb)
        for i in range(10):                                        # upper arms
            t = r.uniform(.05, .75); q = arm[0] * V(-sx, 1, 1) * (1 - t) + arm[1] * V(-sx, 1, 1) * t; a = r.uniform(-1.1, 1.1)
            n = unit(V(0, math.sin(a), math.cos(a))); lock(q + n * (.150 - .06 * t), n, (sx, -.25, -.1), .24, .12, [f"wing_{'l' if sx < 0 else 'r'}_a", f"wing_{'l' if sx < 0 else 'r'}_b", 'chest'])
        side = 'l' if sx < 0 else 'r'
        for i in range(22):                                        # thighs, flanks and forelegs
            u = i / 21; y, z = (-.70 + r.uniform(-.17, .17), r.uniform(.62, 1.04)) if i < 11 else ((r.uniform(-.42, .22), r.uniform(.78, 1.08)) if i < 17 else (.45 + r.uniform(-.09, .09), r.uniform(.58, .86)))
            h = k._fit().find_nearest(Vector((sx * .55, y, z))); p, n = V(tuple(h[0])), V(tuple(h[1]))
            if p[0] * sx < .5: lock(p, n, (0, -.7, -.7), .22, .13, ['body', 'chest', f'leg1_{side}_a', f'leg2_{side}_a', f'leg1_{side}_b', f'leg2_{side}_b'], None, .22)
    for i, y in enumerate(np.linspace(.98, -.80, 17)):             # brown ridge
        for x in ((-.07, .07) if i % 2 else (0,)) if y < .05 else (-.10, 0, .10):
            p, n = k.on_body((x, y - (0 if y < .6 else .25 * (y - .6)), 3), (0, 0, -1)); lock(p, n, (x * .8, -1, -.1), (.28 if y > .05 else .19), .15, trunkb, rgb(BACK) * r.uniform(.85, 1.15), .24 if y > .05 else .05)
    for i in range(9):                                             # breast
        p, n = k.on_body((r.uniform(-.13, .13), 3, 1.12 + i * .045), (0, -1, 0)); lock(p, n, (0, 0, -1), .26, .15, trunkb, rgb(PALE), .24)

    # Face
    E = k.on_body(H(-1, 1.225, 1.855), (1, 0, 0), -.034); p, n = E; k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    o = unit(n + V(-.1, .30, .12)); fr = frame(p, o, (0, 0, 1)); q = .098
    for size, z, kz, c, kind in ((1.24, -.012, .56, '#5f4a43', 'skin'), (1.0, 0, .62, '#3f8088', 'eye'), (.90, .012, .60, '#0d0e14', 'eye')):
        k.add(ball((0, 0, z), (q * size, q * size, q * kz), 3).at(fr), c, kind, 'eye_l', mirror=True)
    for x, y, w in ((.30, .40, .22), (-.30, -.32, .10)): k.add(ball((q * x, q * y, q * .58 + .010), (q * w, q * w, q * .10), 2).at(fr), '#ffffff', 'eye', 'eye_l', glow=.35, mirror=True)
    p, n = k.on_body(H(0, 2, 1.875), TILT @ V(0, -1, 0)); k.add(blend([ball(p + V(0, -.012, .008), (.055, .042, .034), 3), ball(p + V(0, -.004, -.018), (.018, .026, .022), 3)], .008, 3, 260), '#d9626a', 'skin', 'head')
    lip = [k.on_body(H(x, 2, 1.785 - .035 * math.cos(x * 28) - .16 * abs(x)), TILT @ V(0, -1, 0), .0)[0] for x in np.linspace(-.115, .115, 13)]
    k.add(tube(lip, .0075, 5, 24), '#7a4a46', 'skin', 'head'); k.add(tube([p + V(0, .008, -.03), lip[6]], .006, 5, 3), '#7a4a46', 'skin', 'head')
    for i, (a, b) in enumerate(((.05, .10), (0, -.02), (-.05, -.13))):
        s = H(-.10, 1.45, 1.835 + a * .5); k.add(tube([s, s + V(-.17, .04, b * .8), s + V(-.33, -.04, b * 1.3 - .03)], [.005, .004, .001], 4, 6), '#fbf4ea', 'bone', 'head', mirror=True)

    # Ears: a cupped shell with coral inside
    base, way = H(-.17, .99, 1.96), unit(V(-.62, -.66, .38)); up = unit(V(-.50, .72, .30))
    prof = (.50, .85, 1.0, .95, .66, .05)
    e = leaf(base, way, up, .66, .38, -.10, .34, .035, 8, prof); k.add(e, mix('#c7ab92', '#8d7168', smooth(.2, 1, e.t)), 'fur', 'ear_l', mirror=True, smooth=50)
    e = leaf(base + way * .05 + up * .012, way, up, .56, .30, -.10, .34, .012, 8, prof); k.add(e, mix('#a9767a', '#f0837a', smooth(.15, .8, e.t)), 'skin', 'ear_l', mirror=True, smooth=50)
    for i in range(4):
        m = leaf(base + V(.02, -.01, -.03) + up * .02 * i, unit(way + V(0, .3 * (i - 1.5), .25 * (i - 1.5))), up, .20, .08, .1, .2, .012, 3); k.add(m, mix(FUR, PALE, m.t), 'feather', 'ear_l', mirror=True)

    # Paws
    def digits(at, way, spread, size, bone, side=(0, 0, 1)):
        for a in spread:
            w = rot(side, a) @ unit(way); q = V(at) + w * size * 1.15
            k.add(tube([V(at) + w * size * .2, V(at) + w * size * .9, q + w * size * .30], [size * .34, size * .36, size * .20], 6, 4), PALE, 'fur', bone, mirror=True)
            k.add(tube([q + w * size * .02, q + w * size * .34, q + w * size * .72 - V(0, 0, size * .14)], [size * .37, size * .36, size * .10], 7, 5), CLAW, 'claw', bone, mirror=True, smooth=True)
    digits((-.315, .53, .058), (-.05, 1, -.02), (-32, 0, 32), .125, 'leg1_l_c')
    digits((-.365, -.67, .058), (-.05, 1, -.02), (-32, 0, 32), .125, 'leg2_l_c')
    digits((-1.35, .485, 1.075), (-1, .12, -.34), (-46, -16, 14, 44), .115, 'wing_l_c', unit(V(-.32, 0, .95)))

    # Gliding skin between arm, flank and foreleg
    top = [V(-.20, .50, 1.12), arm[1] + V(.02, -.02, -.05), arm[2] + V(.02, -.02, -.03)]
    low = [V(-.25, .16, .66), V(-.60, .10, .42), arm[2] + V(-.03, -.05, -.06)]
    web, seams = _web(top, low, (.16, .30), 7, 7)
    wb = ['chest', 'wing_l_a', 'wing_l_b', 'wing_l_c']
    k.add(web, mix('#5da188', '#a3d8b6', smooth(0, 1, web.t)), 'membrane', wb, mirror=True, smooth=True, glow=.04)
    k.add(tube(seams[-1], .011, 5, 26), '#e8d8a8', 'skin', wb, mirror=True)
    for s in seams[:-1]: k.add(tube(s, [.013] + [.010] * (len(s) - 2) + [.007], 5, 10), '#7fb898', 'skin', wb, mirror=True)

    # Tails: layers of long tufts, cream at the foot, coral at the end
    tb = [f'tail_l_{i}' for i in range(1, 5)]
    c = curve(TAIL, 41); ways = np.gradient(c, axis=0)
    thick = lambda t: np.interp(t, [0, .15, .4, .68, .88, 1], [.07, .13, .25, .33, .27, .10])
    def shade(t, u): # t along the tail, u along the tuft
        a = mix('#e9d3b4', PEACH, smooth(.1, .45, t)); b = mix('#f08f76', CORAL, smooth(.55, .95, t))
        return mix(a * np.ones(3), b, smooth(.36, .60, t + .22 * (u - .4)))
    k.add(tube([c[i] for i in range(0, 41, 4)], [thick(i / 40) * .86 for i in range(0, 41, 4)], 10, 18), lambda v, n: shade(np.clip((v[:, 2] - 1.02) / 1.6, 0, 1), .3) * .85, 'feather', tb, mirror=True)
    rows = 8
    for i in range(rows):
        t = .05 + .90 * i / (rows - 1); j = t * 40; q = np.array([np.interp(j, range(41), c[:, a]) for a in range(3)]); w = unit([np.interp(j, range(41), ways[:, a]) for a in range(3)])
        s = unit(np.cross(w, V(1, 0, 0))); o = np.cross(s, w); count = int(np.interp(t, [0, .5, 1], [5, 7, 6]))
        for a in range(count):
            g = 2 * math.pi * (a + .5 * (i % 2)) / count + r.uniform(-.15, .15); d = s * math.cos(g) + o * math.sin(g)
            L = np.interp(t, [0, .3, .7, 1], [.36, .52, .62, .50]) * r.uniform(.88, 1.12)
            m = leaf(q + d * thick(t) * .72, unit(w + d * np.interp(t, [0, .5, .8, 1], [.22, .42, .40, .22])), d, L, L * .56, .12, -.30, .022, 4, (.35, .85, 1, .85, .5, .03))
            k.add(m, np.array([shade(t, u) for u in m.t]) * r.uniform(.90, 1.08) * (.9 + .18 * m.t[:, None]), 'feather', tb, mirror=True)
    w = unit(ways[-1])
    for i in range(7):
        d = unit(np.cross(w, V(math.cos(i * .9), .2, math.sin(i * .9)))); m = leaf(c[-1] - w * (.28 - .03 * i) + d * .04, w + d * (.34 - .03 * i), d, .56, .27, .1, -.3, .02, 4, (.5, .9, 1, .8, .45, .03)); k.add(m, mix(CORAL, '#f58a76', m.t), 'feather', 'tail_l_4', mirror=True)

    # Gliding harness ------------------------------------------------------
    seat = V(0, -.27, 1.38)
    k.sockets(seat, seat + V(-.17, .44, .20), (-.42, -.10, .80), 'body', (0, 1.72, 1.80), 'head', (0, 1.02, 2.3))
    k.layer = 'saddle'
    k.seat(seat, .56, .42, .34, color=PLUM, shell='#4d3038', rim=GOLD, rim_kind='metal', panel=PLUM, emblem=None, caps=GOLD, sag=.07)
    k.add(hull([seat + V(x, y, z) for x, y, z in ((-.16, .26, -.12), (.16, .26, -.12), (-.16, -.26, -.12), (.16, -.26, -.12), (-.13, .22, -.24), (.13, .22, -.24), (-.13, -.24, -.24), (.13, -.24, -.24))], .02), '#4d3038', 'leather', 'body')
    k.handle(seat + V(-.16, .37, -.08), seat + V(.16, .37, -.08), .25, (0, .12, 1), .024)
    for sx in (-1, 1):   # side flaps that lie on the flanks
        flap = []
        P, O = k.loop((0, -.27, .92), (0, 1, 0), 90 - sx * 28, 90 - sx * 74, 6, .012); rows_ = np.linspace(-1, 1, 7)
        v = [p + V(0, y * .25 * (1 - .28 * i / 5), 0) + o * .012 for i, (p, o) in enumerate(zip(P, O)) for y in rows_]
        v += [p + V(0, y * .25 * (1 - .28 * i / 5), 0) - o * .006 for i, (p, o) in enumerate(zip(P, O)) for y in rows_]
        f = [(i * 7 + j, i * 7 + j + 1, i * 7 + j + 8, i * 7 + j + 7) for i in range(5) for j in range(6)]
        f += [tuple(a + 42 for a in q[::-1]) for q in f]
        k.add(M(v, f if sx < 0 else [q[::-1] for q in f]), PINK, 'leather', 'skin', smooth=True)
        rim = [v[i * 7] for i in range(6)] + [v[35 + j] for j in range(1, 7)] + [v[i * 7 + 6] for i in range(4, -1, -1)]
        k.add(tube(rim, .014, 5, 18), GOLD, 'metal', 'skin', smooth=True)
    k.girth((0, -.12, .92), (0, 1, 0), 60, 480, .075, .008, 30, buckles=(190, 350))
    k.girth((0, .16, .98), (0, 1, .12), 52, 488, .07, .008, 28)
    k.stirrup((-.365, -.10, 1.02), .15, 'body', size=.062); k.stirrup((.365, -.10, 1.02), .15, 'body', side=1, size=.062)
    # breast collar: over the shoulders and down to the gem, then between the forelegs to the girth
    def lay(points, n, lift=.010):
        q = [k._fit().find_nearest(Vector(tuple(p))) for p in curve([V(p) for p in points], n)]; O = np.array([tuple(h[1]) for h in q])
        for _ in range(3): O[1:-1] = (O[:-2] + O[1:-1] * 2 + O[2:]) / 4
        P = np.array([tuple(h[0]) for h in q]); P[1:-1] = (P[:-2] + P[1:-1] * 2 + P[2:]) / 4
        O /= np.linalg.norm(O, axis=1)[:, None]; return P + O * lift, O
    for sx in (-1, 1):
        P, O = lay([(sx * .15, .14, 1.36), (sx * .23, .36, 1.42), (sx * .26, .62, 1.40), (sx * .20, .80, 1.22), (sx * .05, .85, 1.03)], 15); k.strap(P, O, .075)
        k.buckle(P[11] + O[11] * .014, O[11], P[12] - P[10], .048)
    P, O = lay([(0, .84, 1.04), (0, .74, .84), (0, .45, .64), (0, .15, .60)], 9); k.strap(P, O, .075)
    # crupper: from the seat around the rump, below the tails
    P, O = lay([(-.17, -.48, 1.25), (-.30, -.72, 1.12), (-.24, -.95, .92), (0, -1.05, .82), (.24, -.95, .92), (.30, -.72, 1.12), (.17, -.48, 1.25)], 23, .012); k.strap(P, O, .065)

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([seat + V(sx * .235, .26, -.05), seat + V(sx * .255, 0, -.10), seat + V(sx * .235, -.26, -.04)], .017, 5, 8), GOLD, 'metal', 'seat', smooth=True)
        k.add(tube([seat + V(sx * .16, .37, -.08), seat + V(sx * .235, .33, -.13), seat + V(sx * .235, .20, -.10)], .020, 6, 10), GOLD, 'metal', 'seat', smooth=True)
        P, O = k.loop((0, .16, .98), (0, 1, .12), 199 if sx < 0 else -21, 201 if sx < 0 else -19, 3, .02); k.buckle(P[1], O[1], (0, 0, 1), .052)
        q = lay([(sx * .29, -.70, 1.13), (sx * .295, -.75, 1.10), (sx * .29, -.80, 1.06)], 3, .024); k.buckle(q[0][1], q[1][1], (0, 1, .6), .045, emblem=True)
    k.layer = 'advanced'
    p, n = k.on_body((0, 3, 1.04), (0, -1, 0), .03); k.gem(p, n, (0, 0, 1), .085, '#b77df2')
    for sx in (-1, 1): k.gem(seat + V(sx * .195, .36, .0), (sx, .3, 0), (0, 0, 1), .034, '#b77df2', 'seat')
    k.gem(seat + V(0, -.345, .372), (0, .95, .31), (0, 0, 1), .034, '#b77df2', 'seat')
    k.layer = 'armor'
    for i, y in enumerate((.46, .56, .66, .76)):   # neck guard: plates that overlap like tiles
        for x in (-.15, 0, .15):
            p, n = k.on_body((x, y, 3), (0, -.25, -1)); k.add(plate(p + n * (.030 + .004 * (3 - i)), n + V(x, .1, .15), (0, -1, -.3), (.090, .095), .026, i, 6, 0, .5), '#8d7a86' if x else '#a58d92', 'metal', ['chest', 'neck1', 'neck2'])
            if not x: k.add(ball(p + n * .062, .016, 1), GOLD, 'metal', ['chest', 'neck1', 'neck2'])
    k.layer = 'bags'
    k.roll(seat + V(-.27, -.43, -.165), seat + V(.27, -.43, -.165), .068, '#7d8f72', 'body')
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.56, 1.03), (-sx, 0, 0), .004); k.bag(p, n, (0, 0, 1), (.21, .18, .11), bone='body', buckle=False)
    k.layer = 'decor'
    for sx in (-1, 1):
        k.rein([seat + V(sx * .13, .40, .10), (sx * .36, .50, 1.50), (sx * .36, .88, 1.60), H(sx * .27, 1.20, 1.70)], .009, bone=['seat', 'chest', 'neck1', 'neck2', 'head'])
        s = seat + V(sx * .16, .40, .02); m = join([leaf(s, (sx * .6, .1 * a, -.9), (sx, 0, .3), .20, .055, .1, .1, .008, 4) for a in (-3, 0, 3)]); k.add(m, along(s, s + V(sx * .1, 0, -.18), (0, '#eac7a0'), (1, CORAL)), 'feather', 'seat')
    P, O = k.loop(H(0, 1.0, 1.66), (0, .75, .66), 150, 390, 30, .012); k.strap(P, O, .034, .010, bone='head')

def _web(top, low, scallop, across, down):
    """Skin with ribs: ribs run from top[i] to low[i]; between them the lower edge is drawn up. Returns the sheet and [ribs..., edge]."""
    v, t, n = [], [], len(top) - 1; line = curve(top, 200); marks = [int(np.argmin(np.linalg.norm(line - p, axis=1))) for p in top]
    cols = n * across + 1
    def at(i, a):
        s, f = min(i // across, n - 1), 0; f = (i - s * across) / across
        x = np.interp(marks[s] + (marks[s + 1] - marks[s]) * f, range(200), line[:, 0]); p = np.array([np.interp(marks[s] + (marks[s + 1] - marks[s]) * f, range(200), line[:, q]) for q in range(3)])
        e = low[s] * (1 - f) + low[s + 1] * f; e = e + (p - e) * scallop[s] * 4 * f * (1 - f)
        belly = V(-.02, -.07, 0) * math.sin(math.pi * a) * (1 - i / cols)
        return p + (e - p) * a + belly
    for j in range(down + 1):
        for i in range(cols): v.append(at(i, j / down)); t.append(j / down)
    f = [(j * cols + i, j * cols + i + 1, (j + 1) * cols + i + 1, (j + 1) * cols + i) for j in range(down) for i in range(cols - 1)]
    m = M(v, f); m.t = np.array(t)
    ribs = [[at(s * across, a) for a in np.linspace(0, 1, 6)] for s in range(1, n)] + [[at(i, a) for a in np.linspace(0, 1, 6)] for i in (across // 2, across + across // 2)]
    return m, ribs + [[at(i, 1.0) for i in range(cols)]]
